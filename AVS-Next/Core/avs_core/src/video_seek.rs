//! Exact ordinal verification for accelerated demuxer seeks.
// Reject duplicate PTS because a seek could land on either of those frames.
pub(crate) fn unique_ordinal(pts:&[u64],target:u64)->Option<usize>{
 let i=pts.partition_point(|&p|p<target);
 if pts.get(i)==Some(&target)&&pts.get(i+1)!=Some(&target){Some(i)}else{None}
}
// Parse only showinfo frame records, not other FFmpeg diagnostic lines.
pub(crate) fn showinfo_pts(line:&str)->Option<u64>{
 if !line.contains("Parsed_showinfo_")||!line.contains(" n:")||!line.contains("pts_time:"){return None}
 line.split_once(" pts:")?.1.split_whitespace().next()?.parse().ok()
}
#[cfg(test)]mod tests{use super::*;#[test]fn ordinal_and_log(){assert_eq!(unique_ordinal(&[0,4,8,8,12],4),Some(1));assert_eq!(unique_ordinal(&[0,4,8,8,12],8),None);assert_eq!(unique_ordinal(&[0,4],3),None);assert_eq!(unique_ordinal(&[],0),None);assert_eq!(showinfo_pts("[Parsed_showinfo_2 @ x] n: 0 pts: 123456 pts_time:0.123456"),Some(123456));assert_eq!(showinfo_pts("[Parsed_showinfo_2 @ x] n: 0 pts: -1 pts_time:-0.1"),None);assert_eq!(showinfo_pts("other n: 0 pts: 5 pts_time:5"),None);}}
