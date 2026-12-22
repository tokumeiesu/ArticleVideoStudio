//! GPU XY/opacity and uniform words. Reuse transient pose storage; never
//! retain a reference to it in an immutable GPU buffer or cache key.
const RETAIN_WORDS716:usize=128*1024;
pub(super) fn pose_words716<'a>(scratch:&'a mut Vec<u32>,vertices:&[[f32;5]],mode:f32,threshold:Option<f32>)->&'a [u32]{
 scratch.clear();scratch.reserve(vertices.len()*3);
 let override_opacity=if mode==4.||mode==7.||mode==11.||mode==12.||mode==15.{None}else{threshold};
 for v in vertices{scratch.extend_from_slice(&[v[0].to_bits(),v[1].to_bits(),override_opacity.unwrap_or(v[4]).to_bits()]);}
 scratch.as_slice()
}
pub(super) fn uniform_words716(affine:[f32;6],mut grid:[f32;16],lattice:&[f32;40],wide:&[f32;144],large:&[f32;640],threshold:Option<f32>)->[u32;848]{
 if grid[3]==4.||grid[3]==7.||grid[3]==11.||grid[3]==12.{grid[10]=threshold.unwrap_or(grid[10]);}else if grid[3]==15.{grid[11]=threshold.unwrap_or(grid[11]);}
 let rows=[affine[0],affine[1],affine[2],0.,affine[3],affine[4],affine[5],0.];
 let mut words=[0u32;848];
 for (out,v) in words.iter_mut().zip(rows.iter().chain(grid.iter()).chain(lattice.iter()).chain(wide.iter()).chain(large.iter())){*out=v.to_bits();}
 words
}

pub(super) fn weld_words733<'a>(scratch:&'a mut Vec<u32>,terms:&[[f32;4]],storage:bool)->&'a [u32]{
 scratch.clear();
 if !storage{scratch.extend_from_slice(&[0;4]);return scratch.as_slice()}
 scratch.reserve(terms.len().saturating_mul(4));
 for term in terms{scratch.extend(term.iter().map(|v|v.to_bits()));}
 if scratch.is_empty(){scratch.extend_from_slice(&[0;4]);}
 scratch.as_slice()
}
pub(super) fn trim_pose716(scratch:&mut Vec<u32>){scratch.clear();if scratch.capacity()>RETAIN_WORDS716{*scratch=Vec::new();}}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn pose_bits_and_reuse(){let v=[[1.,-0.,0.2,0.3,0.4],[-0.,2.,0.8,0.9,0.7]];let mut scratch=Vec::new();let first=pose_words716(&mut scratch,&v,4.,Some(0.5)).to_vec();let ptr=scratch.as_ptr();assert_eq!(first,[1f32.to_bits(),(-0f32).to_bits(),0.4f32.to_bits(),(-0f32).to_bits(),2f32.to_bits(),0.7f32.to_bits()]);assert_eq!(pose_words716(&mut scratch,&v,7.,Some(0.5)),first.as_slice());assert_eq!(pose_words716(&mut scratch,&v,0.,Some(0.5))[2],0.5f32.to_bits());assert_eq!(scratch.as_ptr(),ptr);trim_pose716(&mut scratch);assert!(scratch.is_empty());assert_eq!(scratch.as_ptr(),ptr);}
 #[test]fn uniform_layout_and_mask_cutoff(){let a=[1.,-0.,3.,4.,5.,6.];let mut g=[0.;16];g[3]=7.;g[10]=0.25;let l=[3.;40];let w=[4.;144];let x=[5.;640];let u=uniform_words716(a,g,&l,&w,&x,Some(-1.));assert_eq!(u[1],(-0f32).to_bits());assert_eq!(u[18],(-1f32).to_bits());assert_eq!(u[24],3f32.to_bits());assert_eq!(u[64],4f32.to_bits());assert_eq!(u[208],5f32.to_bits());assert_eq!(u[847],5f32.to_bits());g[3]=0.;assert_eq!(uniform_words716(a,g,&l,&w,&x,Some(-1.))[18],0.25f32.to_bits());}
 #[test]fn dynamic_weld_slice_tracks_exact_term_count(){let mut scratch=Vec::new();let terms=[[1.,2.,0.5,1./8192.],[-1.,0.,1.,2./8192.]];let words=weld_words733(&mut scratch,&terms,true);assert_eq!(words.len(),8);assert_eq!(words[0],1f32.to_bits());assert_eq!(words[7],(2f32/8192.).to_bits());assert_eq!(weld_words733(&mut scratch,&[],true).len(),4);assert_eq!(weld_words733(&mut scratch,&terms,false),&[0,0,0,0]);}
 #[test]fn path_skin15_preserves_normal_and_uses_grid_w_for_mask_cutoff(){
  let v=[[0.4,0.2,0.,0.,0.75]];let mut scratch=Vec::new();
  assert_eq!(pose_words716(&mut scratch,&v,15.,Some(-1.))[2],0.75f32.to_bits());
  let mut g=[0.;16];g[3]=15.;g[8]=2.;g[10]=4.;g[11]=0.75;
  let u=uniform_words716([0.;6],g,&[0.;40],&[0.;144],&[0.;640],Some(-1.));
  assert_eq!(u[18],4f32.to_bits());assert_eq!(u[19],(-1f32).to_bits());
  let v=uniform_words716([0.;6],g,&[0.;40],&[0.;144],&[0.;640],None);
  assert_eq!(v[19],0.75f32.to_bits());
 }
 #[test]fn deformation_stream_base_survives_uniform_packing(){let mut g=[0.;16];g[3]=14.;g[5]=12.;let u=uniform_words716([0.;6],g,&[0.;40],&[0.;144],&[0.;640],None);assert_eq!(u[13],12f32.to_bits());assert_eq!(u[11],14f32.to_bits());}
 #[test]fn oversize_scratch_is_released(){let mut scratch=Vec::with_capacity(RETAIN_WORDS716+1);scratch.push(3);trim_pose716(&mut scratch);assert_eq!(scratch.capacity(),0);}
}

#[cfg(test)]mod pair724_tests{
 use super::*;
 #[test]fn pair_preserves_normal_and_moves_mask_cutoff(){
  let v=[[0.4,0.2,0.,0.,0.75]];let mut scratch=Vec::new();
  assert_eq!(pose_words716(&mut scratch,&v,11.,Some(-1.))[2],0.75f32.to_bits());
  let mut g=[0.;16];g[3]=11.;g[10]=0.5;
  assert_eq!(uniform_words716([0.;6],g,&[0.;40],&[0.;144],&[0.;640],Some(-1.))[18],(-1f32).to_bits());
 }
}
