def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

# weapon meshes on a dedicated light layer
patch('scripts/player/weapon_models.gd', [
    ('''	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _cyl''',
     '''	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1 << 19
	parent.add_child(mi)
	return mi

static func _cyl'''),
    ('''	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _hands''',
     '''	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1 << 19
	parent.add_child(mi)
	return mi

static func _hands'''),
    # textures on gun metal
    ('''	var gun := StandardMaterial3D.new()
	gun.albedo_color = Color(0.028, 0.031, 0.035)
	gun.metallic = 0.45
	gun.roughness = 0.52''',
     '''	var gun := StandardMaterial3D.new()
	gun.albedo_color = Color(0.42, 0.44, 0.48)
	gun.metallic = 0.42
	gun.roughness = 0.55
	var mt := load("res://assets/textures/metal_albedo.png")
	if mt:
		gun.albedo_texture = mt
		gun.uv1_triplanar = true
		gun.uv1_scale = Vector3(7, 7, 7)
		gun.normal_enabled = true
		gun.normal_texture = load("res://assets/textures/metal_normal.png")
		gun.normal_scale = 0.5'''),
    ('''	tan.albedo_color = Color(0.14, 0.12, 0.085)
	tan.roughness = 0.88
	tan.metallic = 0.02''',
     '''	tan.albedo_color = Color(0.28, 0.24, 0.17)
	tan.roughness = 0.82
	tan.metallic = 0.05
	var wt := load("res://assets/textures/wood_albedo.png")
	if wt:
		tan.albedo_texture = wt
		tan.uv1_triplanar = true
		tan.uv1_scale = Vector3(9, 9, 9)'''),
    # darker scope rings
    ('t.material_override = M["gun"]', 't.material_override = M["dark"]'),
])

patch('scripts/player/player.gd', [
    ('''	fill_light = OmniLight3D.new()
	fill_light.light_color = Color(1.0, 0.84, 0.68)
	fill_light.light_energy = 0.95
	fill_light.omni_range = 2.2
	fill_light.position = Vector3(0.24, 0.18, 0.35)''',
     '''	fill_light = OmniLight3D.new()
	fill_light.light_color = Color(1.0, 0.86, 0.72)
	fill_light.light_energy = 0.55
	fill_light.omni_range = 3.0
	fill_light.light_cull_mask = 1 << 19
	fill_light.position = Vector3(0.22, 0.2, 0.3)'''),
])

patch('scripts/ui/hud.gd', [
    ('''	_text(Vector2(x - 196, y + 48), "%02d" % ammo, 52, Color(1, 0.55, 0.25) if ammo <= int(wd["mag"]) / 5 else WHITE, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 92)
	_text(Vector2(x - 96, y + 46), "/ %03d" % reserve, 16, DIM, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 96)''',
     '''	_text(Vector2(x - 160, y + 48), "%02d" % ammo, 52, Color(1, 0.55, 0.25) if ammo <= int(wd["mag"]) / 5 else WHITE, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 80)
	_text(Vector2(x - 76, y + 46), "/ %03d" % reserve, 16, DIM, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 76)'''),
])

# signs a bit dimmer
patch('scripts/core/material_lib.gd', [
    ('m.set_shader_parameter("energy", energy * 0.52)', 'm.set_shader_parameter("energy", energy * 0.4)'),
])

print('ok')
