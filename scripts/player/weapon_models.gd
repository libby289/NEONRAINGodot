class_name WeaponModels
extends RefCounted
## 四把武器的第一人称模型（全部由基础几何拼装，含手套与瞄具）。

static func build(id: String) -> Dictionary:
	match id:
		"smg":
			return _build_smg()
		"shotgun":
			return _build_shotgun()
		"rail":
			return _build_rail()
		_:
			return _build_rifle()

static func _mats() -> Dictionary:
	var M := {}
	var gun := StandardMaterial3D.new()
	gun.albedo_color = Color(0.42, 0.45, 0.5)
	gun.metallic = 0.4
	gun.roughness = 0.56
	var mt := load("res://assets/textures/metal_albedo.png")
	if mt:
		gun.albedo_texture = mt
		gun.uv1_triplanar = true
		gun.uv1_scale = Vector3(2.6, 2.6, 2.6)
		gun.normal_enabled = true
		gun.normal_texture = load("res://assets/textures/metal_normal.png")
		gun.normal_scale = 0.45
	M["gun"] = gun
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.012, 0.014, 0.016)
	dark.metallic = 0.32
	dark.roughness = 0.62
	M["dark"] = dark
	var poly := StandardMaterial3D.new()
	poly.albedo_color = Color(0.032, 0.033, 0.036)
	poly.roughness = 0.82
	poly.metallic = 0.04
	M["poly"] = poly
	var tan := StandardMaterial3D.new()
	tan.albedo_color = Color(0.28, 0.24, 0.17)
	tan.roughness = 0.82
	tan.metallic = 0.05
	var wt := load("res://assets/textures/wood_albedo.png")
	if wt:
		tan.albedo_texture = wt
		tan.uv1_triplanar = true
		tan.uv1_scale = Vector3(6, 6, 6)
	M["tan"] = tan
	var glove := StandardMaterial3D.new()
	glove.albedo_color = Color(0.022, 0.024, 0.026)
	glove.roughness = 0.95
	M["glove"] = glove
	var pad := StandardMaterial3D.new()
	pad.albedo_color = Color(0.085, 0.09, 0.10)
	pad.roughness = 0.62
	pad.metallic = 0.15
	M["pad"] = pad
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.055, 0.26, 0.3, 0.32)
	glass.metallic = 0.25
	glass.roughness = 0.08
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.emission_enabled = true
	glass.emission = Color(0.15, 0.6, 0.75)
	glass.emission_energy_multiplier = 0.15
	M["glass"] = glass
	M["red"] = _emissive(Color(1.0, 0.12, 0.06), 6.0)
	M["cyan"] = _emissive(Color(0.2, 0.9, 1.0), 4.0)
	M["amber"] = _emissive(Color(1.0, 0.55, 0.15), 3.0)
	return M

static func _emissive(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c * 0.5
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3(PI * 0.5, 0, 0), segs: int = 14) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _hands(root: Node3D, M: Dictionary, left_z: float, left_y: float) -> void:
	# 右手握把
	var rh := Node3D.new()
	rh.position = Vector3(0.015, -0.11, 0.10)
	rh.rotation = Vector3(0.28, 0.06, 0)
	rh.scale = Vector3.ONE * 0.62
	root.add_child(rh)
	_box(rh, Vector3(0.062, 0.08, 0.095), Vector3.ZERO, M["glove"])
	for i in 4:
		_box(rh, Vector3(0.014, 0.055, 0.028), Vector3(-0.024 + float(i) * 0.016, 0.012, -0.055), M["glove"], Vector3(-0.55, 0, 0))
		_box(rh, Vector3(0.014, 0.018, 0.022), Vector3(-0.024 + float(i) * 0.016, 0.043, -0.045), M["pad"])
	_box(rh, Vector3(0.074, 0.08, 0.06), Vector3(0, -0.005, 0.08), M["pad"])
	# 左手护木
	var lh := Node3D.new()
	lh.position = Vector3(-0.005, left_y, left_z)
	lh.rotation = Vector3(0, -0.12, 0)
	lh.scale = Vector3.ONE * 0.62
	lh.visible = false
	rh.visible = false
	root.add_child(lh)
	_box(lh, Vector3(0.065, 0.075, 0.10), Vector3.ZERO, M["glove"])
	for i in 4:
		_box(lh, Vector3(0.014, 0.05, 0.026), Vector3(-0.024 + float(i) * 0.016, 0.008, -0.058), M["glove"], Vector3(-0.5, 0, 0))
	_box(lh, Vector3(0.075, 0.078, 0.06), Vector3(0, -0.006, 0.08), M["pad"])
	# 袖子（压低到画面外，避免遮挡）
	var s1 := _box(root, Vector3(0.075, 0.08, 0.12), Vector3(0.04, -0.21, 0.23), M["glove"])
	s1.rotation = Vector3(0.75, 0, -0.1)
	s1.visible = false
	var s2 := _box(root, Vector3(0.07, 0.075, 0.10), Vector3(-0.02, -0.16, left_z + 0.12), M["glove"])
	s2.rotation = Vector3(0.9, 0, 0.12)
	s2.visible = false

static func _build_rifle() -> Dictionary:
	var M := _mats()
	var root := Node3D.new()
	root.name = "Rifle"
	_box(root, Vector3(0.058, 0.092, 0.32), Vector3(0, 0, 0), M["gun"])
	_box(root, Vector3(0.05, 0.026, 0.28), Vector3(0, 0.058, -0.01), M["dark"])
	_box(root, Vector3(0.062, 0.05, 0.10), Vector3(0, -0.056, 0.015), M["poly"])
	_box(root, Vector3(0.016, 0.034, 0.07), Vector3(0.031, 0.021, 0.03), M["dark"])
	# 护木
	_box(root, Vector3(0.06, 0.064, 0.3), Vector3(0, 0.004, -0.3), M["tan"])
	_box(root, Vector3(0.042, 0.012, 0.3), Vector3(0, 0.041, -0.3), M["dark"])
	for i in 7:
		_box(root, Vector3(0.008, 0.015, 0.026), Vector3(0.032, 0.004, -0.19 - float(i) * 0.038), M["dark"])
		_box(root, Vector3(0.008, 0.015, 0.026), Vector3(-0.032, 0.004, -0.19 - float(i) * 0.038), M["dark"])
	# 枪管 / 制退器
	_cyl(root, 0.0115, 0.22, Vector3(0, 0.006, -0.53), M["dark"], Vector3(PI * 0.5, 0, 0), 14)
	_cyl(root, 0.019, 0.075, Vector3(0, 0.006, -0.665), M["gun"], Vector3(PI * 0.5, 0, 0), 14)
	for i in 3:
		_box(root, Vector3(0.042, 0.006, 0.009), Vector3(0, 0.006, -0.645 - float(i) * 0.02), M["dark"])
	# 弹匣
	var mag := Node3D.new()
	mag.position = Vector3(0, -0.03, 0.02)
	mag.rotation.x = -0.1
	root.add_child(mag)
	_box(mag, Vector3(0.036, 0.135, 0.082), Vector3(0, -0.095, 0), M["poly"])
	_box(mag, Vector3(0.034, 0.075, 0.078), Vector3(0, -0.19, 0.012), M["poly"], Vector3(-0.22, 0, 0))
	for i in 3:
		_box(mag, Vector3(0.038, 0.005, 0.084), Vector3(0, -0.07 - float(i) * 0.03, 0), M["dark"])
	# 握把 / 枪托
	_box(root, Vector3(0.04, 0.125, 0.058), Vector3(0, -0.1, 0.115), M["poly"], Vector3(0.3, 0, 0))
	_box(root, Vector3(0.036, 0.052, 0.11), Vector3(0, -0.004, 0.215), M["poly"])
	_box(root, Vector3(0.046, 0.095, 0.032), Vector3(0, -0.014, 0.282), M["poly"])
	_box(root, Vector3(0.013, 0.032, 0.13), Vector3(0, 0.032, 0.215), M["dark"])
	# 瞄具
	_box(root, Vector3(0.034, 0.026, 0.075), Vector3(0, 0.078, -0.05), M["dark"])
	_cyl(root, 0.023, 0.10, Vector3(0, 0.113, -0.055), M["gun"], Vector3(PI * 0.5, 0, 0), 20)
	for z in [-0.108, 0.0, -0.055]:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.0225
		tm.outer_radius = 0.0265
		tm.rings = 20
		tm.ring_segments = 6
		var t := MeshInstance3D.new()
		t.mesh = tm
		t.material_override = M["gun"]
		t.position = Vector3(0, 0.113, z)
		root.add_child(t)
	var lens := _cyl(root, 0.0215, 0.004, Vector3(0, 0.113, -0.106), M["glass"], Vector3(PI * 0.5, 0, 0), 20)
	_box(root, Vector3(0.009, 0.009, 0.003), Vector3(0, 0.113, -0.109), M["red"])
	# 激光指示器
	_box(root, Vector3(0.03, 0.03, 0.08), Vector3(0.036, -0.008, -0.42), M["dark"])
	_box(root, Vector3(0.008, 0.008, 0.005), Vector3(0.036, -0.008, -0.462), M["red"])
	_hands(root, M, -0.29, -0.045)
	var muzzle := Node3D.new()
	muzzle.position = Vector3(0, 0.006, -0.70)
	root.add_child(muzzle)
	return {"root": root, "muzzle": muzzle, "mag": mag, "scale": 1.0}

static func _build_smg() -> Dictionary:
	var M := _mats()
	var root := Node3D.new()
	root.name = "SMG"
	_box(root, Vector3(0.055, 0.085, 0.24), Vector3(0, 0, 0), M["gun"])
	_box(root, Vector3(0.05, 0.024, 0.2), Vector3(0, 0.054, -0.01), M["dark"])
	_box(root, Vector3(0.05, 0.055, 0.18), Vector3(0, 0.002, -0.21), M["poly"])
	for i in 4:
		_box(root, Vector3(0.054, 0.012, 0.03), Vector3(0, 0.0, -0.15 - float(i) * 0.04), M["dark"])
	_cyl(root, 0.014, 0.16, Vector3(0, 0.01, -0.36), M["dark"], Vector3(PI * 0.5, 0, 0), 12)
	_cyl(root, 0.024, 0.11, Vector3(0, 0.01, -0.47), M["gun"], Vector3(PI * 0.5, 0, 0), 12)
	for i in 3:
		_box(root, Vector3(0.05, 0.006, 0.02), Vector3(0, 0.01, -0.43 - float(i) * 0.03), M["dark"])
	# 弹匣（前倾）
	var mag := Node3D.new()
	mag.position = Vector3(0, -0.06, 0.01)
	mag.rotation = Vector3(-0.28, 0, 0)
	root.add_child(mag)
	_box(mag, Vector3(0.033, 0.19, 0.07), Vector3(0, -0.1, 0), M["poly"])
	for i in 4:
		_box(mag, Vector3(0.035, 0.005, 0.072), Vector3(0, -0.05 - float(i) * 0.03, 0), M["dark"])
	# 折叠托
	_box(root, Vector3(0.03, 0.03, 0.16), Vector3(0, 0.01, 0.2), M["dark"])
	_box(root, Vector3(0.05, 0.09, 0.03), Vector3(0, -0.015, 0.28), M["poly"])
	_box(root, Vector3(0.04, 0.12, 0.05), Vector3(0, -0.09, 0.105), M["poly"], Vector3(0.28, 0, 0))
	# 全息瞄具
	_box(root, Vector3(0.042, 0.03, 0.06), Vector3(0, 0.075, -0.02), M["dark"])
	_box(root, Vector3(0.036, 0.026, 0.004), Vector3(0, 0.086, -0.045), M["glass"])
	_box(root, Vector3(0.005, 0.005, 0.002), Vector3(0, 0.086, -0.048), M["red"])
	_box(root, Vector3(0.03, 0.03, 0.06), Vector3(0.034, -0.005, -0.3), M["dark"])
	_hands(root, M, -0.22, -0.04)
	var muzzle := Node3D.new()
	muzzle.position = Vector3(0, 0.01, -0.53)
	root.add_child(muzzle)
	return {"root": root, "muzzle": muzzle, "mag": mag, "scale": 0.92}

static func _build_shotgun() -> Dictionary:
	var M := _mats()
	var root := Node3D.new()
	root.name = "Shotgun"
	_box(root, Vector3(0.062, 0.095, 0.34), Vector3(0, 0, 0), M["gun"])
	_box(root, Vector3(0.05, 0.03, 0.3), Vector3(0, 0.06, -0.01), M["dark"])
	_cyl(root, 0.017, 0.5, Vector3(0, 0.012, -0.47), M["dark"], Vector3(PI * 0.5, 0, 0), 14)
	_cyl(root, 0.014, 0.42, Vector3(0, -0.032, -0.44), M["gun"], Vector3(PI * 0.5, 0, 0), 12)
	_cyl(root, 0.026, 0.07, Vector3(0, 0.012, -0.74), M["gun"], Vector3(PI * 0.5, 0, 0), 14)
	# 泵
	var pump := Node3D.new()
	pump.position = Vector3(0, -0.01, -0.34)
	root.add_child(pump)
	_box(pump, Vector3(0.06, 0.06, 0.16), Vector3.ZERO, M["tan"])
	for i in 5:
		_box(pump, Vector3(0.062, 0.012, 0.014), Vector3(0, -0.02, -0.06 + float(i) * 0.03), M["dark"])
	# 弹仓装填口
	_box(root, Vector3(0.03, 0.02, 0.06), Vector3(0, -0.05, 0.02), M["dark"])
	for i in 4:
		_cyl(root, 0.012, 0.05, Vector3(-0.02 + float(i) * 0.013, -0.075, 0.01), M["amber"], Vector3(0, 0, 0.1), 8)
	# 枪托
	_box(root, Vector3(0.05, 0.1, 0.2), Vector3(0, -0.015, 0.25), M["tan"], Vector3(-0.06, 0, 0))
	_box(root, Vector3(0.058, 0.12, 0.03), Vector3(0, -0.03, 0.36), M["poly"])
	_box(root, Vector3(0.042, 0.13, 0.06), Vector3(0, -0.1, 0.12), M["poly"], Vector3(0.3, 0, 0))
	# 光纤准星
	_box(root, Vector3(0.008, 0.008, 0.008), Vector3(0, 0.075, -0.6), M["amber"])
	_box(root, Vector3(0.03, 0.012, 0.03), Vector3(0, 0.062, 0.05), M["dark"])
	_hands(root, M, -0.34, -0.055)
	var muzzle := Node3D.new()
	muzzle.position = Vector3(0, 0.012, -0.78)
	root.add_child(muzzle)
	return {"root": root, "muzzle": muzzle, "mag": pump, "scale": 1.0}

static func _build_rail() -> Dictionary:
	var M := _mats()
	var root := Node3D.new()
	root.name = "Railgun"
	_box(root, Vector3(0.075, 0.105, 0.46), Vector3(0, 0, -0.02), M["gun"])
	_box(root, Vector3(0.06, 0.035, 0.4), Vector3(0, 0.07, 0), M["dark"])
	# 双轨
	for x in [-0.035, 0.035]:
		_box(root, Vector3(0.018, 0.03, 0.55), Vector3(x, 0.005, -0.45), M["dark"])
	# 线圈
	for i in 3:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.045
		tm.outer_radius = 0.062
		tm.rings = 24
		tm.ring_segments = 6
		var t := MeshInstance3D.new()
		t.mesh = tm
		t.material_override = M["cyan"]
		t.position = Vector3(0, 0.005, -0.28 - float(i) * 0.13)
		root.add_child(t)
		_cyl(root, 0.05, 0.02, Vector3(0, 0.005, -0.28 - float(i) * 0.13), M["dark"], Vector3(PI * 0.5, 0, 0), 16)
	# 能量槽
	_box(root, Vector3(0.03, 0.06, 0.18), Vector3(0, 0.09, 0.06), M["cyan"])
	_box(root, Vector3(0.04, 0.075, 0.2), Vector3(0, 0.09, 0.06), M["gun"])
	_box(root, Vector3(0.028, 0.058, 0.16), Vector3(0, 0.09, 0.06), M["cyan"])
	# 枪口
	_box(root, Vector3(0.09, 0.08, 0.07), Vector3(0, 0.005, -0.74), M["gun"])
	for x in [-0.04, 0.04]:
		_box(root, Vector3(0.012, 0.012, 0.06), Vector3(x, 0.005, -0.78), M["cyan"])
	# 弹匣 / 电池
	var mag := Node3D.new()
	mag.position = Vector3(0, -0.06, 0.11)
	root.add_child(mag)
	_box(mag, Vector3(0.05, 0.16, 0.1), Vector3(0, -0.075, 0), M["dark"])
	for i in 3:
		_box(mag, Vector3(0.052, 0.012, 0.102), Vector3(0, -0.03 - float(i) * 0.04, 0), M["cyan"])
	# 握把 / 托
	_box(root, Vector3(0.042, 0.14, 0.06), Vector3(0, -0.11, 0.2), M["poly"], Vector3(0.28, 0, 0))
	_box(root, Vector3(0.05, 0.09, 0.16), Vector3(0, -0.005, 0.28), M["poly"])
	# 瞄准镜
	_box(root, Vector3(0.045, 0.04, 0.12), Vector3(0, 0.115, -0.06), M["dark"])
	_cyl(root, 0.03, 0.14, Vector3(0, 0.145, -0.06), M["gun"], Vector3(PI * 0.5, 0, 0), 18)
	_cyl(root, 0.027, 0.004, Vector3(0, 0.145, -0.132), M["glass"], Vector3(PI * 0.5, 0, 0), 18)
	_box(root, Vector3(0.005, 0.005, 0.002), Vector3(0, 0.145, -0.135), M["cyan"])
	_hands(root, M, -0.5, -0.055)
	var muzzle := Node3D.new()
	muzzle.position = Vector3(0, 0.005, -0.82)
	root.add_child(muzzle)
	return {"root": root, "muzzle": muzzle, "mag": mag, "scale": 1.05}
