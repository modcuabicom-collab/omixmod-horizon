shader_type sky;
float hash(vec3 a){
 a=fract(a*vec3(.1031,.1030,.0973));
 a+=dot(a,a.yxz+33.33);
 return fract((a.x+a.y)*a.z);
}
void sky(){
 vec3 d=EYEDIR;
 vec3 c=mix(vec3(.007,.019,.048),vec3(.00065,.0016,.007),smoothstep(0.,.55,abs(d.y)));
 vec3 cell=d*320.;
 float seed=hash(floor(cell));
 float star=1.-smoothstep(.018,.23,length(fract(cell)-.5));
 c+=vec3(.75,.84,1.)*star*step(.954,seed)*smoothstep(.02,.26,d.y)*(.2+seed);
 float moon=length(d-normalize(vec3(.53,.38,-.72)));
 c+=vec3(.64,.77,1.)*(.049*exp(-moon*14.)+2.8*(1.-smoothstep(.012,.014,moon)));
 COLOR=c;
}
