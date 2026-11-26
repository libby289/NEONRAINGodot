shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float energy = 1.6;
uniform float flicker : hint_range(0.0, 1.0) = 0.0;
uniform float scan : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec4 t = texture(tex, UV);
	float f = 1.0;
	if (flicker > 0.001) {
		float tt = floor(TIME * 13.0 + seed * 21.0);
		f = mix(1.0, mix(0.2, 1.0, step(0.18, hash11(tt + seed))), flicker);
	}
	vec3 c = t.rgb * tint * energy * f;
	if (scan > 0.001) {
		c *= mix(1.0, 0.82 + 0.18 * sin(UV.y * 380.0 - TIME * 8.0), scan);
	}
	ALBEDO = c;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
}
