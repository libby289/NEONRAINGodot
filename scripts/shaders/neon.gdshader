shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform vec3 neon_color : source_color = vec3(1.0, 0.2, 0.55);
uniform float energy = 4.0;
uniform float flicker : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	float f = 1.0;
	if (flicker > 0.001) {
		float t = floor(TIME * 11.0 + seed * 17.0);
		float on = step(0.22, hash11(t + seed * 3.1));
		f = mix(1.0, mix(0.15, 1.0, on), flicker);
	}
	if (pulse > 0.001) {
		f *= mix(1.0, 0.72 + 0.28 * sin(TIME * 2.2 + seed * 6.28), pulse);
	}
	vec3 c = neon_color * energy * f;
	ALBEDO = c;
}
