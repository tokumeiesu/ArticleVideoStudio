//! CoreMIDI adapter translated from AppleDawMidi375. The callback copies packets
//! into a bounded queue; no Flutter callback or borrowed packet survives the call.
use std::{ffi::{c_char,c_void,CStr,CString},sync::{Mutex,OnceLock},time::Instant};
use serde_json::{json,Value};
type Ref=*const c_void;
type ReadProc=unsafe extern "C" fn(Ref,*mut c_void,*mut c_void);
#[link(name="CoreMIDI",kind="framework")]
extern "C" {
 fn MIDIGetNumberOfSources()->usize;
 fn MIDIGetSource(index:usize)->u32;
 fn MIDIObjectGetStringProperty(obj:u32,property:Ref,value:*mut Ref)->i32;
 fn MIDIClientCreate(name:Ref,notify:Ref,user:Ref,client:*mut u32)->i32;
 fn MIDIInputPortCreate(client:u32,name:Ref,read:ReadProc,user:*mut c_void,port:*mut u32)->i32;
 fn MIDIPortConnectSource(port:u32,source:u32,connection:Ref)->i32;
 fn MIDIPortDisconnectSource(port:u32,source:u32)->i32;
 fn MIDIPortDispose(port:u32)->i32;
 fn MIDIClientDispose(client:u32)->i32;
}
#[link(name="CoreFoundation",kind="framework")]
extern "C" {
 fn CFStringCreateWithCString(allocator:Ref,text:*const c_char,encoding:u32)->Ref;
 fn CFStringGetCString(value:Ref,buffer:*mut c_char,size:isize,encoding:u32)->u8;
 fn CFRelease(value:Ref);
}
const UTF8:u32=0x08000100;
struct Capture {token:usize,start:Instant,bytes:usize,events:Vec<Value>,overflow:bool,client:u32,port:u32,source:u32}
#[derive(Default)]struct Slot {next:usize,capture:Option<Capture>}
static SLOT:OnceLock<Mutex<Slot>>=OnceLock::new();
// UI-side lifecycle calls are serialized separately from the CoreMIDI callback.
static CONTROL:Mutex<()>=Mutex::new(());
fn slot()->&'static Mutex<Slot>{SLOT.get_or_init(||Mutex::new(Slot::default()))}
unsafe fn cf(s:&str)->Ref{let s=CString::new(s).unwrap();CFStringCreateWithCString(std::ptr::null(),s.as_ptr(),UTF8)}
unsafe fn devices()->Vec<Value>{let mut list=Vec::new();let key=cf("displayName");for i in 0..MIDIGetNumberOfSources().min(4096){let id=MIDIGetSource(i);if id==0{continue}let mut name=format!("MIDI {id}");let mut v=std::ptr::null();if !key.is_null()&&MIDIObjectGetStringProperty(id,key,&mut v)==0&&!v.is_null(){let mut bytes=[0 as c_char;1024];if CFStringGetCString(v,bytes.as_mut_ptr(),1024,UTF8)!=0{name=CStr::from_ptr(bytes.as_ptr()).to_string_lossy().into_owned();}CFRelease(v);}list.push(json!({"id":id.to_string(),"name":name}));}if !key.is_null(){CFRelease(key)}list}
unsafe extern "C" fn receive(packets:Ref,user:*mut c_void,_: *mut c_void){
 let _=std::panic::catch_unwind(||{if packets.is_null(){return}let Ok(mut g)=slot().lock()else{return};let Some(s)=g.capture.as_mut()else{return};if s.token!=user as usize||s.overflow{return}
 let p=packets.cast::<u8>();let count=std::ptr::read_unaligned(p.cast::<u32>()) as usize;if count>4096{s.overflow=true;return}let mut off=4usize;let us=s.start.elapsed().as_micros().min(120_000_000) as u64;
 for _ in 0..count{let len=std::ptr::read_unaligned(p.add(off+8).cast::<u16>()) as usize;if s.bytes+len>65536||s.events.len()>=4096{s.overflow=true;return}if len!=0{let b=std::slice::from_raw_parts(p.add(off+10),len);s.events.push(json!({"us":us,"bytes":b}));s.bytes+=len;}off+=10+len;if cfg!(target_arch="aarch64"){off=(off+3)&!3;}}
 });
}
unsafe fn close(s:Capture){if s.port!=0{let _=MIDIPortDisconnectSource(s.port,s.source);let _=MIDIPortDispose(s.port);}if s.client!=0{let _=MIDIClientDispose(s.client);}}
fn check(code:i32,step:&str)->Result<(),String>{if code==0{Ok(())}else{Err(format!("CoreMIDI {step}: {code}"))}}
unsafe fn command(op:i32,source:u32)->Result<Value,String>{let _guard=CONTROL.lock().map_err(|_|"MIDI control poisoned")?;match op{
 0=>Ok(json!({"devices":devices()})),
 1=>{if !devices().iter().any(|d|d["id"].as_str()==Some(source.to_string().as_str())){return Err("MIDI device disconnected".into())}let token={let mut g=slot().lock().map_err(|_|"MIDI queue poisoned")?;if g.capture.is_some(){return Err("MIDI already open".into())}g.next=g.next.wrapping_add(1).max(1);g.next};let name=cf("AVS MIDI input");if name.is_null(){return Err("CoreMIDI name allocation failed".into())}let mut client=0;let mut port=0;
 let result=(||{check(MIDIClientCreate(name,std::ptr::null(),std::ptr::null(),&mut client),"client")?;check(MIDIInputPortCreate(client,name,receive,token as *mut c_void,&mut port),"port")?;{let mut g=slot().lock().map_err(|_|"MIDI queue poisoned")?;g.capture=Some(Capture{token,start:Instant::now(),bytes:0,events:Vec::new(),overflow:false,client,port,source});}check(MIDIPortConnectSource(port,source,std::ptr::null()),"connect")})();CFRelease(name);if let Err(e)=result{let old=slot().lock().ok().and_then(|mut g|g.capture.take());if let Some(s)=old{close(s)}else{if port!=0{let _=MIDIPortDispose(port);}if client!=0{let _=MIDIClientDispose(client);}}return Err(e)}Ok(json!({}))},
 2=>{let mut g=slot().lock().map_err(|_|"MIDI queue poisoned")?;let s=g.capture.as_mut().ok_or("MIDI not open")?;if s.overflow{return Err("MIDI input overflow".into())}s.bytes=0;Ok(json!({"us":s.start.elapsed().as_micros().min(120_000_000) as u64,"events":std::mem::take(&mut s.events)}))},
 3|4=>{let s=slot().lock().map_err(|_|"MIDI queue poisoned")?.capture.take();if let Some(mut s)=s{let result=if s.overflow&&op==3{Err("MIDI input overflow".into())}else{Ok(json!({"us":s.start.elapsed().as_micros().min(120_000_000) as u64,"events":std::mem::take(&mut s.events)}))};close(s);result}else{Ok(json!({"us":0,"events":[]}))}},
 _=>Err("invalid MIDI operation".into())}}
#[no_mangle]pub unsafe extern "C" fn avs_next_apple_midi(op:i32,source:u32)->*mut c_char{match std::panic::catch_unwind(||command(op,source)){Ok(Ok(v))=>super::reply(json!({"ok":true,"data":v})),Ok(Err(e))=>super::reply(json!({"ok":false,"error":e})),Err(_)=>super::reply(json!({"ok":false,"error":"CoreMIDI panic"}))}}
