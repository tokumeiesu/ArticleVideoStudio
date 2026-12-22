//! Port of Foundation Windows/Linux PlatformRegistration Fix42 and Fix35.
//! Decode to CPU-visible RGBA; do not request a hardware surface until the
//! common renderer supports its device ownership and synchronization contract.
use std::path::PathBuf;
#[cfg(target_os="linux")]
pub(crate) fn render_nodes()->Vec<PathBuf>{
 let mut nodes:Vec<_>=std::fs::read_dir("/dev/dri").into_iter().flatten().filter_map(Result::ok)
  .filter(|e|e.file_name().to_string_lossy().starts_with("renderD")).map(|e|e.path()).collect();
 nodes.sort();nodes
}
#[cfg(not(target_os="linux"))]
pub(crate) fn render_nodes()->Vec<PathBuf>{Vec::new()}
fn cuda_surface()->Vec<String>{vec!["-hwaccel".into(),"cuda".into(),"-hwaccel_output_format".into(),"cuda".into()]}
fn mode(name:&str)->Vec<String>{vec!["-hwaccel".into(),name.into(),"-hwaccel_output_format".into(),"nv12".into()]}
pub(crate) fn decode_modes()->Vec<Vec<String>>{
 // Retain the old opt-out as well as the explicit Next override.
 if std::env::var("AVS_GPU_DECODE").or_else(|_|std::env::var("AVS_FIX42_GPU_DECODE")).as_deref()==Ok("0"){return Vec::new()}
 let mut modes=Vec::new();
 #[cfg(target_os="windows")]{modes.push(cuda_surface());modes.push(mode("cuda"));modes.push(mode("d3d11va"));}
 #[cfg(target_os="linux")]{
  if std::path::Path::new("/dev/nvidia0").exists()||std::path::Path::new("/dev/dxg").exists(){modes.push(cuda_surface());modes.push(mode("cuda"));}
  for node in render_nodes(){let Some(path)=node.to_str()else{continue};let mut args=mode("vaapi");args.extend(["-hwaccel_device".into(),path.into()]);modes.push(args);}
 }
 #[cfg(target_os="macos")]{modes.push(mode("videotoolbox"));}
 modes
}
