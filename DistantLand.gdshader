shader_type spatial;
render_mode cull_disabled;
global uniform bool horizon_night;
uniform sampler2D dem : filter_linear, repeat_disable;
uniform vec2 latitudes;
uniform vec4 detail[9];
uniform vec2 origin_offset;
uniform vec4 city_lights[24];
varying vec3 world;
varying vec3 slope_normal;
float elevation(vec2 uv){
 return dot(textureLod(dem,uv,0.0).rgb*255.0,vec3(256.0,1.0,1.0/256.0))-32768.0;
}
float hash(vec2 p){return fract(sin(dot(mod(p,10000.),vec2(11.41,72.13)))*1345.18);}
float noise2d(vec2 p){
 vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void vertex(){
 vec2 uv=VERTEX.xz+0.5;
 float latitude=radians(mix(latitudes.x,latitudes.y,uv.y));
 uv.y=clamp(64.0*(1.0-asinh(tan(latitude))/PI)-round(64.0*(1.0-asinh(tan(radians(latitudes.x)))/PI)),0.0,1.0);
 vec2 step_uv=vec2(1.0/256.0,0.);
 float dx=elevation(uv-step_uv)-elevation(uv+step_uv);
 float dz=elevation(uv-step_uv.yx)-elevation(uv+step_uv.yx);
 slope_normal=normalize(vec3(dx,2443.25*cos(latitude),dz));
 VERTEX.y=max(-1.0,elevation(uv));
 world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
 vec3 n=normalize(slope_normal);
 if(world.y<=0.05)discard;
 for(int i=0;i<9;i++){
  vec4 b=detail[i];
  if(all(greaterThan(world.xz,b.xy)) && all(lessThan(world.xz,b.zw)))discard;
 }
 vec2 p=world.xz+origin_offset;
 float patchy=noise2d(p*.0008)*.55+noise2d(p*.007)*.3+.075;
 vec3 land=mix(vec3(.09,.18,.09),vec3(.59,.51,.28),patchy);
 land=mix(land,vec3(.37,.34,.31)*(.65+.7*patchy),smoothstep(1900.,2650.,world.y+patchy*180.));
 ALBEDO=mix(land,vec3(.94,.96,.99),smoothstep(2700.,3400.,world.y+patchy*400.))*.83;
 NORMAL=mat3(VIEW_MATRIX)*n;
 ROUGHNESS=.94;
 SPECULAR=.2;
 vec3 emit=vec3(0.);
 float cam_dist=distance(world,CAMERA_POSITION_WORLD);
 if(horizon_night && cam_dist>14000.){
  for(int i=0;i<24;i++){
   float r=city_lights[i].z;
   if(r<=0.)continue;
   float d=length(p-city_lights[i].xy);
   if(d<r){
    float fall=pow(1.-smoothstep(0.,r,d),1.8);
    float pts=smoothstep(.76,.98,hash(floor(p*.018)));
    vec3 tint=mix(vec3(1.,.56,.16),vec3(1.,.86,.58),hash(floor(p*.012)));
    emit+=tint*pts*1.4*fall*city_lights[i].w;
   }
  }
  EMISSION=emit;
 }
 vec3 fog_col=horizon_night?vec3(.007,.019,.048)+min(emit*.2,vec3(.18,.10,.03)):vec3(.1878,.3185,.491);
 float fog_amt=smoothstep(41000.,77000.,cam_dist);
 if(horizon_night)fog_amt*=mix(1.,.45,clamp(length(emit),0.,1.));
 FOG=vec4(fog_col,fog_amt);
}
