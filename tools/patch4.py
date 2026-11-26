def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

patch('scripts/player/weapon_models.gd', [
    ('''	var gun := StandardMaterial3D.new()
	gun.albedo_color = Color(0.075, 0.082, 0.09)
	gun.metallic = 0.92
	gun.roughness = 0.32''',
     '''	var gun := StandardMaterial3D.new()
	gun.albedo_color = Color(0.028, 0.031, 0.035)
	gun.metallic = 0.45
	gun.roughness = 0.52'''),
    ('''	dark.albedo_color = Color(0.035, 0.038, 0.042)
	dark.metallic = 0.85
	dark.roughness = 0.45''',
     '''	dark.albedo_color = Color(0.012, 0.014, 0.016)
	dark.metallic = 0.32
	dark.roughness = 0.62'''),
    ('''	poly.albedo_color = Color(0.055, 0.057, 0.06)
	poly.roughness = 0.68
	poly.metallic = 0.08''',
     '''	poly.albedo_color = Color(0.032, 0.033, 0.036)
	poly.roughness = 0.82
	poly.metallic = 0.04'''),
    ('''	tan.albedo_color = Color(0.24, 0.21, 0.16)
	tan.roughness = 0.72
	tan.metallic = 0.05''',
     '''	tan.albedo_color = Color(0.14, 0.12, 0.085)
	tan.roughness = 0.88
	tan.metallic = 0.02'''),
    ('''	glove.albedo_color = Color(0.045, 0.048, 0.052)
	glove.roughness = 0.88''',
     '''	glove.albedo_color = Color(0.022, 0.024, 0.026)
	glove.roughness = 0.95'''),
])

patch('scripts/player/weapon_system.gd', [
    ('view_root.scale = Vector3.ONE * 0.78', 'view_root.scale = Vector3.ONE * 0.72'),
    ('var hip := Vector3(0.205, -0.205, -0.55)', 'var hip := Vector3(0.215, -0.215, -0.54)'),
    ('var sight_y: float = float(models[current]["sight"]) * 0.78', 'var sight_y: float = float(models[current]["sight"]) * 0.72'),
    ('var ads_pos := Vector3(0.0, -sight_y - 0.004, -0.40)', 'var ads_pos := Vector3(0.0, -sight_y - 0.004, -0.385)'),
])

patch('scripts/player/player.gd', [
    ('''	fill_light = OmniLight3D.new()
	fill_light.light_color = Color(0.55, 0.68, 0.95)
	fill_light.light_energy = 0.55
	fill_light.omni_range = 2.6
	fill_light.position = Vector3(0.1, 0.1, 0.3)''',
     '''	fill_light = OmniLight3D.new()
	fill_light.light_color = Color(1.0, 0.84, 0.68)
	fill_light.light_energy = 0.95
	fill_light.omni_range = 2.2
	fill_light.position = Vector3(0.24, 0.18, 0.35)'''),
])

patch('scripts/ui/hud.gd', [
    ('''	var x := w - 38.0
	var y := h - 76.0
	var wd := player.weapon.get_hud()
	var col: Color = wd["color"]
	_text(Vector2(x - 300, y - 56), String(wd["en"]), 10, Color(col.r, col.g, col.b, 0.7), font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	_text(Vector2(x - 300, y - 32), String(wd["name"]), 18, WHITE, font_bold, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	_text(Vector2(x - 300, y - 11), String(wd["type"]), 10, DIM, font_cn, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	var ammo := int(wd["ammo"])
	var reserve := int(wd["reserve"])
	_text(Vector2(x - 90, y + 46), "%02d" % ammo, 52, Color(1, 0.55, 0.25) if ammo <= int(wd["mag"]) / 5 else WHITE, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 90)
	_text(Vector2(x, y + 44), "/ %03d" % reserve, 16, DIM, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 110)''',
     '''	var x := w - 38.0
	var y := h - 88.0
	var wd := player.weapon.get_hud()
	var col: Color = wd["color"]
	_text(Vector2(x - 320, y - 58), String(wd["en"]), 10, Color(col.r, col.g, col.b, 0.7), font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 320)
	_text(Vector2(x - 320, y - 34), String(wd["name"]), 18, WHITE, font_bold, HORIZONTAL_ALIGNMENT_RIGHT, 320)
	_text(Vector2(x - 320, y - 13), String(wd["type"]), 10, DIM, font_cn, HORIZONTAL_ALIGNMENT_RIGHT, 320)
	var ammo := int(wd["ammo"])
	var reserve := int(wd["reserve"])
	_text(Vector2(x - 72, y + 48), "%02d" % ammo, 52, Color(1, 0.55, 0.25) if ammo <= int(wd["mag"]) / 5 else WHITE, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 92)
	_text(Vector2(x, y + 46), "/ %03d" % reserve, 16, DIM, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 96)'''),
    ('''		draw_rect(Rect2(x - 210, y + 58, 210, 2), Color(0.1, 0.1, 0.1, 0.8), true)
		draw_rect(Rect2(x - 210, y + 58, 210 * rp, 2), AMBER, true)
		_text(Vector2(x - 210, y + 76), "RELOADING", 9, AMBER, font_mono)''',
     '''		draw_rect(Rect2(x - 210, y + 54, 210, 2), Color(0.1, 0.1, 0.1, 0.8), true)
		draw_rect(Rect2(x - 210, y + 54, 210 * rp, 2), AMBER, true)
		_text(Vector2(x - 210, y + 70), "RELOADING", 9, AMBER, font_mono)'''),
    ('''		var sx := x - 300 + float(i) * 26.0
		var sy := y + 62''',
     '''		var sx := x - 168 + float(i) * 26.0
		var sy := y + 58'''),
    ('''func _draw_crosshair(w: float, h: float) -> void:
	var c := Vector2(w / 2.0, h / 2.0)
	var wd := player.weapon.get_hud()
	var spread: float = wd["spread"]
	var ads: float = wd["ads"]
	var gap := clampf(5.0 + spread * 4.2 + float(wd["sprint"]) * 10.0, 5.0, 32.0)
	var col := Color(0.9, 0.98, 1.0, 0.9)
	if ads > 0.55:
		draw_circle(c, 1.6, Color(1.0, 0.4, 0.3, 0.95))
		draw_arc(c, 12.0, 0, TAU, 24, Color(0.8, 0.95, 1.0, 0.25), 1.0)
	else:
		var l := 8.0
		draw_line(c + Vector2(-gap - l, 0), c + Vector2(-gap, 0), col, 1.6)
		draw_line(c + Vector2(gap, 0), c + Vector2(gap + l, 0), col, 1.6)
		draw_line(c + Vector2(0, -gap - l), c + Vector2(0, -gap), col, 1.6)
		draw_line(c + Vector2(0, gap), c + Vector2(0, gap + l), col, 1.6)
		draw_circle(c, 1.4, PINK)''',
     '''func _draw_crosshair(w: float, h: float) -> void:
	var c := Vector2(w / 2.0, h / 2.0)
	var wd := player.weapon.get_hud()
	var spread: float = wd["spread"]
	var ads: float = wd["ads"]
	var gap := clampf(5.0 + spread * 4.2 + float(wd["sprint"]) * 10.0, 5.0, 32.0)
	var col := Color(0.92, 0.99, 1.0, 0.95)
	if ads > 0.55:
		draw_circle(c, 1.8, Color(1.0, 0.4, 0.3, 0.95))
		draw_arc(c, 12.0, 0, TAU, 24, Color(0.8, 0.95, 1.0, 0.25), 1.0)
	else:
		var l := 8.0
		var shadow := Color(0, 0, 0, 0.55)
		draw_line(c + Vector2(-gap - l + 1, 1), c + Vector2(-gap + 1, 1), shadow, 2.0)
		draw_line(c + Vector2(gap + 1, 1), c + Vector2(gap + l + 1, 1), shadow, 2.0)
		draw_line(c + Vector2(1, -gap - l + 1), c + Vector2(1, -gap + 1), shadow, 2.0)
		draw_line(c + Vector2(1, gap + 1), c + Vector2(1, gap + l + 1), shadow, 2.0)
		draw_line(c + Vector2(-gap - l, 0), c + Vector2(-gap, 0), col, 2.0)
		draw_line(c + Vector2(gap, 0), c + Vector2(gap + l, 0), col, 2.0)
		draw_line(c + Vector2(0, -gap - l), c + Vector2(0, -gap), col, 2.0)
		draw_line(c + Vector2(0, gap), c + Vector2(0, gap + l), col, 2.0)
		draw_circle(c, 1.6, PINK)'''),
])

patch('scripts/shaders/wet_ground.gdshader', [
    ('''	ALBEDO = alb * tint * 0.78;
	ROUGHNESS = mix(0.17, 0.012, pud);
	METALLIC = mix(0.38, 0.62, pud);''',
     '''	ALBEDO = alb * tint * 0.6;
	ROUGHNESS = mix(0.085, 0.006, pud);
	METALLIC = mix(0.52, 0.72, pud);'''),
    ('n.xy *= mix(0.38, 0.12, pud);', 'n.xy *= mix(0.2, 0.06, pud);'),
])

patch('scripts/ui/post_fx.gd', [
    ('var droplet_amount := 1.0', 'var droplet_amount := 1.0'),
])

patch('scripts/main.gd', [
    ('post.mat.set_shader_parameter("grain_amount", 0.055 if q >= 2 else 0.035)', 'post.mat.set_shader_parameter("grain_amount", 0.028 if q >= 2 else 0.02)'),
    ('post.mat.set_shader_parameter("vignette_amount", 1.0)', 'post.mat.set_shader_parameter("vignette_amount", 1.0)'),
])

print('ok')
