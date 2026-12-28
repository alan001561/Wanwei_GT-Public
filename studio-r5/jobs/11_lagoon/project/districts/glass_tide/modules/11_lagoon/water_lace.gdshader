shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Local ribbons only. Heights above 0.9 are spring water, never seawater.
uniform float tide_height = 0.0;
uniform float night = 0.0;
uniform bool moving = true;
uniform vec3 focus_local;
varying float pulse;

void vertex() {
	vec2 local = VERTEX.xz-vec2(-512.0,9984.0);
	float sea = 1.0-step(0.5,VERTEX.y);
	VERTEX.y += tide_height * sea;
	pulse = 0.0;
	if (moving) {
		float phase = dot(local,vec2(1.74,2.63));
		vec3 offset = VERTEX-focus_local;
		float reach = 1.0-smoothstep(1.2,5.4,length(offset));
		float wave = sin(length(offset.xz)*4.1 - TIME*3.3) * reach;
		pulse = 0.68*sin(phase + TIME*(0.94+sea*0.5)) + 0.32*wave;
		// The painted contact stays fixed. Only the feathered lip moves.
		VERTEX.xz += vec2(0.72,0.69) * (1.0-COLOR.a) * (0.009*pulse + 0.026*wave);
	}
}

void fragment() {
	vec3 ink = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		ink = mix(ink/12.92, pow((ink+0.055)/1.055,vec3(2.4)),step(vec3(0.04045),ink));
	}
	ALBEDO = ink * mix(vec3(1.0),vec3(0.28,0.44,0.52),night);
	ALPHA = COLOR.a * (0.86+0.14*pulse);
}
