shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// 世界空间程序化楼体：窗格、亮灯、雨痕、污渍。避免 UV 拉伸。

uniform vec4 wall_color : source_color = vec4(0.15, 0.16, 0.18, 1.0);
uniform vec4 win_warm : source_color = vec4(1.0, 0.68, 0.34, 1.0);
uniform vec4 win_cool : source_color = vec4(0.36, 0.78, 1.0, 1.0);
uniform vec2 cell_size = vec2(2.6, 3.2);
uniform vec2 win_ratio = vec2(0.58, 0.52);
uniform float lit_ratio : hint_range(0.0, 1.0) = 0.32;
uniform float seed = 1.0;
uniform float window_energy = 2.2;
uniform sampler2D grunge : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float grunge_scale = 0.055;
uniform float wet_streak = 1.0;
uniform float glass_roughness : hint_range(0.0, 1.0) = 0.22;

varying vec3 wpos;
varying vec3 wnorm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float vert = 1.0 - smoothstep(0.55, 0.88, abs(wnorm.y));
	// 立面朝向决定水平坐标
	float u = mix(wpos.x, wpos.z, step(abs(wnorm.z), abs(wnorm.x)));
	float h = wpos.y;

	vec2 id = floor(vec2(u, h) / cell_size);
	vec2 f = fract(vec2(u, h) / cell_size);

	float rnd = hash21(id + vec2(seed * 13.7, seed * 7.3));
	float rnd2 = hash21(id * 1.71 + 3.1 + seed);
	float rnd3 = hash21(id * 0.53 + 9.2 + seed);

	vec2 lo = 0.5 - win_ratio * 0.5;
	vec2 hi = 0.5 + win_ratio * 0.5;
	float inwin = step(lo.x, f.x) * step(f.x, hi.x) * step(lo.y, f.y) * step(f.y, hi.y);
	inwin *= vert;

	// 窗框外沿 / 窗台
	float frame = (step(lo.x - 0.035, f.x) * step(f.x, hi.x + 0.035) * step(lo.y - 0.03, f.y) * step(f.y, hi.y + 0.03) - inwin) * vert;
	frame = clamp(frame, 0.0, 1.0);

	// 亮灯
	float lit = step(1.0 - lit_ratio, rnd2);
	vec3 wc = mix(win_cool.rgb, win_warm.rgb, step(0.42, rnd3));
	float bright = mix(0.35, 1.0, hash21(id + 5.5));
	// 百叶窗 / 半拉窗帘
	float blind = step(0.58, rnd);
	float bh = mix(0.3, 0.92, hash21(id + 4.4));
	float blind_mask = blind * step(f.y, lo.y + (hi.y - lo.y) * bh);
	// 电视蓝光
	float tv = step(0.93, hash21(id + 11.1));
	vec3 tv_col = vec3(0.25, 0.55, 1.0);

	vec3 em = wc * lit * bright * (1.0 - blind_mask * 0.78) * window_energy * inwin;
	em += tv_col * tv * 0.55 * inwin;

	// 墙面基色 + 多尺度污渍
	vec3 base = wall_color.rgb;
	float g1 = texture(grunge, wpos.xz * grunge_scale + wpos.zy * grunge_scale * 0.5).r;
	float g2 = texture(grunge, vec2(u * 0.021, h * 0.006)).r;
	base *= mix(0.55, 1.18, g1);
	base *= mix(0.78, 1.06, g2);

	// 竖向雨痕
	float streak = texture(grunge, vec2(u * 0.075, h * 0.0025)).r;
	base *= mix(1.0, 0.62, pow(streak, 2.2) * wet_streak);

	// 楼层分隔线
	float floorline = smoothstep(0.0, 0.03, abs(f.y - lo.y + 0.06));
	base *= mix(0.62, 1.0, floorline);

	// 窗洞压暗 + 玻璃
	base = mix(base, base * 0.28, inwin);
	base = mix(base, vec3(0.025, 0.03, 0.04), inwin * 0.65);
	// 窗框金属
	base = mix(base, vec3(0.09, 0.10, 0.115), frame * 0.8);
	// 底部污垢
	base *= mix(0.28, 1.0, smoothstep(0.0, 5.0, h));

	ALBEDO = base;
	ROUGHNESS = mix(0.93, glass_roughness, inwin);
	METALLIC = mix(0.02, 0.45, inwin);
	EMISSION = em;
	AO = mix(0.75, 1.0, smoothstep(0.0, 3.0, h));
	AO_LIGHT_AFFECT = 0.35;
}
