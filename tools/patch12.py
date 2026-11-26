def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

# text signs: no double-sided occlusion
patch('scripts/world/prop_kit.gd', [
    ('	l.shaded = false\n	l.double_sided = true\n	l.no_depth_test = false', '	l.shaded = false\n	l.double_sided = false\n	l.no_depth_test = false'),
    ('	l2.shaded = false\n	l2.double_sided = true\n	l2.no_depth_test = false', '	l2.shaded = false\n	l2.double_sided = false\n	l2.no_depth_test = false'),
    # smaller hands
    ('''	var rh := Node3D.new()
	rh.position = Vector3(0.015, -0.11, 0.10)
	rh.rotation = Vector3(0.28, 0.06, 0)''',
     '''	var rh := Node3D.new()
	rh.position = Vector3(0.015, -0.11, 0.10)
	rh.rotation = Vector3(0.28, 0.06, 0)
	rh.scale = Vector3.ONE * 0.78'''),
    ('''	var lh := Node3D.new()
	lh.position = Vector3(-0.005, left_y, left_z)
	lh.rotation = Vector3(0, -0.12, 0)''',
     '''	var lh := Node3D.new()
	lh.position = Vector3(-0.005, left_y, left_z)
	lh.rotation = Vector3(0, -0.12, 0)
	lh.scale = Vector3.ONE * 0.78'''),
])

patch('scripts/core/material_lib.gd', [
    ('''func container(tint: Color) -> StandardMaterial3D:''',
     '''func wet_tile() -> StandardMaterial3D:
	var m := surface("tile_albedo.png", "tile_normal.png", "tile_orm.png",
		Vector3(0.55, 0.55, 0.55), Color(0.46, 0.5, 0.55), 1.0, 0.7)
	m.roughness = 0.24
	m.metallic = 0.42
	return m

func container(tint: Color) -> StandardMaterial3D:'''),
])

patch('scripts/world/world_builder.gd', [
    ('env.fog_density = 0.019', 'env.fog_density = 0.022'),
    ('env.fog_light_color = Color(0.17, 0.23, 0.36)', 'env.fog_light_color = Color(0.19, 0.26, 0.4)'),
    ('env.fog_light_energy = 1.0', 'env.fog_light_energy = 1.1'),
    ('rim.light_energy = 0.16', 'rim.light_energy = 0.08'),
    ('disc.material_override = mats.tile()', 'disc.material_override = mats.wet_tile()'),
    ('kit.spot(Vector3(-17, 0.4, 16), Vector3(-30, 20, 30), Color(1.0, 0.18, 0.5), 7.0, 46.0, 22.0, false)', 'kit.spot(Vector3(-17, 0.4, 16), Vector3(-30, 20, 30), Color(1.0, 0.18, 0.5), 3.5, 46.0, 22.0, false)'),
    ('kit.spot(Vector3(17, 0.4, 16), Vector3(30, 20, 30), Color(0.2, 0.85, 1.0), 7.0, 46.0, 22.0, false)', 'kit.spot(Vector3(17, 0.4, 16), Vector3(30, 20, 30), Color(0.2, 0.85, 1.0), 5.5, 46.0, 22.0, false)'),
    ('''	kit.omni(Vector3(0, 17, 0), Color(0.25, 0.85, 1.0), 4.0, 15.0, true)''',
     '''	kit.omni(Vector3(0, 17, 0), Color(0.25, 0.85, 1.0), 4.0, 15.0, true)
	kit.omni(Vector3(0, 2.5, 0), Color(0.35, 0.8, 1.0), 2.4, 16.0, false)'''),
    # lit ratios a touch lower
    ('"lit": 0.2, "cell": Vector2(1.9, 2.6)', '"lit": 0.16, "cell": Vector2(1.9, 2.6)'),
    ('"lit": 0.31, "cell": Vector2(1.5, 2.1)', '"lit": 0.26, "cell": Vector2(1.5, 2.1)'),
])

patch('scripts/player/player.gd', [
    ('fill_light.light_energy = 0.65', 'fill_light.light_energy = 0.42'),
])

# bigger red dot
patch('scripts/player/weapon_models.gd', [
    ('_box(root, Vector3(0.004, 0.004, 0.002), Vector3(0, 0.113, -0.109), M["red"])', '_box(root, Vector3(0.009, 0.009, 0.003), Vector3(0, 0.113, -0.109), M["red"])'),
])

print('ok')
