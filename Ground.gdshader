shader_type spatial;
render_mode cull_disabled;
global uniform bool horizon_night;
varying vec3 pos;
uniform vec2 origin_offset;
void vertex(){ pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
float hash(vec2 p){return fract(sin(dot(mod(p,10000.),vec2(11.41,72.13)))*1345.18);}
float noise2d(vec2 p){
 vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void fragment(){
 vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
 vec2 p=pos.xz+origin_offset;
 float patchy=noise2d(p*.0008)*.55+noise2d(p*.007)*.3+noise2d(p*.08)*.15;
 vec3 land=mix(vec3(.09,.18,.09),vec3(.59,.51,.28),patchy);
 float slope=length(n.xz)/max(.001,n.y);
 float forest=UV.x*UV.y*smoothstep(90.,350.,pos.y)*(1.-smoothstep(1750.,2350.,pos.y))
             *smoothstep(.035,.14,slope)*(1.-smoothstep(.65,1.05,slope));
 float needles=noise2d(p*.11);
 land=mix(land,vec3(.055,.145,.075)*(.65+needles*.6),smoothstep(.05,.74,forest));
 float stone=max(smoothstep(.68,1.16,slope),smoothstep(1900.,2650.,pos.y+patchy*180.));
 land=mix(land,vec3(.37,.34,.31)*(.65+.7*patchy),stone);
 land=mix(land,vec3(.94,.96,.99),smoothstep(2700.,3400.,pos.y+patchy*400.));
 // The opaque ocean supplies wave geometry and SSR at sea level.
 if(pos.y<=.05 && UV.x>.001)discard;
 float snow=smoothstep(2700.,3400.,pos.y+patchy*400.);
 float grain=(noise2d(p*1.7)-.5)*(1.-smoothstep(65.,550.,distance(pos,CAMERA_POSITION_WORLD)));
 vec2 relief=vec2(grain,needles-.5)*(.035+stone*.12)*(1.-snow);
 NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(n+vec3(relief.x,0.,relief.y)));
 ALBEDO=land*(.83+.15*grain);
 ROUGHNESS=mix(mix(.93,.68,stone),.57,snow)+grain*.065;
 METALLIC=0.;
 SPECULAR=mix(.24,.42,snow);
 AO=1.-.18*forest;
 FOG=vec4(horizon_night?vec3(.007,.019,.048):vec3(.1878,.3185,.491),smoothstep(41000.,77000.,distance(pos,CAMERA_POSITION_WORLD)));
}
