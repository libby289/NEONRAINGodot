def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

patch('scripts/shaders/sign.gdshader', [
    ('''	ALBEDO = c;
	EMISSION = c;
	ALPHA = t.a;''',
     '''	ALBEDO = c;
	ALPHA = t.a;'''),
])

patch('scripts/shaders/neon.gdshader', [
    ('''	vec3 c = neon_color * energy * f;
	ALBEDO = c;
	EMISSION = c;''',
     '''	vec3 c = neon_color * energy * f;
	ALBEDO = c;'''),
])

patch('scripts/core/material_lib.gd', [
    ('''	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("energy", energy)
	return m''',
     '''	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("energy", energy * 0.52)
	return m'''),
    ('''	m.set_shader_parameter("neon_color", color)
	m.set_shader_parameter("energy", energy)''',
     '''	m.set_shader_parameter("neon_color", color)
	m.set_shader_parameter("energy", energy * 0.68)'''),
])

patch('scripts/world/world_builder.gd', [
    ('''	env.glow_intensity = 1.15
	env.glow_strength = 1.0
	env.glow_bloom = 0.22
	env.glow_hdr_threshold = 0.9''',
     '''	env.glow_intensity = 0.92
	env.glow_strength = 0.95
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 1.08'''),
    ('''	env.set("glow_levels/2", 0.6)
	env.set("glow_levels/3", 0.85)
	env.set("glow_levels/4", 0.7)
	env.set("glow_levels/5", 0.45)''',
     '''	env.set("glow_levels/2", 0.45)
	env.set("glow_levels/3", 0.62)
	env.set("glow_levels/4", 0.45)
	env.set("glow_levels/5", 0.25)'''),
    ('kit.spot(Vector3(-17, 0.4, 16), Vector3(-30, 20, 30), Color(1.0, 0.18, 0.5), 14.0, 46.0, 22.0, false)', 'kit.spot(Vector3(-17, 0.4, 16), Vector3(-30, 20, 30), Color(1.0, 0.18, 0.5), 7.0, 46.0, 22.0, false)'),
    ('kit.spot(Vector3(17, 0.4, 16), Vector3(30, 20, 30), Color(0.2, 0.85, 1.0), 14.0, 46.0, 22.0, false)', 'kit.spot(Vector3(17, 0.4, 16), Vector3(30, 20, 30), Color(0.2, 0.85, 1.0), 7.0, 46.0, 22.0, false)'),
    ('kit.spot(Vector3(-17, 0.4, -16), Vector3(-30, 20, -30), Color(0.2, 0.7, 1.0), 12.0, 46.0, 22.0, false)', 'kit.spot(Vector3(-17, 0.4, -16), Vector3(-30, 20, -30), Color(0.2, 0.7, 1.0), 6.0, 46.0, 22.0, false)'),
    ('kit.spot(Vector3(17, 0.4, -16), Vector3(30, 20, -30), Color(1.0, 0.45, 0.15), 12.0, 46.0, 22.0, false)', 'kit.spot(Vector3(17, 0.4, -16), Vector3(30, 20, -30), Color(1.0, 0.45, 0.15), 6.0, 46.0, 22.0, false)'),
    # lit ratios
    ('"lit": 0.26, "cell": Vector2(1.9, 2.6)', '"lit": 0.2, "cell": Vector2(1.9, 2.6)'),
    ('"lit": 0.4, "cell": Vector2(1.5, 2.1)', '"lit": 0.31, "cell": Vector2(1.5, 2.1)'),
    ('"lit": 0.34, "cell": Vector2(2.1, 2.7)', '"lit": 0.27, "cell": Vector2(2.1, 2.7)'),
    ('"lit": 0.42, "cell": Vector2(1.6, 2.4)', '"lit": 0.33, "cell": Vector2(1.6, 2.4)'),
    ('"lit": 0.36, "cell": Vector2(1.7, 2.3)', '"lit": 0.29, "cell": Vector2(1.7, 2.3)'),
])

patch('scripts/enemies/projectile.gd', [
    ('qm.size = Vector2(radius * 7.0, radius * 7.0)', 'qm.size = Vector2(radius * 3.4, radius * 3.4)'),
    ('bm.size = Vector3(radius * 1.5, radius * 1.5, 0.9)', 'bm.size = Vector3(radius * 1.2, radius * 1.2, 0.75)'),
])

patch('scripts/main.gd', [
    ('post.damage = clampf(player.hurt_flash * 0.85, 0.0, 1.0)', 'post.damage = clampf(player.hurt_flash * 0.55, 0.0, 1.0)'),
])

patch('scripts/ui/hud.gd', [
    ('''	_text(Vector2(x - 72, y + 48), "%02d" % ammo, 52, Color(1, 0.55, 0.25) if ammo <= int(wd["mag"]) / 5 else WHITE, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 92)
	_text(Vector2(x, y + 46), "/ %03d" % reserve, 16, DIM, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 96)''',
     '''	_text(Vector2(x - 92, y + 48), "%02d" % ammo, 52, Color(1, 0.55, 0.25) if ammo <= int(wd["mag"]) / 5 else WHITE, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 92)
	_text(Vector2(x - 96, y + 46), "/ %03d" % reserve, 16, DIM, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 96)'''),
    ('''	_text(Vector2(x + bw, y + 52), "%d%%" % int(pct * 100), 9, Color(1.0, 0.6, 0.5), font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 60)''',
     '''	_text(Vector2(x + bw - 60, y + 52), "%d%%" % int(pct * 100), 9, Color(1.0, 0.6, 0.5), font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 60)'''),
])

print('ok')
