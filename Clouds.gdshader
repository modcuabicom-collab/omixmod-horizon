shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,depth_test_disabled,fog_disabled;
global uniform bool horizon_night;
uniform sampler2D depth_tex : hint_depth_texture,repeat_disable,filter_nearest;
uniform sampler2D rand_tex : repeat_enable,filter_linear;
uniform float cover=.56;
uniform float storm=0.;
uniform float flash=0.;
uniform float base_height=1450.;
uniform vec2 drift;
uniform vec3 sun_dir;
uniform int steps=28;
varying vec3 ray;
void vertex(){
 ray=VERTEX;
 POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
}
float volume_noise(vec3 x){
 vec3 p=floor(x),f=fract(x);
 f=f*f*(3.-2.*f);
 vec2 uv=p.xz+vec2(37.,17.)*p.y+f.xz+.5;
 return mix(textureLod(rand_tex,uv/256.,0.).r,textureLod(rand_tex,(uv+vec2(37.,17.))/256.,0.).r,f.y);
}
float density(vec3 p){
 float h=(p.y-base_height)/(1450.+storm*1700.);
 vec3 q=vec3(p.x+drift.x,p.y*1.45,p.z+drift.y)*.00063;
 float d=.59*volume_noise(q)+.28*volume_noise(q*2.26)+.13*volume_noise(q*6.7);
 return smoothstep(.0,.24,d-.83+.57*cover)*smoothstep(0.,.21,h)*(1.-smoothstep(.42,1.,h));
}
void fragment(){
 vec3 dir=normalize(ray);
 float depth=textureLod(depth_tex,SCREEN_UV,0.).r;
 #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 vec3 ndc=vec3(SCREEN_UV,depth)*2.-1.;
 #else
 vec3 ndc=vec3(SCREEN_UV*2.-1.,depth);
 #endif
 vec4 v=INV_PROJECTION_MATRIX*vec4(ndc,1.);
 float limit=min(30000.,length(v.xyz)/max(.000001,abs(v.w)));
 vec3 eye=CAMERA_POSITION_WORLD;
 float dy=abs(dir.y)<.0001?.0001:dir.y;
 float a=(base_height-eye.y)/dy,b=(base_height+1450.+1700.*storm-eye.y)/dy;
 float start=max(0.,min(a,b)),end_dist=min(limit,max(a,b));
 float mu=clamp(dot(dir,sun_dir),0.,1.);
 float tr=1.;
 vec3 light=vec3(0.);
 if(end_dist>start){
  float ds=(end_dist-start)/float(steps);
  float off=fract(dot(FRAGCOORD.xy,vec2(.75487766,.56984029)));
  for(int i=0;i<56;i++){
   if(i>=steps || tr<.012)break;
   vec3 p=eye+dir*(start+(float(i)+off)*ds);
   float d=density(p);
   if(d>.001){
    float lit=exp(-2.4*density(p+sun_dir*240.)-1.7*density(p+sun_dir*650.));
    vec3 c=mix(vec3(.085,.126,.19),vec3(.53,.57,.61),lit)+vec3(1.,.84,.6)*pow(mu,12.)*lit*.19;
    c=c*(1.-.66*storm)+flash;
    float alpha=1.-exp(-.006*d*ds);
    light+=tr*c*alpha;
    tr*=1.-alpha;
   }
  }
 }
 // Sample the shadow of the moving cloud layer along the visible air column.
 // Stop at opaque surfaces, including the ocean and aircraft.
 float beams=0.;
 if(eye.y<base_height && sun_dir.y>.03 && mu>.15 && limit>15. && cover>.1){
  float len=min(limit,min(10500.,(base_height-eye.y)/max(dir.y,.001)));
  int count=steps<20?8:(steps<40?16:24);
  float ds=len/float(count);
  float off=fract(dot(FRAGCOORD.xy,vec2(.75487766,.56984029)));
  for(int i=0;i<24;i++){
   if(i>=count)break;
   float s=ds*(float(i)+off);
   vec3 p=eye+dir*s;
   vec3 hit=p+sun_dir*((base_height+390.-p.y)/sun_dir.y);
   float veil=volume_noise(vec3(hit.x+drift.x,hit.y,hit.z+drift.y)*.007);
   float obstruction=5.5*density(hit)+4.2*density(hit+sun_dir*880.);
   float shadow=obstruction+2.8*smoothstep(.28,.68,veil)*smoothstep(.03,.7,obstruction);
   beams+=exp(-shadow-.00024*s);
  }
  // Project cloud breaks radially away from the solar disc. Sampling at
  // several radii preserves narrow gaps lost by the coarse volume march.
  vec2 angular=dir.xz*sun_dir.y-sun_dir.xz*dir.y;
  vec2 radial=angular/max(length(angular),.0001);
  vec3 center=eye+sun_dir*((base_height+390.-eye.y)/sun_dir.y);
  float shafts=0.;
  for(int j=0;j<4;j++){
   vec3 gap=center+vec3(radial.x,0.,radial.y)*(480.+float(j)*420.);
   vec3 q=vec3(gap.x+drift.x,gap.y,gap.z+drift.y);
   float fine=volume_noise(q*.0095);
   float window=1.-smoothstep(.24,.59,fine);
   shafts+=window*exp(-3.5*density(gap));
  }
  float angle=sqrt(max(0.,1.-mu*mu));
  float spread=smoothstep(.018,.115,angle)*(1.-smoothstep(.28,.86,angle));
  shafts*=spread*smoothstep(0.,2300.,len)*smoothstep(.15,.52,cover)*(1.-storm);
  float phase=.23*pow(mu,2.)+.77*pow(mu,8.);
  beams*=ds*.00022*phase*smoothstep(.12,.48,cover)*(1.-.94*storm);
  beams=beams*.56+.13*shafts*(1.-.78*smoothstep(sun_dir.y-.18,sun_dir.y+.18,dir.y))*smoothstep(.0,220.,base_height-eye.y);
 }
 float halo=pow(mu,90.)*.14*tr*(1.-storm);
 float alpha=clamp(1.-tr+.65*beams+.16*halo,0.,1.);
 ALBEDO=(light+vec3(1.,.81,.49)*(beams+halo))/max(alpha,.0001);
 if(horizon_night) ALBEDO=light*(vec3(.021,.037,.072)+flash*.36)/max(alpha,.0001);
 ALPHA=alpha;
}
