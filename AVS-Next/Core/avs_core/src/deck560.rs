//! Deck editor commands mutate the ordinary project; no separate deck document.
use super::*;
#[derive(Clone,Debug,Deserialize)]
pub struct Element {pub name:String,pub path:String,pub transform:visual::Transform,pub recipe:Value}
#[derive(Clone,Debug,Deserialize)]
pub struct Slide {pub name:String,pub duration:i64,pub elements:Vec<Element>,#[serde(default)]pub notes:String,#[serde(default)]pub layout563:Option<String>,#[serde(default)]pub section565:Option<String>}
fn marked(n:&Node,role:&str)->bool{n.folder()&&n.legacy.get("deck560").and_then(|v|v.get("role")).and_then(Value::as_str)==Some(role)}
fn lane(p:&mut Project,parent:&Option<String>,start:i64,duration:i64,front:bool)->R<String>{
 let end=start.checked_add(duration).ok_or("deck time overflow")?;
 // To preserve stacking order, a new foreground object must be above existing children.
 let upper=if front {p.lanes.iter().position(|l|p.nodes.iter().any(|n|&n.parent==parent&&n.lane==l.id&&n.start<end&&n.end().unwrap_or(MAX_TIME)>start)).unwrap_or(p.lanes.len())}else{p.lanes.len()};
 if let Some(l)=p.lanes.iter().take(upper).rev().find(|l|!l.locked&&!l.loop_enabled&&!p.nodes.iter().any(|n|&n.parent==parent&&n.lane==l.id&&n.start<end&&n.end().unwrap_or(MAX_TIME)>start)){return Ok(l.id.clone())}
 require(p.lanes.len()<256,"deck layer limit")?;let id=p.id("lane")?;let name=format!("レイヤー {}",p.lanes.len()+1);p.lanes.insert(0,Lane{id:id.clone(),name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});Ok(id)
}
fn node(id:String,name:String,parent:Option<String>,lane:String,start:i64,duration:i64,asset:Option<String>,transform:visual::Transform,legacy:Value)->Node{Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform,id,name,parent,lane,start,duration,source_in:0,asset,locked:false,visible:true,legacy}}
// Reject malformed persisted run metadata at the shared edit boundary. UTF-16
// offsets deliberately match Flutter selection positions, not Rust byte offsets.
fn validate_runs562(recipe:&Value)->R<()> {
 let Some(raw)=recipe.get("runs562") else{return Ok(())};let runs=raw.as_array().ok_or("invalid rich text runs")?;require(runs.len()<=512,"rich text run limit")?;
 let text=recipe.get("text").and_then(Value::as_str).unwrap_or("");let mut boundaries=HashSet::from([0usize]);let mut offset=0usize;for ch in text.chars(){offset+=ch.len_utf16();boundaries.insert(offset);}
 let mut previous=0usize;for run in runs{let a=run.get("start").and_then(Value::as_u64).and_then(|v|usize::try_from(v).ok()).ok_or("invalid rich text start")?;let b=run.get("end").and_then(Value::as_u64).and_then(|v|usize::try_from(v).ok()).ok_or("invalid rich text end")?;
  require(a>=previous&&b>a&&boundaries.contains(&a)&&boundaries.contains(&b),"invalid rich text range")?;previous=b;
  let style=run.get("style").and_then(Value::as_object).ok_or("invalid rich text style")?;require(!style.is_empty()&&style.iter().all(|(key,v)|match key.as_str(){"bold"|"italic"|"underline"=>v.is_boolean(),"fontSize"=>v.as_f64().is_some_and(|x|x.is_finite()&&(6.0..=180.0).contains(&x)),"fontFamily"=>v.as_str().is_some_and(|s|s.encode_utf16().count()<=120),"textColor"=>v.as_u64().is_some_and(|c|c<=u32::MAX as u64),_=>false}),"invalid rich text format")?;
 }Ok(())
}
fn validate_data574(r:&Value)->R<()> {
 match r.get("kind").and_then(Value::as_str){
 Some("table")=>{let rows=r["rows"].as_array().ok_or("table rows")?;let nr=rows.len();let nc=rows.iter().filter_map(Value::as_array).map(Vec::len).max().unwrap_or(0).max(1);let mut used=std::collections::HashSet::new();
 for (key,count) in [("rowWeights575",nr),("columnWeights575",nc)]{if let Some(v)=r.get(key){require(v.as_array().is_some_and(|a|a.len()==count&&a.iter().all(|v|v.as_f64().is_some_and(|n|n.is_finite()&&(0.01..=10000.).contains(&n)))),"invalid table dimensions")?;}}
 if let Some(raw)=r.get("merges574"){let merges=raw.as_array().ok_or("invalid table merges")?;require(merges.len()<=1024,"table merge limit")?;for m in merges{let get=|k:&str|m.get(k).and_then(Value::as_u64).filter(|&v|v<=64).map(|v|v as usize).ok_or("invalid merge coordinate");let (y,x,h,w)=(get("row")?,get("col")?,get("rows")?,get("cols")?);require(m.as_object().is_some_and(|o|o.len()==4)&&h>0&&w>0&&h*w>1&&y+h<=nr&&x+w<=nc,"merge range")?;for j in y..y+h{for i in x..x+w{require(used.insert((j,i)),"overlapping merges")?;}}}}
 if let Some(raw)=r.get("cellStyles574"){let cells=raw.as_object().ok_or("invalid cell styles")?;require(cells.len()<=2048,"cell styles limit")?;for (key,style) in cells{let (y,x)=key.split_once(':').ok_or("cell style coordinate")?;let y=y.parse::<usize>().map_err(|_|"cell row")?;let x=x.parse::<usize>().map_err(|_|"cell col")?;require(y<nr&&x<nc&&*key==format!("{y}:{x}"),"cell style range")?;for (k,v) in style.as_object().ok_or("invalid cell style")?{require(match k.as_str(){"fill"|"textColor"|"borderColor575"=>v.as_u64().is_some_and(|c|(0xff000000..=0xffffffff).contains(&c)),"borderWidth575"=>v.as_f64().is_some_and(|n|n.is_finite()&&(0.0..=8.0).contains(&n)),"bold"=>v.is_boolean(),"align"=>matches!(v.as_str(),Some("left"|"center"|"right")),_=>false},"invalid cell style value")?;}}}
 },
 Some("chart")=>{let n=r["values"].as_array().ok_or("chart values")?.len();if let Some(v)=r.get("seriesName574"){require(v.as_str().is_some_and(|s|s.encode_utf16().count()<=128),"series name")?;}if let Some(v)=r.get("series574"){let series=v.as_array().ok_or("series array")?;require(series.len()<=7&&(series.is_empty()||r["chartType564"]!="pie"),"series count or pie")?;for s in series{require(s.as_object().is_some_and(|o|o.len()==2)&&s["name"].as_str().is_some_and(|v|v.encode_utf16().count()<=128)&&s["values"].as_array().is_some_and(|a|a.len()==n&&a.iter().all(|v|v.as_f64().is_some_and(|x|x.is_finite()&&x.abs()<=1e100))),"series data")?;}}},
 Some("smartart")=>{if let Some(raw)=r.get("parents574"){let p=raw.as_array().ok_or("parent list")?;let n=r["nodes564"].as_array().ok_or("nodes")?.len();require(p.len()==n&&p.first().and_then(Value::as_i64)==Some(-1)&&p.iter().enumerate().skip(1).all(|(i,v)|v.as_u64().is_some_and(|n|n<i as u64)),"invalid hierarchy parents")?;}},
 _=>{}
 }Ok(())
}
fn validate_diagram564(r:&Value)->R<()> {
 if let Some(v)=r.get("chartPalette572"){require(v.as_array().is_some_and(|a|a.len()==6&&a.iter().all(|c|c.as_u64().is_some_and(|n|(0xff000000..=0xffffffff).contains(&n)))),"invalid chart palette")?;}
 match r.get("kind").and_then(Value::as_str){
  Some("table")=>{let rows=r.get("rows").and_then(Value::as_array).ok_or("table rows required")?;require(!rows.is_empty()&&rows.len()<=64&&rows.iter().all(|row|row.as_array().is_some_and(|a|a.len()<=32&&a.iter().all(Value::is_string))),"invalid table rows")?;if let Some(v)=r.get("banded564"){require(v.is_boolean(),"invalid table banding")?;}},
  Some("chart")=>{let values=r.get("values").and_then(Value::as_array).ok_or("chart values required")?;require(!values.is_empty()&&values.len()<=64&&values.iter().all(|v|v.as_f64().is_some_and(|n|n.is_finite()&&n.abs()<=1e100)),"invalid chart values")?;let kind=r.get("chartType564").and_then(Value::as_str).unwrap_or("column");require(matches!(kind,"column"|"bar"|"line"|"pie"|"stackedColumn"|"stackedBar"|"percentColumn"|"percentBar"|"scatter"|"combo"),"invalid chart type")?;if let Some(v)=r.get("trendLinear579"){require(v.is_boolean(),"invalid linear trend flag")?;}if let Some(x)=r.get("scatterX577"){require(x.as_array().is_some_and(|a|a.len()==values.len()&&a.iter().all(|v|v.as_f64().is_some_and(|n|n.is_finite()&&n.abs()<=1e100))),"invalid scatter X values")?;}if kind=="pie"{require(values.iter().all(|v|v.as_f64().unwrap_or(-1.)>=0.)&&values.iter().any(|v|v.as_f64().unwrap_or(0.)>0.),"pie chart requires non-negative values and positive total")?;}if let Some(v)=r.get("labels564"){require(v.as_array().is_some_and(|a|a.len()<=64&&a.iter().all(Value::is_string)),"invalid chart labels")?;}},
  Some("smartart")=>{let nodes=r.get("nodes564").and_then(Value::as_array).ok_or("diagram nodes required")?;require(!nodes.is_empty()&&nodes.len()<=12&&nodes.iter().all(|n|n.as_str().is_some_and(|v|v.encode_utf16().count()<=256)),"invalid diagram nodes")?;require(matches!(r.get("diagramType564").and_then(Value::as_str),Some("process"|"list"|"hierarchy"|"cycle")),"invalid diagram layout")?;},
  _=>{}
 }Ok(())
}
fn element_meta(e:&Element)->R<Value>{
 require(valid_name(&e.name)&&e.transform.valid(),"invalid slide object")?;
 let recipe=&e.recipe;require(recipe.is_object()&&matches!(recipe.get("kind").and_then(Value::as_str),Some("text"|"shape"|"picture"|"table"|"chart"|"smartart"|"background"))&&serde_json::to_vec(recipe).map_err(|e|e.to_string())?.len()<=64*1024,"invalid slide object recipe")?;
 validate_runs562(recipe)?;
 validate_paragraphs563(recipe)?;
 validate_diagram564(recipe)?;
 validate_data574(recipe)?;
 if vector::is_native(&e.path){
  require(recipe.get("kind").and_then(Value::as_str)==Some("shape")&&recipe.get("nativeVector561").and_then(Value::as_bool)==Some(true),"slide vector recipe required")?;
  let mut meta=vector::metadata(&e.path)?;meta["deck560"]=recipe.clone();return Ok(meta)
 }
 require(recipe.get("nativeVector561").and_then(Value::as_bool)!=Some(true),"native slide vector file required")?;
 let dims=raster::validate_png(&e.path)?;
 Ok(json!({"width":dims[0],"height":dims[1],"deck560":recipe}))
}
pub(super) fn add_object(p:&mut Project,slide:&str,e:Element)->R<String>{
 p.editable(slide)?;let f=p.node(slide)?.clone();require(marked(&f,"slide"),"slide folder required")?;
 let meta=element_meta(&e)?;let parent=Some(slide.to_owned());let lane=lane(p,&parent,f.start,f.duration,true)?;
 p.range(&parent,&lane,f.start,f.duration)?;let aid=p.id("asset")?;let id=p.id("placement")?;
 let kind=if vector::is_native(&e.path){"vector"}else{"image"};
 p.assets.push(Asset{id:aid.clone(),name:e.name.clone(),kind:kind.into(),path:e.path,legacy:meta});
 p.nodes.push(node(id.clone(),e.name,parent,lane,f.start,f.duration,Some(aid),e.transform,Value::Null));Ok(id)
}
pub(super) fn update_object(p:&mut Project,id:&str,path:String,recipe:Value)->R<()> {
 p.editable(id)?;let n=p.node(id)?.clone();let parent=n.parent.as_deref().ok_or("slide object parent missing")?;require(marked(p.node(parent)?,"slide"),"slide folder required")?;
 let aid=n.asset.as_deref().ok_or("slide object missing asset")?;let mut a=p.assets.iter().find(|a|a.id==aid).ok_or("slide asset missing")?.clone();
 require(matches!(a.kind.as_str(),"image"|"vector")&&a.legacy.get("deck560").is_some()&&a.path!=path,"editable slide object required")?;
 require((a.kind=="vector")==vector::is_native(&path),"slide object backing type cannot change during edit")?;
 if a.kind=="image"{photo_effect::require_flat(&a)?;}
 let meta=element_meta(&Element{name:n.name.clone(),path:path.clone(),transform:n.transform,recipe})?;
 let shared=p.nodes.iter().filter(|x|x.asset.as_deref()==Some(aid)).count()>1;
 if !matches!(meta["deck560"]["shape"].as_str(),Some("line_connector"|"arrow_connector"|"elbow_connector")){let n=p.nodes.iter_mut().find(|x|x.id==id).unwrap();if n.legacy.get("deckConnector573").is_some(){n.legacy["deckConnector573"]=Value::Null;}}
 a.path=path;a.legacy=preserve_asset_label(&a.legacy,meta);
 if shared{a.id=p.id("asset")?;p.nodes.iter_mut().find(|x|x.id==id).unwrap().asset=Some(a.id.clone());p.assets.push(a);}else{*p.assets.iter_mut().find(|x|x.id==aid).unwrap()=a;}
 Ok(())
}
fn add_slide(p:&mut Project,deck:&str,start:i64,s:Slide)->R<String>{
 require(valid_name(&s.name)&&s.duration>0&&s.notes.len()<=64*1024&&s.elements.len()<=128,"slide size")?;
 if let Some(layout)=&s.layout563{require(valid_layout563(layout),"invalid slide layout")?;}
 if let Some(section)=&s.section565{require(valid_name(section),"invalid slide section")?;}
 let parent=Some(deck.to_owned());let lane=lane(p,&parent,start,s.duration,false)?;p.placement_range(&parent,&lane,start,s.duration)?;
 let id=p.id("folder")?;p.nodes.push(node(id.clone(),s.name,parent,lane,start,s.duration,None,visual::Transform::default(),json!({"deck560":{"role":"slide","notes":s.notes,"layout563":s.layout563,"section565":s.section565}})));
 let mut imported:HashMap<u64,Option<String>>=HashMap::new();let mut links=Vec::new();
 for mut e in s.elements{let source=e.recipe.as_object_mut().and_then(|r|r.remove("pptSource580")).and_then(|v|v.as_u64()).filter(|v|*v>0&&*v<=u32::MAX as u64);let link=e.recipe.as_object_mut().and_then(|r|r.remove("pptLink580"));let placement=add_object(p,&id,e)?;if let Some(source)=source{imported.entry(source).and_modify(|v|*v=None).or_insert_with(||Some(placement.clone()));}if let Some(link)=link{links.push((placement,link));}}
 // Source IDs are scoped to this slide only. Duplicate/missing/unsupported endpoints stay detached.
 for (placement,link) in links{if let (Some(a),Some(b))=(link["from"].as_u64().and_then(|x|imported.get(&x)).and_then(|x|x.clone()),link["to"].as_u64().and_then(|x|imported.get(&x)).and_then(|x|x.clone())){let _=deck_connector573::set(p,&placement,Some(a),Some(b));}}Ok(id)
}
pub(super) fn import(p:&mut Project,name:String,start:i64,slides:Vec<Slide>)->R<String>{
 require(valid_name(&name)&&!slides.is_empty()&&slides.len()<=128,"deck size")?;
 let duration=slides.iter().try_fold(0i64,|n,s|->R<i64>{require(s.duration>0,"slide duration")?;n.checked_add(s.duration).ok_or("deck duration overflow".into())})?;
 require(start>=0&&start.checked_add(duration).is_some_and(|e|e<=MAX_TIME),"deck timeline range")?;
 let lane=lane(p,&None,start,duration,false)?;let id=p.id("folder")?;
 p.nodes.push(node(id.clone(),name,None,lane,start,duration,None,visual::Transform::default(),json!({"deck560":{"role":"deck"}})));
 let mut at=start;for s in slides{let d=s.duration;add_slide(p,&id,at,s)?;at+=d;}Ok(id)
}
pub(super) fn append(p:&mut Project,deck:&str,s:Slide)->R<String>{
 p.editable(deck)?;let d=p.node(deck)?.clone();require(marked(&d,"deck"),"deck folder required")?;
 let at=d.end()?;let end=at.checked_add(s.duration).ok_or("deck time overflow")?;require(s.duration>0&&end<=MAX_TIME,"slide duration")?;
 // No silent overwrite of an unrelated root when extending a presentation.
 require(!p.nodes.iter().any(|n|n.id!=d.id&&n.parent==d.parent&&n.lane==d.lane&&n.start<end&&n.end().unwrap_or(MAX_TIME)>at),"next timeline clip blocks slide extension")?;
 add_slide(p,deck,at,s)
}
pub(super) fn notes(p:&mut Project,id:&str,notes:String)->R<()> {p.editable(id)?;require(marked(p.node(id)?,"slide")&&notes.len()<=64*1024,"slide notes limit")?;let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();n.legacy["deck560"]["notes"]=json!(notes);Ok(())}
#[cfg(test)]mod tests{use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn deck_is_ordinary_folder_and_undo_atomic(){let mut e=Engine::default();run(&mut e,json!({"op":"import_deck560","name":"Demo","start":100,"slides":[{"name":"A","duration":500,"elements":[]},{"name":"B","duration":700,"elements":[]}],"expected_revision":0,"expected_tick":0})).unwrap();let root=e.selection[0].clone();assert_eq!(e.project.nodes.len(),3);assert_eq!(e.project.node(&root).unwrap().duration,1200);let children:Vec<_>=e.project.nodes.iter().filter(|n|n.parent.as_deref()==Some(root.as_str())).collect();assert_eq!(children[0].start,100);assert_eq!(children[1].start,600);let old=e.project.clone();let rev=e.revision;assert!(run(&mut e,json!({"op":"append_deck_slide560","deck":root,"slide":{"name":"bad","duration":0,"elements":[]},"expected_revision":rev})).is_err());assert_eq!(e.project,old);run(&mut e,json!({"op":"undo"})).unwrap();assert!(e.project.nodes.is_empty());}
 #[test]fn overlapping_objects_are_distinct_lanes_and_render_order(){let mut e=Engine::default();let path=std::env::temp_dir().join(format!("avs-deck560-{}.png",std::process::id()));image::RgbaImage::from_pixel(16,9,image::Rgba([1,2,3,255])).save(&path).unwrap();let element=json!({"name":"Box","path":path.to_string_lossy(),"recipe":{"kind":"shape"},"transform":visual::Transform::default()});run(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"S","duration":500,"elements":[element.clone(),element]}],"expected_revision":0,"expected_tick":0})).unwrap();let v=preview::plan(&e.project,0);assert_eq!(v.len(),2);assert_ne!(e.project.node(v[0].id).unwrap().lane,e.project.node(v[1].id).unwrap().lane);assert_eq!(v[1].id,e.project.nodes.last().unwrap().id);let _=std::fs::remove_file(path);}
}
/// Change slide timing without overwriting neighbouring clips; following slides ripple.
pub(super) fn duration(p:&mut Project,id:&str,new_duration:i64)->R<()> {duration_with_fixed571(p,id,new_duration,&HashSet::new())}
// Fit may preserve explicitly timed media; ordinary manual duration keeps its existing semantics.
fn duration_with_fixed571(p:&mut Project,id:&str,new_duration:i64,fixed:&HashSet<String>)->R<()> {
 let slide=p.node(id)?.clone();require(marked(&slide,"slide")&&new_duration>0&&new_duration<=MAX_TIME,"invalid slide duration")?;
 let deck_id=slide.parent.clone().ok_or("deck parent missing")?;let deck=p.node(&deck_id)?.clone();require(marked(&deck,"deck"),"deck folder required")?;
 let mut siblings:Vec<_>=p.nodes.iter().filter(|n|n.parent.as_ref()==Some(&deck_id)).cloned().collect();siblings.sort_by_key(|n|n.start);
 require(siblings.iter().all(|n|marked(n,"slide"))&&siblings.windows(2).all(|w|w[0].end().is_ok_and(|e|e<=w[1].start)),"duration requires non-overlapping slide folders")?;
 p.editable(&deck_id)?;p.time_movable(&deck_id)?;
 let delta=new_duration-slide.duration;let ids=p.descendants(id);let mut later=HashSet::new();for s in siblings.iter().filter(|n|n.start>slide.start){later.extend(p.descendants(&s.id));}
 for n in ids.iter().chain(later.iter()){p.editable(n)?;p.time_movable(n)?;}
 let map=|t:i64|->R<i64>{i64::try_from(slide.start as i128+((t as i128-slide.start as i128)*new_duration as i128).div_euclid(slide.duration as i128)).map_err(|_|"slide time overflow".into())};
 for n in &mut p.nodes {if ids.contains(&n.id){let narration=fixed.contains(&n.id)||n.legacy.get("deckNarration567").and_then(Value::as_bool)==Some(true)||n.legacy.get("deckCaption568").and_then(Value::as_bool)==Some(true);let a=if narration{n.start}else{map(n.start)?};let b=if narration{n.end()?}else{map(n.end()?)?};if narration{require(b<=slide.start.checked_add(new_duration).ok_or("slide time overflow")?,"narration would exceed slide duration")?;}require(b>a,"slide object below one tick")?;n.start=a;n.duration=b-a;}else if later.contains(&n.id){n.start=n.start.checked_add(delta).ok_or("slide time overflow")?;}}
 let end=p.nodes.iter().filter(|n|n.parent.as_ref()==Some(&deck_id)).map(Node::end).collect::<R<Vec<_>>>()?.into_iter().max().ok_or("deck empty")?;
 require(end>deck.start&&end<=MAX_TIME,"deck duration outside timeline")?;
 p.nodes.iter_mut().find(|n|n.id==deck_id).unwrap().duration=end-deck.start;
 // Imported deck is a normal root; if reparented, respect its parent bounds too.
 p.range(&deck.parent,&deck.lane,deck.start,end-deck.start)?;
 require(!p.nodes.iter().any(|n|n.id!=deck_id&&n.parent==deck.parent&&n.lane==deck.lane&&n.start<end&&n.end().unwrap_or(MAX_TIME)>deck.start),"deck would overlap another clip")?;
 Ok(())
}
#[cfg(test)]mod duration_tests{
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn duration_ripples_and_is_undoable(){let mut e=Engine::default();run(&mut e,json!({"op":"import_deck560","name":"Demo","start":0,"slides":[{"name":"A","duration":500,"elements":[]},{"name":"B","duration":700,"elements":[]}],"expected_revision":0,"expected_tick":0})).unwrap();let root=e.selection[0].clone();let a=e.project.nodes[1].id.clone();let b=e.project.nodes[2].id.clone();let before=e.project.clone();let rev=e.revision;run(&mut e,json!({"op":"set_deck_duration560","id":a,"duration":800,"expected_revision":rev})).unwrap();assert_eq!(e.project.node(&b).unwrap().start,800);assert_eq!(e.project.node(&root).unwrap().duration,1500);run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,before.nodes);}
 #[test]fn slide_import_reuses_object_lanes(){let mut e=Engine::default();let path=std::env::temp_dir().join(format!("avs-deck-lanes-{}.png",std::process::id()));image::RgbaImage::from_pixel(16,9,image::Rgba([1,2,3,255])).save(&path).unwrap();let element=json!({"name":"Box","path":path.to_string_lossy(),"recipe":{"kind":"shape"},"transform":visual::Transform::default()});let slides:Vec<_>=(0..10).map(|i|json!({"name":format!("S{i}"),"duration":100,"elements":[element.clone(),element.clone(),element.clone()]})).collect();run(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":slides,"expected_revision":0,"expected_tick":0})).unwrap();assert_eq!(e.project.lanes.len(),3);for i in 0..10{assert_eq!(preview::plan(&e.project,i*100).len(),3);}let _=std::fs::remove_file(path);}
}

#[derive(Clone,Debug,Deserialize)]
#[serde(tag="action",rename_all="snake_case",deny_unknown_fields)]
pub enum SlideStep561 {
 Add{element:Element}, Update{id:String,path:String,recipe:Value}, Transform{id:String,transform:visual::Transform}, Notes{notes:String}, Duration{duration:i64}, Layout563{layout:String}, Narration567{clip:SpeechClip,extend:bool,#[serde(default)] captions570:Option<Vec<Caption568>>}, Captions568{source:String,cues:Vec<Caption568>}, Motion568{id:String,animation:deck_motion566::Animation,ticks:i64}, MotionSequence571{id:String,effects:Vec<deck_motion566::TimedAnimation571>}, Push568{push:Option<deck_motion566::Push>}, Morph568{ticks:i64}
}
pub(super) fn batch561(p:&mut Project,slide:&str,steps:Vec<SlideStep561>)->R<()> {
 require(!steps.is_empty()&&steps.len()<=16,"slide edit step count")?;
 p.editable(slide)?;require(marked(p.node(slide)?,"slide"),"slide folder required")?;
 for step in steps {match step {
  SlideStep561::Add{element}=>{add_object(p,slide,element)?;},
  SlideStep561::Update{id,path,recipe}=>{require(p.node(&id)?.parent.as_deref()==Some(slide),"slide edit target outside selected slide")?;update_object(p,&id,path,recipe)?;},
  SlideStep561::Transform{id,transform}=>{p.editable(&id)?;let n=p.node(&id)?;require(n.parent.as_deref()==Some(slide)&&n.transform_keys.is_empty()&&transform.valid(),"slide transform target or bounds")?;require(n.asset.as_ref().is_some_and(|aid|p.assets.iter().any(|a|&a.id==aid&&a.legacy.get("deck560").is_some()&&matches!(a.kind.as_str(),"image"|"vector"))),"slide asset required")?;p.nodes.iter_mut().find(|x|x.id==id).unwrap().transform=transform;},
  SlideStep561::Notes{notes:body}=>notes(p,slide,body)?,
  SlideStep561::Duration{duration:time}=>duration(p,slide,time)?,
  SlideStep561::Narration567{clip,extend,captions570}=>{narrate_with_captions570(p,slide,clip,extend,captions570)?;},
  SlideStep561::Captions568{source,cues}=>captions568(p,slide,&source,cues)?,
  SlideStep561::Motion568{id,animation,ticks}=>{require(p.node(&id)?.parent.as_deref()==Some(slide),"animation target outside slide")?;deck_motion566::animate(p,&id,animation,ticks)?;},
  SlideStep561::MotionSequence571{id,effects}=>{require(p.node(&id)?.parent.as_deref()==Some(slide),"animation target outside slide")?;deck_motion566::sequence571(p,&id,effects)?;},
  SlideStep561::Push568{push}=>deck_motion566::set_push(p,slide,push)?,
  SlideStep561::Morph568{ticks}=>deck_motion566::morph(p,slide,ticks)?,
  SlideStep561::Layout563{layout}=>{require(valid_layout563(&layout),"invalid slide layout")?;p.nodes.iter_mut().find(|n|n.id==slide).unwrap().legacy["deck560"]["layout563"]=json!(layout);},
 }} Ok(())
}
#[cfg(test)]mod batch561_tests{use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn batch_atomic_scope_and_undo(){let mut e=Engine::default();call(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"A","duration":500,"elements":[]},{"name":"B","duration":500,"elements":[]}],"expected_revision":0,"expected_tick":0})).unwrap();let a=e.project.nodes[1].id.clone();let rev=e.revision;let before=e.project.clone();assert!(call(&mut e,json!({"op":"edit_deck_batch561","slide":a,"steps":[{"action":"notes","notes":"new"},{"action":"duration","duration":0}],"expected_revision":rev,"expected_tick":0})).is_err());assert_eq!(e.project,before);call(&mut e,json!({"op":"edit_deck_batch561","slide":a,"steps":[{"action":"notes","notes":"new"},{"action":"duration","duration":700}],"expected_revision":rev,"expected_tick":0})).unwrap();assert_eq!(e.project.node(&a).unwrap().duration,700);call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);}
}
#[cfg(test)]mod native561_tests{use super::*;
 #[test]fn native_shape_is_shared_vector_and_keeps_undo(){let mut e=Engine::default();let dir=std::env::temp_dir().join(format!("avs-deck561-vector-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let first=dir.join("a.avsv");let second=dir.join("b.avsv");for (path,color) in [(&first,[50,120,207,255]),(&second,[255,0,0,255])]{std::fs::write(path,json!({"schema":1,"shapes":[{"kind":"rectangle","x":0.0,"y":0.0,"w":1.0,"h":1.0,"rgba":color}]}).to_string()).unwrap();}let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());run(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"S","duration":500,"elements":[{"name":"Shape","path":first.to_string_lossy(),"recipe":{"kind":"shape","nativeVector561":true,"shape":"rectangle","fill":0xff3278cfu32},"transform":visual::Transform::default()}]}],"expected_revision":0,"expected_tick":0})).unwrap();assert_eq!(e.project.assets[0].kind,"vector");assert_eq!(vector::dimensions(&e.project.assets[0].legacy),Some([960,540]));assert_eq!(preview::plan(&e.project,0)[0].kind,"vector");let id=e.project.nodes.last().unwrap().id.clone();let rev=e.revision;run(&mut e,json!({"op":"update_deck_object560","id":id,"path":second.to_string_lossy(),"recipe":{"kind":"shape","nativeVector561":true,"shape":"rectangle","fill":0xffff0000u32},"expected_revision":rev})).unwrap();assert_eq!(e.project.assets[0].path,second.to_string_lossy().into_owned());run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.assets[0].path,first.to_string_lossy().into_owned());let _=std::fs::remove_dir_all(dir);}
}

// Slide order is a timeline operation, not a separate deck ordering list.
fn ordered562(p:&Project,deck:&str)->R<Vec<Node>>{
 let d=p.node(deck)?;require(marked(d,"deck"),"deck folder required")?;p.editable(deck)?;p.time_movable(deck)?;
 let mut slides:Vec<_>=p.nodes.iter().filter(|n|n.parent.as_deref()==Some(deck)).cloned().collect();slides.sort_by_key(|n|n.start);
 require(!slides.is_empty()&&slides.iter().all(|n|marked(n,"slide")),"deck contains non-slide children")?;
 let mut at=d.start;for s in &slides{require(s.start==at,"slide order requires contiguous slides")?;at=s.end()?;}require(at==d.end()?,"slide order requires full deck range")?;Ok(slides)
}
fn shift_slide562(p:&mut Project,id:&str,start:i64)->R<()> {
 let root=p.node(id)?.clone();let delta=start-root.start;if delta==0{return Ok(())}let ids=p.descendants(id);
 for x in &ids{p.editable(x)?;p.time_movable(x)?;let n=p.node(x)?;require(n.start>=root.start&&n.end()?<=root.end()?,"slide child extends outside slide")?;}
 for n in &mut p.nodes{if ids.contains(&n.id){n.start=n.start.checked_add(delta).ok_or("slide shift overflow")?;require(n.start>=0&&n.end()?<=MAX_TIME,"slide shift outside timeline")?;}}
 Ok(())
}
pub(super) fn move_slide562(p:&mut Project,id:&str,index:usize)->R<()> {
 let deck=p.node(id)?.parent.clone().ok_or("deck parent missing")?;let mut slides=ordered562(p,&deck)?;let old=slides.iter().position(|s|s.id==id).ok_or("slide not found")?;require(index<slides.len(),"slide index outside deck")?;
 let slide=slides.remove(old);slides.insert(index,slide);let mut at=p.node(&deck)?.start;
 for s in slides{shift_slide562(p,&s.id,at)?;at=at.checked_add(s.duration).ok_or("slide time overflow")?;}Ok(())
}
pub(super) fn duplicate_slide562(p:&mut Project,id:&str)->R<String>{
 let source=p.node(id)?.clone();let deck_id=source.parent.clone().ok_or("deck parent missing")?;let slides=ordered562(p,&deck_id)?;require(slides.iter().any(|s|s.id==id)&&slides.len()<128,"slide duplication limit")?;
 let d=p.node(&deck_id)?.clone();let at=source.end()?;let new_end=d.end()?.checked_add(source.duration).ok_or("deck time overflow")?;require(new_end<=MAX_TIME,"deck time outside timeline")?;
 p.range(&d.parent,&d.lane,d.start,new_end-d.start)?;
 require(!p.nodes.iter().any(|n|n.id!=d.id&&n.parent==d.parent&&n.lane==d.lane&&n.start<new_end&&n.end().unwrap_or(MAX_TIME)>d.start),"next timeline clip blocks slide duplication")?;
 let ids=p.descendants(id);let originals:Vec<_>=p.nodes.iter().filter(|n|ids.contains(&n.id)).cloned().collect();require(p.nodes.len().checked_add(originals.len()).is_some_and(|n|n<=MAX_ITEMS),"duplicate project size")?;
 let mut remap=HashMap::new();for n in &originals{p.editable(&n.id)?;p.time_movable(&n.id)?;require(n.start>=source.start&&n.end()?<=at,"slide child extends outside slide")?;remap.insert(n.id.clone(),p.id(if n.folder(){"folder"}else{"placement"})?);}
 for s in slides.iter().filter(|s|s.start>=at).rev(){shift_slide562(p,&s.id,s.start.checked_add(source.duration).ok_or("slide shift overflow")?)?;}
 p.nodes.iter_mut().find(|n|n.id==deck_id).unwrap().duration=new_end-d.start;
 let root=remap[id].clone();for mut n in originals{let old=n.id.clone();n.id=remap[&old].clone();scene_pose::remap_parent(&mut n,&remap);deck_connector573::remap(&mut n,&remap);
 if old!=id{n.parent=Some(remap.get(n.parent.as_ref().ok_or("missing slide copy parent")?).ok_or("missing slide copy parent")?.clone());}n.start=n.start.checked_add(source.duration).ok_or("slide copy overflow")?;
 if n.legacy["deckCaption568"].as_bool()==Some(true){subtitle_link439::remap_slide569(&mut n,&remap,source.duration);}
 p.nodes.push(n);}
 Ok(root)
}

#[cfg(test)]mod deck562_tests{
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn reorder_duplicate_and_undo(){
  let mut e=Engine::default();run(&mut e,json!({"op":"import_deck560","name":"D","start":100,"slides":[{"name":"A","duration":500,"elements":[],"notes":"note"},{"name":"B","duration":700,"elements":[]},{"name":"C","duration":300,"elements":[]}],"expected_revision":0,"expected_tick":0})).unwrap();
  let a=e.project.nodes[1].id.clone();let b=e.project.nodes[2].id.clone();let c=e.project.nodes[3].id.clone();let root=e.selection[0].clone();let before=e.project.clone();let rev=e.revision;
  run(&mut e,json!({"op":"move_deck_slide562","id":a,"index":2,"expected_revision":rev})).unwrap();assert_eq!(e.project.node(&b).unwrap().start,100);assert_eq!(e.project.node(&c).unwrap().start,800);assert_eq!(e.project.node(&a).unwrap().start,1100);
  let rev=e.revision;let reordered=e.project.clone();run(&mut e,json!({"op":"duplicate_deck_slide562","id":b,"expected_revision":rev})).unwrap();let copy=e.selection[0].clone();assert_ne!(copy,b);assert_eq!(e.project.node(&copy).unwrap().start,800);assert_eq!(e.project.node(&c).unwrap().start,1500);assert_eq!(e.project.node(&root).unwrap().duration,2200);run(&mut e,json!({"op":"undo"})).unwrap();crate::assert_restored_project(&e.project,&reordered);run(&mut e,json!({"op":"undo"})).unwrap();crate::assert_restored_project(&e.project,&before);
 }
 #[test]fn locked_slide_and_stale_revision_are_atomic(){
  let mut e=Engine::default();run(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"A","duration":500,"elements":[]},{"name":"B","duration":700,"elements":[]}],"expected_revision":0,"expected_tick":0})).unwrap();let a=e.project.nodes[1].id.clone();e.project.nodes[2].time_locked=true;let before=e.project.clone();let rev=e.revision;
  for cmd in [json!({"op":"move_deck_slide562","id":a,"index":1,"expected_revision":rev}),json!({"op":"duplicate_deck_slide562","id":a,"expected_revision":rev}),json!({"op":"move_deck_slide562","id":a,"index":0,"expected_revision":rev+1})]{assert!(run(&mut e,cmd).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);}
 }
 #[test]fn duplicate_children_share_assets_until_copy_on_write(){
  let mut e=Engine::default();let dir=std::env::temp_dir().join(format!("avs-deck562-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let a=dir.join("a.png");let b=dir.join("b.png");for path in [&a,&b]{image::RgbaImage::from_pixel(16,9,image::Rgba([1,2,3,255])).save(path).unwrap();}
  run(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"A","duration":500,"elements":[{"name":"text","path":a.to_string_lossy(),"recipe":{"kind":"text","text":"a"},"transform":visual::Transform::default()}]}],"expected_revision":0,"expected_tick":0})).unwrap();let slide=e.project.nodes[1].id.clone();let original=e.project.nodes[2].clone();let rev=e.revision;run(&mut e,json!({"op":"duplicate_deck_slide562","id":slide,"expected_revision":rev})).unwrap();let root=e.selection[0].clone();let child=e.project.nodes.iter().find(|n|n.parent.as_deref()==Some(root.as_str())).unwrap().clone();assert_eq!(child.asset,original.asset);assert_eq!(child.start,500);let rev=e.revision;run(&mut e,json!({"op":"update_deck_object560","id":child.id,"path":b.to_string_lossy(),"recipe":{"kind":"text","text":"b"},"expected_revision":rev})).unwrap();assert_ne!(e.project.nodes.last().unwrap().asset,original.asset);assert_eq!(e.project.assets[0].path,a.to_string_lossy().into_owned());let _=std::fs::remove_dir_all(dir);
 }
 #[test]fn utf16_run_boundaries(){let valid=json!({"kind":"text","text":"A😀B","runs562":[{"start":1,"end":3,"style":{"bold":true}}]});assert!(validate_runs562(&valid).is_ok());let mut bad=valid;bad["runs562"][0]["end"]=json!(2);assert!(validate_runs562(&bad).is_err());}
}

fn valid_layout563(s:&str)->bool{matches!(s,"blank"|"title"|"title_content"|"two_content"|"section")}
#[derive(Clone,Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Master563 {theme:String,variant:u8,layout:String,font:String,#[serde(default)] palette572:Option<Vec<u32>>}
#[derive(Clone,Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ThemeUpdate563 {id:String,path:String,recipe:Value}
pub(super) fn master563(p:&mut Project,deck:&str,master:Master563,updates:Vec<ThemeUpdate563>)->R<()> {
 p.editable(deck)?;require(marked(p.node(deck)?,"deck"),"deck folder required")?;
 require(matches!(master.theme.as_str(),"DeckCraft"|"Harbor"|"Ember"|"Meadow")&&master.variant<4&&valid_layout563(&master.layout)&&matches!(master.font.as_str(),"theme"|"sans-serif"|"serif"|"monospace"),"invalid deck master")?;
 require(master.palette572.as_ref().map_or(true,|v|v.len()==8&&v.iter().all(|c|*c>=0xff000000)),"invalid master palette")?;
 require(updates.len()<=4096,"theme update count")?;
 let mut seen=HashSet::new();
 for u in updates{require(seen.insert(u.id.clone()),"duplicate theme target")?;let n=p.node(&u.id)?;let slide=p.node(n.parent.as_deref().ok_or("theme target missing slide")?)?;require(marked(slide,"slide")&&slide.parent.as_deref()==Some(deck),"theme target outside deck")?;update_object(p,&u.id,u.path,u.recipe)?;}
 let mut metadata=json!({"theme":master.theme,"variant":master.variant,"layout":master.layout,"font":master.font});if let Some(palette)=master.palette572{metadata["palette572"]=json!(palette);}p.nodes.iter_mut().find(|n|n.id==deck).unwrap().legacy["deck560"]["master563"]=metadata;Ok(())
}
fn validate_paragraphs563(r:&Value)->R<()> {
 let Some(raw)=r.get("paragraphs563") else{return Ok(())};let list=raw.as_array().ok_or("invalid paragraph styles")?;let count=r.get("text").and_then(Value::as_str).unwrap_or("").split('\n').count();require(list.len()<=512&&list.len()<=count,"paragraph style count")?;
 for v in list{let m=v.as_object().ok_or("invalid paragraph style")?;require(m.iter().all(|(k,v)|match k.as_str(){"align"=>matches!(v.as_str(),Some("left"|"center"|"right"|"justify")),"lineHeight"=>v.as_f64().is_some_and(|n|n.is_finite()&&(0.8..=3.0).contains(&n)),"after"=>v.as_f64().is_some_and(|n|n.is_finite()&&(0.0..=80.0).contains(&n)),"bullet"=>v.is_boolean(),_=>false}),"invalid paragraph format")?;}Ok(())
}
#[cfg(test)]mod master563_tests{use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn master_and_layout_are_undoable_project_metadata(){let mut e=Engine::default();run(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"S","duration":500,"elements":[]}],"expected_revision":0,"expected_tick":0})).unwrap();let deck=e.selection[0].clone();let slide=e.project.nodes.iter().find(|n|n.parent.as_deref()==Some(deck.as_str())).unwrap().id.clone();let original=e.project.clone();let revision=e.revision;
 run(&mut e,json!({"op":"set_deck_master563","deck":deck,"master":{"theme":"Harbor","variant":3,"font":"serif","layout":"two_content"},"updates":[],"expected_revision":revision})).unwrap();assert_eq!(e.project.node(&deck).unwrap().legacy["deck560"]["master563"]["theme"],"Harbor");let revision=e.revision;
 run(&mut e,json!({"op":"edit_deck_batch561","slide":slide,"steps":[{"action":"layout563","layout":"title"}],"expected_revision":revision,"expected_tick":0})).unwrap();assert_eq!(e.project.node(&slide).unwrap().legacy["deck560"]["layout563"],"title");run(&mut e,json!({"op":"undo"})).unwrap();run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,original);
 }
 #[test]fn invalid_master_and_out_of_scope_update_do_not_commit(){let mut e=Engine::default();run(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"S","duration":500,"elements":[]}],"expected_revision":0,"expected_tick":0})).unwrap();let deck=e.selection[0].clone();let before=e.project.clone();let revision=e.revision;let master=json!({"theme":"Ember","variant":1,"font":"theme","layout":"blank"});for (m,updates) in [(json!({"theme":"bad","variant":0,"font":"theme","layout":"blank"}),json!([])),(master,json!([{"id":"outside","path":"missing.png","recipe":{"kind":"text"}}]))]{assert!(run(&mut e,json!({"op":"set_deck_master563","deck":deck,"master":m,"updates":updates,"expected_revision":revision})).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,revision);}}
 #[test]fn paragraph_guard(){assert!(validate_paragraphs563(&json!({"text":"A\nB","paragraphs563":[{"align":"center","after":8},{"bullet":true,"lineHeight":1.5}]})).is_ok());for r in [json!({"text":"A","paragraphs563":[{},{}]}),json!({"text":"A","paragraphs563":[{"lineHeight":0}]}),json!({"text":"A","paragraphs563":[{"bullet":"yes"}]})]{assert!(validate_paragraphs563(&r).is_err());}}
}
#[cfg(test)]mod master572_tests{use super::*;
 #[test]fn palette_roundtrip_undo_and_invalid_alpha(){let mut e=Engine::default();let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());run(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"S","duration":500,"elements":[]}],"expected_revision":0,"expected_tick":0})).unwrap();let deck=e.selection[0].clone();let before=e.project.clone();let rev=e.revision;let colors=vec![0xff112233u32,0xffffffff,0xff123456,0xff234567,0xff345678,0xff456789,0xff56789a,0xff6789ab];let cmd=|palette:Value|json!({"op":"set_deck_master563","deck":deck,"master":{"theme":"Harbor","variant":0,"font":"theme","layout":"title_content","palette572":palette},"updates":[],"expected_revision":rev});
 for palette in [json!([0xff000000u32]),json!([0,0,0,0,0,0,0,0])]{assert!(run(&mut e,cmd(palette)).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);}
 run(&mut e,cmd(json!(colors))).unwrap();assert_eq!(e.project.node(&deck).unwrap().legacy["deck560"]["master563"]["palette572"],json!(colors));run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);}
 #[test]fn rejects_invalid_chart_palette(){let mut chart=json!({"kind":"chart","values":[1,2],"chartPalette572":[0xff112233u32,0xff222222u32,0xff333333u32,0xff444444u32,0xff555555u32,0xff666666u32]});assert!(validate_diagram564(&chart).is_ok());chart["chartPalette572"]=json!([1,2,3,4,5,6]);assert!(validate_diagram564(&chart).is_err());}
}
#[cfg(test)]mod diagram564_tests{use super::*;
 #[test]fn rejects_invalid_chart_and_accepts_valid_diagrams(){assert!(validate_diagram564(&json!({"kind":"chart","chartType564":"pie","values":[-1,2]})).is_err());assert!(validate_diagram564(&json!({"kind":"chart","chartType564":"pie","values":[0,0]})).is_err());assert!(validate_diagram564(&json!({"kind":"chart","values":[-1,0,2]})).is_ok());assert!(validate_diagram564(&json!({"kind":"smartart","diagramType564":"hierarchy","nodes564":["A","B"]})).is_ok());assert!(validate_diagram564(&json!({"kind":"smartart","diagramType564":"invalid","nodes564":["A"]})).is_err());}
}

/// Section membership is slide metadata, not a new folder or timing layer.
pub(super) fn section565(p:&mut Project,id:&str,section:Option<String>)->R<()> {
 p.editable(id)?;require(marked(p.node(id)?,"slide"),"slide folder required")?;
 if let Some(ref name)=section{require(valid_name(name),"invalid slide section")?;}
 p.nodes.iter_mut().find(|n|n.id==id).unwrap().legacy["deck560"]["section565"]=json!(section);Ok(())
}
#[cfg(test)]mod section565_tests{use super::*;
 #[test]fn section_changes_undo_and_duplicate(){let mut e=Engine::default();e.run(serde_json::from_value(json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"A","duration":500,"elements":[],"section565":"Intro"}],"expected_revision":0,"expected_tick":0})).unwrap()).unwrap();let id=e.project.nodes[1].id.clone();let old=e.project.clone();let rev=e.revision;e.run(serde_json::from_value(json!({"op":"set_deck_section565","id":id,"section":"Body","expected_revision":rev})).unwrap()).unwrap();assert_eq!(e.project.node(&id).unwrap().legacy["deck560"]["section565"],"Body");let rev=e.revision;e.run(serde_json::from_value(json!({"op":"duplicate_deck_slide562","id":id,"expected_revision":rev})).unwrap()).unwrap();assert_eq!(e.project.node(&e.selection[0]).unwrap().legacy["deck560"]["section565"],"Body");e.run(Command::Undo).unwrap();e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&old);}
}

/// A narration is an ordinary Opus asset/placement owned by a slide, never a parallel audio timeline.
#[derive(Clone,Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Narration567 {pub clip:SpeechClip,pub extend:bool,#[serde(default)] pub captions570:Option<Vec<Caption568>>}
#[derive(Clone,Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SlideBatch567 {pub slide:String,pub steps:Vec<SlideStep561>}
pub(super) fn narrate567(p:&mut Project,slide:&str,c:SpeechClip,extend:bool)->R<()> {
 p.editable(slide)?;let original=p.node(slide)?.clone();require(marked(&original,"slide"),"slide folder required")?;
 require(valid_name(&c.name)&&!c.text.trim().is_empty()&&c.text.chars().count()<=2000&&matches!(c.provider.as_str(),"VOICEVOX"|"AivisSpeech"|"重音テト（話し声風）")&&c.path.len()<=32768,"invalid narration clip")?;
 let file=std::path::Path::new(&c.path);require(file.extension().and_then(|v|v.to_str())==Some("opus"),"narration output must be Opus")?;
 let ids=p.descendants(slide);require(!p.nodes.iter().any(|n|ids.contains(&n.id)&&n.legacy.get("deckNarration567").and_then(Value::as_bool)==Some(true)),"slide already has generated narration; remove it before regenerating")?;
 let audio_duration=wave::media_duration(file,p.tick_rate)?;require(audio_duration>0&&audio_duration<=p.tick_rate*300,"narration duration limit")?;
 if audio_duration>original.duration {
  require(extend,"narration exceeds slide duration; request automatic extension")?;
  // The existing duration operation rescales children. Only extend static, full-span visual objects this way.
  require(p.nodes.iter().filter(|n|ids.contains(&n.id)&&n.id!=slide).all(|n|n.parent.as_deref()==Some(slide)&&n.start==original.start&&n.duration==original.duration&&n.transform_keys.is_empty()&&n.asset.as_ref().is_some_and(|id|p.assets.iter().any(|a|&a.id==id&&matches!(a.kind.as_str(),"image"|"vector")))),"automatic extension requires static slide objects; adjust timing manually")?;
  duration(p,slide,audio_duration)?;
 }
 let f=p.node(slide)?.clone();let parent=Some(slide.to_owned());let end=f.start.checked_add(audio_duration).ok_or("narration time overflow")?;
 let lane_id=if let Some(l)=p.lanes.iter().find(|l|!l.locked&&!l.muted&&!l.loop_enabled&&!p.nodes.iter().any(|n|n.parent==parent&&n.lane==l.id&&n.start<end&&n.end().unwrap_or(MAX_TIME)>f.start)){l.id.clone()}else{require(p.lanes.len()<256,"deck layer limit")?;let id=p.id("lane")?;let name=format!("レイヤー {}",p.lanes.len()+1);p.lanes.insert(0,Lane{id:id.clone(),name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});id};
 p.range(&parent,&lane_id,f.start,audio_duration)?;
 let asset=p.id("asset")?;let id=p.id("placement")?;
 p.assets.push(Asset{id:asset.clone(),name:c.name.clone(),kind:"audio".into(),path:c.path,legacy:json!({"speech":{"provider":c.provider,"style_id":c.style_id,"text":c.text},"audio_seconds":audio_duration as f64/p.tick_rate as f64})});
 p.nodes.push(node(id,c.name,parent,lane_id,f.start,audio_duration,Some(asset),visual::Transform::default(),json!({"deckNarration567":true})));Ok(())
}
// One candidate project, including speech and source-linked captions. No partial publish.
fn narrate_with_captions570(p:&mut Project,slide:&str,clip:SpeechClip,extend:bool,cues:Option<Vec<Caption568>>)->R<()> {
 narrate567(p,slide,clip,extend)?;
 if let Some(cues)=cues{let source=p.nodes.iter().find(|n|n.parent.as_deref()==Some(slide)&&n.legacy["deckNarration567"].as_bool()==Some(true)).ok_or("new narration missing")?.id.clone();captions568(p,slide,&source,cues)?;}
 Ok(())
}
pub(super) fn batch_many567(p:&mut Project,deck:&str,batches:Vec<SlideBatch567>)->R<()> {
 p.editable(deck)?;require(marked(p.node(deck)?,"deck")&&!batches.is_empty()&&batches.len()<=12,"deck batch range")?;
 let mut ids=HashSet::new();require(batches.iter().all(|b|ids.insert(b.slide.clone())&&p.node(&b.slide).is_ok_and(|n|marked(n,"slide")&&n.parent.as_deref()==Some(deck))),"duplicate or out-of-scope slide")?;
 require(batches.iter().map(|b|b.steps.len()).sum::<usize>()<=96,"deck batch step limit")?;
 for b in batches{batch561(p,&b.slide,b.steps)?;}Ok(())
}
pub(super) fn import_narrated567(p:&mut Project,name:String,start:i64,slides:Vec<Slide>,narrations:Vec<Option<Narration567>>,fit_duration570:Option<i64>)->R<String>{
 require(slides.len()==narrations.len()&&slides.len()<=12&&narrations.iter().any(Option::is_some),"narration count mismatch")?;
 let deck=import(p,name,start,slides)?;let mut children:Vec<_>=p.nodes.iter().filter(|n|n.parent.as_deref()==Some(deck.as_str())).map(|n|(n.start,n.id.clone())).collect();children.sort_by_key(|n|n.0);
 for ((_,slide),narration) in children.into_iter().zip(narrations){if let Some(n)=narration{narrate_with_captions570(p,&slide,n.clip,n.extend,n.captions570)?;}}if let Some(total)=fit_duration570{fit568(p,&deck,total)?;}Ok(deck)
}

#[cfg(test)]mod narration567_tests {
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 fn fixture()->(Engine,String,String,String){let mut e=Engine::default();run(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"A","duration":50,"elements":[]},{"name":"B","duration":200,"elements":[]}],"expected_revision":0,"expected_tick":0})).unwrap();let d=e.project.nodes[0].id.clone();let a=e.project.nodes[1].id.clone();let b=e.project.nodes[2].id.clone();(e,d,a,b)}
 fn clip()->Value{json!({"name":"Narration","path":concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/tone4801.opus"),"provider":"VOICEVOX","style_id":1,"text":"説明"})}
 #[test]fn multiple_slides_commit_once_and_undo(){let(mut e,d,a,b)=fixture();let before=e.project.clone();let rev=e.revision;run(&mut e,json!({"op":"edit_deck_many567","deck":d,"batches":[{"slide":a,"steps":[{"action":"notes","notes":"A note"}]},{"slide":b,"steps":[{"action":"notes","notes":"B note"}]}],"expected_revision":rev,"expected_tick":0})).unwrap();assert_eq!(e.revision,rev+1);assert_eq!(e.project.node(&a).unwrap().legacy["deck560"]["notes"],"A note");assert_eq!(e.project.node(&b).unwrap().legacy["deck560"]["notes"],"B note");run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);}
 #[test]fn bad_second_slide_rolls_back_first(){let(mut e,d,a,b)=fixture();let before=e.project.clone();let rev=e.revision;let req=json!({"op":"edit_deck_many567","deck":d,"batches":[{"slide":a,"steps":[{"action":"notes","notes":"changed"}]},{"slide":b,"steps":[{"action":"duration","duration":0}]}],"expected_revision":rev,"expected_tick":0});assert!(run(&mut e,req).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);}
 #[test]fn narration_extends_and_preserves_source_duration(){let(mut e,d,a,b)=fixture();let before=e.project.clone();let rev=e.revision;let req=json!({"op":"edit_deck_many567","deck":d,"batches":[{"slide":a,"steps":[{"action":"narration567","clip":clip(),"extend":true}]}],"expected_revision":rev,"expected_tick":0});run(&mut e,req).unwrap();let voice=e.project.nodes.last().unwrap().clone();assert_eq!(voice.duration,101);assert_eq!(voice.parent.as_deref(),Some(a.as_str()));assert_eq!(e.project.node(&b).unwrap().start,101);assert_eq!(e.project.node(&d).unwrap().duration,301);let rev=e.revision;run(&mut e,json!({"op":"set_deck_duration560","id":a,"duration":200,"expected_revision":rev})).unwrap();assert_eq!(e.project.node(&voice.id).unwrap().duration,101);let rev=e.revision;assert!(run(&mut e,json!({"op":"set_deck_duration560","id":a,"duration":90,"expected_revision":rev})).is_err());run(&mut e,json!({"op":"undo"})).unwrap();run(&mut e,json!({"op":"undo"})).unwrap();crate::assert_restored_project(&e.project,&before);}
 #[test]fn fixed_duration_and_invalid_audio_fail_atomically(){let(mut e,d,a,b)=fixture();let before=e.project.clone();let rev=e.revision;for (voice,extend) in [(clip(),false),(json!({"name":"Bad","path":"nonexistent.opus","provider":"VOICEVOX","style_id":1,"text":"test"}),true)]{let req=json!({"op":"edit_deck_many567","deck":d,"batches":[{"slide":b,"steps":[{"action":"notes","notes":"changed"}]},{"slide":a,"steps":[{"action":"narration567","clip":voice,"extend":extend}]}],"expected_revision":rev,"expected_tick":0});assert!(run(&mut e,req).is_err());assert_eq!(e.project,before);}}
 #[test]fn create_narrated_deck_is_single_undo(){let mut e=Engine::default();let before=e.project.clone();run(&mut e,json!({"op":"import_deck_narrated567","name":"New","start":0,"slides":[{"name":"A","duration":50,"elements":[]},{"name":"B","duration":200,"elements":[]}],"narrations":[{"clip":clip(),"extend":true},null],"expected_revision":0,"expected_tick":0})).unwrap();assert_eq!(e.project.nodes[0].duration,301);assert_eq!(e.project.assets[0].kind,"audio");run(&mut e,json!({"op":"undo"})).unwrap();crate::assert_restored_project(&e.project,&before);}
}

#[derive(Clone,Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Caption568 {pub start:i64,pub end:i64,pub text:String,pub path:String}
fn captions568(p:&mut Project,slide:&str,source:&str,cues:Vec<Caption568>)->R<()> {
 p.editable(source)?;let n=p.node(source)?.clone();let f=p.node(slide)?.clone();
 require(n.parent.as_deref()==Some(slide)&&n.legacy["deckNarration567"].as_bool()==Some(true)&&n.source_in==0&&clip_media430::speed(&n)==(1.,1.)&&n.start>=f.start&&n.end()?<=f.end()?,"untrimmed slide narration required")?;
 let a=p.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).ok_or("narration asset missing")?;
 require(a.kind=="audio"&&wave::media_duration(std::path::Path::new(&a.path),p.tick_rate)?==n.duration,"narration file duration changed")?;
 require(!p.nodes.iter().any(|v|v.parent.as_deref()==Some(slide)&&v.legacy["deckCaption568"].as_bool()==Some(true)),"remove existing slide captions first")?;
 require(!cues.is_empty()&&cues.len()<=200&&p.nodes.len()+cues.len()<=MAX_ITEMS&&p.assets.len()+cues.len()<=MAX_ITEMS,"caption count limit")?;
 let mut last=0;let mut paths=HashSet::new();for cue in &cues{require(cue.start>=last&&cue.end>cue.start&&cue.end<=n.duration&&!cue.text.trim().is_empty()&&cue.text.len()<=16000&&!cue.text.contains('\0'),"invalid caption interval or text")?;require(std::path::Path::new(&cue.path).is_absolute()&&paths.insert(cue.path.clone())&&raster::validate_png(&cue.path)?==[1280,720],"invalid caption image")?;last=cue.end;}
 let parent=Some(slide.to_owned());let lane_id=lane(p,&parent,n.start,n.duration,true)?;
 for (i,cue) in cues.into_iter().enumerate(){let name=format!("字幕 {:03}",i+1);let asset=p.id("asset")?;let id=p.id("placement")?;let start=n.start.checked_add(cue.start).ok_or("caption time overflow")?;let duration=cue.end-cue.start;p.range(&parent,&lane_id,start,duration)?;
 p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"image".into(),path:cue.path,legacy:json!({"subtitle436":{"text":cue.text},"width":1280,"height":720})});
 let link=subtitle_link439::new_link(&id,&n,&lane_id,&subtitles436::Cue436{start,duration,text:String::new(),source_start:cue.start as f64/p.tick_rate as f64,source_end:cue.end as f64/p.tick_rate as f64});
 p.nodes.push(node(id,name,parent.clone(),lane_id.clone(),start,duration,Some(asset),visual::Transform::default(),json!({"deckCaption568":true,"subtitle_link439":link})));}Ok(())
}
// Allocate exactly the requested tick count, preserving per-slide minimum media time.
fn allocate568(old:&[i64],minimum:&[i64],total:i64)->R<Vec<i64>>{
 require(!old.is_empty()&&old.len()==minimum.len()&&old.iter().all(|v|*v>0)&&minimum.iter().all(|v|*v>0)&&total>0&&total<=MAX_TIME,"invalid fit duration")?;
 let min_sum: i128=minimum.iter().map(|v|*v as i128).sum();let weight:i128=old.iter().map(|v|*v as i128).sum();let extra=total as i128-min_sum;require(extra>=0,"requested duration shorter than narration/minimum slide time")?;
 let mut cumulative=0i128;let mut previous=0i128;let mut result=Vec::new();for (&w,&m) in old.iter().zip(minimum){cumulative+=w as i128;let part=extra*cumulative/weight;result.push(i64::try_from(m as i128+part-previous).map_err(|_|"fit duration overflow")?);previous=part;}Ok(result)
}
pub(super) fn fit568(p:&mut Project,deck:&str,total:i64)->R<()> {
 let slides=ordered562(p,deck)?;let root=p.node(deck)?.clone();require(root.transform_keys.is_empty(),"fit cannot rescale animated deck folder")?;if total==root.duration{return Ok(())}
 let mut mins=Vec::new();let mut old=Vec::new();let mut fixed571=HashSet::new();for s in &slides{p.editable(&s.id)?;p.time_movable(&s.id)?;require(s.transform_keys.is_empty(),"fit requires unanimated slide folder")?;let mut minimum=1.max(p.tick_rate/10);
 // Preserve the transition's exact time rather than compressing it.
 if let Some(ticks)=s.legacy["deck560"]["push566"]["ticks"].as_i64(){require(ticks>0&&ticks<s.duration,"invalid transition time for fit")?;minimum=minimum.max(ticks+1);}
 for id in p.descendants(&s.id){if id==s.id{continue}let n=p.node(&id)?;p.editable(&id)?;p.time_movable(&id)?;require(n.parent.as_deref()==Some(s.id.as_str()),"fit requires direct slide objects")?;
 let a=p.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).ok_or("fit asset missing")?;
 if n.legacy["deckNarration567"].as_bool()==Some(true)||n.legacy["deckCaption568"].as_bool()==Some(true){require(n.start>=s.start&&n.end()?<=s.end()?&&n.transform_keys.is_empty(),"media outside slide or animated caption")?;minimum=minimum.max(n.end()?-s.start);}
 else{
 let still=matches!(a.kind.as_str(),"image"|"vector")&&!live_capture::is_live(&a.path);
 let video=a.kind=="video"&&video::is_indexed(&a.path)&&!live_capture::is_live(&a.path);
 require((still||video)&&n.start>=s.start&&n.end()?<=s.end()?&&!p.lanes.iter().any(|l|l.id==n.lane&&l.loop_enabled),"fit cannot rescale timed or dynamic media")?;
 // Preserve the complete source interval, speed and keyframes of video or partial stills.
 if video||n.start!=s.start||n.duration!=s.duration{fixed571.insert(n.id.clone());minimum=minimum.max(n.end()?-s.start);}
 else{for k in &n.transform_keys{let local=k.tick.checked_sub(n.source_in).ok_or("key time overflow")?;require(local>=0&&local<n.duration,"fit cannot expose hidden animation keys")?;minimum=minimum.max(local+1);}}}}
 old.push(s.duration);mins.push(minimum);}
 let allocated=allocate568(&old,&mins,total)?;
 // Shrink first to avoid temporary overlap with neighboring project clips.
 for shrink in [true,false]{for (s,&d) in slides.iter().zip(&allocated){if d!=s.duration&&(d<s.duration)==shrink{duration_with_fixed571(p,&s.id,d,&fixed571)?;}}}
 require(p.node(deck)?.duration==total,"fit total mismatch")?;Ok(())
}
#[cfg(test)]mod fit568_tests{use super::*;
 #[test]fn exact_allocation_and_minimum(){assert_eq!(allocate568(&[500,500],&[100,300],1000).unwrap(),vec![400,600]);assert!(allocate568(&[5,5],&[4,5],8).is_err());for total in 9..1000{let d=allocate568(&[3,7],&[4,5],total).unwrap();assert_eq!(d.iter().sum::<i64>(),total);assert!(d[0]>=4&&d[1]>=5);}}
 #[test]fn fit_atomic_and_undo(){let mut e=Engine::default();let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());run(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"A","duration":500,"elements":[]},{"name":"B","duration":700,"elements":[]}],"expected_revision":0,"expected_tick":0})).unwrap();let d=e.project.nodes[0].id.clone();let before=e.project.clone();let revision=e.revision;run(&mut e,json!({"op":"fit_deck568","deck":d,"duration":1500,"expected_revision":revision,"expected_tick":0})).unwrap();assert_eq!(e.project.node(&d).unwrap().duration,1500);run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);}
}

#[cfg(test)]mod pipeline570_tests{
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 fn png()->std::path::PathBuf{let dir=std::env::temp_dir().join(format!("avs-deck570-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();let path=dir.join("cue.png");image::RgbaImage::from_pixel(1280,720,image::Rgba([0,0,0,0])).save(&path).unwrap();path}
 fn request(path:&std::path::Path,end:i64,total:i64)->Value{json!({"op":"import_deck_narrated567","name":"D","start":0,"slides":[{"name":"A","duration":50,"elements":[]},{"name":"B","duration":200,"elements":[]}],"narrations":[{"clip":{"name":"Narration","path":concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/tone4801.opus"),"provider":"VOICEVOX","style_id":1,"text":"説明"},"extend":true,"captions570":[{"start":0,"end":end,"text":"説明","path":path}]},null],"fit_duration570":total,"expected_revision":0,"expected_tick":0})}
 #[test]fn combined_creation_and_fit_single_undo(){let path=png();let mut e=Engine::default();let before=e.project.clone();run(&mut e,request(&path,100,400)).unwrap();let voice=e.project.nodes.iter().find(|n|n.legacy["deckNarration567"]==true).unwrap();let cue=e.project.nodes.iter().find(|n|n.legacy["deckCaption568"]==true).unwrap();assert_eq!(voice.duration,101);assert_eq!(cue.duration,100);assert_eq!(cue.legacy["subtitle_link439"]["source"],voice.id);assert_eq!(e.project.nodes[0].duration,400);run(&mut e,json!({"op":"undo"})).unwrap();crate::assert_restored_project(&e.project,&before);std::fs::remove_dir_all(path.parent().unwrap()).unwrap();}
 #[test]fn combined_failure_has_no_partial_publish(){let path=png();for (end,total) in [(102,400),(100,100)]{let mut e=Engine::default();let before=e.project.clone();assert!(run(&mut e,request(&path,end,total)).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,0);}std::fs::remove_dir_all(path.parent().unwrap()).unwrap();}
 #[test]fn fit_keeps_animated_visual_keys(){let path=png();let mut e=Engine::default();run(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"A","duration":500,"elements":[{"name":"Box","path":path,"recipe":{"kind":"shape"},"transform":visual::Transform::default()}]}],"expected_revision":0,"expected_tick":0})).unwrap();let deck=e.project.nodes[0].id.clone();let id=e.project.nodes[2].id.clone();let rev=e.revision;run(&mut e,json!({"op":"animate_deck_object566","id":id,"animation":"fade_in","ticks":200,"expected_revision":rev})).unwrap();let keys=e.project.node(&id).unwrap().transform_keys.clone();let rev=e.revision;run(&mut e,json!({"op":"fit_deck568","deck":deck,"duration":300,"expected_revision":rev,"expected_tick":0})).unwrap();assert_eq!(e.project.node(&id).unwrap().transform_keys,keys);let before=e.project.clone();let rev=e.revision;assert!(run(&mut e,json!({"op":"fit_deck568","deck":deck,"duration":200,"expected_revision":rev,"expected_tick":0})).is_err());assert_eq!(e.project,before);std::fs::remove_dir_all(path.parent().unwrap()).unwrap();}
}

#[cfg(test)]mod timing571_tests{use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn fit_preserves_video_and_ripples_later_slide(){let mut e=Engine::default();run(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"A","duration":1000,"elements":[]},{"name":"B","duration":1000,"elements":[]}],"expected_revision":0,"expected_tick":0})).unwrap();
 let deck=e.project.nodes[0].id.clone();let first=e.project.nodes[1].clone();let next=e.project.nodes[2].id.clone();
 let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");let asset="video571-test".to_owned();e.project.assets.push(Asset{id:asset.clone(),name:"Video".into(),kind:"video".into(),path:path.into(),legacy:Value::Null});
 let mut n=node("video571-placement".into(),"Video".into(),Some(first.id.clone()),first.lane.clone(),200,300,Some(asset),visual::Transform::default(),json!({"media430":{"speed_start":1.5,"speed_end":1.5}}));n.source_in=50;e.project.nodes.push(n.clone());e.project.validate().unwrap();let before=e.project.clone();let rev=e.revision;
 run(&mut e,json!({"op":"fit_deck568","deck":deck,"duration":1200,"expected_revision":rev,"expected_tick":0})).unwrap();assert_eq!(*e.project.node(&n.id).unwrap(),n);assert_eq!(e.project.node(&next).unwrap().start,800);assert_eq!(e.project.node(&deck).unwrap().duration,1200);
 let committed=e.project.clone();let rev=e.revision;assert!(run(&mut e,json!({"op":"fit_deck568","deck":deck,"duration":599,"expected_revision":rev,"expected_tick":0})).is_err());assert_eq!(e.project,committed);run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
 }
 #[test]fn measure_uses_exact_opus_ticks(){let mut e=Engine::default();let before=e.project.clone();let p=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/tone4801.opus");let v=run(&mut e,json!({"op":"measure_deck_narration571","path":p,"rate":1000})).unwrap();assert_eq!(v["duration"],101);let v=run(&mut e,json!({"op":"measure_deck_narration571","path":p,"rate":48000})).unwrap();assert_eq!(v["duration"],4801);assert_eq!(e.project,before);assert_eq!(e.revision,0);}
}

#[cfg(test)]
mod data574_tests {
 use super::*;
 #[test] fn merge_and_style_validation(){let mut r=json!({"kind":"table","rows":[["A","B"],["C","D"]],"merges574":[{"row":0,"col":0,"rows":1,"cols":2}],"cellStyles574":{"0:0":{"bold":true,"align":"center","fill":0xffeeeeeeu64}}});assert!(validate_data574(&r).is_ok());r["merges574"].as_array_mut().unwrap().push(json!({"row":0,"col":1,"rows":2,"cols":1}));assert!(validate_data574(&r).is_err());}
 #[test] fn series_and_hierarchy_validation(){let mut r=json!({"kind":"chart","values":[1,2],"series574":[{"name":"B","values":[3,4]}]});assert!(validate_data574(&r).is_ok());r["chartType564"]=json!("pie");assert!(validate_data574(&r).is_err());let mut t=json!({"kind":"smartart","nodes564":["A","B","C"],"parents574":[-1,0,1]});assert!(validate_data574(&t).is_ok());t["parents574"]=json!([-1,2,1]);assert!(validate_data574(&t).is_err());}
}

#[cfg(test)]mod table575_tests{use super::*;#[test]fn dimensions_and_border_validation(){let mut r=json!({"kind":"table","rows":[["A","B"],["C","D"]],"rowWeights575":[1,2],"columnWeights575":[3,1],"cellStyles574":{"0:0":{"borderWidth575":2,"borderColor575":4278190080u64}}});assert!(validate_data574(&r).is_ok());r["rowWeights575"]=json!([1]);assert!(validate_data574(&r).is_err());r["rowWeights575"]=json!([1,2]);r["cellStyles574"]["0:0"]["borderWidth575"]=json!(-1);assert!(validate_data574(&r).is_err());}#[test]fn stacked_types(){for kind in ["stackedColumn","stackedBar"]{let r=json!({"kind":"chart","chartType564":kind,"values":[1,-2],"series574":[{"name":"B","values":[3,-4]}]});assert!(validate_diagram564(&r).is_ok());assert!(validate_data574(&r).is_ok());}}}

#[cfg(test)]mod percent576_tests{use super::*;#[test]fn percentage_chart_data_validation(){for kind in ["percentColumn","percentBar"]{let mut r=json!({"kind":"chart","chartType564":kind,"values":[3,-4,0],"series574":[{"name":"B","values":[7,6,0]}]});assert!(validate_diagram564(&r).is_ok());assert!(validate_data574(&r).is_ok());r["series574"][0]["values"]=json!([1]);assert!(validate_data574(&r).is_err());}}}

#[cfg(test)]mod scatter577_tests{use super::*;#[test]fn scatter_numeric_x_guard(){let mut r=json!({"kind":"chart","chartType564":"scatter","values":[3,-4,0],"scatterX577":[-10,0,100],"series574":[{"name":"B","values":[7,6,0]}]});assert!(validate_diagram564(&r).is_ok());assert!(validate_data574(&r).is_ok());r["scatterX577"]=json!([1,2]);assert!(validate_diagram564(&r).is_err());r["scatterX577"]=json!([1,2,"3"]);assert!(validate_diagram564(&r).is_err());}}

#[cfg(test)]mod combo579_tests{use super::*;#[test]fn chart_type_and_trend_guard(){let mut r=json!({"kind":"chart","chartType564":"combo","values":[2,-1],"series574":[{"name":"Line","values":[1,3]}]});assert!(validate_diagram564(&r).is_ok());assert!(validate_data574(&r).is_ok());r["chartType564"]=json!("scatter");r["trendLinear579"]=json!(true);assert!(validate_diagram564(&r).is_ok());r["trendLinear579"]=json!("yes");assert!(validate_diagram564(&r).is_err());}}

#[cfg(test)]mod ppt_links580_tests{use super::*;#[test]fn imported_links_resolve_per_slide_and_adjustment_preserves_elbow(){let dir=std::env::temp_dir().join(format!("avs-deck580-links-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let make=|name:&str,kind:&str,source:u64,link:Value|{let path=dir.join(format!("{name}.avsv"));std::fs::write(&path,json!({"schema":1,"shapes":[{"kind":kind,"x":0.,"y":0.,"w":1.,"h":1.,"rgba":[20,30,40,255]}]}).to_string()).unwrap();let mut recipe=json!({"kind":"shape","shape":kind,"nativeVector561":true,"pptSource580":source});if !link.is_null(){recipe["pptLink580"]=link;}json!({"name":name,"path":path,"recipe":recipe,"transform":visual::Transform::default()})};let a=make("A","rectangle",2,Value::Null);let b=make("B","rectangle",3,Value::Null);let c=make("C","elbow_connector",4,json!({"from":2,"to":3}));let mut engine=Engine::default();let slides=json!([{"name":"one","duration":500,"elements":[c.clone(),a.clone(),b.clone()]},{"name":"two","duration":500,"elements":[c,a]}]);engine.run(serde_json::from_value(json!({"op":"import_deck560","name":"D","start":0,"slides":slides,"expected_revision":0,"expected_tick":0})).unwrap()).unwrap();let connectors:Vec<_>=engine.project.nodes.iter().filter(|n|n.name=="C").collect();let id=connectors[0].id.clone();let link=connectors[0].legacy["deckConnector573"].clone();assert!(link.is_object());assert!(connectors[1].legacy["deckConnector573"].is_null());assert!(engine.project.assets.iter().all(|a|a.legacy["deck560"].get("pptSource580").is_none()&&a.legacy["deck560"].get("pptLink580").is_none()));let path=dir.join("adjusted.avsv");std::fs::write(&path,json!({"schema":1,"shapes":[{"kind":"elbow_connector","x":0.,"y":0.,"w":1.,"h":1.,"rgba":[20,30,40,255],"adjust":0.2}]}).to_string()).unwrap();let rev=engine.revision;engine.run(serde_json::from_value(json!({"op":"update_deck_object560","id":id,"path":path,"recipe":{"kind":"shape","shape":"elbow_connector","nativeVector561":true,"adjust564":0.2},"expected_revision":rev})).unwrap()).unwrap();assert_eq!(engine.project.node(&id).unwrap().legacy["deckConnector573"],link);let _=std::fs::remove_dir_all(dir);}}
