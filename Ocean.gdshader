shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform bool horizon_night;
uniform vec4 waves[16];
uniform float phases[16];
uniform int band_count=13;
uniform float storm;
uniform vec4 detail[9];
uniform vec4 distant[9];
uniform vec4 field0=vec4(0.);
uniform vec4 field1=vec4(0.);
varying vec3 world;

float field_distance(vec2 p,vec4 field){
 if(field.w<=0.)return 100000.;
 vec2 axis=vec2(sin(field.z),-cos(field.z));
 vec2 q=p-field.xy;
 return length(q-axis*clamp(dot(q,axis),-field.w,field.w));
}

void vertex(){
 // Concentrate geometry near the observer and span the horizon with outer rings.
 vec2 grid=VERTEX.xz;
 float r=max(abs(grid.x),abs(grid.y));
 VERTEX.xz=grid*(120.+700.*r*r+68180.*pow(r,10.));
 vec2 p=VERTEX.xz+MODEL_MATRIX[3].xz;
 float height=0.;
 for(int i=0;i<9;i++){
  vec4 wave=waves[i];
  float fade=1.-smoothstep(2.,12.,length(VERTEX.xz)*length(wave.xy)*.018);
  height+=sin(dot(wave.xy,p)+phases[i])*wave.z*fade;
 }
 VERTEX.y=height;
 world=vec3(p.x,height,p.y);
}

void fragment(){
 if(min(field_distance(world.xz,field0),field_distance(world.xz,field1))<680.)discard;
 float dist=distance(CAMERA_POSITION_WORLD,world);
 float footprint=max(length(dFdx(world.xz)),length(dFdy(world.xz)));
 // Never draw open water as a substitute for missing terrain.
 bool mapped=false;
 for(int i=0;i<9;i++){
  vec4 b=distant[i];
  vec4 a=detail[i];
  if((all(greaterThanEqual(world.xz,b.xy)) && all(lessThanEqual(world.xz,b.zw))) ||
     (all(greaterThanEqual(world.xz,a.xy)) && all(lessThanEqual(world.xz,a.zw)))){
   mapped=true;
   break;
  }
 }
 if(!mapped)discard;
 FOG=vec4(horizon_night?vec3(.007,.019,.048):vec3(.1878,.3185,.491),smoothstep(41000.,68000.,dist));
 vec2 gradient=vec2(0.);
 float crest=0.;
 for(int i=0;i<16;i++){
  if(i>=band_count)break;
  vec4 wave=waves[i];
  float k=length(wave.xy);
  float phase=dot(world.xz,wave.xy)+phases[i];
  float amplitude=wave.z*(1.-smoothstep(.65,3.1,k*footprint));
  gradient+=wave.xy*amplitude*cos(phase);
  crest+=k*amplitude*sin(phase);
 }
 vec3 n=normalize(vec3(-gradient.x,1.,-gradient.y));
 NORMAL=normalize(mat3(VIEW_MATRIX)*n);
 float foam=smoothstep(.36-.10*storm,.58,crest);
 vec3 deep=mix(vec3(.005,.063,.102),vec3(.009,.13,.155),clamp(.45+world.y*.53,0.,1.));
 ALBEDO=mix(deep*(1.-.55*storm),vec3(.74,.87,.88),foam);
 METALLIC=0.;
 SPECULAR=.36;
 ROUGHNESS=mix(.095+.09*storm+.13*smoothstep(100.,5500.,dist),.64,foam);
}
