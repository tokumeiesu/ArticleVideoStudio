use super::*;
pub const KEY:&str="photo_graphic930";
#[derive(Clone,Debug,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Recipe {
    kind:String, text:String, color:u32, size:f64, stroke:f64, fill:bool, closed:bool,
    anchor:Vec<[f64;6]>,
}
impl Recipe {
    pub(super) fn valid(&self)->bool {
        self.text.chars().count()<=512&&!self.text.contains('\0')&&
        (0.01..=0.5).contains(&self.size)&&(0.001..=0.1).contains(&self.stroke)&&
        self.anchor.len()<=48&&self.anchor.iter().flatten().all(|v|(-1.0..=2.0).contains(v))&&
        self.anchor.iter().all(|a|(0.0..=1.0).contains(&a[0])&&(0.0..=1.0).contains(&a[1]))&&
        match self.kind.as_str(){
            "text"=>self.anchor.len()==1&&!self.text.trim().is_empty(),
            "rectangle"|"ellipse"=>self.text.is_empty()&&self.anchor.len()==2&&self.anchor[0][0]!=self.anchor[1][0]&&self.anchor[0][1]!=self.anchor[1][1],
            "path"=>self.text.is_empty()&&self.anchor.len()>=2&&(!self.closed||self.anchor.len()>=3),
            _=>false,
        }
    }
}
pub fn validate(a:&Asset)->R<()> {
    if let Some(v)=a.legacy.get(KEY) {
        require(a.kind=="image"&&!live_capture::is_live(&a.path)&&serde_json::from_value::<Recipe>(v.clone()).is_ok_and(|r|r.valid()),"invalid editable photo graphic")?;
    }
    Ok(())
}

#[cfg(test)]
#[test]
fn graphic930_layer_recipe_is_editable_and_undoable() {
 let root=std::env::temp_dir().join(format!("avs930-graphic-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));
 std::fs::create_dir_all(&root).unwrap();
 let png=|name:&str,rgba|{let p=root.join(name);image::RgbaImage::from_pixel(16,9,image::Rgba(rgba)).save(&p).unwrap();p};
 let base=png("base.png",[20,20,20,255]);let graphic=png("graphic.png",[255,40,0,200]);let next=png("edit.png",[50,40,0,220]);
 let mut e=Engine::default();
 let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
 run(&mut e,json!({"op":"create_photo_document","name":"Test","path":base,"start":0,"duration":1000,"expected_revision":0})).unwrap();
 let folder=e.project.node(&e.selection[0]).unwrap().parent.clone().unwrap();let rev=e.revision;
 let recipe=|text:&str|json!({"kind":"text","text":text,"color":4294967295u32,"size":0.12,"stroke":0.012,"fill":true,"closed":false,"anchor":[[0.1,0.2,0.1,0.2,0.1,0.2]]});
 run(&mut e,json!({"op":"add_image_layer","name":"Text","parent":folder,"path":graphic,"lane":"lane-1","start":0,"duration":1000,"expected_revision":rev,"graphic930":recipe("hello")})).unwrap();
 let id=e.selection[0].clone();let rev=e.revision;
 assert!(run(&mut e,json!({"op":"replace_image_layer","id":id,"path":next,"expected_revision":rev})).is_err());
 run(&mut e,json!({"op":"replace_image_layer","id":id,"path":next,"expected_revision":rev,"graphic930":recipe("edited")})).unwrap();
 let get=|p:&Project|p.assets.iter().find(|a|Some(&a.id)==p.node(&id).unwrap().asset.as_ref()).unwrap().legacy[KEY]["text"].as_str().unwrap().to_owned();
 assert_eq!(get(&e.project),"edited");
 let loaded:Project=serde_json::from_slice(&serde_json::to_vec(&e.project).unwrap()).unwrap();loaded.validate().unwrap();
 assert_eq!(get(&loaded),"edited");
 run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(get(&e.project),"hello");
 run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(get(&e.project),"edited");
 std::fs::remove_dir_all(root).unwrap();
}
