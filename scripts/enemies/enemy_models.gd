class_name EnemyModels
extends RefCounted
## 敌机 / 猎犬 / Boss 的程序化模型。

static func _mat(c: Color, metal: float, rough: float, emis: Color = Color.BLACK, e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if e > 0.0:
		m.emission_enabled = true
		m.emission = emis
		m.emission_energy_multiplier = e
	return m

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func _cyl(parent: Node3D, r1: float, r2: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, segs: int = 14) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r1
	cm.bottom_radius = r2
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func _torus(parent: Node3D, inner: float, outer: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = 36
	tm.ring_segments = 8
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func _glow(parent: Node3D, pos: Vector3, color: Color, size: float, energy: float = 2.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = false
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)
	return mi

static func drone(kind: String) -> Dictionary:
	var root := Node3D.new()
	root.name = "Drone_" + kind
	var shell := _mat(Color(0.055, 0.06, 0.07), 0.92, 0.33)
	var shell2 := _mat(Color(0.10, 0.105, 0.12), 0.88, 0.42)
	var plate := _mat(Color(0.22, 0.19, 0.13), 0.55, 0.62)
	var ring_mat := _mat(Color(0.62, 0.66, 0.7), 1.0, 0.2)
	var eye_house := _mat(Color(0.02, 0.022, 0.025), 0.8, 0.35)
	var eye_mat := _mat(Color(0.6, 0.05, 0.02), 0.0, 0.4, Color(1.0, 0.12, 0.05), 6.0)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.44
	sm.height = 0.88
	sm.radial_segments = 24
	sm.rings = 14
	core.mesh = sm
	core.material_override = shell
	core.scale = Vector3(1.0, 0.72, 1.16)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(core)
	# 装甲
	_box(root, Vector3(0.62, 0.12, 0.76), Vector3(0, 0.22, 0.04), shell2, Vector3(0.08, 0, 0))
	_box(root, Vector3(0.56, 0.1, 0.5), Vector3(0, -0.24, 0.08), plate, Vector3(-0.08, 0, 0))
	_box(root, Vector3(0.1, 0.16, 0.62), Vector3(-0.36, 0.06, 0.05), plate, Vector3(0, 0, 0.2))
	_box(root, Vector3(0.1, 0.16, 0.62), Vector3(0.36, 0.06, 0.05), plate, Vector3(0, 0, -0.2))
	# 陀螺环
	var r1 := _torus(root, 0.62, 0.655, Vector3(0, 0.02, 0.02), ring_mat, Vector3(PI * 0.5, 0, 0))
	var r2 := _torus(root, 0.53, 0.565, Vector3(0, 0.02, 0.02), ring_mat, Vector3(0, PI * 0.5, 0))
	# 眼
	_cyl(root, 0.15, 0.19, 0.2, Vector3(0, 0.02, -0.42), eye_house, Vector3(PI * 0.5, 0, 0), 18)
	var eye := MeshInstance3D.new()
	var es := SphereMesh.new()
	es.radius = 0.105
	es.height = 0.21
	es.radial_segments = 14
	es.rings = 10
	eye.mesh = es
	eye.material_override = eye_mat
	eye.position = Vector3(0, 0.02, -0.52)
	root.add_child(eye)
	_glow(root, Vector3(0, 0.02, -0.53), Color(1.0, 0.15, 0.06), 0.85, 1.8)
	# 推进器
	for i in 3:
		var a := float(i) * TAU / 3.0
		var tp := Vector3(cos(a) * 0.34, -0.24, sin(a) * 0.34 + 0.12)
		_cyl(root, 0.085, 0.105, 0.17, tp, shell2, Vector3.ZERO, 10)
		_glow(root, tp + Vector3(0, -0.1, 0), Color(0.3, 0.65, 1.0), 0.45, 1.4)
	# 鳍
	for s in [-1.0, 1.0]:
		_box(root, Vector3(0.72, 0.03, 0.16), Vector3(0, -0.06, 0.34), plate, Vector3(0.18, 0, s * 0.5))
	# 类型差异
	var muzzle := Node3D.new()
	muzzle.position = Vector3(0, 0.02, -0.55)
	root.add_child(muzzle)
	if kind == "gunner":
		root.scale = Vector3.ONE * 1.5
		for s in [-1.0, 1.0]:
			var pod := _box(root, Vector3(0.22, 0.24, 0.5), Vector3(s * 0.52, -0.02, -0.1), shell2)
			for j in 3:
				_cyl(root, 0.035, 0.035, 0.24, Vector3(s * 0.52, -0.1 + float(j) * 0.1, -0.36), eye_house, Vector3(PI * 0.5, 0, 0), 8)
				_glow(root, Vector3(s * 0.52, -0.1 + float(j) * 0.1, -0.44), Color(1.0, 0.4, 0.1), 0.14, 1.0)
		_cyl(root, 0.05, 0.05, 0.3, Vector3(0, -0.08, -0.6), eye_house, Vector3(PI * 0.5, 0, 0), 10)
	elif kind == "sniper":
		root.scale = Vector3.ONE * 1.15
		_cyl(root, 0.028, 0.028, 0.75, Vector3(0, 0.02, -0.8), eye_house, Vector3(PI * 0.5, 0, 0), 10)
		_box(root, Vector3(0.06, 0.06, 0.2), Vector3(0, -0.1, -0.62), shell2)
		_glow(root, Vector3(0, 0.02, -1.18), Color(1.0, 0.15, 0.05), 0.25, 1.2)
		muzzle.position.z = -1.18
	elif kind == "kamikaze":
		root.scale = Vector3.ONE * 0.92
		for i in 6:
			var a := float(i) * TAU / 6.0
			var spike := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 0.09
			cm.height = 0.42
			spike.mesh = cm
			spike.material_override = _mat(Color(0.4, 0.06, 0.04), 0.6, 0.4, Color(1.0, 0.1, 0.02), 3.0)
			spike.position = Vector3(cos(a) * 0.52, sin(a) * 0.4, 0.05)
			spike.rotation = Vector3(0, 0, a + PI * 0.5)
			root.add_child(spike)
		sm.radius = 0.5
		core.material_override = _mat(Color(0.3, 0.04, 0.02), 0.4, 0.5, Color(1.0, 0.08, 0.02), 2.0)
		eye_mat.emission_energy_multiplier = 9.0
	return {
		"root": root, "eye": eye, "eye_mat": eye_mat, "ring1": r1, "ring2": r2,
		"shell_mats": [shell, shell2, plate], "muzzle": muzzle, "scale": root.scale.x
	}

static func hound() -> Dictionary:
	var root := Node3D.new()
	root.name = "Hound"
	var shell := _mat(Color(0.06, 0.065, 0.075), 0.9, 0.38)
	var shell2 := _mat(Color(0.12, 0.12, 0.13), 0.85, 0.45)
	var plate := _mat(Color(0.2, 0.17, 0.13), 0.5, 0.65)
	var eye_mat := _mat(Color(0.8, 0.05, 0.02), 0.0, 0.3, Color(1.0, 0.15, 0.05), 8.0)
	# 躯干
	_box(root, Vector3(0.95, 0.55, 1.55), Vector3(0, 0.82, 0), shell)
	_box(root, Vector3(1.02, 0.16, 1.2), Vector3(0, 1.08, 0.02), shell2)
	_box(root, Vector3(0.8, 0.12, 0.9), Vector3(0, 0.55, 0.05), plate)
	# 头
	_box(root, Vector3(0.6, 0.45, 0.62), Vector3(0, 0.92, -0.92), shell2)
	_box(root, Vector3(0.42, 0.18, 0.3), Vector3(0, 0.78, -1.24), plate)
	_cyl(root, 0.1, 0.12, 0.14, Vector3(0, 0.95, -1.25), _mat(Color(0.02, 0.02, 0.02), 0.8, 0.3), Vector3(PI * 0.5, 0, 0), 10)
	var eye := MeshInstance3D.new()
	var es := SphereMesh.new()
	es.radius = 0.075
	es.height = 0.15
	es.radial_segments = 12
	es.rings = 8
	eye.mesh = es
	eye.material_override = eye_mat
	eye.position = Vector3(0, 0.95, -1.31)
	root.add_child(eye)
	_glow(root, Vector3(0, 0.95, -1.32), Color(1.0, 0.15, 0.05), 0.5, 1.8)
	# 背鳍
	for i in 3:
		_box(root, Vector3(0.06, 0.22, 0.26), Vector3(0, 1.2, 0.35 - float(i) * 0.32), plate, Vector3(0.2, 0, 0))
	# 天线
	_cyl(root, 0.015, 0.015, 0.7, Vector3(0.2, 1.45, 0.55), _mat(Color(0.1, 0.1, 0.1), 0.8, 0.4), Vector3.ZERO, 4)
	_glow(root, Vector3(0.2, 1.8, 0.55), Color(1.0, 0.2, 0.1), 0.2, 1.0)
	# 四条腿
	var legs: Array[Node3D] = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var hip := Node3D.new()
			hip.position = Vector3(sx * 0.52, 0.78, sz * 0.5)
			root.add_child(hip)
			var upper := _cyl(hip, 0.075, 0.06, 0.62, Vector3(0, -0.28, 0), shell2, Vector3(0.28 * sz, 0, -0.18 * sx), 8)
			var knee := Node3D.new()
			knee.position = Vector3(sx * 0.02, -0.58, sz * 0.12)
			hip.add_child(knee)
			var lower := _cyl(knee, 0.05, 0.035, 0.6, Vector3(0, -0.26, 0), shell, Vector3(-0.2 * sz, 0, 0.12 * sx), 8)
			_box(knee, Vector3(0.16, 0.1, 0.26), Vector3(0, -0.55, -0.04), plate)
			legs.append(hip)
	# 尾部
	_cyl(root, 0.06, 0.02, 0.8, Vector3(0, 0.95, 0.95), plate, Vector3(1.2, 0, 0), 6)
	return {
		"root": root, "eye": eye, "eye_mat": eye_mat, "legs": legs,
		"shell_mats": [shell, shell2, plate], "scale": 1.0
	}

static func boss() -> Dictionary:
	var root := Node3D.new()
	root.name = "Boss"
	var shell := _mat(Color(0.09, 0.09, 0.105), 0.62, 0.42, Color(0.35, 0.03, 0.02), 0.35)
	var shell2 := _mat(Color(0.14, 0.14, 0.16), 0.6, 0.46)
	var plate := _mat(Color(0.26, 0.22, 0.15), 0.6, 0.55)
	var ring_mat := _mat(Color(0.7, 0.74, 0.78), 1.0, 0.15)
	var eye_mat := _mat(Color(0.6, 0.02, 0.01), 0.0, 0.25, Color(1.0, 0.08, 0.03), 9.0)
	# 核心
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.35
	sm.height = 2.7
	sm.radial_segments = 32
	sm.rings = 20
	core.mesh = sm
	core.material_override = shell
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(core)
	# 装甲瓣
	for i in 4:
		var a := float(i) * PI * 0.5 + 0.78
		var p := Vector3(cos(a) * 1.25, 0.15, sin(a) * 1.25)
		var arm := _box(root, Vector3(1.8, 0.22, 0.55), p, plate, Vector3(0, -a, 0.35))
	# 红色警示灯带
	var warn := _mat(Color(0.45, 0.02, 0.01), 0.2, 0.5, Color(1.0, 0.08, 0.03), 5.0)
	for i in 8:
		var wa := float(i) * TAU / 8.0
		_box(root, Vector3(0.12, 0.12, 0.5), Vector3(cos(wa) * 1.6, sin(wa) * 0.9, sin(wa) * 1.1), warn, Vector3(wa, 0, 0))
		_glow(root, Vector3(cos(wa) * 1.7, sin(wa) * 0.95, sin(wa) * 1.15), Color(1.0, 0.12, 0.05), 0.5, 1.2)
	# 环
	var r1 := _torus(root, 1.9, 1.98, Vector3(0, 0, 0), ring_mat, Vector3(PI * 0.5, 0, 0))
	var r2 := _torus(root, 1.65, 1.73, Vector3(0, 0, 0), ring_mat, Vector3(0, PI * 0.5, 0))
	var r3 := _torus(root, 2.2, 2.26, Vector3(0, 0, 0), ring_mat, Vector3(0.6, 0.3, 0.0))
	# 眼
	_cyl(root, 0.52, 0.72, 0.5, Vector3(0, 0.05, -1.25), _mat(Color(0.02, 0.02, 0.025), 0.85, 0.3), Vector3(PI * 0.5, 0, 0), 24)
	var eye := MeshInstance3D.new()
	var es := SphereMesh.new()
	es.radius = 0.48
	es.height = 0.96
	es.radial_segments = 20
	es.rings = 14
	eye.mesh = es
	eye.material_override = eye_mat
	eye.position = Vector3(0, 0.05, -1.55)
	root.add_child(eye)
	_glow(root, Vector3(0, 0.05, -1.62), Color(1.0, 0.12, 0.04), 4.2, 2.8)
	# 推进器
	for i in 6:
		var a := float(i) * TAU / 6.0
		var tp := Vector3(cos(a) * 1.15, -0.85, sin(a) * 1.15)
		_cyl(root, 0.22, 0.28, 0.5, tp, shell2, Vector3.ZERO, 12)
		_glow(root, tp + Vector3(0, -0.3, 0), Color(0.3, 0.7, 1.0), 1.0, 1.6)
	# 导弹巢
	for s in [-1.0, 1.0]:
		var pod := _box(root, Vector3(0.6, 0.55, 1.4), Vector3(s * 1.5, 0.1, 0.4), shell2)
		for j in 4:
			_cyl(root, 0.09, 0.09, 0.3, Vector3(s * 1.5, -0.1 + float(j) * 0.18, -0.32), _mat(Color(0.02, 0.02, 0.02), 0.8, 0.4), Vector3(PI * 0.5, 0, 0), 8)
			_glow(root, Vector3(s * 1.5, -0.1 + float(j) * 0.18, -0.44), Color(1.0, 0.4, 0.1), 0.18, 1.2)
	# 顶部天线
	_cyl(root, 0.04, 0.015, 2.0, Vector3(0, 2.4, 0.2), ring_mat, Vector3.ZERO, 6)
	_glow(root, Vector3(0, 3.4, 0.2), Color(1.0, 0.1, 0.1), 0.4, 2.0)
	root.scale = Vector3.ONE * 1.55
	return {
		"root": root, "eye": eye, "eye_mat": eye_mat, "ring1": r1, "ring2": r2, "ring3": r3,
		"shell_mats": [shell, shell2, plate], "scale": 1.55
	}
