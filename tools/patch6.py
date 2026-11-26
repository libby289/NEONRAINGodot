def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

# --- ground surface: smoother, darker, wetter
patch('scripts/shaders/wet_ground.gdshader', [
    ('''	vec3 alb2 = texture(albedo_tex, uv * 0.23 + 0.371).rgb;
	alb = mix(alb, alb2, 0.32);''',
     '''	vec3 alb2 = texture(albedo_tex, uv * 0.23 + 0.371).rgb;
	alb = mix(alb, alb2, 0.32);
	alb = mix(alb, vec3(0.055, 0.058, 0.066), 0.42);'''),
    ('n.xy *= mix(0.2, 0.06, pud);', 'n.xy *= mix(0.12, 0.04, pud);'),
])

# --- environment: fog, exposure, rim light, sky brightness
patch('scripts/world/world_builder.gd', [
    ('env.tonemap_exposure = 1.05', 'env.tonemap_exposure = 1.12'),
    ('env.ambient_light_energy = 0.5', 'env.ambient_light_energy = 0.43'),
    ('''	env.fog_density = 0.011
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.25''',
     '''	env.fog_density = 0.015
	env.fog_aerial_perspective = 0.85
	env.fog_sky_affect = 0.35'''),
    ('env.fog_light_color = Color(0.26, 0.34, 0.5)', 'env.fog_light_color = Color(0.2, 0.27, 0.4)'),
    ('env.fog_light_energy = 0.55', 'env.fog_light_energy = 0.8'),
    ('moon.light_energy = 0.34', 'moon.light_energy = 0.46'),
    ('''	root.add_child(moon)
	lights.append(moon)''',
     '''	root.add_child(moon)
	lights.append(moon)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18.0, -42.0, 0.0)
	rim.light_color = Color(1.0, 0.34, 0.5)
	rim.light_energy = 0.16
	rim.light_specular = 0.4
	rim.shadow_enabled = false
	root.add_child(rim)'''),
])

patch('scripts/shaders/sky_neon.gdshader', [
    ('uniform vec3 zenith_color : source_color = vec3(0.012, 0.018, 0.038);', 'uniform vec3 zenith_color : source_color = vec3(0.022, 0.03, 0.06);'),
    ('uniform vec3 horizon_color : source_color = vec3(0.16, 0.10, 0.15);', 'uniform vec3 horizon_color : source_color = vec3(0.13, 0.10, 0.16);'),
    ('uniform vec3 cloud_dark : source_color = vec3(0.035, 0.045, 0.065);', 'uniform vec3 cloud_dark : source_color = vec3(0.03, 0.04, 0.062);'),
    ('uniform vec3 cloud_lit : source_color = vec3(0.22, 0.17, 0.22);', 'uniform vec3 cloud_lit : source_color = vec3(0.19, 0.16, 0.23);'),
    ('''	col += glow * 0.12;
	COLOR = col;''',
     '''	col += glow * 0.12;
	// 云层后透出的月亮
	vec3 moon_dir = normalize(vec3(-0.35, 0.32, -0.88));
	float md = max(dot(d, moon_dir), 0.0);
	col += vec3(0.55, 0.65, 0.9) * pow(md, 220.0) * 0.55 * (1.0 - clouds * 0.7);
	col += vec3(0.2, 0.28, 0.45) * pow(md, 12.0) * 0.1;
	COLOR = col;'''),
])

# --- obelisk hologram orientation and rings lower
patch('scripts/world/world_builder.gd', [
    ('kit.holo_panel(Vector3(0, 9.0, -1.3), Vector3(0, 0, -1), "poster_1.png", Vector2(5.0, 9.0), Color(1.0, 0.3, 0.6))',
     'kit.holo_panel(Vector3(0, 7.4, 1.3), Vector3(0, 0, 1), "poster_1.png", Vector2(5.2, 9.2), Color(1.0, 0.3, 0.6))'),
    ('tmi.position = Vector3(0, 18.0 + float(i) * 1.2, 0)', 'tmi.position = Vector3(0, 11.5 + float(i) * 1.1, 0)'),
])

# --- weapon smaller/lower
patch('scripts/player/weapon_system.gd', [
    ('view_root.scale = Vector3.ONE * 0.72', 'view_root.scale = Vector3.ONE * 0.64'),
    ('var hip := Vector3(0.215, -0.215, -0.54)', 'var hip := Vector3(0.2, -0.235, -0.58)'),
    ('var sight_y: float = float(models[current]["sight"]) * 0.72', 'var sight_y: float = float(models[current]["sight"]) * 0.64'),
    ('var ads_pos := Vector3(0.0, -sight_y - 0.004, -0.385)', 'var ads_pos := Vector3(0.0, -sight_y - 0.004, -0.42)'),
])

# --- HUD ammo layout, slots, crosshair objective marker
patch('scripts/ui/hud.gd', [
    ('''	_text(Vector2(x - 92, y + 48), "%02d" % ammo, 52, Color(1, 0.55, 0.25) if ammo <= int(wd["mag"]) / 5 else WHITE, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 92)
	_text(Vector2(x - 96, y + 46), "/ %03d" % reserve, 16, DIM, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 96)''',
     '''	_text(Vector2(x - 196, y + 48), "%02d" % ammo, 52, Color(1, 0.55, 0.25) if ammo <= int(wd["mag"]) / 5 else WHITE, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 92)
	_text(Vector2(x - 96, y + 46), "/ %03d" % reserve, 16, DIM, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 96)'''),
    ('''		var sy := y + 58''', '''		var sy := y + 54'''),
    ('''	_draw_killfeed(w, h)''', '''	_draw_markers(w, h)
	_draw_killfeed(w, h)'''),
    ('''func _draw_damage(w: float, h: float) -> void:''',
     '''func _draw_markers(w: float, h: float) -> void:
	if player == null:
		return
	var cam := player.cam
	var marks: Array[Dictionary] = []
	if director.jammer != null and is_instance_valid(director.jammer):
		marks.append({"pos": director.jammer.global_position + Vector3(0, 7.0, 0), "label": "干扰塔", "color": Color(1.0, 0.45, 0.15)})
	if director.boss != null and is_instance_valid(director.boss):
		marks.append({"pos": director.boss.global_position, "label": "WARDEN", "color": Color(1.0, 0.25, 0.25)})
	for m in marks:
		var wp: Vector3 = m["pos"]
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		var d := player.global_position.distance_to(wp)
		var c: Color = m["color"]
		var s := 7.0
		var pts := PackedVector2Array([sp + Vector2(0, -s), sp + Vector2(s, 0), sp + Vector2(0, s), sp + Vector2(-s, 0)])
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color(c.r, c.g, c.b, 0.85), 1.5)
		_text(sp + Vector2(12, 4), "%s  %dm" % [String(m["label"]), int(d)], 10, c, font_mono)

func _draw_damage(w: float, h: float) -> void:'''),
])

print('ok')
