def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

# right-handed sign bases (fix mirrored text/art)
patch('scripts/world/prop_kit.gd', [
    ('var right := n.cross(Vector3.UP).normalized()', 'var right := Vector3.UP.cross(n).normalized()'),
])

# hands scale
patch('scripts/player/weapon_models.gd', [
    ('''	var rh := Node3D.new()
	rh.position = Vector3(0.015, -0.11, 0.10)
	rh.rotation = Vector3(0.28, 0.06, 0)''',
     '''	var rh := Node3D.new()
	rh.position = Vector3(0.015, -0.11, 0.10)
	rh.rotation = Vector3(0.28, 0.06, 0)
	rh.scale = Vector3.ONE * 0.72'''),
    ('''	var lh := Node3D.new()
	lh.position = Vector3(-0.005, left_y, left_z)
	lh.rotation = Vector3(0, -0.12, 0)''',
     '''	var lh := Node3D.new()
	lh.position = Vector3(-0.005, left_y, left_z)
	lh.rotation = Vector3(0, -0.12, 0)
	lh.scale = Vector3.ONE * 0.72'''),
])

# atmosphere + airship + mother tower
patch('scripts/world/world_builder.gd', [
    ('env.fog_density = 0.022', 'env.fog_density = 0.02'),
    ('env.fog_light_color = Color(0.19, 0.26, 0.4)', 'env.fog_light_color = Color(0.22, 0.29, 0.44)'),
    ('env.fog_light_energy = 1.1', 'env.fog_light_energy = 1.2'),
    ('env.fog_aerial_perspective = 0.85', 'env.fog_aerial_perspective = 1.0'),
    ('env.fog_sky_affect = 0.35', 'env.fog_sky_affect = 0.45'),
    # mother tower closer/taller with holo face
    ('bm2.size = Vector3(34, 150, 34)', 'bm2.size = Vector3(38, 190, 38)'),
    ('mot.position = Vector3(0, 75, -190)', 'mot.position = Vector3(0, 95, -150)'),
    ('kit.sphere(Vector3(0, 128, -174), 4.0, mats.neon_material(Color(1.0, 0.1, 0.35), 10.0, 0.4))', 'kit.sphere(Vector3(0, 168, -130), 6.0, mats.neon_material(Color(1.0, 0.1, 0.35), 12.0, 0.4))'),
    ('kit.glow(root, Vector3(0, 128, -170), Color(1.0, 0.1, 0.35), 26.0, 0.8)', 'kit.glow(root, Vector3(0, 168, -126), Color(1.0, 0.1, 0.35), 40.0, 0.9)'),
    ('kit.holo_panel(Vector3(0, 110, -172.8), Vector3(0, 0, 1), "poster_1.png", Vector2(26.0, 46.0), Color(1.0, 0.2, 0.4))',
     'kit.holo_panel(Vector3(0, 110, -130.8), Vector3(0, 0, 1), "poster_2.png", Vector2(34.0, 60.0), Color(1.0, 0.18, 0.4))\n\t_build_airship()'),
    # add airship function
    ('''# ------------------------------------------------------------------ 雨''',
     '''func _build_airship() -> void:
	var g := Node3D.new()
	g.name = "Airship"
	g.position = Vector3(8, 52, -58)
	root.add_child(g)
	var hull := mats.metal(Color(0.12, 0.13, 0.15))
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 4.0
	sm.height = 8.0
	sm.radial_segments = 24
	sm.rings = 16
	body.mesh = sm
	body.material_override = hull
	body.scale = Vector3(1.5, 0.62, 3.4)
	g.add_child(body)
	var gondola := kit.box(g, Vector3(3.2, 1.6, 7.0), Vector3(0, -3.2, 0.5), mats.metal_dark(), false, 0, false)
	for i in 4:
		var win := kit.box(g, Vector3(0.8, 0.5, 0.04), Vector3(-1.2 + float(i) * 0.8, -3.0, 3.55), mats.emissive(Color(1.0, 0.72, 0.35), 1.2), false, 0, false)
	for s in [-1.0, 1.0]:
		kit.box(g, Vector3(0.2, 3.0, 4.0), Vector3(s * 5.2, 0, 5.5), hull, false, 0, false)
	kit.box(g, Vector3(1.0, 4.0, 4.0), Vector3(0, 3.0, 8.0), hull, false, 0, false)
	# 侧舷广告
	kit.billboard(g.position + Vector3(-6.2, 0, 0), Vector3(-1, 0, 0), "poster_3.png", Vector2(8.0, 3.2), 1.2, Color(0.2, 0.9, 1.0))
	kit.billboard(g.position + Vector3(6.2, 0, 0), Vector3(1, 0, 0), "poster_1.png", Vector2(8.0, 3.2), 1.2, Color(1.0, 0.2, 0.5))
	# 探照灯
	for s in [-1.0, 1.0]:
		kit.spot(Vector3(g.position.x + s * 2.0, g.position.y - 2.0, g.position.z), Vector3(g.position.x + s * 18.0, 0, g.position.z + 12.0), Color(0.7, 0.82, 1.0), 20.0, 70.0, 18.0, false)
		kit.light_cone(Vector3(g.position.x + s * 2.0, g.position.y - 2.0, g.position.z), Color(0.55, 0.7, 1.0), 40.0, 5.0, 0.02)
	# 航行灯
	kit.sphere(g.position + Vector3(0, 3.0, 0), 0.5, mats.neon_material(Color(1.0, 0.1, 0.1), 8.0, 0.8))
	kit.sphere(g.position + Vector3(-6.4, 0, 0), 0.35, mats.neon_material(Color(0.2, 1.0, 0.4), 6.0, 0.6))
	g.rotation.y = -0.15

# ------------------------------------------------------------------ 雨'''),
])

# minimap roads
patch('scripts/ui/hud.gd', [
    ('''	# 建筑
	var world_size := 180.0
	var k := s / world_size''',
     '''	# 道路与广场
	var world_size := 180.0
	var k := s / world_size
	draw_rect(Rect2(px + 90.0 * k - 12.0 * k, py, 24.0 * k, s), Color(0.05, 0.075, 0.095, 0.9), true)
	draw_rect(Rect2(px, py + 90.0 * k - 12.0 * k, s, 24.0 * k), Color(0.05, 0.075, 0.095, 0.9), true)
	draw_rect(Rect2(px + (90.0 - 24.0) * k, py + (90.0 - 24.0) * k, 48.0 * k, 48.0 * k), Color(0.07, 0.1, 0.12, 0.95), true)
	for gx in range(1, 6):
		draw_line(Vector2(px + float(gx) * s / 6.0, py), Vector2(px + float(gx) * s / 6.0, py + s), Color(0.15, 0.3, 0.36, 0.2), 1.0)
		draw_line(Vector2(px, py + float(gx) * s / 6.0), Vector2(px + s, py + float(gx) * s / 6.0), Color(0.15, 0.3, 0.36, 0.2), 1.0)
	# 建筑'''),
])

print('ok')
