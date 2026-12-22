//! AVS-only request validation and raster conversion for the original PhotoCraft engine.
use super::reply;
use photocraft_algo::{FilterParams, apply_in_with, puppet::{PuppetPin,PuppetWarp,puppet_warp}, segment::{SurfaceSampler,subject::select_subject}, transform::Interp, warp::{Fold,Outline,warp_mesh_surface_checked}};
use photocraft_color::PixelFormat;
use photocraft_geom::{Rect,warp::{BezierMesh,Warp}};
use photocraft_raster::{Interrupt, Surface};
use serde_json::{Value,json};
use std::{ffi::{CStr,c_char},panic::{AssertUnwindSafe,catch_unwind}};

fn number(v:&Value,lo:f64,hi:f64)->Result<f64,String>{
    v.as_f64().filter(|n|n.is_finite()&&(lo..=hi).contains(n)).ok_or_else(||"invalid PhotoCraft input".into())
}
fn pair(v:&Value,w:u32,h:u32)->Result<[f64;2],String>{
    let a=v.as_array().filter(|a|a.len()==2).ok_or("invalid mesh pair")?;
    Ok([number(&a[0],0.,1.)?*f64::from(w), number(&a[1],0.,1.)?*f64::from(h)])
}
fn filter(v:&Value)->Result<FilterParams,String>{
    let radius=||number(&v["radius"],0.,40.).map(|n|n as f32);
    let amt=||number(&v["amount"],0.,400.).map(|n|n as f32);
    Ok(match v["filter"].as_str().unwrap_or("") {
        "gaussianBlur"=>FilterParams::GaussianBlur{radius:radius()?},
        "boxBlur"=>FilterParams::BoxBlur{radius:radius()?},
        "motionBlur"=>FilterParams::MotionBlur{angle:number(&v["angle"],-360.,360.)? as f32,distance:radius()?},
        "median"=>FilterParams::Median{radius:radius()?},
        "minimum"=>FilterParams::Minimum{radius:radius()?,preserve:photocraft_algo::Preserve::Squareness},
        "maximum"=>FilterParams::Maximum{radius:radius()?,preserve:photocraft_algo::Preserve::Squareness},
        "unsharpMask"=>FilterParams::UnsharpMask{radius:radius()?,amount:amt()?,threshold:number(&v["threshold"],0.,255.)? as f32},
        "addNoise"=>FilterParams::AddNoise{amount:amt()?,distribution:if v["gaussian"].as_bool()==Some(true){photocraft_algo::Distribution::Gaussian}else{photocraft_algo::Distribution::Uniform},monochromatic:v["mono"].as_bool().unwrap_or(false),seed:42},
        "highPass"=>FilterParams::HighPass{radius:radius()?},
        "mosaic"=>FilterParams::Mosaic{cell_size:number(&v["radius"],1.,40.)? as f32},
        "average"=>FilterParams::Average,
        "findEdges"=>FilterParams::FindEdges,
        "desaturate"=>FilterParams::Desaturate,
        _=>return Err("unknown PhotoCraft filter".into()),
    })
}

fn run(v:&Value,w:u32,h:u32,rgba:&[u8],mask:Option<&[u8]>)->Result<(Vec<u8>,bool),String>{
    let bounds=Rect::from_xywh(0,0,w,h);
    let mut src=Surface::new(PixelFormat::RGBA8);
    src.try_write_interleaved(bounds,rgba).map_err(|_|"invalid PhotoCraft source")?;
    let ctl=&Interrupt::NONE;
    let result=match v["op"].as_str() {
        Some("subject")=>{
            let mut mask=vec![0u8;rgba.len()/4];
            if let Some(r)=select_subject(&SurfaceSampler(&src),bounds) {
                let b=r.bbox;
                for y in b.y0..b.y1 {
                    let a=(y-b.y0) as usize*b.width() as usize;
                    let dst=(y*w as i32+b.x0) as usize;
                    mask[dst..dst+b.width() as usize].copy_from_slice(&r.mask[a..a+b.width() as usize]);
                }
            }
            let nonempty=mask.iter().any(|&v|v!=0);
            return Ok((mask,nonempty))
        }
        Some("mesh")=>{
            let mut mesh=BezierMesh::identity([0.,0.,w as f64,h as f64],1,1);
            let requested=v["points"].as_array().filter(|p|p.len()==mesh.points.len()).ok_or("expected 16 Bezier controls")?;
            for (to,from) in mesh.points.iter_mut().zip(requested){*to=pair(from,w,h)?;}
            let warp=Warp::custom(mesh,[0.,0.,w as f64,h as f64]);
            warp_mesh_surface_checked(&src,bounds,&|x,y|warp.map(x,y),Fold::IN_PLACE,Interp::Bicubic,Outline::Antialiased,ctl)
                .map_err(|_|"PhotoCraft mesh allocation failed")?.ok_or("PhotoCraft mesh failed")?
        }
        Some("puppet")=>{
            let requested=v["pins"].as_array().filter(|p|(2..=12).contains(&p.len())).ok_or("expected 2–12 pins")?;
            let mut pins=Vec::new();
            for q in requested {let src=pair(&q["src"],w,h)?;let dst=pair(&q["dst"],w,h)?;if pins.iter().any(|p:&PuppetPin|p.src==src){return Err("duplicate pins".into())}pins.push(PuppetPin{src,dst,rotate:None,depth:0});}
            let config=PuppetWarp{pins,mode:Default::default(),density:Default::default(),expansion:2.};
            puppet_warp(&src,bounds,&config,Interp::Bicubic).ok_or("PhotoCraft puppet mesh failed")?
        }
        Some("filter")=>{
            let m=mask.map(|x| {
                let mut s=Surface::new(PixelFormat::GRAY8);
                s.try_write_interleaved(bounds,x).map(|_|s).map_err(|_|"invalid PhotoCraft filter mask")
            }).transpose()?;
            apply_in_with(&src,&filter(v)?,bounds,bounds,m.as_ref(),bounds,ctl).ok_or("PhotoCraft filter failed")?
        }
        _=>return Err("unknown PhotoCraft operation".into()),
    };
    let out=result.try_to_interleaved(bounds).map_err(|_|"PhotoCraft result too large")?;
    let changed=out!=rgba;
    Ok((out,changed))
}

/// Private buffers allocated and sized by the AVS worker. A subject request writes width * height bytes.
#[no_mangle]
pub unsafe extern "C" fn avs_next_photocraft_advanced935(req:*const c_char,w:u32,h:u32,base:*const u8,mask:*const u8,out:*mut u8,len:u32)->*mut c_char{
    let result=catch_unwind(AssertUnwindSafe(||->Result<bool,String>{
        if req.is_null()||base.is_null()||out.is_null()||w==0||h==0||w>8192||h>8192||u64::from(w)*u64::from(h)>16*1024*1024{return Err("PhotoCraft image exceeds 16 Mpx or 8192 pixels per side".into());}
        let n=w as usize*h as usize;
        let request=CStr::from_ptr(req).to_bytes();
        if request.len()>8192{return Err("PhotoCraft request exceeds 8 KiB".into())}
        let v:Value=serde_json::from_slice(request).map_err(|_|"invalid PhotoCraft request")?;
        let expected=if v["op"]=="subject"{n}else{n*4};
        if len as usize!=expected{return Err("invalid PhotoCraft output size".into())}
        let rgba=std::slice::from_raw_parts(base,n*4);
        let (bytes,changed)=run(&v,w,h,rgba,if mask.is_null(){None}else{Some(std::slice::from_raw_parts(mask,n))})?;
        if bytes.len()!=expected{return Err("invalid PhotoCraft returned size".into())}
        std::ptr::copy_nonoverlapping(bytes.as_ptr(),out,expected);
        Ok(changed)
    }));
    match result{Ok(Ok(changed))=>reply(json!({"ok":true,"changed":changed})),Ok(Err(e))=>reply(json!({"ok":false,"error":e})),Err(_)=>reply(json!({"ok":false,"error":"PhotoCraft operation rejected"}))}
}
