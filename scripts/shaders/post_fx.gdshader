shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float time = 0.0;
uniform float damage : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp : hint_range(0.0, 1.0) = 0.0;
uniform float aberration : hint_range(0.0, 0.02) = 0.0012;
uniform float vignette_amount : hint_range(0.0, 2.0) = 1.0;
uniform float grain_amount : hint_range(0.0, 0.3) = 0.055;
uniform float scan_amount : hint_range(0.0, 0.2) = 0.018;
uniform float droplet_amount : hint_range(0.0, 2.0) = 1.0;
uniform vec2 res = vec2(1600.0, 900.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float hurt_dir_x = 0.0;
uniform float hurt_dir_y = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);

	// 轻微桶形畸变
	uv = 0.5 + c * (1.0 - 0.012 * r2);

	// 镜头雨滴：少量大水滴扭曲 + 高光
	vec2 aspect = vec2(res.x / max(res.y, 1.0), 1.0);
	vec2 dp = uv * aspect * 6.0;
	vec2 cell = floor(dp);
	vec2 f = fract(dp) - 0.5;
	float h = hash(cell);
	vec2 dc = (vec2(hash(cell + 1.37), hash(cell + 7.71)) - 0.5) * 0.55;
	float d = length(f - dc);
	float drop = smoothstep(0.19, 0.02, d) * step(0.9, h) * droplet_amount;
	uv += (f - dc) * drop * 0.022;

	vec2 off = c * aberration * (1.0 + r2 * 2.5) + vec2(drop * 0.0035, 0.0);
	vec3 col;
	col.r = texture(screen_tex, clamp(uv + off, vec2(0.001), vec2(0.999))).r;
	col.g = texture(screen_tex, clamp(uv, vec2(0.001), vec2(0.999))).g;
	col.b = texture(screen_tex, clamp(uv - off, vec2(0.001), vec2(0.999))).b;

	// 高光点
	col += vec3(0.55, 0.7, 0.85) * drop * 0.18;

	// 胶片颗粒
	float g = hash(uv * res + fract(time) * 431.0) - 0.5;
	col += g * grain_amount;

	// 扫描线
	float s = sin(uv.y * res.y * 1.35) * 0.5 + 0.5;
	col *= 1.0 - scan_amount * s;

	// 暗角
	float v = smoothstep(0.92, 0.28, length(c) * 1.32);
	col *= mix(1.0, v, clamp(vignette_amount * 0.62, 0.0, 1.0));

	// 受伤：边缘红晕，偏向受击方向
	float edge = smoothstep(0.18, 0.72, length(c));
	float dirbias = 0.65 + 0.35 * clamp(dot(normalize(c + vec2(0.0001)), normalize(vec2(hurt_dir_x, hurt_dir_y) + vec2(0.0001))), -1.0, 1.0);
	col = mix(col, vec3(0.72, 0.02, 0.05), damage * edge * dirbias * 0.62);

	// 低血量脉冲
	float pulse = 0.5 + 0.5 * sin(time * 5.2);
	col = mix(col, vec3(0.42, 0.0, 0.03), low_hp * edge * (0.14 + 0.14 * pulse));

	// 白闪（爆炸/受击）
	col += vec3(flash) * vec3(0.9, 0.95, 1.0);

	// 冷阴影 / 暖高光，轻微去洋红
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum), 0.06);
	col *= vec3(0.975, 0.99, 1.035);
	col = max(col, vec3(0.0));
	COLOR = vec4(col, 1.0);
}
