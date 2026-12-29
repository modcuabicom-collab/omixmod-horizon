shader_type spatial;
render_mode blend_add,unshaded,cull_disabled,depth_draw_never,fog_disabled;
global uniform bool horizon_night;
varying float fade;
void vertex(){
 vec3 center=MODELVIEW_MATRIX[3].xyz;
 float dist=length(center);
 float diameter=min(33.,1.35+dist*.011);
 fade=(1.-smoothstep(5500.,14000.,dist))/(1.+.00000068*dist*dist);
 POSITION=PROJECTION_MATRIX*vec4(center+vec3(VERTEX.xy*diameter,0.),1.);
 if(!horizon_night || fade==0.)POSITION=vec4(2.,2.,2.,1.);
}
void fragment(){
 float r=length(UV-.5)*2.;
 ALBEDO=COLOR.rgb*(4.2*exp(-r*r*80.)+.44*exp(-r*r*6.));
 ALPHA=fade;
}
