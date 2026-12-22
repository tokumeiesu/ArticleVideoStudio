//! Validated authoring graphs. Version 4 opts into procedural GPU evaluation; version 5 adds image inputs; version 6 adds optical/AO outputs.
use serde::Deserialize;
#[derive(Clone, Copy, Deserialize)]
#[serde(rename_all="snake_case")]
enum Kind { Rgb, Value, MixRgb, ColorRamp, Multiply, Add, Invert, UvU, UvV, Noise, Checker, ImageTexture, ImageValue, Clamp, MapRange, MathOp, HueSaturationValue, Gamma, BrightContrast, RgbToBw, CombineColorRgb, SeparateColorRgb }
impl Kind {
    fn spatial(self)->bool {matches!(self,Self::UvU|Self::UvV|Self::Noise|Self::Checker|Self::ImageTexture|Self::ImageValue)}
    fn image(self)->bool {matches!(self,Self::ImageTexture|Self::ImageValue)}
    fn color(self)->bool {matches!(self,Self::Rgb|Self::MixRgb|Self::ColorRamp|Self::ImageTexture|Self::HueSaturationValue|Self::Gamma|Self::BrightContrast|Self::CombineColorRgb)}
    fn inputs(self)->&'static [bool] {match self {Self::Rgb|Self::Value|Self::UvU|Self::UvV|Self::Noise|Self::Checker|Self::ImageTexture|Self::ImageValue=>&[],Self::MixRgb|Self::ColorRamp=>&[true,true,false],Self::Multiply|Self::Add=>&[false,false],Self::Invert=>&[false],Self::Clamp=>&[false,false,false],Self::MapRange=>&[false;5],Self::MathOp=>&[false;3],Self::HueSaturationValue=>&[false,false,false,false,true],Self::Gamma=>&[true,false],Self::BrightContrast=>&[true,false,false],Self::RgbToBw|Self::SeparateColorRgb=>&[true],Self::CombineColorRgb=>&[false;3]}}
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Node {kind:Kind,rgb:[u8;3],value:f64,inputs:Vec<i32>,#[serde(default)] clamp_defaults872:Option<[f64;3]>,#[serde(default)] map_defaults873:Option<[f64;5]>,#[serde(default)] math_defaults874:Option<[f64;3]>,#[serde(default)] hsv_defaults875:Option<[f64;4]>,#[serde(default)] tone876:Option<Vec<f64>>,#[serde(default)] channels877:Option<[f64;3]>,#[serde(default)] combine_mode878:u8,x:f64,y:f64,#[serde(default,deserialize_with="crate::mesh::read_texture")] image:Option<crate::mesh::Texture>}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct Graph {version:u32,nodes:Vec<Node>,outputs:Vec<usize>}
// Legacy refs 0..31; 32 is inactive in the program; >=64 select a channel.
fn valid_ref879(id:usize)->bool{id<32||(64..160).contains(&id)}
fn node_ref879(id:usize)->usize{if id>=64{id&31}else{id}}
fn read_ref879(regs:&[[f64;3];32],id:usize)->Option<[f64;3]>{
    if !valid_ref879(id){return None}
    let v=regs[node_ref879(id)];
    Some(if id>=64{[v[(id>>5)-2];3]}else{v})
}
pub(crate) fn read<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Graph>,D::Error>{Graph::deserialize(d).map(Some)}
impl Graph {
    pub(crate) fn live(&self)->bool{matches!(self.version,4|5|6)}
    pub(crate) fn image_pixels(&self)->u64 {self.nodes.iter().filter_map(|n|n.image.as_ref()).map(|t|u64::from(t.width)*u64::from(t.height)).sum()}
    pub(crate) fn valid(&self)->bool {
        if !matches!(self.version,1|2|3|4|5|6)||!(self.outputs.len()==5||self.version==6&&self.outputs.len()==6)||!(1..=32).contains(&self.nodes.len()){return false}
        if self.nodes.iter().filter(|n|n.kind.image()).count()>4||self.nodes.iter().any(|n|match &n.image{Some(t)=>!n.kind.image()||t.width>256||t.height>256||!t.valid(),None=>n.kind.image()}){return false}
        if self.nodes.iter().any(|n| !(0.0..=if matches!(n.kind,Kind::MathOp){25.0}else if matches!(n.kind,Kind::MapRange){3.0}else{1.0}).contains(&n.value)||!(0.0..=1000.0).contains(&n.x)||!(0.0..=800.0).contains(&n.y)||n.inputs.len()!=n.kind.inputs().len()){return false}
        if self.nodes.iter().any(|n|match (n.kind,n.clamp_defaults872) {
            (Kind::Clamp,Some(v))=>!(n.value==0.||n.value==1.)||v.iter().any(|x|!(0.0..=1.0).contains(x)),
            (Kind::Clamp,None)|(_,Some(_))=>true,
            _=>false,
        }){return false}
        if self.nodes.iter().any(|n|match (n.kind,n.map_defaults873) {
            (Kind::MapRange,Some(v))=>n.value.fract()!=0.||v.iter().any(|x|!(0.0..=1.0).contains(x)),
            (Kind::MapRange,None)|(_,Some(_))=>true,
            _=>false,
        }){return false}
        if self.nodes.iter().any(|n|match (n.kind,n.math_defaults874){
            (Kind::MathOp,Some(v))=>{
                let mode=n.value as u32&15;let arity=match mode{4=>3,7=>1,_=>2};
                n.value.fract()!=0.||mode>=10||v.iter().any(|x|!(0.0..=1.0).contains(x))||n.inputs.iter().skip(arity).any(|&x|x!= -1)
            },
            (Kind::MathOp,None)|(_,Some(_))=>true,
            _=>false,
        }){return false}
        if self.nodes.iter().any(|n|n.combine_mode878>2||n.combine_mode878!=0&&!matches!(n.kind,Kind::CombineColorRgb|Kind::SeparateColorRgb)){return false}
        if self.nodes.iter().any(|n|match(n.kind,n.channels877){
            (Kind::CombineColorRgb,Some(v))=>v.iter().any(|x|!(0. ..=1.).contains(x)),
            (Kind::CombineColorRgb,None)|(_,Some(_))=>true,_=>false,
        }){return false}
        if self.nodes.iter().any(|n|match(n.kind,n.tone876.as_deref()){
            (Kind::Gamma,Some([g]))=>!(0.001..=10.).contains(g),
            (Kind::BrightContrast,Some([b,c]))=>!(-100. ..=100.).contains(b)||!(-100. ..=100.).contains(c),
            (Kind::Gamma|Kind::BrightContrast,_)|(_,Some(_))=>true,_=>false,
        }){return false}
        if self.nodes.iter().any(|n|match(n.kind,n.hsv_defaults875){
            (Kind::HueSaturationValue,Some(v))=>v.iter().enumerate().any(|(i,x)|!(0.0..=if i==1||i==2{2.}else{1.}).contains(x)),
            (Kind::HueSaturationValue,None)|(_,Some(_))=>true,_=>false,
        }){return false}
        // RGB is range-checked during deserialization; read it here to make the
        // metadata contract explicit even though the renderer uses baked RGB.
        let _=self.nodes.iter().map(|n|n.rgb).count();
        fn check(g:&Graph,reference:usize,color:bool,marks:&mut [u8])->bool {
            let id=node_ref879(reference);if !valid_ref879(reference)||id>=g.nodes.len()||g.nodes[id].kind.color()!=color||matches!(g.nodes[id].kind,Kind::SeparateColorRgb)!=(reference>=64){return false}
            visit(g,id,marks)
        }
        fn visit(g:&Graph,id:usize,marks:&mut [u8])->bool {
            match marks[id]{1=>return false,2=>return true,_=>{}}
            marks[id]=1;let n=&g.nodes[id];
            for (&source,&color) in n.inputs.iter().zip(n.kind.inputs()){if matches!(n.kind,Kind::Clamp|Kind::MapRange|Kind::MathOp|Kind::HueSaturationValue|Kind::Gamma|Kind::BrightContrast|Kind::RgbToBw|Kind::CombineColorRgb|Kind::SeparateColorRgb)&&source== -1{continue}if source<0||!check(g,source as usize,color,marks){return false}}
            marks[id]=2;true
        }
        let mut marks=[0u8;32];
        for i in 0..self.nodes.len(){if !visit(self,i,&mut marks){return false}}
        if !self.outputs.iter().zip([true,false,false,false,false,false]).all(|(&id,color)|check(self,id,color,&mut marks)){return false}
        // V1–V5 retain their previous constraints; V6 permits spatial optical/AO outputs.
        fn spatial(g:&Graph,reference:usize,cache:&mut [Option<bool>;32])->bool {
            let id=node_ref879(reference);
            if let Some(v)=cache[id]{return v}
            let n=&g.nodes[id];let value=n.kind.spatial()||n.inputs.iter().any(|&source|source>=0&&spatial(g,source as usize,cache));
            cache[id]=Some(value);value
        }
        let mut cache=[None;32];
        if self.version==6{return (self.outputs.len()==6||self.outputs[3..].iter().any(|&id|spatial(self,id,&mut cache)))&&self.outputs.iter().any(|&id|spatial(self,id,&mut cache))}
        if self.outputs[3..].iter().any(|&id|spatial(self,id,&mut cache)){return false}
        let v=if self.nodes.iter().any(|n|n.kind.image())||self.outputs[1..3].iter().any(|&id|spatial(self,id,&mut cache)){3}else if self.nodes.iter().any(|n|n.kind.spatial()){2}else{1};
        if self.live(){return (self.version==5)==self.nodes.iter().any(|n|n.kind.image()) && self.outputs[..3].iter().any(|&id|spatial(self,id,&mut cache))}
        self.version==v
    }
}
// 32-byte header: instruction count and six output register indices (32 = unchanged).
// Each instruction is four vec4 rows, 64 bytes; input registers always precede their consumer.
pub(crate) const PROGRAM_BYTES:usize=32+32*64;
pub(crate) struct GraphProgram { words:[u32;PROGRAM_BYTES/4], atlas:Option<(Vec<u8>,[u32;2])> }
impl GraphProgram {
    pub(crate) fn disabled()->Self{Self{words:[0;PROGRAM_BYTES/4],atlas:None}}
    pub(crate) fn bytes(&self)->Vec<u8>{self.words.iter().flat_map(|w|w.to_le_bytes()).collect()}
    pub(crate) fn image_atlas(&self)->Option<(&[u8],[u32;2])>{self.atlas.as_ref().map(|(p,s)|(p.as_slice(),*s))}
    pub(crate) fn active(&self)->bool{self.words[0]!=0}
    pub(crate) fn dynamic_alpha(&self)->bool{self.active()&&valid_ref879(self.words[5] as usize)}
    // CPU reference only, never used as a GPU failure fallback.
    pub(crate) fn evaluate(&self,uv:[f64;2])->[Option<[f64;3]>;6]{
        if !self.active(){return [None;6]}
        let uv=uv.map(|v|v.clamp(0.,1.));let mut regs=[[0.;3];32];
        fn hash(x:u32,y:u32)->f64{let h=x.wrapping_mul(374761393).wrapping_add(y.wrapping_mul(668265263));let h=(h^(h>>13)).wrapping_mul(1274126177);(h^(h>>16)) as f64/4294967295.}
        fn smooth(t:f64)->f64{t*t*(3.-2.*t)}
        for i in 0..self.words[0] as usize{let w=&self.words[8+i*16..24+i*16];let data:[f64;4]=std::array::from_fn(|j|f32::from_bits(w[4+j]) as f64);let a=read_ref879(&regs,w[1] as usize).unwrap_or([data[0];3]);let b=read_ref879(&regs,w[2] as usize).unwrap_or([data[1];3]);let c=read_ref879(&regs,w[3] as usize).map(|r|r[0]).unwrap_or(data[2]);let v=data[3];
            regs[i]=match w[0]{0=>[data[0],data[1],data[2]],1=>[v;3],2|3=>{let t=if w[0]==3{smooth(c)}else{c};std::array::from_fn(|k|a[k]*(1.-t)+b[k]*t)},4=>[a[0]*b[0];3],5=>[(a[0]+b[0]).min(1.);3],6=>[1.-a[0];3],7=>[uv[0];3],8=>[uv[1];3],9=>{let p=uv.map(|u|u*(1.+63.*v));let [x,y]=p.map(|u|u.floor() as u32);let [u,t]=p.map(|u|smooth(u.fract()));let ab=hash(x,y)*(1.-u)+hash(x+1,y)*u;let cd=hash(x,y+1)*(1.-u)+hash(x+1,y+1)*u;[ab*(1.-t)+cd*t;3]},10=>[(((uv[0]*(2.+30.*v)).floor() as u32+(uv[1]*(2.+30.*v)).floor() as u32)&1) as f64;3],11|12=>{let (pixels,[stride,_])=self.image_atlas().expect("validated image atlas");let [w,h,row]=[data[0] as usize,data[1] as usize,data[2] as usize];let x=((uv[0]*w as f64).floor() as usize).min(w-1);let y=(((1.-uv[1])*h as f64).floor() as usize).min(h-1);let at=((row+y)*stride as usize+x)*4;let rgb: [f64;3]=std::array::from_fn(|k|pixels[at+k] as f64/255.);if self.words[8+i*16]==11{rgb.map(|x|if x<=0.04045{x/12.92}else{((x+0.055)/1.055).powf(2.4)})}else{[rgb.iter().sum::<f64>()/3.;3]}},21=>{
                let rgb=read_ref879(&regs,w[1] as usize).unwrap_or([data[0],data[1],data[2]]);
                if v==0.{rgb}else{
                    let [r,g,b]=rgb;
                    let hi=r.max(g).max(b);let lo=r.min(g).min(b);let delta=hi-lo;let sum=hi+lo;
                    let level=if v==1.{hi}else{(sum*0.5).min(1.)};
                    if delta==0.||v==1.&&hi==0.{[0.,0.,level]}else{
                        let denominator=if v==1.{hi}else if level>0.5{2.-sum}else{sum};
                        let sector=if hi==r{(g-b)/delta}else if hi==g{2.+(b-r)/delta}else{4.+(r-g)/delta};
                        [(sector/6.).rem_euclid(1.),if denominator==0.{0.}else{delta/denominator},level]
                    }
                }
            },19=>{
                let rgb=read_ref879(&regs,w[1] as usize).unwrap_or([data[0],data[1],data[2]]);
                [rgb[0]*0.2126+rgb[1]*0.7152+rgb[2]*0.0722;3]
            },20=>{
                if v==0.{[a[0],b[0],c]}else{
                    let h=a[0].rem_euclid(1.)*6.;
                    let unit=[(h-3.).abs()-1.,2.-(h-2.).abs(),2.-(h-4.).abs()];
                    let chroma=if v==1.{c*b[0]}else{(1.-(2.*c-1.).abs())*b[0]};
                    let low=if v==1.{c-chroma}else{c-chroma*0.5};
                    unit.map(|x|low+x.clamp(0.,1.)*chroma)
                }
            },17|18=>{
                let fallback=std::array::from_fn(|k|f32::from_bits(w[12+k]) as f64);
                let rgb=read_ref879(&regs,w[1] as usize).unwrap_or(fallback);
                if w[0]==17{rgb.map(|x|if x>0.{x.powf(b[0])}else{x})}
                else{rgb.map(|x|(b[0]+x*(1.+c)-0.5*c).max(0.))}
            },16=>{
                let factor=read_ref879(&regs,w[8] as usize).map(|r|r[0]).unwrap_or(data[3]);
                let fallback=std::array::from_fn(|k|f32::from_bits(w[12+k]) as f64);
                let rgb=read_ref879(&regs,w[9] as usize).unwrap_or(fallback);
                let hi=rgb[0].max(rgb[1]).max(rgb[2]);let lo=rgb[0].min(rgb[1]).min(rgb[2]);let d=hi-lo;
                let h=if d==0.{0.}else if hi==rgb[0]{(rgb[1]-rgb[2])/d}else if hi==rgb[1]{2.+(rgb[2]-rgb[0])/d}else{4.+(rgb[0]-rgb[1])/d};
                let hue=(h/6.+a[0]+0.5).rem_euclid(1.)*6.;
                let sat=if hi==0.{0.}else{(d/hi*b[0]).clamp(0.,1.)};
                let value=hi*c;
                std::array::from_fn(|k|{
                    let phase=(hue+[5.,3.,1.][k]).rem_euclid(6.);
                    let adjusted=value*(1.-sat*phase.min(4.-phase).clamp(0.,1.));
                    (rgb[k]+factor*(adjusted-rgb[k])).max(0.)
                })
            },15=>{
                let mode=v as u32;
                let (a,b)=(a[0],b[0]);
                let x=match mode&15{0=>a+b,1=>a-b,2=>a*b,3=>if b==0.{0.}else{a/b},4=>a*b+c,5=>a.min(b),6=>a.max(b),7=>a.abs(),8=>(a<b) as u8 as f64,_=>(a>b) as u8 as f64};
                [if mode&16==0{x}else{x.clamp(0.,1.)};3]
            },14=>{
                let slot=|j:usize| {
                    let word=if j<3{w[j+1]}else{w[j+5]};
                    let fallback=if j<3{data[j]}else{f32::from_bits(w[j+9]) as f64};
                    read_ref879(&regs,word as usize).map(|r|r[0]).unwrap_or(fallback)
                };
                let width=slot(2)-slot(1);
                let mut t=if width==0.{0.}else{((slot(0)-slot(1))/width).clamp(-1e6,1e6)};
                if v!=1.{t=t.clamp(0.,1.);}
                if v==2.{t=smooth(t);}
                if v==3.{t=t*t*t*(t*(t*6.-15.)+10.);}
                [(slot(3)+t*(slot(4)-slot(3))).clamp(-1e6,1e6);3]
            },13=>[if v==0.{a[0].max(b[0]).min(c)}else{a[0].clamp(b[0].min(c),b[0].max(c))};3],_=>unreachable!("validated opcode")}.map(|v|v.clamp(-1e6,1e6));
        }
        std::array::from_fn(|i|read_ref879(&regs,self.words[i+1] as usize).map(|r|r.map(|v|v.clamp(0.,1.))))
    }
}
impl Graph {
    pub(crate) fn program(&self)->GraphProgram{
        let mut p=GraphProgram::disabled();if !self.live()||!self.valid(){return p}
        let mut order=Vec::new();let mut seen=[false;32];
        fn visit(g:&Graph,i:usize,seen:&mut [bool;32],order:&mut Vec<usize>){if seen[i]{return}seen[i]=true;for &j in &g.nodes[i].inputs{if j>=0{visit(g,node_ref879(j as usize),seen,order)}}order.push(i);}
        for &i in &self.outputs{visit(self,node_ref879(i),&mut seen,&mut order);}
        // Pack only reachable images, preserving native dimensions and top-first rows.
        // At most 4*256 rows; no resampling, external references or slot inheritance.
        let width=order.iter().filter_map(|&id|self.nodes[id].image.as_ref()).map(|t|t.width).max().unwrap_or(0);
        let height:u32=order.iter().filter_map(|&id|self.nodes[id].image.as_ref()).map(|t|t.height).sum();
        if width>0{p.atlas=Some((vec![0;(width*height*4) as usize],[width,height]));}
        let mut row=0u32;
        let mut ids=[0usize;32];let mut spatial=[false;32];
        for (i,&id) in order.iter().enumerate(){ids[id]=i;let n=&self.nodes[id];spatial[id]=n.kind.spatial()||n.inputs.iter().any(|&j|j>=0&&spatial[node_ref879(j as usize)]);let w=&mut p.words[8+i*16..24+i*16];
            w[0]=match n.kind{Kind::Rgb=>0,Kind::Value=>1,Kind::MixRgb=>2,Kind::ColorRamp=>3,Kind::Multiply=>4,Kind::Add=>5,Kind::Invert=>6,Kind::UvU=>7,Kind::UvV=>8,Kind::Noise=>9,Kind::Checker=>10,Kind::ImageTexture=>11,Kind::ImageValue=>12,Kind::Clamp=>13,Kind::MapRange=>14,Kind::MathOp=>15,Kind::HueSaturationValue=>16,Kind::Gamma=>17,Kind::BrightContrast=>18,Kind::RgbToBw=>19,Kind::CombineColorRgb=>20,Kind::SeparateColorRgb=>21};
            for (k,&j) in n.inputs.iter().enumerate(){w[if k<3{k+1}else{k+5}]=if j<0{32}else{(ids[node_ref879(j as usize)]+(j as usize&!31)) as u32};}
            for k in 0..3{let x=n.rgb[k] as f64/255.;let l=if x<=0.04045{x/12.92}else{((x+0.055)/1.055).powf(2.4)};w[4+k]=(l as f32).to_bits();}w[7]=(n.value as f32).to_bits();
            if let Some(defaults)=n.clamp_defaults872{for k in 0..3{w[4+k]=(defaults[k] as f32).to_bits();}}
            if matches!(n.kind,Kind::SeparateColorRgb){w[7]=(n.combine_mode878 as f32).to_bits();}
            if let Some(channels)=n.channels877{for k in 0..3{w[4+k]=(channels[k] as f32).to_bits();}w[7]=(n.combine_mode878 as f32).to_bits();}
            if let Some(defaults)=&n.tone876{
                for k in 0..3{w[12+k]=w[4+k];}
                for (k,&v) in defaults.iter().enumerate(){w[5+k]=(v as f32).to_bits();}
            }
            if let Some(defaults)=n.hsv_defaults875{
                for k in 0..3{w[12+k]=w[4+k];}
                for k in 0..4{w[4+k]=(defaults[k] as f32).to_bits();}
            }
            if let Some(defaults)=n.math_defaults874 {for k in 0..3{w[4+k]=(defaults[k] as f32).to_bits();}}
            if let Some(defaults)=n.map_defaults873 {
                for k in 0..5{w[if k<3{k+4}else{k+9}]=(defaults[k] as f32).to_bits();}
            }
            if let Some(t)=&n.image{
                let rgba=t.rgba();let (atlas,_)=p.atlas.as_mut().expect("allocated atlas");
                for y in 0..t.height{let src=(y*t.width*4) as usize;let dst=((row+y)*width*4) as usize;let len=(t.width*4) as usize;atlas[dst..dst+len].copy_from_slice(&rgba[src..src+len]);}
                w[4]=(t.width as f32).to_bits();w[5]=(t.height as f32).to_bits();w[6]=(row as f32).to_bits();row+=t.height;
            }
        }
        p.words[0]=order.len() as u32;p.words[1..7].fill(32);for (i,&id) in self.outputs.iter().enumerate(){p.words[i+1]=if spatial[node_ref879(id)]{(ids[node_ref879(id)]+(id&!31)) as u32}else{32};}p
    }
}
#[cfg(test)]mod tests{
    use super::*;use serde_json::json;
    #[test]fn blender_clamp872_default_bounds_and_swapped_range_on_live_program(){
        let n=|kind:&str,inputs:Vec<i32>|json!({"kind":kind,"rgb":[255,255,255],"value":0,"inputs":inputs,"x":0,"y":0});
        let mut clamp=n("clamp",vec![2,-1,-1]);
        clamp["clamp_defaults872"]=json!([1.,0.75,0.25]);
        let mut graph=json!({"version":4,"nodes":[n("rgb",vec![]),n("value",vec![]),n("uv_u",vec![]),clamp],"outputs":[0,1,3,1,1]});
        let eval=|j:&serde_json::Value,u:f64|{
            let g:Graph=serde_json::from_value(j.clone()).unwrap();
            assert!(g.valid());g.program().evaluate([u,0.0])[2].unwrap()[0]
        };
        assert_eq!(eval(&graph,0.5),0.25);
        graph["nodes"][3]["value"]=json!(1);
        assert_eq!(eval(&graph,0.0),0.25);
        assert_eq!(eval(&graph,0.5),0.5);
        assert_eq!(eval(&graph,1.0),0.75);
        graph["nodes"][3]["inputs"][1]=json!(-2);
        assert!(!serde_json::from_value::<Graph>(graph).unwrap().valid());
    }
    #[test]fn scalar_map_range873_modes_and_reversed_bounds(){
        let n=|kind:&str,inputs:Vec<i32>|json!({"kind":kind,"rgb":[255,255,255],"value":0,"inputs":inputs,"x":0,"y":0});
        let mut remap=n("map_range",vec![2,-1,-1,-1,-1]);
        remap["map_defaults873"]=json!([1.,0.25,0.75,0.25,0.75]);
        let mut j=json!({"version":4,"nodes":[n("rgb",vec![]),n("value",vec![]),n("uv_u",vec![]),remap],"outputs":[0,1,3,1,1]});
        let eval=|j:&serde_json::Value,u:f64|{
            let g:Graph=serde_json::from_value(j.clone()).unwrap();assert!(g.valid());g.program().evaluate([u,0.])[2].unwrap()[0]
        };
        for (mode,lo,inside,hi) in [(0,0.25,0.375,0.75),(1,0.,0.375,1.),(2,0.25,0.328125,0.75),(3,0.25,0.3017578125,0.75)]{
            j["nodes"][3]["value"]=json!(mode);assert_eq!((eval(&j,0.),eval(&j,0.375),eval(&j,1.)),(lo,inside,hi));
        }
        j["nodes"][3]["value"]=json!(0);
        j["nodes"][3]["map_defaults873"]=json!([1.,1.,0.,1.,0.]);assert_eq!(eval(&j,0.25),0.25);
        j["nodes"][3]["inputs"][4]=json!(1);assert_eq!(eval(&j,0.),0.);
        j["nodes"][3]["inputs"][4]=json!(-1);
        j["nodes"][3]["map_defaults873"]=json!([1.,0.5,0.5,0.25,0.75]);assert_eq!(eval(&j,0.75),0.25);
    }
    #[test]fn math874_operations_and_arity_reference(){
        let n=|kind:&str,inputs:Vec<i32>|json!({"kind":kind,"rgb":[255,255,255],"value":0,"inputs":inputs,"x":0,"y":0});
        let mut m=n("math_op",vec![2,-1,-1]);
        m["math_defaults874"]=json!([0.5,0.25,0.125]);
        let mut j=json!({"version":4,"nodes":[n("rgb",vec![]),n("value",vec![]),n("uv_u",vec![]),m],"outputs":[0,1,3,1,1]});
        let eval=|j:&serde_json::Value,u:f64|{
            let g:Graph=serde_json::from_value(j.clone()).unwrap();assert!(g.valid());g.program().evaluate([u,0.])[2].unwrap()[0]
        };
        for (mode,value) in [0.75,0.25,0.125,1.,0.25,0.25,0.5,0.5,0.,1.].into_iter().enumerate(){
            j["nodes"][3]["value"]=json!(mode);assert_eq!(eval(&j,0.5),value);
        }
        j["nodes"][3]["value"]=json!(3);
        j["nodes"][3]["math_defaults874"]=json!([0.5,0.,0.]);assert_eq!(eval(&j,0.5),0.);
        j["nodes"][3]["value"]=json!(7);
        j["nodes"][3]["inputs"][1]=json!(1);
        assert!(!serde_json::from_value::<Graph>(j).unwrap().valid());
    }
    #[test]fn separate880_modes_roundtrip_and_numeric_ports(){
        let n=|kind:&str,inputs:Vec<i32>|json!({"kind":kind,"rgb":[0,255,0],"value":0,"inputs":inputs,"x":0,"y":0});
        let mut src=n("combine_color_rgb",vec![-1,1,-1]);src["channels877"]=json!([0.25,0.,1.]);
        let mut split=n("separate_color_rgb",vec![2]);split["combine_mode878"]=json!(1);
        let mut dst=n("combine_color_rgb",vec![67,99,131]);dst["channels877"]=json!([0.,0.,0.]);dst["combine_mode878"]=json!(1);
        let mut j=json!({"version":4,"nodes":[n("value",vec![]),n("uv_u",vec![]),src,split,dst],"outputs":[4,99,131,0,0]});
        let at=|j:&serde_json::Value,uv:f64|{let g:Graph=serde_json::from_value(j.clone()).unwrap();assert!(g.valid());g.program().evaluate([uv,0.])};
        let a=at(&j,0.5_f64);
        assert!(a[0].unwrap().into_iter().zip([0.25,0.5,1.]).all(|(a,b)|(a-b).abs()<1e-12));assert_eq!(a[1],Some([0.75;3]));assert_eq!(a[2],Some([1.;3]));
        j["nodes"][3]["combine_mode878"]=json!(2);j["nodes"][4]["combine_mode878"]=json!(2);
        let b=at(&j,0.5_f64);
        assert!(b[0].unwrap().into_iter().zip(a[0].unwrap()).all(|(a,b)|(a-b).abs()<1e-12));assert_eq!(b[1],Some([1.;3]));assert_eq!(b[2],Some([0.625;3]));
        j["nodes"][3]["combine_mode878"]=json!(3);
        assert!(!serde_json::from_value::<Graph>(j).unwrap().valid());
    }
    #[test]fn separate879_routes_reordered_channels_and_optical_outputs(){
        let n=|kind:&str,inputs:Vec<i32>|json!({"kind":kind,"rgb":[0,255,0],"value":0,"inputs":inputs,"x":0,"y":0});
        let mut src=n("combine_color_rgb",vec![-1,1,-1]);src["channels877"]=json!([0.25,0.,1.]);
        let mut dst=n("combine_color_rgb",vec![131,67,99]);dst["channels877"]=json!([0.,0.,0.]);
        let mut j=json!({"version":6,"nodes":[n("value",vec![]),n("uv_u",vec![]),src,n("separate_color_rgb",vec![2]),dst],"outputs":[4,99,67,0,131]});
        let g:Graph=serde_json::from_value(j.clone()).unwrap();assert!(g.valid());
        let p=g.program();assert!(p.dynamic_alpha());
        let ev=p.evaluate([0.5,0.]);
        assert_eq!(ev[0],Some([1.,0.25,0.5]));
        assert_eq!(ev[1],Some([0.5;3]));assert_eq!(ev[2],Some([0.25;3]));assert_eq!(ev[4],Some([1.;3]));
        j["nodes"][4]["inputs"][0]=json!(3); // Explicit R/G/B selection required.
        assert!(!serde_json::from_value::<Graph>(j.clone()).unwrap().valid());
        j["nodes"][4]["inputs"][0]=json!(130); // A regular Color socket cannot claim a channel.
        assert!(!serde_json::from_value::<Graph>(j).unwrap().valid());
    }
    #[test]fn combine878_hsv_hsl_share_wired_hue_and_preserve_rgb(){
        let n=|kind:&str,inputs:Vec<i32>|json!({"kind":kind,"rgb":[0,255,0],"value":0,"inputs":inputs,"x":0,"y":0});
        let mut combine=n("combine_color_rgb",vec![1,-1,-1]);combine["channels877"]=json!([0.,1.,0.25]);
        let mut j=json!({"version":4,"nodes":[n("value",vec![]),n("uv_u",vec![]),combine],"outputs":[2,0,0,0,0]});
        let at=|j:&serde_json::Value,u:f64|{let g:Graph=serde_json::from_value(j.clone()).unwrap();assert!(g.valid());g.program().evaluate([u,0.])[0].unwrap()};
        assert_eq!(at(&j,0.5),[0.5,1.,0.25]);
        j["nodes"][2]["combine_mode878"]=json!(1);
        assert_eq!(at(&j,0.5),[0.,0.25,0.25]);
        assert_eq!(at(&j,1.),[0.25,0.,0.]);
        j["nodes"][2]["combine_mode878"]=json!(2);
        assert_eq!(at(&j,0.5),[0.,0.5,0.5]);
        j["nodes"][2]["combine_mode878"]=json!(3);
        assert!(!serde_json::from_value::<Graph>(j).unwrap().valid());
    }
    #[test]fn color877_linear_luminance_and_combine(){
        let n=|kind:&str,inputs:Vec<i32>|json!({"kind":kind,"rgb":[0,255,0],"value":0,"inputs":inputs,"x":0,"y":0});
        let bw=n("rgb_to_bw",vec![-1]);
        let mut combine=n("combine_color_rgb",vec![3,-1,2]);combine["channels877"]=json!([0.,0.25,0.]);
        let mut j=json!({"version":4,"nodes":[n("value",vec![]),n("rgb",vec![]),n("uv_u",vec![]),bw,combine],"outputs":[4,0,0,0,0]});
        let run=|j:&serde_json::Value|{let g:Graph=serde_json::from_value(j.clone()).unwrap();assert!(g.valid());g.program().evaluate([0.5,0.])[0].unwrap()};
        assert_eq!(run(&j),[0.7152,0.25,0.5]);
        j["nodes"][1]["rgb"]=json!([255,0,0]);j["nodes"][3]["inputs"][0]=json!(1);
        assert_eq!(run(&j),[0.2126,0.25,0.5]);
        j["nodes"][4]["channels877"][1]=json!(1.5);
        assert!(!serde_json::from_value::<Graph>(j).unwrap().valid());
    }
    #[test]fn tone876_live_and_validation(){
        let n=|kind:&str,inputs:Vec<i32>|json!({"kind":kind,"rgb":[255,0,0],"value":0,"inputs":inputs,"x":0,"y":0});
        let mut bc=n("bright_contrast",vec![1,2,-1]);bc["tone876"]=json!([0.,0.]);
        let mut gamma=n("gamma",vec![3,-1]);gamma["tone876"]=json!([2.]);
        let mut j=json!({"version":4,"nodes":[n("value",vec![]),n("rgb",vec![]),n("uv_u",vec![]),bc,gamma],"outputs":[4,0,0,0,0]});
        let eval=|j:&serde_json::Value| {let g:Graph=serde_json::from_value(j.clone()).unwrap();assert!(g.valid());g.program().evaluate([0.5,0.])[0].unwrap()};
        assert_eq!(eval(&j),[1.,0.25,0.25]);
        j["nodes"][3]["inputs"][0]=json!(-1);
        j["nodes"][3]["rgb"]=json!([0,255,0]);
        assert_eq!(eval(&j),[0.25,1.,0.25]);
        j["nodes"][4]["tone876"]=json!([0.0]);
        assert!(!serde_json::from_value::<Graph>(j).unwrap().valid());
    }
    #[test]fn hsv875_material_shader_live_branch(){
        let n=|kind:&str,inputs:Vec<i32>|json!({"kind":kind,"rgb":[255,0,0],"value":0,"inputs":inputs,"x":0,"y":0});
        let mut hsv=n("hue_saturation_value",vec![2,-1,-1,-1,-1]);hsv["hsv_defaults875"]=json!([0.5,1.,1.,1.]);
        let mut j=json!({"version":4,"nodes":[n("value",vec![]),n("rgb",vec![]),n("uv_u",vec![]),hsv],"outputs":[3,0,0,0,0]});
        let eval=|j:&serde_json::Value,u:f64|{let g:Graph=serde_json::from_value(j.clone()).unwrap();assert!(g.valid());g.program().evaluate([u,0.])[0].unwrap()};
        let close=|a:[f64;3],b:[f64;3]|assert!(a.iter().zip(b).all(|(x,y)|(x-y).abs()<1e-8),"{a:?} != {b:?}");
        close(eval(&j,0.),[0.,1.,1.]);close(eval(&j,0.5),[1.,0.,0.]);close(eval(&j,5./6.),[0.,1.,0.]);
        j["nodes"][3]["inputs"][4]=json!(1);
        j["nodes"][3]["hsv_defaults875"]=json!([0.5,0.,0.5,1.]);close(eval(&j,0.5),[0.5;3]);
        j["nodes"][3]["hsv_defaults875"]=json!([0.5,1.,1.,0.]);close(eval(&j,0.),[1.,0.,0.]);
    }
    #[test]fn live_optical_v6_registers_and_legacy_guard(){
        let node=|kind:&str|json!({"kind":kind,"rgb":[255,255,255],"value":0.5,"inputs":[],"x":0,"y":0});
        let mut j=json!({"version":6,"nodes":[node("rgb"),node("value"),node("uv_u"),node("uv_v")],"outputs":[0,1,1,2,3,2]});
        let g:Graph=serde_json::from_value(j.clone()).unwrap();assert!(g.valid());let p=g.program();
        assert_eq!(p.bytes().len(),PROGRAM_BYTES);assert!(p.dynamic_alpha());
        assert_eq!(p.evaluate([0.25,0.75]),[None,None,None,Some([0.25;3]),Some([0.75;3]),Some([0.25;3])]);
        assert_eq!(p.evaluate([0.,1.])[4],Some([1.;3]));assert_eq!(p.evaluate([1.,0.])[4],Some([0.;3]));
        j["version"]=json!(5);assert!(!serde_json::from_value::<Graph>(j.clone()).unwrap().valid());
        j["version"]=json!(6);j["outputs"]=json!([0,1,1,2,1]);let g:Graph=serde_json::from_value(j.clone()).unwrap();assert!(g.valid());assert!(!g.program().dynamic_alpha());assert!(g.program().evaluate([0.5,0.5])[5].is_none());
        j["outputs"]=json!([0,1,1,2,0]);assert!(!serde_json::from_value::<Graph>(j.clone()).unwrap().valid());
        j["outputs"]=json!([0,1,1,1,1,99]);assert!(!serde_json::from_value::<Graph>(j).unwrap().valid());
    }
    #[test]fn validates_all_nodes_and_rejects_cycles(){
        let node=|kind:&str,inputs:Vec<usize>|json!({"kind":kind,"rgb":[255,255,255],"value":0.5,"inputs":inputs,"x":0,"y":0});
        let mut j=json!({"version":1,"nodes":[node("rgb",vec![]),node("value",vec![]),node("multiply",vec![1,1])],"outputs":[0,2,1,1,1]});
        let valid=|j:&serde_json::Value|serde_json::from_value::<Graph>(j.clone()).is_ok_and(|g|g.valid());
        assert!(valid(&j));j["nodes"][2]["inputs"][0]=json!(2);assert!(!valid(&j));j["nodes"][2]["inputs"][0]=json!(0);assert!(!valid(&j));j["nodes"][2]["inputs"][0]=json!(1);j["outputs"][0]=json!(1);assert!(!valid(&j));
    }
    #[test]fn spatial_version_and_constant_scalar_guard(){
        let node=|kind:&str,inputs:Vec<usize>|json!({"kind":kind,"rgb":[255,255,255],"value":0.5,"inputs":inputs,"x":0,"y":0});
        let mut j=json!({"version":2,"nodes":[node("rgb",vec![]),node("value",vec![]),node("uv_u",vec![]),node("mix_rgb",vec![0,0,2]),node("multiply",vec![2,1]),node("uv_v",vec![]),node("noise",vec![]),node("checker",vec![])],"outputs":[3,1,1,1,1]});
        let valid=|j:&serde_json::Value|serde_json::from_value::<Graph>(j.clone()).is_ok_and(|g|g.valid());
        assert!(valid(&j));j["version"]=json!(1);assert!(!valid(&j));j["version"]=json!(2);j["outputs"][1]=json!(4);assert!(!valid(&j));j["version"]=json!(3);assert!(valid(&j));j["outputs"][3]=json!(4);assert!(!valid(&j));
    }

    #[test]fn image_metadata_and_spatial_orm_v3(){
        let node=|kind:&str|json!({"kind":kind,"rgb":[255,255,255],"value":0.5,"inputs":[],"x":0,"y":0});
        let mut image=node("image_texture");image["image"]=json!({"width":1,"height":1,"rgb_hex":"ff0000"});
        let mut data=node("image_value");data["image"]=json!({"width":1,"height":1,"rgb_hex":"808080"});
        let mut j=json!({"version":3,"nodes":[image,data,node("value")],"outputs":[0,1,1,2,2]});
        let valid=|j:&serde_json::Value|serde_json::from_value::<Graph>(j.clone()).is_ok_and(|g|g.valid());
        assert!(valid(&j));assert_eq!(serde_json::from_value::<Graph>(j.clone()).unwrap().image_pixels(),2);
        j["version"]=json!(2);assert!(!valid(&j));j["version"]=json!(3);
        j["outputs"][4]=json!(1);assert!(!valid(&j));j["outputs"][4]=json!(2);
        j["nodes"][0]["image"]["rgb_hex"]=json!("xx0000");assert!(!valid(&j));
        j["nodes"][0]["image"]=json!(null);assert!(!valid(&j));
        j["nodes"][0].as_object_mut().unwrap().remove("image");assert!(!valid(&j));
    }
    #[test]fn live_program_orders_forward_references_and_keeps_constant_channels(){
        let node=|kind:&str,rgb:[u8;3],inputs:Vec<usize>|json!({"kind":kind,"rgb":rgb,"value":0.5,"inputs":inputs,"x":0,"y":0});
        let mut j=json!({"version":4,"nodes":[node("color_ramp",[255;3],vec![2,3,4]),node("value",[255;3],vec![]),node("rgb",[0;3],vec![]),node("rgb",[255;3],vec![]),node("uv_u",[255;3],vec![]),node("uv_v",[255;3],vec![])],"outputs":[0,5,1,1,1]});
        let g:Graph=serde_json::from_value(j.clone()).unwrap();assert!(g.valid());let p=g.program();assert_eq!(p.bytes().len(),PROGRAM_BYTES);
        let [color,metal,rough,_,_,_]=p.evaluate([0.25,0.75]);assert_eq!(color,Some([0.15625;3]));assert_eq!(metal,Some([0.75;3]));assert!(rough.is_none());
        assert_eq!(p.evaluate([-1.,2.])[0],Some([0.;3]));assert_eq!(p.evaluate([-1.,2.])[1],Some([1.;3]));
        j["version"]=json!(3);let baked:Graph=serde_json::from_value(j.clone()).unwrap();assert!(baked.valid());assert!(!baked.program().active());
        j["version"]=json!(4);j["outputs"][4]=json!(5);assert!(!serde_json::from_value::<Graph>(j).unwrap().valid());
    }
    #[test]fn live_image_atlas_keeps_dimensions_rows_and_color_space(){
        let node=|kind:&str|json!({"kind":kind,"rgb":[255,255,255],"value":0.5,"inputs":[],"x":0,"y":0});
        let mut a=node("image_texture");a["image"]=json!({"width":2,"height":2,"rgb_hex":"ff00008080800000ff00ff00"});
        let mut b=node("image_value");b["image"]=json!({"width":1,"height":2,"rgb_hex":"808080ffffff"});
        let mut j=json!({"version":5,"nodes":[a,b,node("value")],"outputs":[0,1,2,2,2]});
        let g:Graph=serde_json::from_value(j.clone()).unwrap();assert!(g.valid());let p=g.program();let (atlas,dim)=p.image_atlas().unwrap();assert_eq!(dim,[2,4]);assert_eq!(atlas.len(),32);
        assert_eq!(&atlas[16..20],&[128,128,128,255]);assert_eq!(&atlas[20..24],&[0;4]);
        let [color,metal,rough,_,_,_]=p.evaluate([0.25,0.75]);assert_eq!(color,Some([1.,0.,0.]));assert!((metal.unwrap()[0]-128./255.).abs()<1e-12);assert!(rough.is_none());
        assert_eq!(p.evaluate([1.,0.])[0],Some([0.,1.,0.]));assert_eq!(p.evaluate([1.,0.])[1],Some([1.;3]));
        assert!((p.evaluate([0.75,0.75])[0].unwrap()[0]-0.21586050011389926).abs()<1e-12);
        j["version"]=json!(4);assert!(!serde_json::from_value::<Graph>(j.clone()).unwrap().valid());
        j["version"]=json!(3);let baked:Graph=serde_json::from_value(j.clone()).unwrap();assert!(baked.valid());assert!(baked.program().image_atlas().is_none());
        j["version"]=json!(5);j["outputs"][4]=json!(1);assert!(!serde_json::from_value::<Graph>(j).unwrap().valid());
    }

}
