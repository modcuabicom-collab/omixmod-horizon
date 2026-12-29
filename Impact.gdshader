shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D turbulence : repeat_enable,filter_linear_mipmap;
instance uniform vec4 state;
void fragment(){
 vec2 p=UV*2.-1.;
 float t=state.x;
 vec2 uv=p*.22+vec2(state.y,t*.21);
 float n=texture(turbulence,uv).r;
 n=.58*n+.29*texture(turbulence,uv*2.7+n*.16).r+.13*texture(turbulence,uv*6.1).r;
 float r=length(p);
 float thickness=1.-r+(n-.54)*.92;
 float heat=state.z*(.44+thickness*.94+n*.27);
 vec3 soot=mix(vec3(.016,.014,.013),vec3(.17,.155,.14),clamp(n-.44*p.y,0.,1.));
 if(state.z<0.)soot=vec3(.34,.255,.17)*(.46+n);
 vec3 flame=mix(vec3(.62,.033,.001),vec3(4.,.53,.008),smoothstep(.28,.83,heat));
 flame=mix(flame,vec3(7.,3.2,.62),smoothstep(.9,1.48,heat));
 ALBEDO=mix(soot,flame,smoothstep(.28,.68,heat));
 ALPHA=state.w*smoothstep(.0,.41,thickness)*(1.-smoothstep(.78,1.,r));
}
