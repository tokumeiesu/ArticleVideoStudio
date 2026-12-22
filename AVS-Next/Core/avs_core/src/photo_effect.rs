//! Re-editable single image effect. Original and rendered references are stored
//! together in the normal project asset; rendering uses the normal image path.
use super::*;
const KEY:&str="photo_effect_385";
#[derive(Clone,Debug,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Recipe {shape:String,points:Vec<[f64;2]>,feather:f64,invert:bool,mode:String,brightness:f64,contrast:f64,strength:f64,
    #[serde(default,skip_serializing_if="Vec::is_empty")] stages:Vec<Recipe>,
    #[serde(default="default_radius")] radius:f64,
    #[serde(default="default_amount")] amount:f64,
    #[serde(default)] threshold:u32,
    #[serde(default)] mono:bool,
    #[serde(default)] gaussian:bool,
    #[serde(default,rename="styleColor")] style_color:u32,
    #[serde(default="default_style_size",rename="styleSize")] style_size:f64,
    #[serde(default="default_style_distance",rename="styleDistance")] style_distance:f64,
    #[serde(default="default_style_angle",rename="styleAngle")] style_angle:f64,
    #[serde(default="default_style_position",rename="stylePosition")] style_position:String,
    #[serde(default="default_gradient_to",rename="gradientTo",skip_serializing_if="is_default_gradient_to")] gradient_to:u32,
    #[serde(default="default_gradient_shape",rename="gradientShape",skip_serializing_if="is_default_gradient_shape")] gradient_shape:String,
    #[serde(default="default_gradient_one",rename="gradientScale",skip_serializing_if="is_gradient_one")] gradient_scale:f64,
    #[serde(default,rename="gradientReverse",skip_serializing_if="is_false")] gradient_reverse:bool,
    #[serde(default,rename="gradientX",skip_serializing_if="is_zero")] gradient_x:f64,
    #[serde(default,rename="gradientY",skip_serializing_if="is_zero")] gradient_y:f64,
    #[serde(default="default_gradient_one",rename="gradientEndOpacity",skip_serializing_if="is_gradient_one")] gradient_end_opacity:f64,
    #[serde(default,rename="gradientColorStops",skip_serializing_if="Vec::is_empty")] gradient_color_stops:Vec<Vec<f64>>,
    #[serde(default,rename="gradientOpacityStops",skip_serializing_if="Vec::is_empty")] gradient_opacity_stops:Vec<Vec<f64>>,
    #[serde(default,skip_serializing_if="Option::is_none")] bevel:Option<BevelSettings>,
    #[serde(default,rename="maskDabs",skip_serializing_if="Vec::is_empty")] mask_dabs:Vec<[f64;5]>,
} 
#[derive(Clone,Debug,Serialize,Deserialize)]
#[serde(deny_unknown_fields,rename_all="camelCase")]
struct BevelSettings { #[serde(default="default_bevel_style",skip_serializing_if="is_inner_bevel")] style:String, #[serde(default="default_bevel_technique",skip_serializing_if="is_smooth_bevel")] technique:String, depth:f64, altitude:f64, soften:f64, up:bool, highlight_color:u32, shadow_color:u32, highlight_opacity:f64, shadow_opacity:f64 }
fn default_bevel_technique()->String{"smooth".into()}
fn is_smooth_bevel(v:&String)->bool{v=="smooth"}
fn default_bevel_style()->String{"inner".into()}
fn is_inner_bevel(v:&String)->bool{v=="inner"}
impl BevelSettings { fn valid(&self)->bool{matches!(self.style.as_str(),"inner"|"outer"|"emboss"|"pillow")&&matches!(self.technique.as_str(),"smooth"|"chiselHard"|"chiselSoft")&&(0.0..=10.0).contains(&self.depth)&&(0.0..=90.0).contains(&self.altitude)&&(0.0..=16.0).contains(&self.soften)&&self.highlight_color<=0xffffff&&self.shadow_color<=0xffffff&&(0.0..=1.0).contains(&self.highlight_opacity)&&(0.0..=1.0).contains(&self.shadow_opacity)} }
fn default_gradient_to()->u32{0xffffff}
fn default_gradient_shape()->String{"linear".into()}
fn default_gradient_one()->f64{1.0}
fn is_default_gradient_to(v:&u32)->bool{*v==0xffffff}
fn is_default_gradient_shape(v:&String)->bool{v=="linear"}
fn is_gradient_one(v:&f64)->bool{*v==1.0}
fn is_zero(v:&f64)->bool{*v==0.0}
fn is_false(v:&bool)->bool{!*v}
fn default_style_size()->f64{8.0}
fn default_style_distance()->f64{5.0}
fn default_style_angle()->f64{120.0}
fn default_style_position()->String{"inside".into()}
fn default_radius()->f64{2.0}
fn default_amount()->f64{50.0}
fn gradient_stops_valid(stops:&[Vec<f64>],opacity:bool)->bool{
    let upper=if opacity{1.0}else{16777215.0};
    stops.is_empty()||((2..=16).contains(&stops.len())&&stops.iter().all(|s|(s.len()==2||s.len()==3)&&(s.len()==2||(0.01..=0.99).contains(&s[2]))&&(0.0..=1.0).contains(&s[0])&&(0.0..=upper).contains(&s[1])&&(opacity||s[1].fract()==0.0))&&stops.windows(2).all(|p|p[0][0]<p[1][0]))
}
impl Recipe {
    pub(super) fn is_gradient_fill(&self)->bool{self.mode=="gradientFill"&&self.valid()}
    fn valid(&self)->bool{
        if (self.mode=="bevel")!=self.bevel.is_some()||self.bevel.as_ref().is_some_and(|b|!b.valid()){return false;}
        if !gradient_stops_valid(&self.gradient_color_stops,false)||!gradient_stops_valid(&self.gradient_opacity_stops,true)||(!matches!(self.mode.as_str(),"gradientFill"|"gradientOverlay")&&(!self.gradient_color_stops.is_empty()||!self.gradient_opacity_stops.is_empty())){return false;}
        if self.mode=="stack" {return self.shape=="all"&&self.points.is_empty()&&self.mask_dabs.is_empty()&&(1..=8).contains(&self.stages.len())&&self.stages.iter().all(|r|r.mode!="stack"&&r.valid());}
        if !self.stages.is_empty(){return false;}
        let count=match self.shape.as_str(){"all"=>self.points.is_empty(),"rect"|"ellipse"=>self.points.len()==2&&self.points[0][0]!=self.points[1][0]&&self.points[0][1]!=self.points[1][1],"lasso"=>(3..=256).contains(&self.points.len()),_=>false};
        count&&self.points.iter().flatten().all(|v|(0.0..=1.0).contains(v))&& (0.0..=0.1).contains(&self.feather)&&matches!(self.mode.as_str(),"tone"|"mask"|"blur"|"sharpen"|"noise"|"average"|"boxBlur"|"motionBlur"|"median"|"minimum"|"maximum"|"stroke"|"innerGlow"|"outerGlow"|"dropShadow"|"colorOverlay"|"innerShadow"|"bevel"|"gradientFill"|"gradientOverlay")&&self.gradient_to<=0xffffff&&matches!(self.gradient_shape.as_str(),"linear"|"radial"|"angle"|"reflected"|"diamond")&&(0.01..=10.0).contains(&self.gradient_scale)&&(-1.0..=1.0).contains(&self.gradient_x)&&(-1.0..=1.0).contains(&self.gradient_y)&&(0.0..=1.0).contains(&self.gradient_end_opacity)&&self.style_color<=0xffffff&&(1.0..=64.0).contains(&self.style_size)&&(0.0..=64.0).contains(&self.style_distance)&&(0.0..=360.0).contains(&self.style_angle)&&matches!(self.style_position.as_str(),"inside"|"outside"|"center")&&(self.mask_dabs.is_empty()||self.mode=="mask"&&self.mask_dabs.len()<=2048&&self.mask_dabs.iter().all(|d|(0.0..=1.0).contains(&d[0])&&(0.0..=1.0).contains(&d[1])&&(0.001..=0.05).contains(&d[2])&&(0.0..=1.0).contains(&d[3])&&(d[4]==0.0||d[4]==1.0)))&&(0.5..=10.0).contains(&self.radius)&&(0.0..=100.0).contains(&self.amount)&&self.threshold<=255&&(-1.0..=1.0).contains(&self.brightness)&&(0.0..=2.0).contains(&self.contrast)&&(0.0..=1.0).contains(&self.strength)
    }
}
#[derive(Clone,Debug,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
struct Record {original:String,rendered:String,enabled:bool,recipe:Recipe}
fn read(a:&Asset)->R<Option<Record>>{
    let Some(v)=a.legacy.get(KEY) else{return Ok(None)};
    let r:Record=serde_json::from_value(v.clone()).map_err(|_|"invalid PhotoCraft effect record")?;
    require(a.kind=="image"&&r.recipe.valid()&&!r.original.is_empty()&&!r.rendered.is_empty()&&r.original!=r.rendered&&r.original.len()<=32768&&r.rendered.len()<=32768&&!live_capture::is_live(&r.original)&&!live_capture::is_live(&r.rendered)&&a.path.as_str()==if r.enabled{r.rendered.as_str()}else{r.original.as_str()},"invalid PhotoCraft effect references")?;
    Ok(Some(r))
}
pub fn validate(a:&Asset)->R<()>{read(a).map(|_|())}
pub fn require_unfiltered(a:&Asset)->R<()>{crate::photo_smart::require_flat(a)?;require(read(a)?.is_none(),"PhotoCraft effect: remove or flatten before direct pixel editing")}
pub fn require_flat(a:&Asset)->R<()>{require_unfiltered(a)?;require(a.legacy.get(crate::photo_graphic930::KEY).is_none(),"editable graphic requires its dedicated settings") }
fn original_size(path:&str)->R<[u32;2]>{
    let meta=std::fs::metadata(path).map_err(|e|e.to_string())?;
    require(meta.is_file()&&meta.len()>0&&meta.len()<=raster::MAX_PNG_BYTES,"image source size limit")?;
    let (w,h)=image::ImageReader::open(path).map_err(|e|e.to_string())?.with_guessed_format().map_err(|e|e.to_string())?.into_dimensions().map_err(|e|e.to_string())?;
    require(w>0&&h>0&&w<=raster::MAX_DIMENSION&&h<=raster::MAX_DIMENSION&&u64::from(w)*u64::from(h)<=raster::MAX_PIXELS,"image source dimensions")?;Ok([w,h])
}
fn target(p:&Project,id:&str)->R<Asset>{p.editable(id)?;let n=p.node(id)?;require(n.parent.is_some(),"PhotoCraft requires a folder image layer")?;let aid=n.asset.as_deref().ok_or("missing image asset")?;let a=p.assets.iter().find(|a|a.id==aid).ok_or("missing image asset")?;require(a.kind=="image"&&!live_capture::is_live(&a.path),"PhotoCraft requires a static image")?;Ok(a.clone())}
fn store(p:&mut Project,id:&str,mut a:Asset)->R<()>{
    let aid=a.id.clone();let shared=p.nodes.iter().filter(|n|n.asset.as_deref()==Some(aid.as_str())).count()>1;
    let meta=asset_meta(&mut a);meta.remove("VisionDescription");meta.remove("VisionModel");
    if shared{a.id=p.id("asset")?;p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(a.id.clone());p.assets.push(a);}else{*p.assets.iter_mut().find(|v|v.id==aid).unwrap()=a;}Ok(())
}
pub fn set(p:&mut Project,id:&str,source_path:&str,path:String,recipe:Recipe)->R<()>{
    let mut a=target(p,id)?;crate::photo_smart::require_flat(&a)?;require(a.path==source_path&&a.path!=path&&recipe.valid(),"PhotoCraft source changed or invalid recipe")?;
    let previous=read(&a)?;let original=previous.as_ref().map(|r|r.original.clone()).unwrap_or_else(||a.path.clone());
    require(path!=original&&previous.as_ref().is_none_or(|r|path!=r.rendered),"PhotoCraft requires a fresh output")?;
    require(raster::validate_png(&path)?==original_size(&original)?,"PhotoCraft must preserve image dimensions")?;
    a.path=path.clone();asset_meta(&mut a).insert(KEY.into(),json!(Record{original,rendered:path,enabled:true,recipe}));store(p,id,a)
}
pub fn state(p:&mut Project,id:&str,action:&str)->R<()>{
    let mut a=target(p,id)?;let mut r=read(&a)?.ok_or("missing PhotoCraft effect")?;
    match action{
        "toggle"=>{r.enabled=!r.enabled;if r.enabled{require(raster::validate_png(&r.rendered)?==original_size(&r.original)?,"PhotoCraft image dimensions changed")?;}else{original_size(&r.original)?;}a.path=if r.enabled{r.rendered.clone()}else{r.original.clone()};asset_meta(&mut a).insert(KEY.into(),json!(r));},
        "remove"=>{original_size(&r.original)?;a.path=r.original;asset_meta(&mut a).remove(KEY);},
        "flatten"=>{asset_meta(&mut a).remove(KEY);},
        _=>return Err("unknown PhotoCraft effect action".into()),
    };store(p,id,a)
}

#[cfg(test)] mod tests{
    use super::*;
    fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
    #[test] fn gradient_stops_validate_and_preserve_legacy(){
        let mut r=json!({"shape":"all","points":[],"feather":0.0,"invert":false,"mode":"gradientFill","brightness":0.0,"contrast":1.0,"strength":1.0});
        let legacy:Recipe=serde_json::from_value(r.clone()).unwrap();assert!(legacy.valid());assert!(serde_json::to_value(legacy).unwrap().get("gradientColorStops").is_none());
        r["gradientColorStops"]=json!([[0.0,0],[0.5,16711680],[1.0,16777215]]);
        r["gradientOpacityStops"]=json!([[0.0,1.0],[0.25,0.0],[1.0,0.8]]);
        let parsed:Recipe=serde_json::from_value(r.clone()).unwrap();assert!(parsed.valid());assert_eq!(parsed.gradient_color_stops[1],vec![0.5,16711680.0]);
        let saved:Recipe=serde_json::from_value(serde_json::to_value(parsed).unwrap()).unwrap();assert!(saved.valid());assert_eq!(saved.gradient_opacity_stops[1],vec![0.25,0.0]);
        for invalid in [json!([[0.0,0],[0.0,255]]),json!([[0.8,0],[0.2,255]]),json!([[0.0,0],[1.0,1.5]]),json!([[0.0,0],[1.0,16777216]]),json!([[0.0,0]]),json!([[-0.1,0],[1.0,1]])]{let mut v=r.clone();v["gradientColorStops"]=invalid;assert!(!serde_json::from_value::<Recipe>(v).unwrap().valid());}
        let mut v=r.clone();v["gradientOpacityStops"]=json!([[0.0,1.0],[1.0,1.1]]);assert!(!serde_json::from_value::<Recipe>(v).unwrap().valid());
        let mut biased=r.clone();biased["gradientColorStops"]=json!([[0.0,0,0.25],[1.0,16777215]]);
        biased["gradientOpacityStops"]=json!([[0.0,1.0,0.75],[1.0,0.0]]);
        let parsed:Recipe=serde_json::from_value(biased.clone()).unwrap();assert!(parsed.valid());
        let saved=serde_json::to_value(parsed).unwrap();assert_eq!(saved["gradientColorStops"][0][2],json!(0.25));assert_eq!(saved["gradientOpacityStops"][0][2],json!(0.75));
        for invalid in [json!([[],[1.0,1]]),json!([[0.0,0,0.0],[1.0,1]]),json!([[0.0,0,1.0],[1.0,1]]),json!([[0.0,0,0.5,1.0],[1.0,1]])]{let mut v=biased.clone();v["gradientColorStops"]=invalid;assert!(!serde_json::from_value::<Recipe>(v).unwrap().valid());}
        r["mode"]=json!("tone");assert!(!serde_json::from_value::<Recipe>(r).unwrap().valid());
    }
    #[test] fn gradient_fill_creation_is_atomic_and_reeditable(){
        let root=std::env::temp_dir().join(format!("avs-gradient-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));
        std::fs::create_dir(&root).unwrap();
        let original=root.join("original.png");let rendered=root.join("rendered.png");let wrong=root.join("wrong.png");
        image::RgbaImage::new(4,3).save(&original).unwrap();image::RgbaImage::from_pixel(4,3,image::Rgba([10,20,30,255])).save(&rendered).unwrap();image::RgbaImage::new(2,3).save(&wrong).unwrap();
        let mut e=Engine::default();let path=original.to_str().unwrap();let initial_revision=e.revision;
        run(&mut e,json!({"op":"create_photo_document","name":"Canvas","path":path,"start":0,"duration":1000,"expected_revision":initial_revision})).unwrap();
        let folder=e.project.node(&e.selection[0]).unwrap().parent.clone().unwrap();let lane=e.project.node(&folder).unwrap().lane.clone();
        let recipe=json!({"mode":"gradientFill","shape":"all","points":[],"feather":0.0,"invert":false,"brightness":0.0,"contrast":1.0,"strength":1.0,"gradientShape":"radial","gradientScale":0.7,"gradientTo":1193046,"gradientReverse":true});
        let rev=e.revision;let before=e.project.clone();
        let cmd=|out:&std::path::Path,revision|json!({"op":"add_image_layer","name":"Gradient","path":path,"rendered_path":out.to_str().unwrap(),"gradient":recipe,"parent":folder,"lane":lane,"start":0,"duration":1000,"expected_revision":revision});
        assert!(run(&mut e,cmd(&wrong,rev)).is_err());assert_eq!(e.project,before);
        assert!(run(&mut e,cmd(&rendered,rev+1)).is_err());assert_eq!(e.project,before);
        run(&mut e,cmd(&rendered,rev)).unwrap();let id=e.selection[0].clone();let asset=e.project.node(&id).unwrap().asset.as_ref().unwrap();let a=e.project.assets.iter().find(|a|&a.id==asset).unwrap();
        let rec=read(a).unwrap().unwrap();assert!(rec.recipe.is_gradient_fill());assert_eq!(rec.recipe.gradient_shape,"radial");assert_eq!(rec.recipe.gradient_to,1193046);assert_eq!(a.path,rendered.to_str().unwrap());
        run(&mut e,json!({"op":"undo"})).unwrap();crate::assert_restored_project(&e.project,&before);
        run(&mut e,json!({"op":"redo"})).unwrap();assert!(e.project.node(&id).is_ok());
        std::fs::remove_dir_all(root).unwrap();
    }
    #[test] fn bevel_recipe_roundtrip_and_bounds(){
        let mut r=json!({"shape":"all","points":[],"feather":0.0,"invert":false,"mode":"bevel","brightness":0.0,"contrast":1.0,"strength":1.0,"styleSize":5.0,"bevel":{"depth":1.0,"altitude":30.0,"soften":0.0,"up":true,"highlightColor":16777215,"shadowColor":0,"highlightOpacity":0.75,"shadowOpacity":0.75}});
        let valid:Recipe=serde_json::from_value(r.clone()).unwrap();assert!(valid.valid());assert!(serde_json::from_value::<Recipe>(serde_json::to_value(valid).unwrap()).unwrap().valid());
        for style in ["inner","outer","emboss","pillow"]{r["bevel"]["style"]=json!(style);assert!(serde_json::from_value::<Recipe>(r.clone()).unwrap().valid());}
        r["bevel"]["style"]=json!("invalid");assert!(!serde_json::from_value::<Recipe>(r.clone()).unwrap().valid());
        r["bevel"]["style"]=json!("inner");
        for technique in ["smooth","chiselHard","chiselSoft"]{r["bevel"]["technique"]=json!(technique);let recipe=serde_json::from_value::<Recipe>(r.clone()).unwrap();assert!(recipe.valid());let encoded=serde_json::to_value(recipe).unwrap();assert_eq!(encoded["bevel"]["technique"],if technique=="smooth"{serde_json::Value::Null}else{json!(technique)});}
        r["bevel"]["technique"]=json!("invalid");assert!(!serde_json::from_value::<Recipe>(r.clone()).unwrap().valid());
        r["bevel"].as_object_mut().unwrap().remove("technique");
        r["bevel"]["depth"]=json!(10.01);assert!(!serde_json::from_value::<Recipe>(r.clone()).unwrap().valid());
        r["bevel"]["depth"]=json!(1.0);r["mode"]=json!("tone");assert!(!serde_json::from_value::<Recipe>(r.clone()).unwrap().valid());
        r.as_object_mut().unwrap().remove("bevel");assert!(serde_json::from_value::<Recipe>(r.clone()).unwrap().valid());
        r["mode"]=json!("bevel");assert!(!serde_json::from_value::<Recipe>(r).unwrap().valid());
    }
    #[test] fn style_and_brush_mask_bounds(){
        let mut r=json!({"shape":"all","points":[],"feather":0.0,"invert":false,"mode":"stroke","brightness":0.0,"contrast":1.0,"strength":1.0,"styleColor":16711680,"styleSize":5.0,"stylePosition":"outside"});
        assert!(serde_json::from_value::<Recipe>(r.clone()).unwrap().valid());
        r["styleSize"]=json!(65.0);assert!(!serde_json::from_value::<Recipe>(r.clone()).unwrap().valid());
        r["styleSize"]=json!(5.0);r["mode"]=json!("mask");r["maskDabs"]=json!([[0.5,0.5,0.01,1.0,0.0]]);
        assert!(serde_json::from_value::<Recipe>(r.clone()).unwrap().valid());
        r["maskDabs"]=json!([[0.5,0.5,0.1,1.0,0.0]]);assert!(!serde_json::from_value::<Recipe>(r).unwrap().valid());
    }
    #[test] fn stack_recipe_legacy_and_bounds(){
        let old=json!({"shape":"all","points":[],"feather":0.0,"invert":false,"mode":"tone","brightness":0.0,"contrast":1.0,"strength":1.0});
        let legacy:Recipe=serde_json::from_value(old.clone()).unwrap();assert!(legacy.valid());
        let mut stack=old.clone();stack["mode"]=json!("stack");stack["stages"]=json!([old.clone(),old.clone()]);
        let parsed:Recipe=serde_json::from_value(stack.clone()).unwrap();assert!(parsed.valid());
        assert!(serde_json::from_value::<Recipe>(serde_json::to_value(parsed).unwrap()).unwrap().valid());
        let mut nested=stack.clone();nested["stages"]=json!([stack.clone()]);assert!(!serde_json::from_value::<Recipe>(nested).unwrap().valid());
        stack["stages"]=json!(vec![old;9]);assert!(!serde_json::from_value::<Recipe>(stack).unwrap().valid());
    }
    #[test] fn effect_detaches_and_toggles_with_undo_and_rejects_stale_edits(){
        let root=std::env::temp_dir().join(format!("avs-photo-effect-{}-{:?}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));
        std::fs::create_dir(&root).unwrap();let original=root.join("original.png");let rendered=root.join("rendered.png");let bad=root.join("bad.png");
        image::RgbaImage::from_pixel(4,3,image::Rgba([10,20,30,128])).save(&original).unwrap();
        image::RgbaImage::from_pixel(4,3,image::Rgba([10,20,30,64])).save(&rendered).unwrap();
        image::RgbaImage::new(2,3).save(&bad).unwrap();
        let source=original.to_str().unwrap();let out=rendered.to_str().unwrap();let mut e=Engine::default();
        run(&mut e,json!({"op":"add_folder","name":"Canvas","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let folder=e.selection[0].clone();
        run(&mut e,json!({"op":"add_image_layer","name":"Image","path":source,"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();let a=e.selection[0].clone();let aid=e.project.node(&a).unwrap().asset.clone().unwrap();
        run(&mut e,json!({"op":"place","asset":aid,"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();let b=e.selection[0].clone();
        let recipe=json!({"shape":"rect","points":[[0.1,0.1],[0.9,0.9]],"mode":"mask","feather":0.02,"invert":false,"brightness":0.0,"contrast":1.0,"strength":1.0});
        let request=|path:&str,rev|json!({"op":"set_photo_effect","id":a,"source_path":source,"path":path,"recipe":recipe,"expected_revision":rev});
        let before=e.project.clone();let rev=e.revision;assert!(run(&mut e,request(out,rev+1)).is_err());assert!(run(&mut e,request(bad.to_str().unwrap(),rev)).is_err());assert_eq!(e.project,before);
        run(&mut e,request(out,rev)).unwrap();
        let path=|e:&Engine,id:&str|{let aid=e.project.node(id).unwrap().asset.as_ref().unwrap();e.project.assets.iter().find(|v|&v.id==aid).unwrap().path.clone()};
        assert_eq!(path(&e,&a),out);assert_eq!(path(&e,&b),source);
        let rev=e.revision;assert!(run(&mut e,json!({"op":"replace_image_layer","id":a,"path":bad.to_str().unwrap(),"expected_revision":rev})).is_err());
        let req=|rev,action|json!({"op":"photo_effect_state","id":a,"action":action,"expected_revision":rev});
        run(&mut e,req(rev,"toggle")).unwrap();assert_eq!(path(&e,&a),source);
        run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(path(&e,&a),out);
        run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(path(&e,&a),source);
        let rev=e.revision;run(&mut e,req(rev,"remove")).unwrap();assert_eq!(path(&e,&a),source);assert!(require_flat(&target(&e.project,&a).unwrap()).is_ok());
        let rev=e.revision;run(&mut e,request(out,rev)).unwrap();let rev=e.revision;run(&mut e,req(rev,"flatten")).unwrap();assert_eq!(path(&e,&a),out);assert!(require_flat(&target(&e.project,&a).unwrap()).is_ok());
        std::fs::remove_dir_all(root).unwrap();
    }
}

#[cfg(test)]
#[test]
fn photo_recipe929_accepts_new_stages_and_rejects_out_of_range_angle() {
 let stage=|mode:&str|json!({"mode":mode,"shape":"all","points":[],"feather":0,"invert":false,"brightness":0,"contrast":1,"strength":1});
 for mode in ["average","boxBlur","motionBlur","median","minimum","maximum"] {
  let value=stage(mode);let parsed:Recipe=serde_json::from_value(value.clone()).unwrap();assert!(parsed.valid(),"{mode}");
  let mut stack=stage("stack");stack["stages"]=json!([value]);let parsed:Recipe=serde_json::from_value(stack).unwrap();assert!(parsed.valid());
 }
 let mut value=stage("motionBlur");value["styleAngle"]=json!(361);let parsed:Recipe=serde_json::from_value(value).unwrap();assert!(!parsed.valid());
}
