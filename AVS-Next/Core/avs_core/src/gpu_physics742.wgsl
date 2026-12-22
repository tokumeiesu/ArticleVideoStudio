struct Driver {
 state0: vec4<f32>,
 state1: vec4<f32>,
 params0: vec4<f32>,
 params1: vec4<f32>,
 flags: vec4<u32>,
 result: vec4<f32>,
};
struct Params { count:u32, pad0:u32, pad1:u32, pad2:u32 };
@group(0) @binding(0) var<storage,read_write> drivers:array<Driver>;
@group(0) @binding(1) var<uniform> params:Params;
@group(0) @binding(2) var<storage,read> active_slots:array<u32>;
@group(0) @binding(3) var<storage,read_write> compact_results:array<vec4<f32>>;

fn pendulum_derivative(s:vec2<f32>,ratio:f32,damping:f32,critical:f32)->vec2<f32>{
 return vec2<f32>(s.y,-ratio*sin(s.x)-s.y*damping*critical);
}
fn pendulum_rk4(s:vec2<f32>,h:f32,ratio:f32,damping:f32,critical:f32)->vec2<f32>{
 let a=pendulum_derivative(s,ratio,damping,critical);
 let b=pendulum_derivative(s+a*(h*0.5),ratio,damping,critical);
 let c=pendulum_derivative(s+b*(h*0.5),ratio,damping,critical);
 let d=pendulum_derivative(s+c*h,ratio,damping,critical);
 return s+(a+2.0*b+2.0*c+d)*(h/6.0);
}
fn spring_derivative(s:vec4<f32>,anchor:vec2<f32>,rest:f32,w:f32,angle_damping:f32,length_damping:f32,critical:f32,g:f32)->vec4<f32>{
 let delta=s.xy-anchor;let distance=length(delta);
 var nx=0.0;var ny=1.0;if distance>1e-9{nx=delta.x/distance;ny=delta.y/distance;}
 let radial=s.z*nx+s.w*ny;let tangent=s.z*ny-s.w*nx;
 let r=-(distance-rest)*w*w-radial*length_damping*2.0*w;
 let t=-tangent*angle_damping*critical;
 return vec4<f32>(s.z,s.w,r*nx+t*ny,g+r*ny-t*nx);
}
fn spring_rk4(s:vec4<f32>,h:f32,anchor:vec2<f32>,rest:f32,w:f32,angle_damping:f32,length_damping:f32,critical:f32,g:f32)->vec4<f32>{
 let a=spring_derivative(s,anchor,rest,w,angle_damping,length_damping,critical,g);
 let b=spring_derivative(s+a*(h*0.5),anchor,rest,w,angle_damping,length_damping,critical,g);
 let c=spring_derivative(s+b*(h*0.5),anchor,rest,w,angle_damping,length_damping,critical,g);
 let d=spring_derivative(s+c*h,anchor,rest,w,angle_damping,length_damping,critical,g);
 return s+(a+2.0*b+2.0*c+d)*(h/6.0);
}
@compute @workgroup_size(32) fn step(@builtin(global_invocation_id) gid:vec3<u32>){
 let i=gid.x;if i>=params.count{return;}
 let slot=active_slots[i];var d=drivers[slot];
 var ax=d.state0.x;var ay=d.state0.y;var bx=d.state0.z;var by=d.state0.w;
 var omega=d.state1.x;var vx=d.state1.y;var vy=d.state1.z;
 let target=clamp(d.params0.xy,vec2<f32>(-1e6),vec2<f32>(1e6));
 let dt=clamp(d.params0.z,0.0,0.05);let g=d.params0.w;
 let length_value=d.params1.x;let frequency=d.params1.y;
 let angle_damping=d.params1.z;let length_damping=d.params1.w;
 let spring=d.flags.x==1u;let w=6.283185307179586*frequency;
 let ratio=g/length_value;let critical=2.0*sqrt(ratio);
 let stiffness=max(1.0,max(sqrt(ratio),select(0.0,w,spring)));
 let damping=max(angle_damping,length_damping);
 let max_h=min(1.0/240.0,0.3/(stiffness*(1.0+2.0*damping)));
 if dt>0.0{
  let n=clamp(u32(ceil(dt/max_h)),1u,10000u);let h=dt/f32(n);
  for(var k=1u;k<=n;k+=1u){
   let t=f32(k)/f32(n);ax=d.state0.x+(target.x-d.state0.x)*t;ay=d.state0.y+(target.y-d.state0.y)*t;
   if spring{
    let rest=length_value-g/(w*w);
    let state=spring_rk4(vec4<f32>(bx,by,vx,vy),h,vec2<f32>(ax,ay),rest,w,angle_damping,length_damping,critical,g);
    bx=state.x;by=state.y;vx=state.z;vy=state.w;
   }else{
    let angle=atan2(ax-bx,by-ay);let state=pendulum_rk4(vec2<f32>(angle,omega),h,ratio,angle_damping,critical);
    omega=state.y;bx=ax-length_value*sin(state.x);by=ay+length_value*cos(state.x);
   }
  }
 }
 d.state0=vec4<f32>(ax,ay,bx,by);d.state1=vec4<f32>(omega,vx,vy,d.state1.w);
 d.result=vec4<f32>(bx-ax,by-ay,bx,by);
 drivers[slot]=d;compact_results[i]=d.result;
}
