shader_type spatial;
render_mode cull_disabled;
uniform mat4 to_body;
uniform bool wide;
uniform vec3 stripe : source_color;
varying vec3 p;
void vertex(){
    p=(to_body*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
    float x=abs(p.x);
    float y=p.y-(wide?0.84:0.56);
    float z=-p.z;
    float spacing=wide?0.90:0.72;
    float aa=clamp(fwidth(z)*0.45,0.003,0.12);
    vec2 pane=vec2(mod(z+spacing*0.5,spacing)-spacing*0.5,y);
    float edge=length(max(abs(pane)-vec2(0.066,0.139),vec2(0.0)))-0.104;
    float glass=1.0-smoothstep(-aa,aa,edge);
    if(x<(wide?1.65:1.15)||x>(wide?3.3:2.13)||abs(z)>(wide?27.6:14.6)
        ||abs(abs(z)-(wide?13.5:5.0))<0.65) glass=0.0;
    vec3 base=vec3(0.78,0.82,0.87);
    if(x<(wide?3.3:2.13)&&abs(z)<(wide?30.0:15.4)){
        base=mix(base,stripe,1.0-smoothstep(0.065,0.095,abs(y+0.48)));
    }
    if(wide){
        float front=z+0.75*x;
        if(front>34.02 && z>31.9 && y>0.12 && y<0.92 && x>0.055 && abs(x-1.22)>0.055)glass=1.0;
    } else if(z+0.7*x>17.52 && z>16.52 && y>0.018 && y<0.54 && x>0.04 && abs(x-0.61)>0.045){
        glass=1.0;
    }
    ALBEDO=mix(base,vec3(0.014,0.041,0.071),glass);
    ROUGHNESS=mix(0.37,0.13,glass);
    METALLIC=0.21;
}
