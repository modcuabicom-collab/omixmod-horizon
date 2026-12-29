shader_type spatial;
global uniform bool horizon_night;
varying vec4 finish;
varying vec3 local;
void vertex(){
 finish=INSTANCE_CUSTOM;
 local=VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
}
void fragment(){
 vec2 q=floor(local.xz*12.);
 float grain=fract(52.982*fract(dot(q,vec2(.06711,.00584))))-.5;
 grain*=smoothstep(.65,.85,finish.x)*(1.-smoothstep(25.,110.,length(VERTEX)));
 ALBEDO=COLOR.rgb*(1.+grain*.26);
 ROUGHNESS=finish.x+grain*.09;
 METALLIC=finish.y;
 SPECULAR=finish.z;
 EMISSION=COLOR.rgb*finish.w*3.;
 if(horizon_night){
  if(finish.x<.12) EMISSION=vec3(.78,.55,.28);
  if(finish.y>.75 && finish.x<.36 && abs(NORMAL.y)<.99 && abs(local.y)>1.){
   vec2 pane=fract(vec2((local.z+local.x)*.27,local.y*.29));
   EMISSION=vec3(.85,.55,.25)*step(.19,pane.x)*step(.36,pane.y);
  }
 }
}
