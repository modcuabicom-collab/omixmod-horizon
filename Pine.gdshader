shader_type spatial;
render_mode cull_disabled;
uniform float radius;
varying float tint;
void vertex(){
 float d=distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz);
 VERTEX*=1.-smoothstep(radius*.72,radius,d);
 tint=.78+.38*fract(float(INSTANCE_ID)*.618034);
}
void fragment(){
 ALBEDO=COLOR.rgb*tint;
 float leaf=step(COLOR.r,COLOR.g);
 METALLIC=0.;
 SPECULAR=mix(.22,.34,leaf);
 ROUGHNESS=mix(.94,.79,leaf);
 BACKLIGHT=COLOR.rgb*.13*leaf;
}
