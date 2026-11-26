shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 holo_color : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform sampler2D holo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float speed = 0.05;
uniform float opacity = 1.0;
uniform float glitch_amount = 0.03;
uniform float scan_density = 240.0;

void fragment() {
	vec2 uv = UV;
	// 水平撕裂
	float line = floor(uv.y * 90.0);
	float gl = step(0.992, fract(sin(line * 12.9898 + floor(TIME * 9.0)) * 43758.5453));
	uv.x += (gl - 0.5) * glitch_amount;
	uv.y += TIME * speed * 0.02;
	vec4 t = texture(holo_tex, uv);
	float scan = 0.72 + 0.28 * sin(uv.y * scan_density - TIME * 9.0);
	float bands = 0.9 + 0.1 * sin(uv.y * 18.0 + TIME * 2.0);
	vec3 c = holo_color.rgb * (t.rgb * 1.15 + 0.04) * scan * bands;
	ALBEDO = c;
	EMISSION = c * 2.2;
	ALPHA = clamp((t.a * 0.6 + 0.03) * opacity * scan, 0.0, 1.0);
}
