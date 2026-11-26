def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

patch('scripts/world/world_builder.gd', [
    ('add_building(Rect2(30, -64, 16, 34), 34.0, "tower", 63.7, true, false, 0)', 'add_building(Rect2(30, -64, 16, 34), 34.0, "tower", 63.7, true, true, 0)'),
    # plaza floor pattern
    ('''	obstacles.append(Rect2(-3.7, -3.7, 7.4, 7.4))''',
     '''	obstacles.append(Rect2(-3.7, -3.7, 7.4, 7.4))
	# 广场铺装：圆形石台 + 放射导引线
	var disc := MeshInstance3D.new()
	var dcm := CylinderMesh.new()
	dcm.top_radius = 14.0
	dcm.bottom_radius = 14.0
	dcm.height = 0.05
	dcm.radial_segments = 64
	disc.mesh = dcm
	disc.material_override = mats.tile()
	disc.position = Vector3(0, 0.025, 0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 13.7
	ring_mesh.outer_radius = 13.82
	ring_mesh.rings = 64
	ring_mesh.ring_segments = 4
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ring_mesh
	ring_mi.material_override = mats.neon_material(Color(0.2, 0.85, 1.0), 2.0, 0.1)
	ring_mi.position = Vector3(0, 0.06, 0)
	ring_mi.rotation.x = PI * 0.5
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring_mi)
	for i in 12:
		var a := float(i) * TAU / 12.0
		var mi := kit.box(root, Vector3(0.07, 0.012, 7.0), Vector3(cos(a) * 9.5, 0.055, sin(a) * 9.5), mats.neon_material(Color(0.2, 0.85, 1.0), 1.4, 0.2), false, 0, false)
		mi.rotation.y = -a
	# 地灯
	for i in 6:
		var a2 := float(i) * TAU / 6.0 + 0.26
		kit.light_pool(Vector3(cos(a2) * 11.0, 0.02, sin(a2) * 11.0), Color(0.2, 0.8, 1.0), 4.0, 0.1)'''),
    # reposition foreground props
    ('kit.barricade(Vector3(-6.5, 0, 21.0), 0.08)', 'kit.barricade(Vector3(-5.2, 0, 10.8), 0.08)'),
    ('kit.barricade(Vector3(6.5, 0, 21.0), -0.08)', 'kit.barricade(Vector3(5.2, 0, 10.8), -0.08)'),
    ('kit.stall(Vector3(-10.5, 0, 16.5), PI * 0.5, Color(0.65, 0.1, 0.2))', 'kit.stall(Vector3(-8.2, 0, 13.2), 0.15, Color(0.65, 0.1, 0.2))'),
    ('kit.stall(Vector3(11.5, 0, 8.5), -PI * 0.5, Color(0.1, 0.35, 0.45))', 'kit.stall(Vector3(8.4, 0, 12.6), -0.1, Color(0.1, 0.35, 0.45))'),
    # extra foreground clutter + kiosk sign
    ('''	kit.stall(Vector3(8.4, 0, 12.6), -0.1, Color(0.1, 0.35, 0.45))''',
     '''	kit.stall(Vector3(8.4, 0, 12.6), -0.1, Color(0.1, 0.35, 0.45))
	kit.vending(Vector3(13.5, 0, 19.0), -PI * 0.5, Color(0.95, 0.2, 0.5))
	kit.crate(Vector3(-4.0, 0, 7.0), Vector3(1.2, 1.1, 1.2), 0.3)
	kit.crate(Vector3(4.4, 0, 7.4), Vector3(1.0, 0.9, 1.0), -0.2)
	kit.trash(Vector3(2.0, 0, 18.0))
	kit.trash(Vector3(-3.0, 0, 18.5))'''),
])

print('ok')
