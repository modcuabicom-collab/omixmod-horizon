shader_type spatial;
render_mode cull_disabled;
global uniform bool horizon_night;
float random_cell(vec3 p){
 p=fract(p*.1031);
 p+=dot(p,p.yzx+33.33);
 return fract((p.x+p.y)*p.z);
}
varying vec3 local_p;
varying vec3 view_p;
void vertex(){
 local_p=VERTEX;
 view_p=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
 vec3 n=normalize(cross(dFdx(view_p),dFdy(view_p)));
 NORMAL=dot(n,VIEW)<0.?-n:n;
 vec3 c=COLOR.rgb;
 float glass=0.;
 float vertical=abs((INV_VIEW_MATRIX*vec4(n,0.)).y);
 if(horizon_night){
  float dist=length(view_p);
  float fade=1.-smoothstep(12000.,26000.,dist);
  if(vertical<.4){
   vec2 dir=normalize((INV_VIEW_MATRIX*vec4(n,0.)).xz);
   vec2 plane=vec2(dot(local_p.xz,vec2(dir.y,-dir.x))*.32,local_p.y*.31);
   vec2 uv=abs(fract(plane)-.5);
   float seed=random_cell(vec3(floor(plane),floor(dot(local_p.xz,dir)*.2+.3)));
   float panes=1.-smoothstep(.24,.32,max(uv.x,uv.y));
   float on=step(.49,seed);
   vec3 tint=mix(vec3(1.,.52,.15),vec3(1.,.85,.58),fract(seed*23.));
   if(seed>.94)tint=vec3(.51,.73,1.);
   float distant=smoothstep(580.,1900.,dist);
   float district=random_cell(vec3(floor(plane*.19),floor(dot(local_p.xz,dir)*.2+.3)));
   EMISSION=tint*mix(on*panes*1.45,.045+.24*district*district,distant)*fade;
  }else{
   float rseed=random_cell(floor(local_p*.04));
   vec3 rtint=mix(vec3(1.,.58,.20),vec3(1.,.86,.58),rseed);
   EMISSION=rtint*(.03+.11*step(.42,rseed))*fade;
  }
 }
 if(vertical<.4 && length(view_p)<1200.){
  vec2 uv=fract(vec2((local_p.x+local_p.z)*.33,local_p.y*.31));
  glass=step(.24,uv.x)*step(.29,uv.y)*step(uv.y,.86)*(1.-smoothstep(850.,1200.,length(view_p)));
  c=mix(c,vec3(.052,.106,.16),glass);
 }
 ALBEDO=c;
 METALLIC=.025*glass;
 SPECULAR=mix(.28,.55,glass);
 ROUGHNESS=mix(vertical>.85?.86:.72,.135,glass);
}
