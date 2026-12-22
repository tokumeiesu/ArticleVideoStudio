//! AVS boundary only: stroke inputs and RGBA bytes pass into unmodified PhotoCraft paint.
use super::reply;
use photocraft_color::PixelFormat;
use photocraft_geom::Rect;
use photocraft_paint::{presets,render_stroke_clipped,BrushSettings,Control,StrokePoint};
use photocraft_raster::Surface;
use serde_json::{json,Value};
use std::{ffi::{CStr,c_char},panic::{catch_unwind,AssertUnwindSafe}};

#[no_mangle]
pub extern "C" fn avs_next_photocraft_presets934()->*mut c_char {
    match catch_unwind(|| {
        presets::builtin_shared().iter().map(|p|{
            let b=&p.brush;
            json!({"name":p.name,"group":p.group,"size":b.size,"keepsSize":!p.captures.size,
                "hardness":b.hardness,"spacing":b.spacing,"roundness":b.roundness,"angle":b.angle,
                "flow":b.flow,"smoothing":b.smoothing.amount,"buildRate":if b.build_up{b.build_up_rate}else{0.},
                "pressureSize":b.pressure_size||(b.shape_dynamics.enabled&&b.shape_dynamics.size.control==Control::PenPressure),
                "pressureOpacity":b.pressure_opacity||(b.transfer.enabled&&b.transfer.opacity.control==Control::PenPressure),
                "pressureFlow":b.transfer.enabled&&b.transfer.flow.control==Control::PenPressure})
        }).collect::<Vec<_>>()
    }) {Ok(p)=>reply(json!({"ok":true,"presets":p})),Err(_)=>reply(json!({"ok":false,"error":"PhotoCraft presets unavailable"}))}
}
fn bounded(v:&Value,key:&str,lo:f64,hi:f64)->Option<f32>{v.get(key)?.as_f64().filter(|v|v.is_finite()&&*v>=lo&&*v<=hi).map(|v|v as f32)}
fn brush(v:&Value)->Result<BrushSettings,String>{
    let mut b=if let Some(name)=v.get("preset").and_then(Value::as_str){
        if name.len()>200{return Err("preset name limit".into())}
        presets::find(presets::builtin_shared().as_ref(),name).ok_or("unknown PhotoCraft preset")?.brush.clone()
    }else{BrushSettings::default()};
    macro_rules! numeric { ($name:literal,$field:ident,$lo:expr,$hi:expr)=>{if v.get($name).is_some(){b.$field=bounded(v,$name,$lo,$hi).ok_or(concat!("invalid ",$name))?;}}; }
    numeric!("size",size,0.01,5000.);numeric!("hardness",hardness,0.,1.);numeric!("spacing",spacing,0.01,10.);
    numeric!("roundness",roundness,0.01,1.);numeric!("angle",angle,-360.,360.);numeric!("flow",flow,0.,1.);numeric!("opacity",opacity,0.,1.);
    // Only override what the AVS controls actually changed. Selecting a preset alone retains the entire native recipe.
    if let Some(n)=bounded(v,"smoothing",0.,1.){b.smoothing.amount=n;b.smoothing.enabled=n>0.;}
    if let Some(f)=v.get("pressureSize").and_then(Value::as_bool){
        b.pressure_size=f;
        if !f&&b.shape_dynamics.size.control==Control::PenPressure{b.shape_dynamics.size.control=Control::Off;}
    }
    if let Some(f)=v.get("pressureOpacity").and_then(Value::as_bool){
        b.pressure_opacity=f;
        if !f&&b.transfer.opacity.control==Control::PenPressure{b.transfer.opacity.control=Control::Off;}
    }
    if let Some(f)=v.get("pressureFlow").and_then(Value::as_bool){
        if f{b.transfer.enabled=true;b.transfer.flow.control=Control::PenPressure;}
        else if b.transfer.flow.control==Control::PenPressure{b.transfer.flow.control=Control::Off;}
    }
    let color=v.get("rgb").and_then(Value::as_array).ok_or("missing sRGB ink")?;
    if color.len()!=3{return Err("invalid sRGB ink".into())}
    for i in 0..3{b.color[i]=color[i].as_f64().filter(|n|(0.0..=1.0).contains(n)).ok_or("invalid sRGB")? as f32;}
    b.color[3]=1.0;
    b.erase=v.get("erase").and_then(Value::as_bool).unwrap_or(false);
    b.seed=v.get("seed").and_then(Value::as_u64).unwrap_or(42);
    Ok(b)
}
fn points(v:&Value)->Result<Vec<StrokePoint>,String>{
    let a=v.get("points").and_then(Value::as_array).ok_or("missing pointer samples")?;
    if a.is_empty()||a.len()>32768{return Err("pointer sample limit".into())}
    let mut output=Vec::with_capacity(a.len());
    for q in a {
        let z=q.as_array().filter(|z|z.len()==5).ok_or("invalid pointer sample")?;
        let x=z[0].as_f64().filter(|p|p.abs()<65536.).ok_or("invalid x")?;
        let y=z[1].as_f64().filter(|p|p.abs()<65536.).ok_or("invalid y")?;
        let pressure=z[2].as_f64().filter(|p|(0.0..=1.0).contains(p)).ok_or("invalid pressure")?;
        let time=z[3].as_f64().filter(|p|(0.0..=3_600_000.).contains(p)).ok_or("invalid time")?;
        let present=z[4].as_bool().ok_or("invalid pressure provenance")?;
        let mut p=if present{StrokePoint::new(x,y,pressure as f32)}else{StrokePoint::without_pressure(x,y)};
        p.time=time;output.push(p);
    }
    Ok(output)
}
fn render(v:&Value,w:u32,h:u32,base:&[u8],selection:Option<&[u8]>)->Result<Vec<u8>,String>{
    let rect=Rect::from_xywh(0,0,w,h);
    let mut surface=Surface::new(PixelFormat::RGBA8);
    surface.try_write_interleaved(rect,base).map_err(|_|"base surface allocation failed")?;
    let mask=selection.map(|m|{
        let mut s=Surface::new(PixelFormat::GRAY8);
        s.try_write_interleaved(rect,m).map(|_|s).map_err(|_|"selection surface allocation failed")
    }).transpose()?;
    let b=brush(v)?;
    render_stroke_clipped(&mut surface,&b,&points(v)?,mask.as_ref(),false,1.0,Some(rect));
    surface.try_to_interleaved(rect).map_err(|_|"output surface allocation failed".into())
}
/// Private buffers owned by the Dart worker; neither pointer escapes the call.
#[no_mangle]
pub unsafe extern "C" fn avs_next_photocraft_paint934(req:*const c_char,w:u32,h:u32,base:*const u8,mask:*const u8,out:*mut u8,len:u32)->*mut c_char{
    let result=catch_unwind(AssertUnwindSafe(||->Result<(),String>{
        if req.is_null()||base.is_null()||out.is_null()||w==0||h==0||w>8192||h>8192||w as u64*h as u64>32*1024*1024||len as u64!=w as u64*h as u64*4{return Err("invalid paint dimensions".into());}
        let bytes=CStr::from_ptr(req).to_bytes();
        if bytes.len()>4*1024*1024{return Err("paint request exceeds 4 MiB".into());}
        let v=serde_json::from_slice(bytes).map_err(|e|e.to_string())?;
        let data=render(&v,w,h,std::slice::from_raw_parts(base,len as usize),if mask.is_null(){None}else{Some(std::slice::from_raw_parts(mask,len as usize/4))})?;
        if data.len()!=len as usize{return Err("invalid paint output size".into());}
        std::ptr::copy_nonoverlapping(data.as_ptr(),out,len as usize);
        Ok(())
    }));
    match result{Ok(Ok(()))=>reply(json!({"ok":true})),Ok(Err(e))=>reply(json!({"ok":false,"error":e})),Err(_)=>reply(json!({"ok":false,"error":"PhotoCraft paint rejected input"}))}
}
#[cfg(test)]
mod tests{
    use super::*;
    #[test]
    fn upstream_catalog_and_exact_render_adapter(){
        assert_eq!(presets::builtin_shared().len(),39);
        let (w,h)=(320,128);
        let rect=Rect::from_xywh(0,0,w,h);
        let input=vec![255;w as usize*h as usize*4];
        let names=["Soft Round","Hard Round","Hard Round Pressure Opacity","Calligraphy Flat","Watercolor Wash","Confetti","Airbrush Soft"];
        let mut frames=Vec::new();
        for name in names{
            let req=json!({"preset":name,"size":42,"rgb":[0.22,0.13,0.6],"points":[[44,58,0.25,10,true],[147,42,0.6,300,true],[260,78,1,550,true]]});
            let got=render(&req,w,h,&input,None).unwrap();
            let mut expected=Surface::from_interleaved(PixelFormat::RGBA8,rect,&input);
            let mut b=presets::find(presets::builtin_shared().as_ref(),name).unwrap().brush.clone();
            b.size=42.;b.color=[0.22,0.13,0.6,1.];b.seed=42;
            let mut q=[StrokePoint::new(44.,58.,0.25),StrokePoint::new(147.,42.,0.6),StrokePoint::new(260.,78.,1.)];
            for (sample,t) in q.iter_mut().zip([10.,300.,550.]){sample.time=t;}
            render_stroke_clipped(&mut expected,&b,&q,None,false,1.,Some(rect));
            assert!(got==expected.to_interleaved(rect),"{} differs",name);
            assert_ne!(&got,&input);assert!(!frames.contains(&got));frames.push(got);
        }
        let erase=json!({"preset":"Hard Round","size":35,"erase":true,"rgb":[0.,0.,0.],"points":[[64,64,1,10,false]]});
        let mut mask=vec![0;w as usize*h as usize];mask[64*w as usize+64]=255;
        let got=render(&erase,w,h,&input,Some(&mask)).unwrap();
        assert_eq!(got[(64*w as usize+64)*4+3],0);
        assert_eq!(got[(64*w as usize+65)*4+3],255);
    }
}
