shader_type spatial;
render_mode cull_disabled;
varying vec2 coord;
void vertex(){coord=VERTEX.xz;}
void fragment(){
    float q=sin(coord.x*4.21+TIME*1.92+coord.y*6.1)+.26*sin(17.9*coord.y+TIME*2.8);
    float shine=smoothstep(.876,1.023,q);
    ALBEDO=mix(vec3(.031,.128,.167),vec3(.139,.378,.367),.351+.292*q);
    EMISSION=vec3(.13,.306,.319)*shine;
    ROUGHNESS=.218;SPECULAR=.761;
}
