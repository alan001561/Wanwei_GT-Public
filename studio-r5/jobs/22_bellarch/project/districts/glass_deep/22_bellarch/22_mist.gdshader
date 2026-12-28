shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
uniform float tide = 0.0;
uniform float heat = 1.0;
varying float strength;
void vertex(){
    float u = UV.y;
    float root = COLOR.r*6.283185;
    VERTEX.x += (sin(tide*1.77+u*4.1+root)*.109+sin(tide*.91+root)*.059)*u;
    VERTEX.z += cos(tide*1.63+u*4.1+root)*.077*u;
    VERTEX.y += .054*u*sin(tide*1.3+root);
    strength = (1.0-u)*smoothstep(.0,.13,u) * (.76+.24*cos(u*10.0-tide*2.9+root));
}
void fragment(){
    ALBEDO=vec3(1.0,.89,.68);
    ALPHA=.285*strength*heat*(1.0-smoothstep(.16,.5,abs(UV.x-.5)));
}
