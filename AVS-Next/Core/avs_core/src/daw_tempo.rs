//! Legacy StudioDawTempo362: musical coordinates use PPQ 480; placements remain in project ticks.
use serde::{Deserialize,Serialize};
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
pub struct Point {pub tick:i64,pub bpm:f64,pub n:u8,pub d:u8}
pub fn defaults()->Vec<Point>{vec![Point{tick:0,bpm:120.,n:4,d:4}]}
pub fn valid(points:&[Point])->bool{
 !points.is_empty()&&points.len()<=256&&points[0].tick==0&&points.windows(2).all(|p|p[0].tick<p[1].tick)&&points.iter().all(|p|(0..=100_000_000).contains(&p.tick)&&p.bpm.is_finite()&&(20.0..=300.0).contains(&p.bpm)&&(1..=16).contains(&p.n)&&matches!(p.d,2|4|8|16))
}
