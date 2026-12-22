"""Port of StudioAivisOnnx343.Describe / ReadStyleE10d1b for bounded offline inspection.
Reads only ModelProto metadata_props (field 14). Does not load ONNX or execute model.
"""
import base64, json, math, struct, ast, os, hashlib

def _varint(f,end):
    value=0
    for i in range(10):
        if f.tell()>=end:raise ValueError('truncated protobuf')
        b=f.read(1)
        if not b:raise ValueError('truncated protobuf')
        n=b[0];value|=(n&127)<<(7*i)
        if n<128:
            if i==9 and n>1:raise ValueError('varint overflow')
            return value
    raise ValueError('varint overflow')

def _fields(f,end):
    count=0
    while f.tell()<end:
        count+=1
        if count>100000:raise ValueError('protobuf field limit')
        tag=_varint(f,end);key,wire=tag>>3,tag&7
        if not key:raise ValueError('invalid protobuf field')
        if wire==0:_varint(f,end);continue
        if wire in (1,5):size=8 if wire==1 else 4
        elif wire==2:size=_varint(f,end)
        else:raise ValueError('unsupported protobuf wire')
        start=f.tell();stop=start+size
        if stop>end:raise ValueError('protobuf field exceeds file')
        yield key,wire,start,stop
        f.seek(stop)

def _style(encoded):
    if not isinstance(encoded,str) or len(encoded)>4*1024*1024:raise ValueError('style metadata limit')
    data=base64.b64decode(encoded,validate=True)
    if len(data)<10 or data[:8]!=b'\x93NUMPY\x01\x00':raise ValueError('style NPY version')
    h=struct.unpack_from('<H',data,8)[0]
    if not 1<=h<=4096 or 10+h>len(data):raise ValueError('style NPY header length')
    header=ast.literal_eval(data[10:10+h].decode('ascii').strip());shape=header.get('shape')
    if set(header)!= {'descr','fortran_order','shape'} or header['descr']!='<f4' or header['fortran_order'] is not False or type(shape) is not tuple or len(shape)!=2 or type(shape[0]) is not int or not 1<=shape[0]<=2048 or shape[1]!=256 or len(data)!=10+h+shape[0]*1024:raise ValueError('style NPY dtype/order/shape')
    style=struct.unpack_from('<256f',data,10+h)
    if any(not math.isfinite(v) or abs(v)>1000 for v in style):raise ValueError('style NPY invalid values')
    return list(style)

def inspect_aivmx278(path):
    if not isinstance(path,str) or '\0' in path:raise ValueError('AIVMX path')
    size=os.path.getsize(path)
    if size<32:raise ValueError('AIVMX size')
    fields={};seen=set();graph=False;total=0
    with open(path,'rb') as f:
        for key,wire,start,stop in _fields(f,size):
            if key==7 and wire==2:graph=True
            if key!=14 or wire!=2:continue
            # Official manifests can include inline speaker portraits / audio.
            # Keep a total 8 MiB envelope; only the manifest may exceed 5 MiB.
            total+=stop-start
            if total>8*1024*1024:raise ValueError('metadata limit')
            pair={}
            for k,w,a,b in _fields(f,stop):
                if k not in (1,2) or w!=2 or k in pair:raise ValueError('invalid metadata entry')
                pair[k]=(a,b)
            if set(pair)!={1,2} or not 0<pair[1][1]-pair[1][0]<=1024:raise ValueError('invalid metadata entry')
            a,b=pair[1];f.seek(a);name=f.read(b-a).decode('utf8')
            if name in seen or len(seen)>=128:raise ValueError('duplicate metadata')
            seen.add(name)
            a,b=pair[2]
            limits={'aivm_manifest':8*1024*1024,'aivm_hyper_parameters':1024*1024,'aivm_style_vectors':4*1024*1024}
            if stop-start>(8 if name=='aivm_manifest' else 5)*1024*1024 or (name in limits and b-a>limits[name]):raise ValueError('metadata limit')
            if name in limits:
                f.seek(a);fields[name]=f.read(b-a).decode('utf8')
        if not graph:raise ValueError('ONNX graph absent')
        manifest=json.loads(fields['aivm_manifest']);hp=json.loads(fields['aivm_hyper_parameters'])['data']
        if manifest['manifest_version']!='1.0' or manifest['model_format']!='ONNX' or manifest['model_architecture']!='Style-Bert-VITS2 (JP-Extra)':raise ValueError('AIVMX 1.0 JP-Extra only')
        speakers=manifest['speakers']
        if len(speakers)!=1 or type(speakers[0]['local_id']) is not int or speakers[0]['local_id']!=0 or 'ja' not in speakers[0]['supported_languages']:raise ValueError('single Japanese speaker id 0 only')
        rate=hp['sampling_rate'];blank=hp['add_blank'];name=manifest['name'];license=manifest.get('license','')
        if type(rate) is not int or not 16000<=rate<=48000 or type(blank) is not bool or not isinstance(name,str) or not 1<=len(name)<=80 or not isinstance(license,str) or len(license)>16000:raise ValueError('invalid AIVMX metadata')
        style=_style(fields['aivm_style_vectors']);f.seek(0);sha=hashlib.sha256()
        while True:
            block=f.read(1024*1024)
            if not block:break
            sha.update(block)
        if f.tell()!=size:raise ValueError('model changed')
    return {'name':name,'license':license,'sample_rate':rate,'add_blank':blank,'style':style,'sha256':sha.hexdigest(),'bytes':size,'metadata_only':True}
