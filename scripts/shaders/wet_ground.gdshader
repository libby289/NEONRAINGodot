shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D puddle_tex : filter_linear_mipmap, repeat_enable;
uniform float tex_scale = 0.14;
uniform float puddle_scale = 0.017;
uniform vec3 tint : source_color = vec3(1.0);
uniform float wetness : hint_range(0.0, 1.5) = 1.0;
uniform float puddle_threshold : hint_range(0.0, 1.0) = 0.54;
uniform float ripple_strength = 1.0;

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.7);
	return fract(p.x * p.y);
}

float ripples(vec2 p, float t) {
	float acc = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 g = p * (1.7 + float(i) * 0.85) + float(i) * 13.0;
		vec2 id = floor(g);
		vec2 f = fract(g) - 0.5;
		float h = hash21(id);
		float ph = fract(t * (0.5 + 0.35 * h) + h + float(i) * 0.37);
		vec2 c = (vec2(hash21(id + 3.1), hash21(id + 7.7)) - 0.5) * 0.55;
		float d = length(f - c);
		float ring = smoothstep(0.05, 0.0, abs(d - ph * 0.42)) * (1.0 - ph) * step(0.4, h);
		acc += ring;
	}
	return acc;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * tex_scale;
	vec3 alb = texture(albedo_tex, uv).rgb;
	vec3 alb2 = texture(albedo_tex, uv * 0.23 + 0.371).rgb;
	alb = mix(alb, alb2, 0.32);
	alb = mix(alb, vec3(0.055, 0.058, 0.066), 0.42);
	vec3 orm = texture(orm_tex, uv).rgb;

	float pud = smoothstep(puddle_threshold, puddle_threshold + 0.13, texture(puddle_tex, wpos.xz * puddle_scale).r);
	pud *= wetness;

	alb *= mix(0.85, 0.28, pud);
	ALBEDO = alb * tint * 0.6;
	ROUGHNESS = mix(0.085, 0.006, pud);
	METALLIC = mix(0.52, 0.72, pud);
	AO = mix(orm.r, 1.0, pud * 0.5);

	vec3 n = texture(normal_tex, uv).rgb * 2.0 - 1.0;
	n.xy *= mix(0.12, 0.04, pud);
	float rip = ripples(wpos.xz, TIME) * pud * ripple_strength;
	n = normalize(n + vec3(rip * 0.55, rip * 0.45, 0.0));
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 0.85;
}
