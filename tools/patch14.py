def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

patch('scripts/player/weapon_models.gd', [
    ('	rh.scale = Vector3.ONE * 0.72', '	rh.scale = Vector3.ONE * 0.62'),
    ('''	lh.rotation = Vector3(0, -0.12, 0)
	lh.scale = Vector3.ONE * 0.72''',
     '''	lh.rotation = Vector3(0, -0.12, 0)
	lh.scale = Vector3.ONE * 0.62
	lh.visible = false'''),
])

patch('scripts/world/world_builder.gd', [
    # balanced plaza lights
    ('kit.spot(Vector3(-17, 0.4, 16), Vector3(-30, 20, 30), Color(1.0, 0.18, 0.5), 3.5, 46.0, 22.0, false)', 'kit.spot(Vector3(-17, 0.4, 16), Vector3(-30, 20, 30), Color(0.18, 0.82, 1.0), 4.5, 46.0, 22.0, false)'),
    ('kit.spot(Vector3(17, 0.4, 16), Vector3(30, 20, 30), Color(0.2, 0.85, 1.0), 5.5, 46.0, 22.0, false)', 'kit.spot(Vector3(17, 0.4, 16), Vector3(30, 20, 30), Color(1.0, 0.48, 0.16), 5.0, 46.0, 22.0, false)'),
    ('kit.spot(Vector3(-17, 0.4, -16), Vector3(-30, 20, -30), Color(0.2, 0.7, 1.0), 6.0, 46.0, 22.0, false)', 'kit.spot(Vector3(-17, 0.4, -16), Vector3(-30, 20, -30), Color(0.2, 0.55, 1.0), 5.0, 46.0, 22.0, false)'),
    # fog lighter
    ('env.fog_density = 0.02', 'env.fog_density = 0.018'),
    ('env.fog_light_color = Color(0.22, 0.29, 0.44)', 'env.fog_light_color = Color(0.27, 0.34, 0.5)'),
    ('env.fog_light_energy = 1.2', 'env.fog_light_energy = 1.35'),
    # kiosks + lantern cables
    ('''	# 广场四周的招牌与霓虹''',
     '''	# 街角小店
	_kiosk(Vector3(-24.5, 0, -5.0), Vector3(1, 0, 0), Color(1.0, 0.5, 0.2), "夜  食")
	_kiosk(Vector3(24.5, 0, 5.0), Vector3(-1, 0, 0), Color(0.2, 0.85, 1.0), "义体维修")
	_kiosk(Vector3(-10.0, 0, -24.5), Vector3(0, 0, 1), Color(1.0, 0.25, 0.55), "当  铺")
	_kiosk(Vector3(10.0, 0, 24.5), Vector3(0, 0, -1), Color(0.4, 1.0, 0.6), "数据黑市")
	# 头顶电缆与灯笼
	for i in 3:
		var z := -9.0 + float(i) * 9.0
		var p0 := Vector3(-26.0, 9.0 + float(i) * 0.6, z)
		var p1 := Vector3(26.0, 9.4 + float(i) * 0.4, z + 5.0)
		kit.cable(p0, p1, 1.6, 0.03)
		for k in 5:
			var t := 0.18 + float(k) * 0.16
			var lp := p0.lerp(p1, t)
			lp.y -= sin(t * PI) * 1.6 + 0.5
			var col := Color(1.0, 0.4, 0.15) if (k + i) % 2 == 0 else Color(1.0, 0.2, 0.5)
			kit.sphere(lp, 0.24, mats.emissive(col, 2.6))
			kit.glow(root, lp, col, 1.4, 0.55)
		if i == 1:
			kit.omni(Vector3(0, 8.0, z), Color(1.0, 0.4, 0.2), 2.4, 12.0, false)

	# 广场四周的招牌与霓虹'''),
    # kiosk function
    ('''# ------------------------------------------------------------------ 北 · 霓虹市场''',
     '''func _kiosk(pos: Vector3, normal: Vector3, color: Color, text: String) -> void:
	var n := normal.normalized()
	var right := Vector3.UP.cross(n).normalized()
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(right, Vector3.UP, n), pos)
	root.add_child(holder)
	var metal := mats.metal(Color(0.12, 0.13, 0.15))
	# 主体（局部 +Z 为店面朝向）
	box_static(holder, Vector3(5.6, 3.2, 2.6), Vector3(0, 1.6, -1.3), metal)
	# 玻璃与门
	var glass := mats.emissive(color, 1.05)
	kit.box(holder, Vector3(4.6, 1.9, 0.06), Vector3(-0.2, 1.35, 0.02), glass, false, 0, false)
	kit.box(holder, Vector3(1.2, 2.1, 0.08), Vector3(1.7, 1.15, 0.04), mats.metal_dark(), false, 0, false)
	# 门框/窗棂
	for i in 4:
		kit.box(holder, Vector3(0.07, 2.0, 0.07), Vector3(-2.0 + float(i) * 1.15, 1.35, 0.06), mats.metal_dark(), false, 0, false)
	# 雨棚
	var aw := kit.box(holder, Vector3(5.2, 0.08, 1.3), Vector3(0, 2.95, 0.6), mats.plastic(Color(0.18, 0.06, 0.08)), false, 0, false)
	aw.rotation.x = 0.12
	# 招牌
	kit.text_sign(pos + n * 0.12 + Vector3(0, 3.9, 0), n, text, color, 110, 0.014)
	kit.omni(pos + Vector3(0, 2.4, 0) + n * 1.0, color, 3.2, 9.0, false)
	kit.light_smear(pos + n * 1.6 + Vector3(0, 0.02, 0), color, 3.0, 11.0, atan2(n.x, n.z), 0.15)
	kit.light_cone(pos + n * 0.6 + Vector3(0, 3.0, 0), color, 6.0, 1.2, 0.04)
	obstacles.append(Rect2(pos.x - 3.2, pos.z - 1.8, 6.4, 3.6))

func box_static(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	parent.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)

# ------------------------------------------------------------------ 北 · 霓虹市场'''),
])

patch('scripts/shaders/sky_neon.gdshader', [
    ('uniform vec3 zenith_color : source_color = vec3(0.022, 0.03, 0.06);', 'uniform vec3 zenith_color : source_color = vec3(0.045, 0.058, 0.1);'),
    ('uniform vec3 horizon_color : source_color = vec3(0.13, 0.10, 0.16);', 'uniform vec3 horizon_color : source_color = vec3(0.17, 0.14, 0.2);'),
    ('uniform vec3 cloud_lit : source_color = vec3(0.19, 0.16, 0.23);', 'uniform vec3 cloud_lit : source_color = vec3(0.28, 0.25, 0.34);'),
    ('float clouds = smoothstep(0.42, 0.78, n * 0.72 + n2 * 0.28);', 'float clouds = smoothstep(0.34, 0.72, n * 0.72 + n2 * 0.28);'),
])

print('ok')
