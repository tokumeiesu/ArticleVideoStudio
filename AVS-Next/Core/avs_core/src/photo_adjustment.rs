//! Independent, document-scoped adjustment placement. The virtual source is a
//! validated, immutable recipe, not a file or a flattened copy of lower pixels.
use super::*;
pub const KIND:&str="photo_adjustment";
pub const PREFIX:&str="avs-photo-adjustment://";
#[derive(Clone,Debug,PartialEq)]
pub struct Recipe{pub mode:u32,pub a:i32,pub b:i32,pub channels:Option<[[i32;2];3]>,pub points:Option<[[i32;16];4]>,pub selective:Option<[[i32;4];9]>,pub lookup:Option<String>}
impl Recipe{
 pub fn new(mode:&str,a:i32,b:i32)->R<Self>{let mode=match mode{"brightness_contrast" if (-150..=150).contains(&a)&&(-50..=100).contains(&b)=>1,"saturation" if (-100..=100).contains(&a)&&b==0=>2,"invert" if a==0&&b==0=>3,"levels" if valid_levels(a,b)=>4,"curves" if valid_curves(a,b)=>5,"hue_saturation" if (-180..=180).contains(&a)&&(0..=40400).contains(&b)=>6,"exposure" if (-2000..=2000).contains(&a)&&(0..=2000999).contains(&b)&&(10..=999).contains(&(b%1000))=>7,"black_white" if (0..=0xffffff).contains(&a)&&(0..=0xffffff).contains(&b)=>8,"posterize" if (2..=255).contains(&a)&&b==0=>9,"threshold" if (1..=255).contains(&a)&&b==0=>10,"vibrance" if (-100..=100).contains(&a)&&(-100..=100).contains(&b)=>14,"color_balance" if (0..=1).contains(&a)&&b==0=>15,"gradient_map" if (0..=0xffffff).contains(&a)&&(0..=0xffffff).contains(&b)=>16,"channel_mixer" if (0..=1).contains(&a)&&b==0=>17,"photo_filter" if (0..=0xffffff).contains(&a)&&(0..=201).contains(&b)=>18,"selective_color" if (0..=1).contains(&a)&&b==0=>19,"lookup" if (2..=33).contains(&a)&&(0..=1).contains(&b)=>20,_=>return Err("invalid adjustment recipe".into())};Ok(Self{mode,a,b,channels:match mode{16=>Some([[0,0];3]),17=>Some(mixer_identity413()),_=>None},points:None,selective:if mode==19{Some([[0;4];9])}else{None},lookup:None})}
 pub fn name(&self)->&'static str{match self.mode{1=>"明るさ・コントラスト",2=>"色相・彩度（彩度）",4=>"レベル補正",5=>"トーンカーブ",6=>"色相・彩度",7=>"露光量",8=>"白黒",9=>"ポスタリゼーション",10=>"2階調化",14=>"自然な彩度（旧方式）",15=>"カラーバランス",16=>"グラデーションマップ",17=>"チャンネルミキサー",18=>"レンズフィルター",19=>"特定色域の選択",20=>"カラールックアップ",_=>"階調反転"}}
 fn key(&self)->&'static str{match self.mode{1=>"brightness_contrast",2=>"saturation",4=>"levels",5=>"curves",6=>"hue_saturation",7=>"exposure",8=>"black_white",9=>"posterize",10=>"threshold",14=>"vibrance",15=>"color_balance",16=>"gradient_map",17=>"channel_mixer",18=>"photo_filter",19=>"selective_color",20=>"lookup",_=>"invert"}}
 pub fn with_channels(mut self,channels:[[i32;2];3])->R<Self>{
  require(self.points.is_none()&&matches!(self.mode,4|5|15|16|17)&&(if self.mode==16{valid_gradient413(&channels)}else{channels.iter().all(|v|if self.mode==4{valid_levels(v[0],v[1])}else if self.mode==15{valid_balance412(v)}else if self.mode==17{valid_mixer413(v)}else{valid_curves(v[0],v[1])})}),"invalid RGB channel adjustment")?;
  self.channels=Some(channels);Ok(self)
 }
 pub fn with_points(mut self,points:[[i32;16];4])->R<Self>{
  require(self.mode==5&&self.a==85*257&&self.b==170*257&&self.channels.is_none()&&points.iter().all(valid_points411),"invalid curve points")?;
  self.points=Some(points);Ok(self)
 }
 pub fn with_selective(mut self,rows:[[i32;4];9])->R<Self>{require(self.mode==19&&rows.iter().flatten().all(|v|(-100..=100).contains(v)),"invalid selective color settings")?;self.selective=Some(rows);Ok(self)}
 pub fn with_lookup(mut self,hex:String)->R<Self>{require(self.mode==20&&hex.len()==self.a as usize*self.a as usize*self.a as usize*6&&hex.bytes().all(|b|b.is_ascii_digit()||(b'a'..=b'f').contains(&b)),"invalid RGB8 cube LUT")?;self.lookup=Some(hex);Ok(self)}
 pub fn lookup_words(&self)->Option<Vec<u32>>{let hex=self.lookup.as_ref()?;let nib=|b:u8|if b<=b'9'{b-b'0'}else{b-b'a'+10};Some(hex.as_bytes().chunks_exact(6).map(|v|{let c=|i:usize|u32::from(nib(v[i])*16+nib(v[i+1]));c(0)|(c(2)<<8)|(c(4)<<16)|0xff000000}).collect())}
 pub fn curve_lut(&self)->Option<[[u8;256];3]>{if let Some(rows)=self.selective{let mut table=[[0u8;256];3];for (i,row) in rows.iter().enumerate(){for c in 0..3{table[c][i]=(row[c]+100) as u8;}table[0][i+9]=(row[3]+100) as u8;}return Some(table);}if self.mode==15{return Some(balance_lut412(self.channels.unwrap_or([[0x646464,0];3]),self.a==1));}let points=self.points?;let tables=points.map(curve_table411);Some(std::array::from_fn(|c|std::array::from_fn(|x|tables[0][tables[c+1][x] as usize])))}
 pub fn path(&self)->String{let mut out=format!("{PREFIX}{}/{}/{}",self.key(),self.a,self.b);if let Some(channels)=self.channels{out.push_str("/rgb");for [a,b] in channels{out.push_str(&format!("/{a}/{b}"));}}if let Some(points)=self.points{out.push_str("/points");for row in points{out.push('/');out.push_str(&row.iter().take_while(|&&v|v>=0).map(i32::to_string).collect::<Vec<_>>().join(","));}}if let Some(rows)=self.selective{out.push_str("/selective");for row in rows{out.push('/');out.push_str(&row.iter().map(i32::to_string).collect::<Vec<_>>().join(","));}}if let Some(hex)=&self.lookup{out.push_str("/cube/");out.push_str(hex);}out}
 pub fn shader_mode(&self)->u32{if self.mode==20{19}else if self.mode==16{15}else if self.mode==17{16}else if self.mode==18{17}else if self.mode==19{18}else if self.points.is_some()||self.mode==15{13}else if self.channels.is_some(){self.mode+7}else{self.mode}}
 fn parse_base(path:&str)->R<Self>{let mut parts=path.strip_prefix(PREFIX).ok_or("not an adjustment source")?.split('/');let mode=parts.next().ok_or("missing adjustment mode")?;let a=parts.next().and_then(|v|v.parse::<i32>().ok()).ok_or("invalid adjustment value")?;let b=parts.next().and_then(|v|v.parse::<i32>().ok()).ok_or("invalid adjustment value")?;let mut r=Self::new(mode,a,b)?;
  if let Some(tag)=parts.next(){if tag=="cube"{r=r.with_lookup(parts.next().ok_or("missing cube table")?.to_owned())?;}else if tag=="selective"{let mut rows=[[0;4];9];for row in &mut rows{let field=parts.next().ok_or("missing selective color range")?;let mut values=field.split(',');for v in row{*v=values.next().and_then(|v|v.parse::<i32>().ok()).ok_or("invalid selective color value")?;}require(values.next().is_none(),"too many selective color values")?;}r=r.with_selective(rows)?;}else if tag=="points"{let mut points=[[-1;16];4];for row in &mut points{let field=parts.next().ok_or("missing curve channel")?;for (i,v) in field.split(',').enumerate(){require(i<16,"too many curve points")?;row[i]=v.parse::<i32>().map_err(|_|"invalid curve point")?;}}r=r.with_points(points)?;}else{require(tag=="rgb","invalid adjustment channel tag")?;let mut channels=[[0;2];3];for pair in &mut channels{for v in pair{*v=parts.next().and_then(|v|v.parse::<i32>().ok()).ok_or("invalid channel value")?;}}r=r.with_channels(channels)?;}}
  require(parts.next().is_none()&&(r.mode!=20||r.lookup.is_some())&&r.path()==path,"noncanonical adjustment source")?;Ok(r)}
}
pub const MASK_W:u32=128;
pub const MASK_H:u32=72;
pub const MASK_LEN:usize=(MASK_W*MASK_H) as usize;
pub const MASK_HD_W:u32=512;
pub const MASK_HD_H:u32=288;
pub const MASK_HD_LEN:usize=(MASK_HD_W*MASK_HD_H) as usize;
// Only canonical virtual adjustment URIs may use the extended path budget.
pub fn source_length_valid(path:&str)->bool{path.len()<=32768||(is_source(path)&&path.len()<=MASK_HD_LEN*2+1024+if path.starts_with("avs-photo-adjustment://lookup/"){33usize.pow(3)*6}else{0})}
/// Embedded grayscale coverage, independent of the adjustment recipe and source pixels.
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Mask{pub enabled:bool,pub density:u32,pub pixels:String}
impl Mask{
 pub fn validate(&self)->R<()>{require(self.density<=100&&matches!(self.pixels.len(),n if n==MASK_LEN*2||n==MASK_HD_LEN*2)&&self.pixels.bytes().all(|b|b.is_ascii_digit()||(b'a'..=b'f').contains(&b)),"invalid adjustment mask")}
 pub fn dimensions(&self)->(u32,u32){if self.pixels.len()==MASK_HD_LEN*2{(MASK_HD_W,MASK_HD_H)}else{(MASK_W,MASK_H)}}
 pub fn bytes(&self)->R<Vec<u8>>{self.validate()?;let nibble=|b:u8|if b<=b'9'{b-b'0'}else{b-b'a'+10};Ok(self.pixels.as_bytes().chunks_exact(2).map(|v|nibble(v[0])*16+nibble(v[1])).collect())}
 pub fn suffix(&self)->String{format!("/mask/{}/{}/{}",u8::from(self.enabled),self.density,self.pixels)}
}
pub fn parse_masked(path:&str)->R<(Recipe,Option<Mask>)>{
 let Some((base,tail))=path.split_once("/mask/") else{return Ok((Recipe::parse_base(path)?,None))};
 let recipe=Recipe::parse_base(base)?;let mut fields=tail.split('/');let enabled=match fields.next(){Some("0")=>false,Some("1")=>true,_=>return Err("invalid adjustment mask enabled".into())};
 let density=fields.next().and_then(|v|v.parse::<u32>().ok()).ok_or("invalid adjustment mask density")?;
 let pixels=fields.next().ok_or("missing adjustment mask pixels")?.to_owned();let mask=Mask{enabled,density,pixels};mask.validate()?;
 require(fields.next().is_none()&&format!("{}{}",recipe.path(),mask.suffix())==path,"noncanonical adjustment mask")?;Ok((recipe,Some(mask)))
}
impl Recipe{pub fn parse(path:&str)->R<Self>{parse_masked(path).map(|v|v.0)}}
// Keep existing canonical URI and command ABI; only new modes interpret packed values.
// Levels a = inputBlack + outputBlack*256 + outputWhite*65536; b = inputWhite*1000 + gammaHundredths.
fn valid_levels(a:i32,b:i32)->bool{(0..=0xffffff).contains(&a)&&(0..=255999).contains(&b)&&(a&255)<b/1000&&(10..=999).contains(&(b%1000))&&((a>>8)&255)<=(a>>16)}
// Curves: two movable interior points plus fixed black/white endpoints.
fn valid_curves(a:i32,b:i32)->bool{(0..=65535).contains(&a)&&(0..=65535).contains(&b)&&a/256>0&&a/256<b/256&&b/256<255}
// Canonical packed points, with -1 padding; endpoints cannot be removed.
fn valid_points411(row:&[i32;16])->bool{
 let n=row.iter().take_while(|&&v|v>=0).count();n>=2&&row[..n].iter().all(|v|(0..=65535).contains(v))&&row[n..].iter().all(|&v|v== -1)&&row[0]/256==0&&row[n-1]/256==255&&row[..n].windows(2).all(|w|w[0]/256<w[1]/256)
}
fn curve_table411(row:[i32;16])->[u8;256]{
 let n=row.iter().take_while(|&&v|v>=0).count();let x:Vec<f64>=row[..n].iter().map(|v|(v/256) as f64).collect();let y:Vec<f64>=row[..n].iter().map(|v|(v%256) as f64).collect();
 let (mut c,mut d,mut m)=([0.0;16],[0.0;16],[0.0;16]);
 for i in 1..n-1{let h0=x[i]-x[i-1];let h1=x[i+1]-x[i];let den=2.0*(h0+h1)-h0*c[i-1];c[i]=h1/den;d[i]=(6.0*((y[i+1]-y[i])/h1-(y[i]-y[i-1])/h0)-h0*d[i-1])/den;}
 for i in (1..n-1).rev(){m[i]=d[i]-c[i]*m[i+1];}
 std::array::from_fn(|k|{let v=k as f64;let i=(0..n-1).find(|&i|v<=x[i+1]).unwrap_or(n-2);let h=x[i+1]-x[i];let t=(v-x[i])/h;let s=1.0-t;(s*y[i]+t*y[i+1]+((s*s*s-s)*m[i]+(t*t*t-t)*m[i+1])*h*h/6.0).clamp(0.0,255.0).round() as u8})
}
// PhotoCraft color.rs BalanceCurve: fold all three tonal ranges before evaluating.
fn valid_balance412(pair:&[i32;2])->bool{pair[1]==0&&(0..=0xffffff).contains(&pair[0])&&(0..3).all(|i|((pair[0]>>(8*i))&255)<=200)}
fn balance_lut412(pairs:[[i32;2];3],preserve:bool)->[[u8;256];3]{
 let t=pairs.map(|p|std::array::from_fn::<f64,3,_>(|i|((p[0]>>(8*i))&255) as f64-100.0));
 let max=|r:[f64;3]|r[0].max(r[1]).max(r[2]);let min=|r:[f64;3]|r[0].min(r[1]).min(r[2]);
 std::array::from_fn(|c|{let [s,m,h]=t.map(|r|r[c]);let (black,white,mid)=if preserve{(max(t[0])-s,h-min(t[2]),m-(max(t[1])+min(t[1]))/2.0)}else{((-s).max(0.0),h.max(0.0),m+(s+h)/2.0)};
 let b=black/255.0;let w=1.0-white/255.0;let gamma=2f64.powf(mid/100.0);let e=1.0/gamma;let slope=2f64.powf(gamma);
 let join=if gamma>1.0{(2.0*slope.powf(1.0/(e-1.0))).min(1.0)}else{0.0};
 std::array::from_fn(|i|{let v=i as f64/255.0;let y=if v>=w{1.0}else if v<=b{0.0}else{let u=(v-b)/(w-b);if join>0.0&&u<join{let t=u/join;let t2=t*t;let t3=t2*t;(t3-2.0*t2+t)*join*slope+(3.0*t2-2.0*t3)*join.powf(e)+(t3-t2)*join*e*join.powf(e-1.0)}else{u.powf(e)}};(y.clamp(0.0,1.0)*255.0).round() as u8})})
}
// RGB24 endpoints, up to three interior stops (RGB24, 8-bit location), zero padding.
fn valid_gradient413(rows:&[[i32;2];3])->bool{let mut last=0;let mut padding=false;for &[color,pos] in rows{if pos==0{if color!=0{return false}padding=true;}else{if padding||pos<=last||pos>=255||!(0..=0xffffff).contains(&color){return false}last=pos;}}true}
// Each pair stores two signed percentages offset by 200, in radix 401.
fn valid_mixer413(row:&[i32;2])->bool{row.iter().all(|v|(0..401*401).contains(v))}
fn mixer_identity413()->[[i32;2];3]{std::array::from_fn(|i|{let w=|j|if i==j{300}else{200};[w(0)+401*w(1),w(2)+401*200]})}
pub fn is_source(path:&str)->bool{path.starts_with(PREFIX)}
pub fn validate_asset(a:&Asset)->R<()>{if a.kind==KIND||is_source(&a.path){require(a.kind==KIND&&a.legacy.is_null(),"invalid adjustment asset")?;Recipe::parse(&a.path)?;}Ok(())}
pub fn validate_node(p:&Project,n:&Node)->R<()>{
 let Some(a)=n.asset.as_ref().and_then(|id|p.assets.iter().find(|a|&a.id==id)) else{return Ok(())};if a.kind!=KIND{return Ok(())}
 let folder=p.node(n.parent.as_deref().ok_or("adjustment requires an isolated document")?)?;
 require(photo_group::enabled(folder)&&folder.folder_kind.as_deref()==Some("image")&&!scene_pose::composite(folder),"adjustment requires isolated image document")?;
 require(n.transform==(visual::Transform{opacity:n.transform.opacity,..Default::default()})&&n.transform_keys.is_empty()&&n.source_in==0,"adjustment placement supports opacity only")?;Ok(())
}
pub fn create(p:&mut Project,folder:&str,above:Option<&str>,recipe:Recipe)->R<String>{
 require(recipe.mode!=20||recipe.lookup.is_some(),"missing RGB cube LUT")?;
 p.editable(folder)?;let f=p.node(folder)?.clone();require(f.folder()&&f.folder_kind.as_deref()==Some("image")&&photo_group::enabled(&f),"switch document to Normal (isolated) before adding adjustment")?;
 let selected=above.map(|id|p.node(id)).transpose()?;if let Some(n)=selected{require(n.parent.as_deref()==Some(folder)&&n.asset.is_some(),"select direct layer in document")?;}
 let lane=selected.map(|n|n.lane.clone()).unwrap_or_else(||f.lane.clone());require(!p.lanes.iter().any(|l|l.id==lane&&l.locked),"adjustment lane locked")?;
 // With no selection, insert at the top lane already used by document children.
 let lane=if selected.is_none(){p.lanes.iter().find(|l|p.nodes.iter().any(|n|n.parent.as_deref()==Some(folder)&&n.lane==l.id)).map(|l|l.id.clone()).unwrap_or(lane)}else{lane};
 require(!p.lanes.iter().any(|l|l.id==lane&&l.locked),"adjustment lane locked")?;
 let at=above.and_then(|id|p.nodes.iter().position(|n|n.id==id)).map(|i|i+1).unwrap_or(p.nodes.len());
 let aid=p.id("asset")?;let id=p.id("photo-adjustment")?;let name=recipe.name().to_owned();
 p.assets.push(Asset{id:aid.clone(),name:name.clone(),kind:KIND.into(),path:recipe.path(),legacy:Value::Null});
 p.nodes.insert(at,Node{id:id.clone(),name,parent:Some(folder.into()),lane,start:f.start,duration:f.duration,source_in:0,asset:Some(aid),locked:false,visible:true,legacy:Value::Null,transform:Default::default(),transform_keys:vec![],time_locked:false,folder_kind:None});Ok(id)
}
pub fn edit(p:&mut Project,id:&str,recipe:Recipe)->R<()>{require(recipe.mode!=20||recipe.lookup.is_some(),"missing RGB cube LUT")?;p.editable(id)?;let n=p.node(id)?;let old=p.assets.iter().find(|a|Some(a.id.as_str())==n.asset.as_deref()).ok_or("missing adjustment asset")?;require(old.kind==KIND&&Recipe::parse(&old.path)?.mode==recipe.mode,"adjustment type changed")?;let (previous,mask)=parse_masked(&old.path)?;require((previous.channels.is_none()||recipe.channels.is_some()||recipe.points.is_some())&&(previous.points.is_none()||recipe.points.is_some()),"RGB channel settings required")?;let path=format!("{}{}",recipe.path(),mask.as_ref().map(Mask::suffix).unwrap_or_default());if old.path==path{return Ok(())}let mut a=old.clone();a.id=p.id("asset")?;a.path=path;p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(a.id.clone());p.assets.push(a);Ok(())}

pub fn set_mask(p:&mut Project,id:&str,mask:Option<Mask>)->R<()>{
 p.editable(id)?;let n=p.node(id)?;let old=p.assets.iter().find(|a|Some(a.id.as_str())==n.asset.as_deref()).ok_or("missing adjustment asset")?;
 require(old.kind==KIND,"adjustment layer required")?;let (recipe,_)=parse_masked(&old.path)?;
 if let Some(m)=&mask{m.validate()?;}let path=format!("{}{}",recipe.path(),mask.as_ref().map(Mask::suffix).unwrap_or_default());if old.path==path{return Ok(())}
 let mut a=old.clone();a.id=p.id("asset")?;a.path=path;p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(a.id.clone());p.assets.push(a);Ok(())
}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn canonical_recipe_and_range(){for (mode,a,b) in [("brightness_contrast",150,-50),("saturation",-100,0),("invert",0,0),("levels",255<<16,255100),("curves",85*257,170*257)]{let r=Recipe::new(mode,a,b).unwrap();assert_eq!(Recipe::parse(&r.path()).unwrap(),r);}assert!(Recipe::new("saturation",101,0).is_err());assert!(Recipe::new("levels",255,255100).is_err());assert!(Recipe::new("curves",85*257,85*257).is_err());assert!(Recipe::parse("avs-photo-adjustment://invert/00/0").is_err());}
 #[test]fn embedded_mask_canonical_and_copy_on_write404(){
  let base=Recipe::new("invert",0,0).unwrap();let mask=Mask{enabled:true,density:60,pixels:"807f".repeat(MASK_LEN/2)};
  let path=format!("{}{}",base.path(),mask.suffix());assert_eq!(parse_masked(&path).unwrap(),(base,Some(mask.clone())));assert_eq!(mask.bytes().unwrap()[..2],[128,127]);assert!(parse_masked(&path.replace("/60/","/060/")).is_err());assert!(parse_masked(&format!("{path}0")).is_err());assert!(parse_masked(&path.replace("807f","807F")).is_err());
  let mut e=Engine::default();let doc=Node{id:"doc".into(),name:"doc".into(),parent:None,lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:None,locked:false,visible:true,legacy:json!({"photo_isolated_group_v1":true}),transform:Default::default(),transform_keys:vec![],time_locked:false,folder_kind:Some("image".into())};e.project.nodes.push(doc);
  let rev=e.revision;e.run(Command::CreatePhotoAdjustment{folder:"doc".into(),above:None,mode:"saturation".into(),a:25,b:0,expected_revision:rev}).unwrap();let id=e.selection[0].clone();let old=e.project.clone();let rev=e.revision;
  e.run(Command::SetPhotoAdjustmentMask{id:id.clone(),mask:Some(mask.clone()),expected_revision:rev}).unwrap();let masked=e.project.clone();assert_eq!(parse_masked(preview::composite_plan(&masked,0)[0].path).unwrap().1,Some(mask.clone()));
  assert!(e.run(Command::SetPhotoAdjustmentMask{id:id.clone(),mask:None,expected_revision:rev}).is_err());assert_eq!(e.project,masked);
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&old);e.run(Command::Redo).unwrap();assert_eq!(e.project,masked);
  let rev=e.revision;e.run(Command::EditPhotoAdjustment{id:id.clone(),mode:"saturation".into(),a:40,b:0,expected_revision:rev}).unwrap();let (r,m)=parse_masked(preview::composite_plan(&e.project,0)[0].path).unwrap();assert_eq!(r.a,40);assert_eq!(m,Some(mask));let rev=e.revision;e.run(Command::SetPhotoAdjustmentMask{id,mask:None,expected_revision:rev}).unwrap();assert!(parse_masked(preview::composite_plan(&e.project,0)[0].path).unwrap().1.is_none());
 }
 #[test]fn mask406_hd_history_and_path_budget(){
  let mut e=Engine::default();e.project.nodes.push(Node{id:"doc".into(),name:"doc".into(),parent:None,lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:None,locked:false,visible:true,legacy:json!({"photo_isolated_group_v1":true}),transform:Default::default(),transform_keys:vec![],time_locked:false,folder_kind:Some("image".into())});
  e.run(Command::CreatePhotoAdjustment{folder:"doc".into(),above:None,mode:"invert".into(),a:0,b:0,expected_revision:0}).unwrap();let id=e.selection[0].clone();
  let old=Mask{enabled:true,density:80,pixels:"ff".repeat(MASK_LEN)};
  let hd=Mask{enabled:true,density:80,pixels:"00ff".repeat(MASK_HD_LEN/2)};
  assert_eq!(old.dimensions(),(128,72));assert_eq!(hd.dimensions(),(512,288));assert_eq!(hd.bytes().unwrap().len(),MASK_HD_LEN);
  let rev=e.revision;e.run(Command::SetPhotoAdjustmentMask{id:id.clone(),mask:Some(old),expected_revision:rev}).unwrap();let before=e.project.clone();
  let rev=e.revision;e.run(Command::SetPhotoAdjustmentMask{id:id.clone(),mask:Some(hd.clone()),expected_revision:rev}).unwrap();let after=e.project.clone();
  let v=preview::composite_plan(&after,0);let path=v[0].path;assert!(path.len()>32768&&source_length_valid(path));assert_eq!(parse_masked(path).unwrap().1,Some(hd));assert!(parse_masked(&format!("{path}00")).is_err());assert!(!source_length_valid(&"a".repeat(32769)));
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
 }
 #[test]fn expanded_recipe403(){
  for (mode,a,b) in [("hue_saturation",180,40400),("exposure",-2000,1000100),("black_white",0xffffff,0),("posterize",255,0),("threshold",128,0)]{let r=Recipe::new(mode,a,b).unwrap();assert_eq!(Recipe::parse(&r.path()).unwrap(),r);assert!((r.a as f32) as i32==r.a&&(r.b as f32) as i32==r.b);}
  for (mode,a,b) in [("hue_saturation",181,0),("hue_saturation",0,40401),("exposure",0,1000000),("exposure",0,2001100),("black_white",0x1000000,0),("posterize",1,0),("threshold",0,0),("threshold",128,1)]{assert!(Recipe::new(mode,a,b).is_err());}
 }
 #[test]fn placement_order_edit_undo_and_scope(){
  let mut e=Engine::default();let make=|id:&str,parent:Option<&str>,asset:Option<&str>|Node{id:id.into(),name:id.into(),parent:parent.map(str::to_owned),lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:asset.map(str::to_owned),locked:false,visible:true,legacy:Value::Null,transform:Default::default(),transform_keys:vec![],time_locked:false,folder_kind:None};
  e.project.assets.push(Asset{id:"a".into(),name:"a".into(),kind:"image".into(),path:"a.png".into(),legacy:Value::Null});
  e.project.nodes=vec![make("outside",None,Some("a")),make("doc",None,None),make("bottom",Some("doc"),Some("a")),make("top",Some("doc"),Some("a"))];e.project.nodes[1].folder_kind=Some("image".into());e.project.nodes[1].legacy=json!({"photo_isolated_group_v1":true});e.project.validate().unwrap();
  let rev=e.revision;e.run(Command::CreatePhotoAdjustment{folder:"doc".into(),above:Some("bottom".into()),mode:"saturation".into(),a:-100,b:0,expected_revision:rev}).unwrap();let id=e.selection[0].clone();
  let plan=preview::composite_plan(&e.project,0);assert_eq!(plan.iter().map(|v|v.id).collect::<Vec<_>>(),vec!["outside","bottom",id.as_str(),"top"]);assert_eq!(plan[2].group_scopes[0].id,"doc");assert_eq!(preview::plan(&e.project,0).len(),3);let before=e.project.clone();drop(plan);
  let rev=e.revision;assert!(e.run(Command::SetPhotoGroupIsolation{folder:"doc".into(),enabled:false,expected_revision:rev}).is_err());assert_eq!(e.project,before);
  e.run(Command::EditPhotoAdjustment{id:id.clone(),mode:"saturation".into(),a:40,b:0,expected_revision:rev}).unwrap();assert!(preview::composite_plan(&e.project,0)[2].path.ends_with("/40/0"));e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);e.run(Command::Redo).unwrap();let saved:Project=serde_json::from_value(serde_json::to_value(&e.project).unwrap()).unwrap();saved.validate().unwrap();assert_eq!(preview::composite_plan(&saved,0)[2].path,"avs-photo-adjustment://saturation/40/0");
 }
}

#[cfg(test)]mod channel410_tests{
 use super::*;
 #[test]fn channel_recipes_mask_and_history410(){
  let identity=[255<<16,255100];let channels=[[64|(255<<16),192100],identity,identity];
  let master=Recipe::new("levels",255<<16,255100).unwrap();let rgb=master.clone().with_channels(channels).unwrap();
  assert_eq!(rgb.shader_mode(),11);assert_eq!(Recipe::parse(&rgb.path()).unwrap(),rgb);assert_eq!(Recipe::parse(&master.path()).unwrap(),master);
  assert!(master.clone().with_channels([[255,255100],identity,identity]).is_err());assert!(Recipe::new("invert",0,0).unwrap().with_channels(channels).is_err());
  assert!(Recipe::parse(&format!("{}/0",rgb.path())).is_err());assert!(Recipe::parse(&rgb.path().replace("/192100/","/0192100/")).is_err());
  let mut e=Engine::default();e.project.nodes.push(Node{id:"doc".into(),name:"doc".into(),parent:None,lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:None,locked:false,visible:true,legacy:json!({"photo_isolated_group_v1":true}),transform:Default::default(),transform_keys:vec![],time_locked:false,folder_kind:Some("image".into())});
  e.run(Command::CreatePhotoChannelAdjustment{folder:"doc".into(),above:None,mode:"levels".into(),a:master.a,b:master.b,channels,expected_revision:0}).unwrap();let id=e.selection[0].clone();
  let mask=Mask{enabled:true,density:80,pixels:"ff".repeat(MASK_HD_LEN)};let rev=e.revision;e.run(Command::SetPhotoAdjustmentMask{id:id.clone(),mask:Some(mask.clone()),expected_revision:rev}).unwrap();
  let before=e.project.clone();let rev=e.revision;
  assert!(e.run(Command::EditPhotoAdjustment{id:id.clone(),mode:"levels".into(),a:master.a,b:master.b,expected_revision:rev}).is_err());assert_eq!(e.project,before);
  e.run(Command::EditPhotoChannelAdjustment{id,mode:"levels".into(),a:master.a,b:master.b,channels:[identity,identity,channels[0]],expected_revision:rev}).unwrap();
  let after=e.project.clone();let saved:Project=serde_json::from_value(serde_json::to_value(&after).unwrap()).unwrap();saved.validate().unwrap();let plan=preview::composite_plan(&saved,0);let (r,m)=parse_masked(plan[0].path).unwrap();assert_eq!(r.channels,Some([identity,identity,channels[0]]));assert_eq!(m,Some(mask));assert!(source_length_valid(plan[0].path));
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
 }
}

#[cfg(test)]mod points411_tests{
 use super::*;
 fn row(p:&[i32])->[i32;16]{let mut r=[-1;16];r[..p.len()].copy_from_slice(p);r}
 #[test]fn arbitrary_curve_points_mask_history411(){
  let identity=row(&[0,65535]);let reverse=row(&[255,65280]);let mid=row(&[0,64*256+80,128*256+190,192*256+220,65535]);
  let points=[identity,reverse,mid,identity];let r=Recipe::new("curves",21845,43690).unwrap().with_points(points).unwrap();
  assert_eq!(Recipe::parse(&r.path()).unwrap(),r);assert_eq!(r.shader_mode(),13);let t=r.curve_lut().unwrap();assert_eq!(t[0][127],128);assert_eq!(t[1][128],190);assert_eq!(t[2][200],200);
  assert!(r.clone().with_points([identity,row(&[0,256,257,65535]),identity,identity]).is_err());assert!(Recipe::parse(&r.path().replace("/points/0,65535","/points/00,65535")).is_err());
  let mut e=Engine::default();e.project.nodes.push(Node{id:"doc".into(),name:"doc".into(),parent:None,lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:None,locked:false,visible:true,legacy:json!({"photo_isolated_group_v1":true}),transform:Default::default(),transform_keys:vec![],time_locked:false,folder_kind:Some("image".into())});
  e.run(Command::CreatePhotoCurvePoints{folder:"doc".into(),above:None,points,expected_revision:0}).unwrap();let id=e.selection[0].clone();let mask=Mask{enabled:true,density:60,pixels:"ff".repeat(MASK_HD_LEN)};let rev=e.revision;e.run(Command::SetPhotoAdjustmentMask{id:id.clone(),mask:Some(mask.clone()),expected_revision:rev}).unwrap();let before=e.project.clone();let rev=e.revision;
  assert!(e.run(Command::EditPhotoAdjustment{id:id.clone(),mode:"curves".into(),a:21845,b:43690,expected_revision:rev}).is_err());
  e.run(Command::EditPhotoCurvePoints{id,points:[mid,reverse,identity,identity],expected_revision:rev}).unwrap();let after=e.project.clone();let restored:Project=serde_json::from_value(serde_json::to_value(&after).unwrap()).unwrap();restored.validate().unwrap();let plan=preview::composite_plan(&restored,0);assert_eq!(parse_masked(plan[0].path).unwrap().1,Some(mask));e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
 }
}

#[cfg(test)]mod balance412_tests{
 use super::*;
 #[test]fn balance_and_vibrance_recipe_history412(){
  let neutral=[0x646464,0];let highlight=[0x6464c8,0];let r=Recipe::new("color_balance",0,0).unwrap().with_channels([neutral,neutral,highlight]).unwrap();
  assert_eq!(r.shader_mode(),13);assert_eq!(Recipe::parse(&r.path()).unwrap(),r);let lut=r.curve_lut().unwrap();assert_eq!(lut[0][155],255);assert_eq!(lut[1][155],155);assert_eq!(lut[2][155],155);
  assert!(r.clone().with_channels([[0x6464c9,0],neutral,neutral]).is_err());assert!(r.with_channels([[0x646464,1],neutral,neutral]).is_err());
  for p in 0..=1{let identity=Recipe::new("color_balance",p,0).unwrap().curve_lut().unwrap();for channel in identity{assert_eq!(channel,std::array::from_fn::<u8,256,_>(|i|i as u8));}}
  let v=Recipe::new("vibrance",30,-20).unwrap();assert_eq!(v.shader_mode(),14);assert_eq!(Recipe::parse(&v.path()).unwrap(),v);assert!(Recipe::new("vibrance",101,0).is_err());assert!(v.with_channels([neutral;3]).is_err());
  let mut e=Engine::default();e.project.nodes.push(Node{id:"doc".into(),name:"doc".into(),parent:None,lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:None,locked:false,visible:true,legacy:json!({"photo_isolated_group_v1":true}),transform:Default::default(),transform_keys:vec![],time_locked:false,folder_kind:Some("image".into())});
  e.run(Command::CreatePhotoChannelAdjustment{folder:"doc".into(),above:None,mode:"color_balance".into(),a:0,b:0,channels:[neutral,neutral,highlight],expected_revision:0}).unwrap();let id=e.selection[0].clone();let rev=e.revision;let mask=Mask{enabled:true,density:70,pixels:"ff".repeat(MASK_HD_LEN)};e.run(Command::SetPhotoAdjustmentMask{id:id.clone(),mask:Some(mask.clone()),expected_revision:rev}).unwrap();let before=e.project.clone();let rev=e.revision;
  e.run(Command::EditPhotoChannelAdjustment{id,mode:"color_balance".into(),a:1,b:0,channels:[neutral,highlight,neutral],expected_revision:rev}).unwrap();let after=e.project.clone();let restored:Project=serde_json::from_value(serde_json::to_value(&after).unwrap()).unwrap();restored.validate().unwrap();let plan=preview::composite_plan(&restored,0);let (recipe,m)=parse_masked(plan[0].path).unwrap();assert_eq!(m,Some(mask));assert_eq!(recipe.channels,Some([neutral,highlight,neutral]));e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
 }
}

#[cfg(test)]mod gradient_mixer413_tests{
 use super::*;
 #[test]fn gradient_mixer_recipes_history413(){
  let stops=[[0xff0000,128],[0x0000ff,192],[0,0]];
  let r=Recipe::new("gradient_map",0,0xffffff).unwrap().with_channels(stops).unwrap();
  assert_eq!(r.shader_mode(),15);assert_eq!(Recipe::parse(&r.path()).unwrap(),r);
  for bad in [[[0,128],[0,128],[0,0]],[[0,0],[0,128],[0,0]],[[1,0],[0,0],[0,0]],[[0,255],[0,0],[0,0]]]{assert!(r.clone().with_channels(bad).is_err());}
  assert!(Recipe::parse("avs-photo-adjustment://gradient_map/0/16777215").is_err());
  assert!(Recipe::new("gradient_map",-1,0).is_err());
  let m=Recipe::new("channel_mixer",0,0).unwrap();assert_eq!(m.shader_mode(),16);assert_eq!(Recipe::parse(&m.path()).unwrap(),m);assert!(m.with_channels([[401*401,0];3]).is_err());
  let mut e=Engine::default();e.project.nodes.push(Node{id:"doc".into(),name:"doc".into(),parent:None,lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:None,locked:false,visible:true,legacy:json!({"photo_isolated_group_v1":true}),transform:Default::default(),transform_keys:vec![],time_locked:false,folder_kind:Some("image".into())});
  e.run(Command::CreatePhotoChannelAdjustment{folder:"doc".into(),above:None,mode:"gradient_map".into(),a:0,b:0xffffff,channels:stops,expected_revision:0}).unwrap();let id=e.selection[0].clone();let rev=e.revision;
  let mask=Mask{enabled:true,density:75,pixels:"80".repeat(MASK_HD_LEN)};e.run(Command::SetPhotoAdjustmentMask{id:id.clone(),mask:Some(mask.clone()),expected_revision:rev}).unwrap();let before=e.project.clone();let rev=e.revision;
  e.run(Command::EditPhotoChannelAdjustment{id,mode:"gradient_map".into(),a:0xffffff,b:0,channels:[[0x0000ff,63],[0xff0000,127],[0,0]],expected_revision:rev}).unwrap();let after=e.project.clone();let restored:Project=serde_json::from_value(serde_json::to_value(&after).unwrap()).unwrap();restored.validate().unwrap();let plan=preview::composite_plan(&restored,0);let (rr,mm)=parse_masked(plan[0].path).unwrap();assert_eq!(rr.a,0xffffff);assert_eq!(mm,Some(mask));e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
 }
}

#[cfg(test)]mod filter_selective414_tests{
 use super::*;
 #[test]fn selective_and_filter_canonical_history414(){
  let f=Recipe::new("photo_filter",0xec8a00,126).unwrap();assert_eq!(f.shader_mode(),17);assert_eq!(Recipe::parse(&f.path()).unwrap(),f);
  assert!(Recipe::new("photo_filter",0x1000000,126).is_err());assert!(Recipe::new("photo_filter",0,202).is_err());
  let mut rows=[[0;4];9];rows[0]=[50,-20,100,-100];rows[8]=[-100,100,0,50];
  let r=Recipe::new("selective_color",0,0).unwrap().with_selective(rows).unwrap();assert_eq!(r.shader_mode(),18);assert_eq!(Recipe::parse(&r.path()).unwrap(),r);assert!(Recipe::parse("avs-photo-adjustment://selective_color/0/0").is_err());assert!(r.clone().with_selective([[101;4];9]).is_err());assert!(f.with_selective(rows).is_err());
  let table=r.curve_lut().unwrap();assert_eq!([table[0][0],table[1][0],table[2][0],table[0][9]],[150,80,200,0]);assert_eq!(table[0][17],150);
  let mut e=Engine::default();e.project.nodes.push(Node{id:"doc".into(),name:"doc".into(),parent:None,lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:None,locked:false,visible:true,legacy:json!({"photo_isolated_group_v1":true}),transform:Default::default(),transform_keys:vec![],time_locked:false,folder_kind:Some("image".into())});
  e.run(Command::CreatePhotoSelectiveAdjustment{folder:"doc".into(),above:None,relative:false,rows,expected_revision:0}).unwrap();let id=e.selection[0].clone();let rev=e.revision;let mask=Mask{enabled:true,density:60,pixels:"80".repeat(MASK_HD_LEN)};e.run(Command::SetPhotoAdjustmentMask{id:id.clone(),mask:Some(mask.clone()),expected_revision:rev}).unwrap();let before=e.project.clone();let rev=e.revision;
  e.run(Command::EditPhotoSelectiveAdjustment{id,relative:true,rows:[[0;4];9],expected_revision:rev}).unwrap();let after=e.project.clone();let restored:Project=serde_json::from_value(serde_json::to_value(&after).unwrap()).unwrap();restored.validate().unwrap();let plan=preview::composite_plan(&restored,0);let (rr,mm)=parse_masked(plan[0].path).unwrap();assert_eq!(rr.a,1);assert_eq!(rr.selective,Some([[0;4];9]));assert_eq!(mm,Some(mask));e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
 }
}

#[cfg(test)]mod lookup415_tests{
 use super::*;
 #[test]fn cube_canonical_mask_history415(){
  // Explicit red-fastest identity, 8 RGB triples.
  let hex=(0..8).map(|i|format!("{:02x}{:02x}{:02x}",if i&1!=0{255}else{0},if i&2!=0{255}else{0},if i&4!=0{255}else{0})).collect::<Vec<_>>().join("");
  let r=Recipe::new("lookup",2,0).unwrap().with_lookup(hex.clone()).unwrap();assert_eq!(r.shader_mode(),19);assert_eq!(r.lookup_words().unwrap()[1],0xff0000ff);assert_eq!(Recipe::parse(&r.path()).unwrap(),r);assert!(Recipe::parse("avs-photo-adjustment://lookup/2/0").is_err());assert!(r.clone().with_lookup("00".into()).is_err());assert!(r.clone().with_lookup(hex.to_uppercase()).is_err());
  let mut e=Engine::default();e.project.nodes.push(Node{id:"doc".into(),name:"doc".into(),parent:None,lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:None,locked:false,visible:true,legacy:json!({"photo_isolated_group_v1":true}),transform:Default::default(),transform_keys:vec![],time_locked:false,folder_kind:Some("image".into())});
  e.run(Command::CreatePhotoLookup{folder:"doc".into(),above:None,size:2,linear:false,hex:hex.clone(),expected_revision:0}).unwrap();let id=e.selection[0].clone();let rev=e.revision;let mask=Mask{enabled:true,density:60,pixels:"80".repeat(MASK_HD_LEN)};e.run(Command::SetPhotoAdjustmentMask{id:id.clone(),mask:Some(mask.clone()),expected_revision:rev}).unwrap();let before=e.project.clone();let rev=e.revision;
  e.run(Command::EditPhotoLookup{id,size:2,linear:true,hex,expected_revision:rev}).unwrap();let after=e.project.clone();let restored:Project=serde_json::from_value(serde_json::to_value(&after).unwrap()).unwrap();restored.validate().unwrap();let plan=preview::composite_plan(&restored,0);let (rr,mm)=parse_masked(plan[0].path).unwrap();assert_eq!(rr.b,1);assert_eq!(mm,Some(mask));e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
 }
}
