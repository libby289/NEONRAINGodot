shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.045, 0.058, 0.1);
uniform vec3 horizon_color : source_color = vec3(0.17, 0.14, 0.2);
uniform vec3 city_glow : source_color = vec3(1.0, 0.28, 0.42);
uniform vec3 city_glow2 : source_color = vec3(0.18, 0.75, 1.0);
uniform vec3 cloud_dark : source_color = vec3(0.03, 0.04, 0.062);
uniform vec3 cloud_lit : source_color = vec3(0.28, 0.25, 0.34);
uniform float flash = 0.0;
uniform float cloud_speed = 0.006;
uniform float star_amount = 0.4;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.7);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = d.y;
	vec3 col = mix(horizon_color, zenith_color, smoothstep(-0.05, 0.62, y));

	// 云层投影：把方向投影到一层平面上
	vec2 p = d.xz / max(0.06, y + 0.18);
	float n = fbm(p * 1.15 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4));
	float n2 = fbm(p * 3.1 - vec2(TIME * cloud_speed * 1.7, 0.0));
	float clouds = smoothstep(0.34, 0.72, n * 0.72 + n2 * 0.28);
	clouds *= smoothstep(-0.02, 0.22, y);

	// 城市灯光从下方照亮云底
	float horizon = exp(-max(0.0, y) * 5.5);
	float ang = atan(d.z, d.x);
	float glow_shape = 0.55 + 0.45 * sin(ang * 2.0 + 1.2);
	vec3 glow = mix(city_glow, city_glow2, 0.35 + 0.35 * sin(ang * 3.0)) * horizon * glow_shape;
	col += glow * 0.55;

	vec3 cc = mix(cloud_dark, cloud_lit + glow * 0.55, smoothstep(0.35, 0.95, n2) * 0.85);
	col = mix(col, cc, clouds * 0.92);
	col += glow * clouds * 0.35;

	// 闪电
	col += vec3(0.65, 0.75, 1.0) * flash * (0.35 + clouds * 1.4);

	// 星点（云薄处）
	vec2 sp = floor(d.xz * 420.0 / max(0.1, y + 0.3));
	float star = step(0.9975, hash21(sp)) * smoothstep(0.2, 0.7, y) * (1.0 - clouds);
	col += vec3(0.7, 0.8, 1.0) * star * star_amount;

	// 远处霓虹雾
	col += glow * 0.12;
	// 云层后透出的月亮
	vec3 moon_dir = normalize(vec3(-0.35, 0.32, -0.88));
	float md = max(dot(d, moon_dir), 0.0);
	col += vec3(0.65, 0.75, 1.0) * pow(md, 320.0) * 0.55 * (1.0 - clouds * 0.7);
	col += vec3(0.2, 0.28, 0.45) * pow(md, 12.0) * 0.1;
	COLOR = col;
}
