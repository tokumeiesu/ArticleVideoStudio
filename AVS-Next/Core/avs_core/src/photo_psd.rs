//! Bounded PSD v1 RGB8 raster subset. No silent flattening of unsupported layers.
//! Layer records in PSD are front-to-back; AVS placements are inserted back-to-front.
use super::*;
use std::{io::{Read, Write}, path::Path};
const MAX_FILE:usize=128*1024*1024;
const MAX_TOTAL:u64=32*1024*1024; // document-sized pixels summed over layers
const MAX_LAYERS:usize=32;
struct Reader<'a>{b:&'a [u8],p:usize}
impl<'a> Reader<'a>{
 fn new(b:&'a [u8])->Self{Self{b,p:0}}
 fn left(&self)->usize{self.b.len()-self.p}
 fn take(&mut self,n:usize)->R<&'a [u8]>{let end=self.p.checked_add(n).ok_or("PSD length overflow")?;let v=self.b.get(self.p..end).ok_or("truncated PSD")?;self.p=end;Ok(v)}
 fn u8(&mut self)->R<u8>{Ok(self.take(1)?[0])}
 fn u16(&mut self)->R<u16>{Ok(u16::from_be_bytes(self.take(2)?.try_into().unwrap()))}
 fn i16(&mut self)->R<i16>{Ok(self.u16()? as i16)}
 fn u32(&mut self)->R<u32>{Ok(u32::from_be_bytes(self.take(4)?.try_into().unwrap()))}
 fn i32(&mut self)->R<i32>{Ok(self.u32()? as i32)}
 fn block(&mut self)->R<Reader<'a>>{let n=self.u32()? as usize;Ok(Reader::new(self.take(n)?))}
 fn done(&self)->R<()>{require(self.left()==0,"unexpected trailing PSD data")}
}
struct Layer {name:String,visible:bool,opacity:u8,blend:visual::Blend,rect:[usize;4],channels:Vec<(i16,usize)>,section:u32}
// PSD records are top-to-bottom. The reversed event stream builds INP Nodes
// bottom-to-top, preserving group hierarchy without flattening raster layers.
#[derive(Debug)]
enum Group618 { Part, Divider, Header(String,bool) }
struct Pixels {name:String,visible:bool,opacity:u8,blend:visual::Blend,rgba:image::RgbaImage}
struct Document {w:u32,h:u32,layers:Vec<Pixels>}
fn bounded(w:u32,h:u32,n:usize)->R<()>{require(w>0&&h>0&&w<=raster::MAX_DIMENSION&&h<=raster::MAX_DIMENSION&&n>0&&n<=MAX_LAYERS&&u64::from(w)*u64::from(h)*n as u64<=MAX_TOTAL,"PSD image/layer memory budget exceeded")}
fn packbits(src:&[u8],width:usize)->R<Vec<u8>>{
 let mut r=Reader::new(src);let mut out=Vec::with_capacity(width);
 while r.left()>0 {let n=r.u8()? as i8;match n {
  0..=127=>{let count=n as usize+1;require(out.len()+count<=width,"PSD PackBits row overflow")?;out.extend_from_slice(r.take(count)?);},
  -127..=-1=>{let count=(1i16-n as i16) as usize;require(out.len()+count<=width,"PSD PackBits row overflow")?;let v=r.u8()?;out.resize(out.len()+count,v);},
  -128=>{},
 }}require(out.len()==width,"PSD PackBits row length mismatch")?;Ok(out)
}
fn planes(r:&mut Reader<'_>,w:usize,h:usize,count:usize)->R<Vec<Vec<u8>>>{
 let compression=r.u16()?;let size=w.checked_mul(h).ok_or("PSD plane overflow")?;
 match compression {
  0=>(0..count).map(|_|Ok(r.take(size)?.to_vec())).collect(),
  1=>{let rows=count.checked_mul(h).ok_or("PSD row overflow")?;let lengths:Vec<_>=(0..rows).map(|_|r.u16().map(usize::from)).collect::<R<_>>()?;let mut result=Vec::with_capacity(count);
   for ch in 0..count{let mut p=Vec::with_capacity(size);for y in 0..h{p.extend(packbits(r.take(lengths[ch*h+y])?,w)?);}result.push(p);}Ok(result)},
  _=>Err("PSD compression not supported (only Raw / PackBits RLE)".into()),
 }
}
fn layer_name(extra:&mut Reader<'_>,groups:bool)->R<(String,u32)>{
 let mut section=0;let mut seen_section=false;
 let mask=extra.block()?;require(mask.left()==0,"PSD layer masks not supported")?;
 let ranges=extra.block()?; // Default blending ranges are 0,0,255,255 for source and destination.
 require(ranges.b.chunks_exact(4).remainder().is_empty()&&ranges.b.chunks_exact(4).all(|c|c==[0,0,255,255]),"PSD custom blend ranges not supported")?;
 let n=extra.u8()? as usize;let mut name:String=extra.take(n)?.iter().map(|&b|char::from(b)).collect();extra.take((4-(n+1)%4)%4)?;
 while extra.left()>0{
  if extra.left()<12 {require(extra.take(extra.left())?.iter().all(|&x|x==0),"invalid PSD extra padding")?;break;}
  require(extra.take(4)?==b"8BIM","unsupported PSD additional layer signature")?;let key=extra.take(4)?;let mut value=extra.block()?;let len=value.left();
  match key{
   b"luni"=>{let count=value.u32()? as usize;require(count<=256&&count.checked_mul(2).is_some_and(|n|n<=value.left()&&value.left()-n<=3),"invalid PSD Unicode layer name")?;let units=(0..count).map(|_|value.u16()).collect::<R<Vec<_>>>()?;require(value.take(value.left())?.iter().all(|&b|b==0),"invalid PSD Unicode padding")?;name=String::from_utf16(&units).map_err(|_|"invalid PSD Unicode layer name")?;if name.ends_with('\0'){name.pop();}},
   b"lyid"=>{require(len==4,"invalid PSD layer ID")?;},
   b"iOpa"=>{require((len==1||len==4)&&value.u8()?==255&&value.take(value.left())?.iter().all(|&b|b==0),"PSD non-default fill opacity not supported")?;},
   b"lsct" if groups=>{require(!seen_section&&[4,12,16].contains(&len),"invalid PSD folder record")?;seen_section=true;section=value.u32()?;require((1..=4).contains(&section),"invalid PSD folder type")?;if section==4{ return Err("PSD folder type 4 unsupported".into()); }if len>=12{require(value.take(4)?==b"8BIM","invalid PSD folder signature")?;let blend=value.take(4)?;require(blend==b"pass"||blend==b"norm","PSD special group blend unsupported")?;}if len==16{require(value.u32()?==0,"PSD artboard group unsupported")?;}value.done()?;},
   _=>return Err(format!("unsupported PSD layer feature: {}",String::from_utf8_lossy(key))),
  }
  if len%2!=0{extra.take(1)?;}
 }
 if name.trim().is_empty(){name="レイヤー".into();}require(valid_name(&name)&&!name.contains('\0'),"invalid PSD layer name")?;Ok((name,section))
}
fn decode(bytes:&[u8])->R<Document>{Ok(decode618(bytes,false)?.0)}
fn decode618(bytes:&[u8],groups:bool)->R<(Document,Vec<Group618>)>{
 require(bytes.len()<=MAX_FILE,"PSD file too large")?;let mut r=Reader::new(bytes);
 require(r.take(4)?==b"8BPS"&&r.u16()?==1,"only PSD version 1 supported (not PSB)")?;
 require(r.take(6)?.iter().all(|&x|x==0),"invalid PSD reserved bytes")?;let channels=r.u16()?;let h=r.u32()?;let w=r.u32()?;
 require((3..=4).contains(&channels)&&r.u16()?==8&&r.u16()?==3,"only RGB 8-bit PSD supported")?;bounded(w,h,1)?;
 require(r.block()?.left()==0,"unsupported PSD color mode data")?;
 // Resources: profile and other display metadata are not retained; explicitly disclosed in GUI.
 let _resources=r.block()?;let mut section=r.block()?;
 let mut info=if section.left()==0{Reader::new(&[])}else{section.block()?};
 if section.left()>0{let mut mask=section.block()?;
    if mask.left()!=0{
      // Kind 128 stores per-layer masks. The bytes here are UI overlay colour/opacity, not a raster mask.
      // Real per-layer mask data are still refused by layer_name.
      require([13,14].contains(&mask.left()),"PSD global layer mask not supported")?;
      let ui_overlay=mask.take(13)?;
      require(ui_overlay[12]==128&&u16::from_be_bytes([ui_overlay[10],ui_overlay[11]])<=100&&mask.take(mask.left())?.iter().all(|&b|b==0),"PSD global mask overlay unsupported")?;
    }require(section.take(section.left())?.iter().all(|&x|x==0),"PSD global layer features not supported")?;}
 let signed=if info.left()==0{0}else{info.i16()?};let n=usize::from(signed.unsigned_abs());
 if n==0{
  require(channels==3,"flat PSD extra channels are ambiguous")?;require(info.take(info.left())?.iter().all(|&x|x==0),"invalid empty PSD layer section")?;
  let c=planes(&mut r,w as usize,h as usize,3)?;r.done()?;let rgba=image::RgbaImage::from_fn(w,h,|x,y|{let i=(y*w+x) as usize;image::Rgba([c[0][i],c[1][i],c[2][i],255])});return Ok((Document{w,h,layers:vec![Pixels{name:"背景".into(),visible:true,opacity:255,blend:visual::Blend::Normal,rgba}]},vec![Group618::Part]));
 }
 if groups{require(n<=128,"PSD folder record limit")?;}else{bounded(w,h,n)?;}require((channels==3&&signed>0)||(channels==4&&signed<0),"PSD extra composite channels not supported")?;
 let mut records=Vec::with_capacity(n);
 for _ in 0..n {
  let t=info.i32()?;let l=info.i32()?;let b=info.i32()?;let rr=info.i32()?;
  let count=info.u16()? as usize;require(count<=4,"PSD masks or additional channels not supported")?;
  let mut channel_data=Vec::with_capacity(count);let mut ids=HashSet::new();
  for _ in 0..count{let id=info.i16()?;let len=info.u32()? as usize;require((-1..=2).contains(&id)&&ids.insert(id)&&len>=2,"invalid PSD layer channel")?;channel_data.push((id,len));}
  require(info.take(4)?==b"8BIM","invalid PSD blend signature")?;let blend=info.take(4)?;
  let opacity=info.u8()?;require(info.u8()?==0,"PSD clipping layers not supported")?;let flags=info.u8()?;require(info.u8()?==0,"invalid PSD layer filler")?;
  let (name,section)=layer_name(&mut info.block()?,groups)?;
  if section!=0{
   require(groups&&t==b&&l==rr&&opacity==255&&(blend==b"pass"||blend==b"norm")&&flags&!0b00011111==0,"PSD only supports empty full-opacity normal/pass-through folder records")?;
   require(channel_data.iter().all(|&(_,len)|len==2),"PSD folder has raster data")?;
  }else{
   require(t>=0&&l>=0&&b>t&&rr>l&&b as u32<=h&&rr as u32<=w,"PSD layer outside canvas or empty (not supported)")?;
   require([0,1,2].iter().all(|i|ids.contains(i)),"PSD RGB channels missing")?;
   require(psd_blend930(blend).is_some()&&(!groups||blend==b"norm"),"unsupported PSD raster blend (puppet import still requires Normal)")?;
   require(flags&!0b00001111==0&&flags&1==0,"PSD locked or special layer not supported")?;
  }
  records.push(Layer{name,visible:flags&2==0,opacity,blend:psd_blend930(blend).unwrap_or(visual::Blend::Normal),rect:[l.max(0) as usize,t.max(0) as usize,rr.max(0) as usize,b.max(0) as usize],channels:channel_data,section});
 }
 let raster_count=records.iter().filter(|r|r.section==0).count();bounded(w,h,raster_count)?;
 let mut layers=Vec::with_capacity(raster_count);let mut events=Vec::with_capacity(n);
 for rec in records {
  if rec.section!=0{
   for (_,len) in rec.channels {let mut ch=Reader::new(info.take(len)?);require(ch.u16()?<=1,"PSD folder compression unsupported")?;ch.done()?;}
   events.push(if rec.section==3{Group618::Divider}else{Group618::Header(rec.name,rec.visible)});continue;
  }
  events.push(Group618::Part);let [l,t,rr,b]=rec.rect;let lw=rr-l;let lh=b-t;let mut rgba=image::RgbaImage::new(w,h);
  let mut data:HashMap<i16,Vec<u8>>=HashMap::new();for (id,len) in rec.channels{let mut ch=Reader::new(info.take(len)?);let mut p=planes(&mut ch,lw,lh,1)?;ch.done()?;data.insert(id,p.pop().unwrap());}
  for y in 0..lh{for x in 0..lw{let i=y*lw+x;rgba.put_pixel((l+x) as u32,(t+y) as u32,image::Rgba([data[&0][i],data[&1][i],data[&2][i],data.get(&-1).map_or(255,|a|a[i])]));}}
  layers.push(Pixels{name:rec.name,visible:rec.visible,opacity:rec.opacity,blend:rec.blend,rgba});
 }
 require(info.left()<=3&&info.take(info.left())?.iter().all(|&x|x==0),"unexpected PSD layer data")?;
 // Validate merged data as well; the real layer pixels are authoritative.
 let _merged=planes(&mut r,w as usize,h as usize,channels as usize)?;r.done()?;
 layers.reverse();events.reverse();require(!layers.is_empty(),"PSD has no raster parts")?;Ok((Document{w,h,layers},events))
}

pub(super) fn import(p:&mut Project,name:String,source:&str,output:&str,start:i64,duration:i64)->R<String>{
 require(valid_name(&name),"invalid PSD document name")?;
 let file=std::fs::File::open(source).map_err(|e|e.to_string())?;let mut bytes=Vec::new();file.take(MAX_FILE as u64+1).read_to_end(&mut bytes).map_err(|e|e.to_string())?;
 let doc=decode(&bytes)?;drop(bytes);
 require(p.nodes.len()+doc.layers.len()+1<=MAX_ITEMS&&p.assets.len()+doc.layers.len()<=MAX_ITEMS,"PSD project item limit")?;
 let lane=p.auto_lane(&None,start,duration)?;p.placement_range(&None,&lane,start,duration)?;
 let folder=p.id("folder")?;p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:Some("image".into()),transform:visual::Transform::default(),id:folder.clone(),name,parent:None,lane:lane.clone(),start,duration,source_in:0,asset:None,locked:false,visible:true,legacy:json!({"photo_document_v1":{"width":doc.w,"height":doc.h}})});
 let dir=Path::new(output);require(dir.is_dir(),"PSD staging directory missing")?;
 let mut selected=None;let mut fallback=String::new();
 for (i,layer) in doc.layers.into_iter().enumerate(){
  let path=dir.join(format!("layer-{i}.png"));let path_string=path.to_str().ok_or("invalid PSD staging path")?.to_owned();
  let mut file=std::fs::OpenOptions::new().write(true).create_new(true).open(&path).map_err(|e|e.to_string())?;
  image::DynamicImage::ImageRgba8(layer.rgba).write_to(&mut file,image::ImageFormat::Png).map_err(|e|e.to_string())?;file.flush().map_err(|e|e.to_string())?;drop(file);require(raster::validate_png(&path_string)?==[doc.w,doc.h],"PSD layer output size mismatch")?;
  let asset=p.id("asset")?;let id=p.id("image-layer")?;p.assets.push(Asset{id:asset.clone(),name:layer.name.clone(),kind:"image".into(),path:path_string,legacy:json!({"paint_layer":true,"width":doc.w,"height":doc.h})});
  p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform{opacity:layer.opacity as f32/255.,blend:layer.blend,..Default::default()},id:id.clone(),name:layer.name,parent:Some(folder.clone()),lane:lane.clone(),start,duration,source_in:0,asset:Some(asset),locked:false,visible:layer.visible,legacy:json!({"image_layer":true})});
  fallback=id.clone();if layer.visible{selected=Some(id);}
 }Ok(selected.unwrap_or(fallback))
}

/// Import normal RGB8 PSD raster layers into one INP1 model. All PSD
/// positions use the same document-centred coordinate frame. Do not flatten
/// unsupported Photoshop groups, clipping, masks or effects: decode rejects them.
/// The 618 entry point adds normal/pass-through full-opacity groups.
#[cfg(test)]
fn puppet_bytes617(doc:Document,name:&str)->R<Vec<u8>>{
 let events=(0..doc.layers.len()).map(|_|Group618::Part).collect();puppet_bytes618(doc,events,name)
}
fn puppet_bytes618(doc:Document,events:Vec<Group618>,name:&str)->R<Vec<u8>>{
 require(valid_name(name),"invalid PSD puppet name")?;
 let (w,h)=(doc.w,doc.h);require(w<=4096&&h<=4096,"PSD puppet texture dimensions exceed 4096")?;
 let identity=json!({"trans":[0.0,0.0,0.0],"rot":[0.0,0.0,0.0],"scale":[1.0,1.0]});
 let mut children=Vec::new();let mut textures=Vec::new();let mut total=0usize;
 for (i,layer) in doc.layers.into_iter().enumerate(){
  // Tight crop of nonzero alpha, preserving the original canvas position.
  // An empty layer keeps its name/opacity and a transparent 1x1 texture.
  let (mut l,mut t,mut rr,mut b)=(w,h,0u32,0u32);
  for (x,y,p) in layer.rgba.enumerate_pixels(){if p.0[3]!=0{l=l.min(x);t=t.min(y);rr=rr.max(x+1);b=b.max(y+1);}}
  if rr==0{l=0;t=0;rr=1;b=1;}
  let (tw,th)=(rr-l,b-t);let crop=image::imageops::crop_imm(&layer.rgba,l,t,tw,th).to_image();
  let mut png=std::io::Cursor::new(Vec::new());image::DynamicImage::ImageRgba8(crop).write_to(&mut png,image::ImageFormat::Png).map_err(|e|e.to_string())?;
  let png=png.into_inner();total=total.checked_add(png.len()+5).ok_or("PSD puppet size overflow")?;require(total<=240*1024*1024,"PSD puppet texture budget exceeded")?;textures.push(png);
  let (x,y)=(f64::from(tw)/2.0,f64::from(th)/2.0);
  let mut transform=identity.clone();transform["trans"]=json!([f64::from(l)+x-f64::from(w)/2.0,f64::from(t)+y-f64::from(h)/2.0,0.0]);
  children.push(json!({"uuid":i+2,"name":layer.name,"type":"Part","enabled":layer.visible,"zsort":i as f64,"transform":transform,"lockToRoot":false,"mesh":{"verts":[-x,-y,-x,y,x,-y,x,y],"uvs":[0.0,0.0,0.0,1.0,1.0,0.0,1.0,1.0],"indices":[0,1,2,2,1,3],"origin":[0.0,0.0]},"textures":[i,4294967295u32,4294967295u32],"blend_mode":"Normal","tint":[1.0,1.0,1.0],"screenTint":[0.0,0.0,0.0],"emissionStrength":1.0,"mask_threshold":0.5,"opacity":f64::from(layer.opacity)/255.0,"children":[]}));
 }
 let part_count=children.len();let mut next_uuid=part_count+2;let mut parts=children.into_iter();let mut stack:Vec<Vec<Value>>=vec![Vec::new()];
 for event in events{match event{
  Group618::Part=>stack.last_mut().unwrap().push(parts.next().ok_or("PSD group part count mismatch")?),
  Group618::Divider=>{require(stack.len()<32,"PSD folder nesting limit")?;stack.push(Vec::new());},
  Group618::Header(name,visible)=>{require(stack.len()>1,"unbalanced PSD folder header")?;let nested=stack.pop().unwrap();stack.last_mut().unwrap().push(json!({"uuid":next_uuid,"name":name,"type":"Node","enabled":visible,"zsort":0.0,"transform":identity.clone(),"lockToRoot":false,"children":nested}));next_uuid+=1;},
 }}require(stack.len()==1&&parts.next().is_none(),"unbalanced PSD folder records")?;let children=stack.pop().unwrap();
 let root=json!({"meta":{"name":name,"version":"v0.8.6","rigger":"","artist":"","rights":null,"copyright":"","licenseURL":"","contact":"","reference":"","thumbnailId":4294967295u32,"preservePixels":false},"physics":{"pixelsPerMeter":1000.0,"gravity":9.8},"nodes":{"uuid":1,"name":"Root","type":"Node","enabled":true,"zsort":0.0,"transform":identity,"lockToRoot":false,"children":children},"param":null,"automation":null,"animations":null,"groups":[]});
 let json=serde_json::to_vec(&root).map_err(|e|e.to_string())?;
 let mut out=b"TRNSRTS\0".to_vec();block(&mut out,&json);out.extend(b"TEX_SECT");put32(&mut out,textures.len() as u32);
 for png in textures{put32(&mut out,png.len() as u32);out.push(0);out.extend(png);}require(out.len()<=256*1024*1024,"PSD puppet size exceeded")?;Ok(out)
}
pub(super) fn convert_puppet617(source:&str,output:&str,name:&str)->R<()>{
 let mut bytes=Vec::new();std::fs::File::open(source).map_err(|e|e.to_string())?.take(MAX_FILE as u64+1).read_to_end(&mut bytes).map_err(|e|e.to_string())?;
 let (doc,events)=decode618(&bytes,true)?;drop(bytes);let model=puppet_bytes618(doc,events,name)?;
 let mut file=std::fs::OpenOptions::new().write(true).create_new(true).open(output).map_err(|e|e.to_string())?;
 file.write_all(&model).map_err(|e|e.to_string())?;file.flush().map_err(|e|e.to_string())?;drop(file);puppet::validate_new(output)
}

fn put16(out:&mut Vec<u8>,v:u16){out.extend(v.to_be_bytes());}
fn put32(out:&mut Vec<u8>,v:u32){out.extend(v.to_be_bytes());}
fn block(out:&mut Vec<u8>,data:&[u8]){put32(out,data.len() as u32);out.extend_from_slice(data);}
fn psd_blend930(key:&[u8])->Option<visual::Blend>{
 use visual::Blend::*;
 Some(match key{b"norm"=>Normal,b"mul "=>Multiply,b"scrn"=>Screen,b"over"=>Overlay,b"dark"=>Darken,b"lite"=>Lighten,_=>return None})
}
fn blend_key930(mode:visual::Blend)->&'static [u8;4]{
 use visual::Blend::*;
 match mode{Normal=>b"norm",Multiply=>b"mul ",Screen=>b"scrn",Overlay=>b"over",Darken=>b"dark",Lighten=>b"lite"}
}
fn blend_psd930(dst:&mut image::RgbaImage,src:&image::RgbaImage,mode:visual::Blend){
 use visual::Blend::*;
 if mode==Normal{image::imageops::overlay(dst,src,0,0);return;}
 for (d,s) in dst.pixels_mut().zip(src.pixels()){
  let sa=f64::from(s[3])/255.;if sa==0.{continue;}
  let da=f64::from(d[3])/255.;let a=sa+da*(1.-sa);
  for c in 0..3{
   let b=f64::from(d[c])/255.;let v=f64::from(s[c])/255.;
   let m=match mode{Multiply=>b*v,Screen=>b+v-b*v,Overlay=>if b<=0.5{2.*b*v}else{1.-2.*(1.-b)*(1.-v)},Darken=>b.min(v),Lighten=>b.max(v),Normal=>v};
   let value=(v*sa*(1.-da)+m*sa*da+b*da*(1.-sa))/a;
   d[c]=(255.*value).round().clamp(0.,255.) as u8;
  }
  d[3]=(255.*a).round() as u8;
 }
}
fn encode(doc:&Document)->R<Vec<u8>>{
 bounded(doc.w,doc.h,doc.layers.len())?;
 let n=doc.w as usize*doc.h as usize;
 // Keep peak memory and serialized size bounded, including merged planes.
 require((doc.layers.len()+1)*n*4+65536<=MAX_FILE,"PSD output too large")?;
 let mut merged=image::RgbaImage::new(doc.w,doc.h);
 for l in &doc.layers{require(l.rgba.dimensions()==(doc.w,doc.h)&&valid_name(&l.name),"invalid PSD export layer")?;if l.visible{let mut layer=l.rgba.clone();for px in layer.pixels_mut(){px.0[3]=((u32::from(px.0[3])*u32::from(l.opacity)+127)/255) as u8;}blend_psd930(&mut merged,&layer,l.blend);}}
 let alpha=merged.pixels().any(|p|p.0[3]!=255);
 let mut info=Vec::new();put16(&mut info,if alpha{(-(doc.layers.len() as i16)) as u16}else{doc.layers.len() as u16});
 for l in doc.layers.iter().rev(){
  for v in [0,0,doc.h,doc.w]{put32(&mut info,v);}put16(&mut info,4);
  for id in [0u16,1,2,65535]{put16(&mut info,id);put32(&mut info,(n+2) as u32);}
  info.extend(b"8BIM");info.extend(blend_key930(l.blend));info.extend([l.opacity,0,if l.visible{0}else{2},0]);
  let mut extra=Vec::new();put32(&mut extra,0);put32(&mut extra,0);
  let short:Vec<u8>=l.name.chars().take(255).map(|c|if c.is_ascii(){c as u8}else{b'?'}).collect();extra.push(short.len() as u8);extra.extend(&short);while extra.len()%4!=0{extra.push(0);}
  let mut unicode=Vec::new();let units:Vec<_>=l.name.encode_utf16().collect();require(units.len()<=256&&!l.name.contains('\0'),"PSD name too long")?;put32(&mut unicode,units.len() as u32);for u in units{put16(&mut unicode,u);}
  extra.extend(b"8BIMluni");block(&mut extra,&unicode);block(&mut info,&extra);
 }
 for l in doc.layers.iter().rev(){for ch in 0..4{put16(&mut info,0);info.extend(l.rgba.pixels().map(|p|p.0[ch]));}}
 if info.len()%2!=0{info.push(0);}let mut section=Vec::new();block(&mut section,&info);put32(&mut section,0);drop(info);
 let mut out=Vec::new();out.extend(b"8BPS");put16(&mut out,1);out.extend([0;6]);put16(&mut out,if alpha{4}else{3});put32(&mut out,doc.h);put32(&mut out,doc.w);put16(&mut out,8);put16(&mut out,3);put32(&mut out,0);put32(&mut out,0);block(&mut out,&section);drop(section);
 put16(&mut out,0);
 // Merged compatibility image uses white matte, matching PhotoCraft / Photoshop.
 for ch in 0..3{out.extend(merged.pixels().map(|p|((u32::from(p.0[ch])*u32::from(p.0[3])+255*(255-u32::from(p.0[3]))+127)/255) as u8));}
 if alpha{out.extend(merged.pixels().map(|p|p.0[3]));}
 require(out.len()<=MAX_FILE,"PSD output too large")?;Ok(out)
}

pub(super) fn export(p:&Project,folder:&str,path:&str)->R<usize>{
 require(!photo_clip::contains(p,folder),"release clipping chains before this operation")?;
 let f=p.node(folder)?;require(f.folder()&&f.folder_kind.as_deref()==Some("image"),"PSD export requires image document")?;
 let doc=&f.legacy["photo_document_v1"];let w=u32::try_from(doc["width"].as_u64().ok_or("missing document width")?).map_err(|_|"invalid document width")?;let h=u32::try_from(doc["height"].as_u64().ok_or("missing document height")?).map_err(|_|"invalid document height")?;
 let mut children:Vec<_>=p.nodes.iter().enumerate().filter(|(_,n)|n.parent.as_deref()==Some(folder)).collect();bounded(w,h,children.len())?;
 require((children.len()+1)*w as usize*h as usize*4+65536<=MAX_FILE,"PSD output too large")?;
 children.sort_by_key(|(i,n)|(std::cmp::Reverse(p.lanes.iter().position(|l|l.id==n.lane).unwrap_or(usize::MAX)),*i));
 let mut layers=Vec::with_capacity(children.len());
 for (_,n) in children {
  let t=n.transform;
  require(n.start==f.start&&n.duration==f.duration&&n.source_in==0&&n.transform_keys.is_empty()&&!n.locked&&t.x==0.&&t.y==0.&&t.rotation==0.&&t.scale_x.unwrap_or(t.scale)==1.&&t.scale_y.unwrap_or(t.scale)==1. ,"PSD export requires unlocked untransformed layers of full document duration")?;
  let a=n.asset.as_ref().and_then(|id|p.assets.iter().find(|a|&a.id==id)).ok_or("PSD nested layers not supported")?;
  require(a.kind=="image"&&!live_capture::is_live(&a.path),"PSD export requires static images")?;photo_effect::require_unfiltered(a)?;
  require(raster::validate_png(&a.path)?==[w,h],"PSD export requires document-sized PNG layers")?;
  let rgba=image::open(&a.path).map_err(|e|e.to_string())?.into_rgba8();require(rgba.dimensions()==(w,h),"PSD source dimensions changed")?;
  layers.push(Pixels{name:n.name.clone(),visible:n.visible,opacity:(t.opacity*255.).round() as u8,blend:t.blend,rgba});
 }
 let count=layers.len();let bytes=encode(&Document{w,h,layers})?;
 require(Path::new(path).extension().and_then(|s|s.to_str()).is_some_and(|s|s.eq_ignore_ascii_case("psd")),"PSD output extension required")?;
 let mut file=std::fs::OpenOptions::new().write(true).create_new(true).open(path).map_err(|e|e.to_string())?;
 let result=file.write_all(&bytes).and_then(|_|file.sync_all());drop(file);if let Err(e)=result{let _=std::fs::remove_file(path);return Err(e.to_string());}Ok(count)
}

// Flat export shares PSD layer coordinates/order but accepts a saved PNG
// effect render as the visible source. It never mutates the project.
pub(super) fn export_flat929(p:&Project,folder:&str,path:&str,format:&str,quality:u8)->R<[u32;2]>{
 let ext=Path::new(path).extension().and_then(|v|v.to_str()).unwrap_or("").to_ascii_lowercase();
 require((format=="png"&&ext=="png")||(format=="jpeg"&&matches!(ext.as_str(),"jpg"|"jpeg")),"PNG/JPEG output extension required")?;
 require((1..=100).contains(&quality),"JPEG quality out of range")?;
 require(!photo_clip::contains(p,folder),"flat export does not yet support clipping chains")?;
 let f=p.node(folder)?;
 require(f.folder()&&f.folder_kind.as_deref()==Some("image"),"flat export requires image document")?;
 let doc=&f.legacy["photo_document_v1"];let w=u32::try_from(doc["width"].as_u64().ok_or("missing document width")?).map_err(|_|"invalid document width")?;let h=u32::try_from(doc["height"].as_u64().ok_or("missing document height")?).map_err(|_|"invalid document height")?;
 let mut children:Vec<_>=p.nodes.iter().enumerate().filter(|(_,n)|n.parent.as_deref()==Some(folder)&&n.visible).collect();
 bounded(w,h,children.len().max(1))?;
 children.sort_by_key(|(i,n)|(std::cmp::Reverse(p.lanes.iter().position(|l|l.id==n.lane).unwrap_or(usize::MAX)),*i));
 let mut merged=image::RgbaImage::new(w,h);
 for (_,n) in children {
  let t=n.transform;
  require(n.start==f.start&&n.duration==f.duration&&n.source_in==0&&n.transform_keys.is_empty()&&t.x==0.&&t.y==0.&&t.rotation==0.&&t.scale_x.unwrap_or(t.scale)==1.&&t.scale_y.unwrap_or(t.scale)==1.&&t.blend==visual::Blend::Normal,"flat export requires full-duration normal untransformed image layers")?;
  let a=n.asset.as_ref().and_then(|id|p.assets.iter().find(|a|&a.id==id)).ok_or("flat export does not yet support nested folders")?;
  require(a.kind=="image"&&!live_capture::is_live(&a.path)&&raster::validate_png(&a.path)?==[w,h],"flat export requires document-sized static PNG layers")?;
  let mut layer=image::open(&a.path).map_err(|e|e.to_string())?.into_rgba8();
  require(layer.dimensions()==(w,h),"flat export source dimensions changed")?;
  for px in layer.pixels_mut(){px.0[3]=(f32::from(px.0[3])*t.opacity).round() as u8;}
  image::imageops::overlay(&mut merged,&layer,0,0);
 }
 // No overwrite, and never touch a project source or an earlier export.
 let mut buf=std::io::Cursor::new(Vec::new());
 if format=="png"{
  image::DynamicImage::ImageRgba8(merged).write_to(&mut buf,image::ImageFormat::Png).map_err(|e|e.to_string())?;
 }else{
  let flat=image::RgbImage::from_fn(w,h,|x,y|{let px=merged.get_pixel(x,y).0;let a=u32::from(px[3]);image::Rgb([0,1,2].map(|c|((u32::from(px[c])*a+255*(255-a)+127)/255) as u8))});
  image::codecs::jpeg::JpegEncoder::new_with_quality(&mut buf,quality).encode_image(&flat).map_err(|e|e.to_string())?;
 }
 require(buf.get_ref().len()<=MAX_FILE,"PNG/JPEG output too large")?;
 let mut f=std::fs::OpenOptions::new().write(true).create_new(true).open(path).map_err(|e|e.to_string())?;
 let result=f.write_all(buf.get_ref()).and_then(|_|f.sync_all());drop(f);
 if let Err(e)=result{let _=std::fs::remove_file(path);return Err(e.to_string());}
 Ok([w,h])
}

#[cfg(test)]mod tests{
 use super::*;
 #[test]fn nested_psd618_preserves_nodes(){
  let src=include_bytes!("../../../Tests/fixtures/niji618_groups.psd");assert!(decode(src).is_err());
  let (doc,events)=decode618(src,true).unwrap();assert_eq!(doc.layers.len(),3);
  let bytes=puppet_bytes618(doc,events,"Groups").unwrap();let mut reader=Reader::new(&bytes);assert_eq!(reader.take(8).unwrap(),b"TRNSRTS\0");let root:Value=serde_json::from_slice(reader.block().unwrap().b).unwrap();
  let c=root["nodes"]["children"].as_array().unwrap();assert_eq!(c.len(),2);assert_eq!(c[0]["name"],"Bottom");assert_eq!(c[1]["name"],"Outer");assert_eq!(c[1]["enabled"],false);assert_eq!(c[1]["type"],"Node");assert_eq!(c[1]["children"][0]["name"],"Face");assert_eq!(c[1]["children"][1]["children"][0]["name"],"Eye");assert_eq!(c[1]["children"][1]["children"][0]["opacity"],128.0/255.0);
  assert_eq!(reader.take(8).unwrap(),b"TEX_SECT");assert_eq!(reader.u32().unwrap(),3);
  let (doc,_)=decode618(src,true).unwrap();assert!(puppet_bytes618(doc,vec![Group618::Header("bad".into(),true)],"bad").is_err());
 }
 #[test]fn puppet617_offset_layers(){
  for src in [include_bytes!("../../../Tests/fixtures/photocraft397_raw.psd").as_slice(),include_bytes!("../../../Tests/fixtures/photocraft397_rle.psd").as_slice()]{
   let bytes=puppet_bytes617(decode(src).unwrap(),"PSD puppet").unwrap();let mut r=Reader::new(&bytes);assert_eq!(r.take(8).unwrap(),b"TRNSRTS\0");let root:Value=serde_json::from_slice(r.block().unwrap().b).unwrap();let children=root["nodes"]["children"].as_array().unwrap();assert_eq!(children.len(),2);assert_eq!(children[0]["name"],"背景");assert_eq!(children[1]["name"],"上層");assert_eq!(children[1]["enabled"],false);assert_eq!(children[1]["zsort"],1.0);assert_eq!(children[1]["opacity"],128.0/255.0);assert_eq!(children[1]["transform"]["trans"],json!([0.0,0.5,0.0]));
   assert_eq!(r.take(8).unwrap(),b"TEX_SECT");assert_eq!(r.u32().unwrap(),2);for i in 0..2{let len=r.u32().unwrap() as usize;assert_eq!(r.u8().unwrap(),0);let png=image::load_from_memory(r.take(len).unwrap()).unwrap().into_rgba8();if i==1{assert_eq!(png.dimensions(),(2,2));assert_eq!(png.get_pixel(0,0).0,[10,20,30,40]);assert_eq!(png.get_pixel(1,1).0,[100,110,120,130]);}}r.done().unwrap();
  }
 }
 #[test]fn rgb8_roundtrip_preserves_layers(){let doc=Document{w:3,h:2,layers:vec![Pixels{name:"背景".into(),visible:true,opacity:255,blend:visual::Blend::Normal,rgba:image::RgbaImage::from_pixel(3,2,image::Rgba([2,5,6,100]))},Pixels{name:"上層".into(),visible:false,opacity:127,blend:visual::Blend::Normal,rgba:image::RgbaImage::from_pixel(3,2,image::Rgba([9,12,13,42]))}]};let bytes=encode(&doc).unwrap();let back=decode(&bytes).unwrap();assert_eq!(back.layers.len(),2);for(a,b)in doc.layers.iter().zip(&back.layers){assert_eq!(a.name,b.name);assert_eq!(a.visible,b.visible);assert_eq!(a.opacity,b.opacity);assert_eq!(a.rgba,b.rgba);}for n in 0..bytes.len(){assert!(decode(&bytes[..n]).is_err(),"accepted truncation {n}");}}
 #[test]fn rle_strict_row(){assert_eq!(packbits(&[1,5,6,254,9,128],5).unwrap(),vec![5,6,9,9,9]);assert!(packbits(&[254,9],2).is_err());assert!(packbits(&[2,5,6],3).is_err());assert!(packbits(&[0,1],2).is_err());}
 #[test]fn offset_layer_fixtures(){
  for bytes in [include_bytes!("../../../Tests/fixtures/photocraft397_raw.psd").as_slice(),include_bytes!("../../../Tests/fixtures/photocraft397_rle.psd").as_slice()]{
   let doc=decode(bytes).unwrap();assert_eq!((doc.w,doc.h),(4,3));assert_eq!(doc.layers.len(),2);assert_eq!(doc.layers[0].name,"背景");assert_eq!(doc.layers[1].name,"上層");assert!(!doc.layers[1].visible);assert_eq!(doc.layers[1].opacity,128);assert_eq!(doc.layers[1].rgba.get_pixel(0,0).0,[0,0,0,0]);assert_eq!(doc.layers[1].rgba.get_pixel(1,1).0,[10,20,30,40]);assert_eq!(doc.layers[1].rgba.get_pixel(2,2).0,[100,110,120,130]);
   let mut invalid=bytes.to_vec();invalid[25]=4;assert!(decode(&invalid).is_err());
  }
 }

 #[test]fn export_photo_flat929_is_read_only_and_refuses_overwrite(){
  let root=std::env::temp_dir().join(format!("avs929-flat-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));
  std::fs::create_dir_all(&root).unwrap();
  let src=root.join("source.png");image::RgbaImage::from_pixel(12,7,image::Rgba([200,0,0,128])).save(&src).unwrap();
  let before=std::fs::read(&src).unwrap();
  let mut e=Engine::default();
  let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
  run(&mut e,json!({"op":"create_photo_document","name":"AVS929","path":src,"start":0,"duration":1000,"expected_revision":0})).unwrap();
  let folder=e.project.node(&e.selection[0]).unwrap().parent.clone().unwrap();let revision=e.revision;
  let png=root.join("out.png");let jpeg=root.join("out.jpg");
  let call=|e:&mut Engine,path:&Path,format:&str,rev:u64|run(e,json!({"op":"export_photo_flat929","folder":folder,"path":path,"format":format,"quality":92,"expected_revision":rev}));
  assert!(call(&mut e,&png,"png",revision+1).is_err());assert!(!png.exists());
  assert_eq!(call(&mut e,&png,"png",revision).unwrap()["width"],12);
  assert_eq!(image::open(&png).unwrap().into_rgba8().get_pixel(0,0).0,[200,0,0,128]);
  assert!(call(&mut e,&png,"png",revision).is_err());
  call(&mut e,&jpeg,"jpeg",revision).unwrap();
  let px=image::open(&jpeg).unwrap().into_rgb8().get_pixel(0,0).0;
  assert!((224..=230).contains(&px[0])&&(124..=130).contains(&px[1])&&(124..=130).contains(&px[2]));
  assert_eq!(e.revision,revision);assert_eq!(std::fs::read(src).unwrap(),before);
  std::fs::remove_dir_all(root).unwrap();
 }


 #[test]fn psd_vendor930_multiply_with_default_fill_and_padded_unicode(){
   let from_vendor=include_bytes!("../../../Tests/fixtures/photocraft930_multiply_official.psd");
   let doc=decode(from_vendor).unwrap();
   assert_eq!((doc.w,doc.h,doc.layers.len()),(4,2,2));
   assert_eq!(doc.layers[0].name,"Bottom");
   assert_eq!(doc.layers[1].name,"Top");
   assert_eq!(doc.layers[1].blend,visual::Blend::Multiply);
   let packed=encode(&doc).unwrap();
   let reopened=decode(&packed).unwrap();
   assert_eq!(reopened.layers[1].blend,visual::Blend::Multiply);
   assert_eq!(reopened.layers[1].rgba,doc.layers[1].rgba);
   let mut unsupported=from_vendor.to_vec();
   let tag=unsupported.windows(4).position(|v|v==b"iOpa").unwrap();
   unsupported[tag+8]=129;
   assert!(decode(&unsupported).is_err());
   for mode in [visual::Blend::Normal,visual::Blend::Multiply,visual::Blend::Screen,visual::Blend::Overlay,visual::Blend::Darken,visual::Blend::Lighten]{
     assert_eq!(psd_blend930(blend_key930(mode)),Some(mode));
   }
 }
 #[test]fn psd_blend930_nonflat_roundtrip() {
  let root=std::env::temp_dir().join(format!("avs930-blend-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));
  std::fs::create_dir_all(&root).unwrap();
  let a=root.join("a.png");let b=root.join("b.png");let path=root.join("multi.psd");
  image::RgbaImage::from_pixel(4,2,image::Rgba([100,200,100,255])).save(&a).unwrap();
  image::RgbaImage::from_pixel(4,2,image::Rgba([128,128,64,255])).save(&b).unwrap();
  let mut e=Engine::default();
  let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
  run(&mut e,json!({"op":"create_photo_document","name":"Blend","path":a,"start":0,"duration":1000,"expected_revision":0})).unwrap();
  let folder=e.project.node(&e.selection[0]).unwrap().parent.clone().unwrap();
  run(&mut e,json!({"op":"add_image_layer","name":"Top","parent":folder,"path":b,"lane":"lane-1","start":0,"duration":1000})).unwrap();
  let top=e.selection[0].clone();
  let n=e.project.nodes.iter_mut().find(|n|n.id==top).unwrap();n.transform.blend=visual::Blend::Multiply;
  export(&e.project,&folder,path.to_str().unwrap()).unwrap();
  let psd=std::fs::read(&path).unwrap();assert!(psd.windows(8).any(|v|v==b"8BIMmul "));
  let decoded=decode(&psd).unwrap();
  assert_eq!(decoded.layers.len(),2);assert_eq!(decoded.layers[1].blend,visual::Blend::Multiply);
  assert_eq!(decoded.layers[1].rgba.get_pixel(0,0).0,[128,128,64,255]);
  let (r,g,b)=(&psd[psd.len()-24..psd.len()-16],&psd[psd.len()-16..psd.len()-8],&psd[psd.len()-8..]);
  assert!(r.iter().all(|&v|v==50)&&g.iter().all(|&v|v==100)&&b.iter().all(|&v|v==25));
  let stage=root.join("stage");std::fs::create_dir(&stage).unwrap();
  let mut fresh=Engine::default();
  run(&mut fresh,json!({"op":"import_photo_psd","name":"Reopened","source":path,"output":stage,"start":0,"duration":1000,"expected_revision":0})).unwrap();
  let n=fresh.project.node(&fresh.selection[0]).unwrap();
  assert_eq!(n.transform.blend,visual::Blend::Multiply);
  assert_eq!(n.name,"Top");
  std::fs::remove_dir_all(root).unwrap();
 }
 #[test]fn import_export_undo(){let dir=std::env::temp_dir().join(format!("avs-psd397-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir_all(&dir).unwrap();let src=dir.join("source.psd");let out=dir.join("out.psd");let doc=Document{w:2,h:2,layers:vec![Pixels{name:"Bottom".into(),visible:true,opacity:255,blend:visual::Blend::Normal,rgba:image::RgbaImage::from_pixel(2,2,image::Rgba([0,0,255,255]))},Pixels{name:"Top".into(),visible:true,opacity:128,blend:visual::Blend::Normal,rgba:image::RgbaImage::from_pixel(2,2,image::Rgba([255,0,0,255]))}]};std::fs::write(&src,encode(&doc).unwrap()).unwrap();let mut e=Engine::default();let rev=e.revision;let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());run(&mut e,json!({"op":"import_photo_psd","name":"PSD","source":src,"output":dir,"start":0,"duration":5000,"expected_revision":rev})).unwrap();let f=e.project.nodes.iter().find(|n|n.folder()).unwrap().id.clone();let visible=preview::plan(&e.project,0);assert_eq!(visible.iter().map(|v|v.name).collect::<Vec<_>>(),vec!["Bottom","Top"]);assert_eq!(export(&e.project,&f,out.to_str().unwrap()).unwrap(),2);assert_eq!(decode(&std::fs::read(out).unwrap()).unwrap().layers[1].opacity,128);run(&mut e,json!({"op":"undo"})).unwrap();assert!(e.project.nodes.is_empty());run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project.nodes.len(),3);std::fs::remove_dir_all(dir).unwrap();}
}
