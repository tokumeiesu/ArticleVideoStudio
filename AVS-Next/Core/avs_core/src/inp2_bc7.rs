//! Bounded BC7 preview decoder for INP2 texture blobs wrapped as DX10 DDS.
//! The INP2 TEX_SECT stores opaque texture bytes; a raw BC7 block stream has
//! no dimensions, so preview accepts only a self-describing DDS DX10 payload.
use bcdec_rs;

pub const MAX_DIMENSION:u32=4096;
pub const MAX_RGBA_BYTES:usize=128*1024*1024;
pub const DDS_DATA_OFFSET:usize=148;

fn u32le(data:&[u8],offset:usize)->Result<u32,String>{
 let end=offset.checked_add(4).ok_or("BC7 DDS offset overflow")?;
 let b=data.get(offset..end).ok_or("BC7 DDS header truncated")?;
 Ok(u32::from_le_bytes([b[0],b[1],b[2],b[3]]))
}

#[derive(Clone,Copy,Debug,PartialEq,Eq)]
pub struct DdsBc7Info739{pub width:u32,pub height:u32,pub data_offset:usize,pub top_level_bytes:usize,pub mip_count:u32,pub srgb:bool}

pub fn inspect_dds739(data:&[u8])->Result<DdsBc7Info739,String>{
 if data.len()<DDS_DATA_OFFSET||data.len()>MAX_RGBA_BYTES{return Err("BC7 DDS size outside limits".into())}
 if data.get(0..4)!=Some(&b"DDS "[..]){return Err("BC7 preview requires a DX10 DDS header".into())}
 if u32le(data,4)?!=124{return Err("BC7 DDS header size".into())}
 let flags=u32le(data,8)?;
 if (flags&0x1007)!=0x1007{return Err("BC7 DDS required flags".into())}
 let height=u32le(data,12)?;let width=u32le(data,16)?;let depth=u32le(data,24)?;let mip_count=u32le(data,28)?.max(1);
 if width==0||height==0||width>MAX_DIMENSION||height>MAX_DIMENSION||depth>1||mip_count>16{return Err("BC7 DDS dimensions or mip count".into())}
 let pixel_format_size=u32le(data,76)?;let pixel_format_flags=u32le(data,80)?;
 if pixel_format_size!=32||(pixel_format_flags&4)==0||data.get(84..88)!=Some(&b"DX10"[..]){return Err("BC7 DDS pixel format must be DX10".into())}
 let dxgi=u32le(data,128)?;let dimension=u32le(data,132)?;let misc=u32le(data,136)?;let array_size=u32le(data,140)?;
 if dxgi!=98&&dxgi!=99{return Err("DDS DXGI format is not BC7 UNORM/SRGB".into())}
 if dimension!=3||(misc&4)!=0||array_size!=1{return Err("BC7 DDS must be a single non-cubemap 2D texture".into())}
 let mut w=width;let mut h=height;let mut total=0usize;let mut top=0usize;
 for level in 0..mip_count{
  let blocks_x=(w as usize+3)/4;let blocks_y=(h as usize+3)/4;
  let bytes=blocks_x.checked_mul(blocks_y).and_then(|v|v.checked_mul(16)).ok_or("BC7 mip size overflow")?;
  if level==0{top=bytes;}
  total=total.checked_add(bytes).ok_or("BC7 mip chain overflow")?;
  w=(w/2).max(1);h=(h/2).max(1);
 }
 let rgba=(width as usize).checked_mul(height as usize).and_then(|v|v.checked_mul(4)).ok_or("BC7 RGBA size overflow")?;
 if rgba>MAX_RGBA_BYTES||total>MAX_RGBA_BYTES||DDS_DATA_OFFSET.checked_add(total).map_or(true,|v|v>data.len()){return Err("BC7 DDS payload truncated or exceeds preview budget".into())}
 let declared=u32le(data,20)? as usize;
 if declared!=0&&declared<top{return Err("BC7 DDS linear size is smaller than top mip".into())}
 Ok(DdsBc7Info739{width,height,data_offset:DDS_DATA_OFFSET,top_level_bytes:top,mip_count,srgb:dxgi==99})
}

pub fn decode_dds739(data:&[u8],expected_width:u32,expected_height:u32)->Result<Vec<u8>,String>{
 let info=inspect_dds739(data)?;
 if info.width!=expected_width||info.height!=expected_height{return Err("BC7 DDS dimensions changed between inspect and decode".into())}
 let w=info.width as usize;let h=info.height as usize;
 let mut rgba=vec![0u8;w.checked_mul(h).and_then(|v|v.checked_mul(4)).ok_or("BC7 RGBA allocation overflow")?];
 let blocks_x=(w+3)/4;let blocks_y=(h+3)/4;let mut block=[0u8;64];
 for by in 0..blocks_y{for bx in 0..blocks_x{
  let offset=info.data_offset+(by*blocks_x+bx)*16;
  let compressed=data.get(offset..offset+16).ok_or("BC7 block truncated")?;
  bcdec_rs::bc7(compressed,&mut block,16);
  for py in 0..4{let y=by*4+py;if y>=h{continue;}for px in 0..4{let x=bx*4+px;if x>=w{continue;}
   let src=(py*4+px)*4;let dst=(y*w+x)*4;rgba[dst..dst+4].copy_from_slice(&block[src..src+4]);
  }}
 }}
 Ok(rgba)
}

#[cfg(test)]mod tests{
 use super::*;
 fn dds(w:u32,h:u32,block:[u8;16])->Vec<u8>{
  let mut b=vec![0u8;DDS_DATA_OFFSET+16];b[0..4].copy_from_slice(b"DDS ");
  let put=|b:&mut[u8],o:usize,v:u32|b[o..o+4].copy_from_slice(&v.to_le_bytes());
  put(&mut b,4,124);put(&mut b,8,0x81007);put(&mut b,12,h);put(&mut b,16,w);put(&mut b,20,16);put(&mut b,24,0);put(&mut b,28,1);
  put(&mut b,76,32);put(&mut b,80,4);b[84..88].copy_from_slice(b"DX10");put(&mut b,108,0x1000);
  put(&mut b,128,98);put(&mut b,132,3);put(&mut b,136,0);put(&mut b,140,1);put(&mut b,144,0);b[148..164].copy_from_slice(&block);b
 }
 #[test]fn inspects_bc7_dx10_dimensions_and_mip(){let b=dds(4,4,[0x40;16]);let i=inspect_dds739(&b).unwrap();assert_eq!((i.width,i.height,i.top_level_bytes),(4,4,16));}
 #[test]fn decodes_one_bc7_block_to_rgba(){let b=dds(4,4,[0x40;16]);let rgba=decode_dds739(&b,4,4).unwrap();assert_eq!(rgba.len(),64);}
 #[test]fn rejects_wrong_format_and_dimensions(){let mut b=dds(4,4,[0x40;16]);b[128..132].copy_from_slice(&71u32.to_le_bytes());assert!(inspect_dds739(&b).is_err());let b=dds(4,4,[0x40;16]);assert!(decode_dds739(&b,8,4).is_err());}
 #[test]fn rejects_truncated_and_oversized_payloads(){let mut b=dds(4,4,[0x40;16]);b.pop();assert!(inspect_dds739(&b).is_err());let mut b=dds(4,4,[0x40;16]);b[12..16].copy_from_slice(&8192u32.to_le_bytes());assert!(inspect_dds739(&b).is_err());}
}
