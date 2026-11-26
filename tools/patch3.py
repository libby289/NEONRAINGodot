def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

patch('scripts/world/prop_kit.gd', [
    ('''func spot(pos: Vector3, look_at_pos: Vector3, color: Color, energy: float, range_m: float,
		angle: float = 45.0, shadows: bool = false) -> SpotLight3D:''',
     '''func spot(pos: Vector3, look_at_pos: Vector3, color: Color, energy: float, range_m: float,
		angle: float = 45.0, shadows: bool = false) -> SpotLight3D:'''),
    ('''	root.add_child(l)
	l.look_at_from_position(pos, look_at_pos, Vector3.UP)
	lights.append(l)
	return l''',
     '''	root.add_child(l)
	var dir := (look_at_pos - pos).normalized()
	var up := Vector3.UP
	if absf(dir.dot(Vector3.UP)) > 0.97:
		up = Vector3.FORWARD
	l.look_at_from_position(pos, look_at_pos, up)
	lights.append(l)
	return l

func light_pool(pos: Vector3, color: Color, size: float = 6.0, alpha: float = 0.16) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = mats.tex("glow.png")
	if m.albedo_texture == null:
		m.albedo_color = Color(color.r, color.g, color.b, alpha)
	else:
		m.albedo_color = Color(color.r * 1.4, color.g * 1.4, color.b * 1.4, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.018, 0)
	mi.rotation.x = -PI * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

func light_smear(pos: Vector3, color: Color, width: float = 1.6, length: float = 9.0, rot_y: float = 0.0, alpha: float = 0.2) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(width, length)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = mats.tex("glow.png")
	m.albedo_color = Color(color.r * 1.8, color.g * 1.8, color.b * 1.8, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.02, 0)
	mi.rotation = Vector3(-PI * 0.5, 0, -rot_y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)'''),
    ('''	glow(root, arm_end + Vector3(0, -0.1, 0), color, 1.6, 2.2)
	spot(arm_end + Vector3(0, -0.1, 0), arm_end + Vector3(0, -9, 0), color, 9.0, 18.0, 52.0, shadows)''',
     '''	glow(root, arm_end + Vector3(0, -0.1, 0), color, 1.6, 2.2)
	spot(arm_end + Vector3(0, -0.1, 0), arm_end + Vector3(0, -9, 0), color, 9.0, 18.0, 52.0, shadows)
	light_pool(pos + arm_dir * 1.7, color, 9.0, 0.13)'''),
    ('''	# 溢光
	var lp := pos + n * 0.5
	omni(lp, color, 2.2, 6.5, false)
	glow(holder, Vector3(0, 0, 0.1), color, size.x * 2.4, 0.9)''',
     '''	# 溢光
	var lp := pos + n * 0.5
	omni(lp, color, 2.2, 6.5, false)
	glow(holder, Vector3(0, 0, 0.1), color, size.x * 2.4, 0.9)
	if pos.y < 8.5:
		light_smear(Vector3(pos.x, 0.02, pos.z) + n * 1.2, color, size.x * 1.4, 7.0, atan2(n.x, n.z), 0.14)'''),
])

patch('scripts/world/world_builder.gd', [
    # smaller window cells / less blowout
    ('''		"tower":
			return {"wall": Color(0.085, 0.10, 0.13), "lit": 0.24, "cell": Vector2(2.8, 3.3), "energy": 2.6}
		"apartment":
			return {"wall": Color(0.15, 0.12, 0.105), "lit": 0.46, "cell": Vector2(2.2, 2.9), "energy": 1.9}
		"shop":
			return {"wall": Color(0.11, 0.12, 0.14), "lit": 0.38, "cell": Vector2(3.2, 3.6), "energy": 2.2}
		"industrial":
			return {"wall": Color(0.105, 0.11, 0.115), "lit": 0.12, "cell": Vector2(4.0, 4.2), "energy": 2.0}
		"station":
			return {"wall": Color(0.12, 0.145, 0.17), "lit": 0.5, "cell": Vector2(2.0, 3.0), "energy": 2.4}
		"market":
			return {"wall": Color(0.14, 0.115, 0.10), "lit": 0.42, "cell": Vector2(2.4, 3.0), "energy": 2.0}''',
     '''		"tower":
			return {"wall": Color(0.075, 0.09, 0.115), "lit": 0.26, "cell": Vector2(1.9, 2.6), "energy": 1.7}
		"apartment":
			return {"wall": Color(0.13, 0.105, 0.09), "lit": 0.4, "cell": Vector2(1.5, 2.1), "energy": 1.45}
		"shop":
			return {"wall": Color(0.10, 0.11, 0.13), "lit": 0.34, "cell": Vector2(2.1, 2.7), "energy": 1.6}
		"industrial":
			return {"wall": Color(0.095, 0.10, 0.105), "lit": 0.1, "cell": Vector2(3.0, 3.4), "energy": 1.5}
		"station":
			return {"wall": Color(0.105, 0.13, 0.155), "lit": 0.42, "cell": Vector2(1.6, 2.4), "energy": 1.7}
		"market":
			return {"wall": Color(0.12, 0.10, 0.09), "lit": 0.36, "cell": Vector2(1.7, 2.3), "energy": 1.5}'''),
    # call facade details
    ('''	if roof_props:
		_roof_details(rect, h, seed)''',
     '''	if roof_props:
		_roof_details(rect, h, seed)
	_facade_details(rect, h, style, seed)'''),
    # add facade details function before roof details
    ('''func _roof_details(rect: Rect2, h: float, seed: float) -> void:''',
     '''func _facade_details(rect: Rect2, h: float, style: String, seed: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(seed * 441.0) + 31
	var faces := [
		{"n": Vector3(0, 0, 1), "p": Vector3(rect.get_center().x, 0, rect.end.y), "rot": 0.0},
		{"n": Vector3(0, 0, -1), "p": Vector3(rect.get_center().x, 0, rect.position.y), "rot": PI},
		{"n": Vector3(1, 0, 0), "p": Vector3(rect.end.x, 0, rect.get_center().y), "rot": PI * 0.5},
		{"n": Vector3(-1, 0, 0), "p": Vector3(rect.position.x, 0, rect.get_center().y), "rot": -PI * 0.5},
	]
	for f in faces:
		var n: Vector3 = f["n"]
		var base: Vector3 = f["p"]
		var rot: float = f["rot"]
		var width := (rect.size.x if absf(n.z) > 0.5 else rect.size.y)
		# 空调外机
		if r.randf() < 0.8:
			for i in r.randi_range(1, 3):
				var y := r.randf_range(3.0, maxf(4.0, h - 2.0))
				var lateral := r.randf_range(-width * 0.4, width * 0.4)
				var right := n.cross(Vector3.UP).normalized()
				kit.ac_unit(base + n * 0.45 + right * lateral + Vector3(0, y, 0), rot, false)
		# 立管
		if r.randf() < 0.65:
			var right2 := n.cross(Vector3.UP).normalized()
			var pipe_pos := base + n * 0.22 + right2 * width * 0.42
			kit.cyl(root, 0.07, h * 0.85, pipe_pos + Vector3(0, h * 0.43, 0), mats.metal_dark(), Vector3.ZERO, false, 6)
		# 阳台（公寓）
		if style == "apartment" and r.randf() < 0.8:
			for i in r.randi_range(1, 2):
				var y2 := r.randf_range(4.0, maxf(5.0, h - 2.0))
				var right3 := n.cross(Vector3.UP).normalized()
				var bp := base + n * 0.55 + right3 * r.randf_range(-width * 0.3, width * 0.3) + Vector3(0, y2, 0)
				var slab := kit.box(root, Vector3(2.4, 0.12, 1.1) if absf(n.z) > 0.5 else Vector3(1.1, 0.12, 2.4), bp, mats.concrete_dark(), false, 0, false)
				for j in 3:
					var off := -1.0 + float(j)
					var rp := bp + right3 * off + Vector3(0, 0.45, 0) + n * 0.45
					kit.box(root, Vector3(0.05, 0.9, 0.05) if absf(n.z) > 0.5 else Vector3(0.05, 0.9, 0.05), rp, mats.metal_dark(), false, 0, false)
				kit.box(root, Vector3(2.4, 0.06, 0.06) if absf(n.z) > 0.5 else Vector3(0.06, 0.06, 2.4), bp + Vector3(0, 0.9, 0) + n * 0.45, mats.metal_dark(), false, 0, false)
	# 墙面霓虹腰线
	if r.randf() < 0.32:
		var face: Dictionary = faces[r.randi_range(0, 3)]
		var n2: Vector3 = face["n"]
		var p2: Vector3 = face["p"]
		var w2 := (rect.size.x if absf(n2.z) > 0.5 else rect.size.y) * 0.7
		var y3 := r.randf_range(3.2, minf(7.0, h - 2.0))
		var col := Color(0.2, 0.9, 1.0) if r.randf() < 0.5 else Color(1.0, 0.2, 0.5)
		kit.box(root, Vector3(w2, 0.06, 0.08) if absf(n2.z) > 0.5 else Vector3(0.08, 0.06, w2),
			p2 + n2 * 0.12 + Vector3(0, y3, 0), mats.neon_material(col, 3.2, 0.15), false, 0, false)
		kit.omni(p2 + n2 * 0.8 + Vector3(0, y3, 0), col, 1.2, 6.0, false)

func _roof_details(rect: Rect2, h: float, seed: float) -> void:'''),
    # plaza uplights + smears
    ('''	kit.omni(Vector3(0, 17, 0), Color(0.25, 0.85, 1.0), 4.0, 15.0, true)
	kit.glow(root, Vector3(0, 17, 0), Color(0.3, 0.9, 1.0), 6.0, 1.2)''',
     '''	kit.omni(Vector3(0, 17, 0), Color(0.25, 0.85, 1.0), 4.0, 15.0, true)
	kit.glow(root, Vector3(0, 17, 0), Color(0.3, 0.9, 1.0), 6.0, 1.2)
	kit.light_smear(Vector3(0, 0.02, 0), Color(0.25, 0.85, 1.0), 5.0, 16.0, 0.0, 0.16)
	kit.light_smear(Vector3(0, 0.02, 6.0), Color(1.0, 0.2, 0.5), 3.0, 10.0, 0.0, 0.12)
	# 楼体洗墙灯
	kit.spot(Vector3(-17, 0.4, 16), Vector3(-30, 20, 30), Color(1.0, 0.18, 0.5), 14.0, 46.0, 22.0, false)
	kit.spot(Vector3(17, 0.4, 16), Vector3(30, 20, 30), Color(0.2, 0.85, 1.0), 14.0, 46.0, 22.0, false)
	kit.spot(Vector3(-17, 0.4, -16), Vector3(-30, 20, -30), Color(0.2, 0.7, 1.0), 12.0, 46.0, 22.0, false)
	kit.spot(Vector3(17, 0.4, -16), Vector3(30, 20, -30), Color(1.0, 0.45, 0.15), 12.0, 46.0, 22.0, false)'''),
])

print('ok')
