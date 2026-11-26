def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

patch('scripts/enemies/hound.gd', [
    ('var player: Player\nvar fx: FX', 'var kind := "hound"\nvar player: Player\nvar fx: FX'),
])

patch('scripts/player/weapon_models.gd', [
    ('	lh.visible = false', '	lh.visible = false\n	rh.visible = false'),
])

patch('scripts/player/player.gd', [
    ('fill_light.light_energy = 0.42', 'fill_light.light_energy = 0.16'),
])

patch('scripts/world/world_builder.gd', [
    # remove south kiosk (close behind spawn)
    ('\t_kiosk(Vector3(10.0, 0, 24.5), Vector3(0, 0, -1), Color(0.4, 1.0, 0.6), "数据黑市")\n', ''),
    # smaller lanterns
    ('kit.sphere(lp, 0.24, mats.emissive(col, 2.6))', 'kit.sphere(lp, 0.16, mats.emissive(col, 2.2))'),
    ('kit.glow(root, lp, col, 1.4, 0.55)', 'kit.glow(root, lp, col, 0.55, 0.3)'),
    ('for k in 5:', 'for k in 3:'),
    # less mirror-bright disc
    ('m.roughness = 0.24\n\tm.metallic = 0.42', 'm.roughness = 0.4\n\tm.metallic = 0.24'),
])

patch('scripts/enemies/enemy_models.gd', [
    ('''	var shell := _mat(Color(0.05, 0.055, 0.065), 0.95, 0.3)
	var shell2 := _mat(Color(0.09, 0.095, 0.11), 0.9, 0.4)''',
     '''	var shell := _mat(Color(0.09, 0.09, 0.105), 0.62, 0.42, Color(0.35, 0.03, 0.02), 0.35)
	var shell2 := _mat(Color(0.14, 0.14, 0.16), 0.6, 0.46)'''),
    # red strips on boss armor
    ('''	# 环
	var r1 := _torus(root, 1.9, 1.98, Vector3(0, 0, 0), ring_mat, Vector3(PI * 0.5, 0, 0))''',
     '''	# 红色警示灯带
	var warn := _mat(Color(0.45, 0.02, 0.01), 0.2, 0.5, Color(1.0, 0.08, 0.03), 5.0)
	for i in 8:
		var wa := float(i) * TAU / 8.0
		_box(root, Vector3(0.12, 0.12, 0.5), Vector3(cos(wa) * 1.6, sin(wa) * 0.9, sin(wa) * 1.1), warn, Vector3(wa, 0, 0))
		_glow(root, Vector3(cos(wa) * 1.7, sin(wa) * 0.95, sin(wa) * 1.15), Color(1.0, 0.12, 0.05), 0.5, 1.2)
	# 环
	var r1 := _torus(root, 1.9, 1.98, Vector3(0, 0, 0), ring_mat, Vector3(PI * 0.5, 0, 0))'''),
    # bigger eye
    ('es.radius = 0.34\n\tes.height = 0.68', 'es.radius = 0.48\n\tes.height = 0.96'),
    ('eye.position = Vector3(0, 0.05, -1.5)', 'eye.position = Vector3(0, 0.05, -1.55)'),
    ('_glow(root, Vector3(0, 0.05, -1.56), Color(1.0, 0.1, 0.04), 2.6, 2.4)', '_glow(root, Vector3(0, 0.05, -1.62), Color(1.0, 0.12, 0.04), 4.2, 2.8)'),
])

patch('scripts/enemies/boss.gd', [
    ('''	_build_beam()
	Audio.sfx_at("sfx_boss_roar", global_position, 4.0, 0.85, 120.0)''',
     '''	_build_beam()
	var core_light := OmniLight3D.new()
	core_light.light_color = Color(1.0, 0.12, 0.06)
	core_light.light_energy = 10.0
	core_light.omni_range = 22.0
	core_light.shadow_enabled = false
	core_light.position = Vector3(0, 0, -1.0)
	add_child(core_light)
	var back_light := OmniLight3D.new()
	back_light.light_color = Color(0.2, 0.7, 1.0)
	back_light.light_energy = 5.0
	back_light.omni_range = 16.0
	back_light.shadow_enabled = false
	back_light.position = Vector3(0, 0, 1.5)
	add_child(back_light)
	if player:
		look_at(player.global_position + Vector3(0, 1.0, 0), Vector3.UP)
	Audio.sfx_at("sfx_boss_roar", global_position, 4.0, 0.85, 120.0)'''),
])

print('ok')
