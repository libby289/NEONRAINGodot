def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

# readable text signs from both sides
patch('scripts/world/prop_kit.gd', [
    ('''	l.position = Vector3(0, 0, 0.03)
	holder.add_child(l)''',
     '''	l.position = Vector3(0, 0, 0.03)
	holder.add_child(l)
	var l2 := Label3D.new()
	l2.text = text
	l2.font = l.font
	l2.font_size = font_size
	l2.pixel_size = pixel
	l2.modulate = l.modulate
	l2.outline_size = 18
	l2.outline_modulate = l.outline_modulate
	l2.shaded = false
	l2.double_sided = true
	l2.no_depth_test = false
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l2.position = Vector3(0, 0, -0.03)
	l2.rotation.y = PI
	holder.add_child(l2)'''),
    # billboards slightly dimmer
    ('''	q.material_override = mats.sign_material(tex_name, Color.WHITE, energy)
	q.position = Vector3(0, 0, 0.04)''',
     '''	q.material_override = mats.sign_material(tex_name, Color.WHITE, energy * 0.72)
	q.position = Vector3(0, 0, 0.04)'''),
])

patch('scripts/core/material_lib.gd', [
    ('m.set_shader_parameter("energy", energy * 0.4)', 'm.set_shader_parameter("energy", energy * 0.34)'),
])

# hologram dimmer
patch('scripts/shaders/hologram.gdshader', [
    ('vec3 c = holo_color.rgb * (t.rgb * 1.6 + 0.06) * scan * bands;', 'vec3 c = holo_color.rgb * (t.rgb * 1.15 + 0.04) * scan * bands;'),
    ('ALPHA = clamp((t.a * 0.75 + 0.04) * opacity * scan, 0.0, 1.0);', 'ALPHA = clamp((t.a * 0.6 + 0.03) * opacity * scan, 0.0, 1.0);'),
])

# weapon: remove sleeves / dimmer glass
patch('scripts/player/weapon_models.gd', [
    ('''	# 袖子
	var s1 := _box(root, Vector3(0.09, 0.10, 0.16), Vector3(0.03, -0.17, 0.19), M["glove"])
	s1.rotation = Vector3(0.55, 0, -0.1)
	var s2 := _box(root, Vector3(0.085, 0.095, 0.13), Vector3(-0.02, -0.12, left_z + 0.11), M["glove"])
	s2.rotation = Vector3(0.75, 0, 0.12)''',
     '''	# 袖子（压低到画面外，避免遮挡）
	var s1 := _box(root, Vector3(0.075, 0.08, 0.12), Vector3(0.04, -0.21, 0.23), M["glove"])
	s1.rotation = Vector3(0.75, 0, -0.1)
	s1.visible = false
	var s2 := _box(root, Vector3(0.07, 0.075, 0.10), Vector3(-0.02, -0.16, left_z + 0.12), M["glove"])
	s2.rotation = Vector3(0.9, 0, 0.12)
	s2.visible = false'''),
    ('''	glass.albedo_color = Color(0.18, 0.55, 0.65, 0.28)
	glass.metallic = 0.5
	glass.roughness = 0.04''',
     '''	glass.albedo_color = Color(0.055, 0.26, 0.3, 0.32)
	glass.metallic = 0.25
	glass.roughness = 0.08'''),
    ('glass.emission_energy_multiplier = 0.4', 'glass.emission_energy_multiplier = 0.15'),
    ('gun.albedo_color = Color(0.42, 0.44, 0.48)', 'gun.albedo_color = Color(0.3, 0.32, 0.36)'),
])

patch('scripts/player/player.gd', [
    ('fill_light.light_energy = 0.55', 'fill_light.light_energy = 0.28'),
])

# sky / fog / rain
patch('scripts/world/world_builder.gd', [
    ('env.fog_density = 0.015', 'env.fog_density = 0.019'),
    ('env.fog_light_color = Color(0.2, 0.27, 0.4)', 'env.fog_light_color = Color(0.17, 0.23, 0.36)'),
    ('env.fog_light_energy = 0.8', 'env.fog_light_energy = 1.0'),
    ('rain.amount = 9000', 'rain.amount = 12000'),
    ('splash.amount = 500', 'splash.amount = 700'),
    # corner blocks shopfronts
    ('add_building(Rect2(-64, -42, 34, 12), 18.0, "apartment", 62.4, true, true, 0)', 'add_building(Rect2(-64, -42, 34, 12), 18.0, "apartment", 62.4, true, true, 0)'),
    ('add_building(Rect2(30, -64, 16, 34), 34.0, "tower", 63.7, true, false, 0)', 'add_building(Rect2(30, -64, 16, 34), 34.0, "tower", 63.7, true, true, 0)'),
    ('add_building(Rect2(-64, 30, 18, 34), 24.0, "shop", 65.9, true, true, 1)', 'add_building(Rect2(-64, 30, 18, 34), 24.0, "shop", 65.9, true, true, 1)'),
    ('add_building(Rect2(30, 30, 16, 34), 28.0, "tower", 67.8, true, true, 1)', 'add_building(Rect2(30, 30, 16, 34), 28.0, "tower", 67.8, true, true, 1)'),
])

patch('scripts/shaders/sky_neon.gdshader', [
    ('vec3(0.55, 0.65, 0.9) * pow(md, 220.0) * 0.55', 'vec3(0.65, 0.75, 1.0) * pow(md, 140.0) * 1.1'),
    ('uniform float star_amount = 0.25;', 'uniform float star_amount = 0.4;'),
])

print('ok')
