class_name PropKit
extends RefCounted
## 场景道具构建工具箱：一切几何都由基础体拼装，风格统一、可交互。

var mats: MatLib
var root: Node3D
var rng: RandomNumberGenerator
var glow_tex: Texture2D
var obstacles: Array[Rect2] = []
var lights: Array[Light3D] = []
var blinkers: Array[MeshInstance3D] = []
var emitters: Array[GPUParticles3D] = []

func _init(p_root: Node3D, p_mats: MatLib, p_rng: RandomNumberGenerator) -> void:
	root = p_root
	mats = p_mats
	rng = p_rng

func _mesh(size: Vector3, pos: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi

func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, collide: bool = false,
		rot_y: float = 0.0, cast_shadow: bool = true) -> MeshInstance3D:
	var holder: Node3D = parent
	var body: StaticBody3D = null
	if collide:
		body = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos
		body.rotation.y = rot_y
		parent.add_child(body)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		holder = body
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = Vector3.ZERO if collide else pos
	mi.rotation.y = 0.0 if collide else rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	return mi

func cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material,
		rot: Vector3 = Vector3.ZERO, collide: bool = false, segs: int = 12) -> MeshInstance3D:
	var holder: Node3D = parent
	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos
		body.rotation = rot
		parent.add_child(body)
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = radius
		cy.height = height
		cs.shape = cy
		body.add_child(cs)
		holder = body
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = Vector3.ZERO if collide else pos
	mi.rotation = Vector3.ZERO if collide else rot
	holder.add_child(mi)
	return mi

func sphere(pos: Vector3, radius: float, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 12
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	(parent if parent != null else root).add_child(mi)
	return mi

func quad(parent: Node3D, size: Vector2, pos: Vector3, normal: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = mat
	mi.position = pos
	mi.basis = Basis.looking_at(-normal.normalized(), Vector3.UP)
	parent.add_child(mi)
	return mi

func glow(parent: Node3D, pos: Vector3, color: Color, size: float, energy: float = 1.5) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	mi.mesh = qm
	mi.material_override = mats.glow_material(color, energy)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func omni(pos: Vector3, color: Color, energy: float, rng_m: float, shadows: bool = false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng_m
	l.omni_attenuation = 1.4
	l.shadow_enabled = shadows
	l.distance_fade_enabled = true
	l.distance_fade_begin = 30.0
	l.distance_fade_length = 20.0
	root.add_child(l)
	lights.append(l)
	return l

func spot(pos: Vector3, look_at_pos: Vector3, color: Color, energy: float, range_m: float,
		angle: float = 45.0, shadows: bool = false) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.spot_range = range_m
	l.spot_angle = angle
	l.spot_angle_attenuation = 1.2
	l.shadow_enabled = shadows
	l.light_size = 0.15
	root.add_child(l)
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
	root.add_child(mi)

# ------------------------------------------------------------------ 道具

func crate(pos: Vector3, s: Vector3 = Vector3(1.2, 1.2, 1.2), rot_y: float = 0.0) -> void:
	box(root, s, pos + Vector3(0, s.y * 0.5, 0), mats.wood(), true, rot_y)
	var strip := mats.metal_dark()
	var y := pos.y + s.y * 0.5
	box(root, Vector3(s.x * 1.02, 0.07, 0.07), pos + Vector3(0, s.y - 0.1, s.z * 0.5), strip, false, rot_y, false)
	box(root, Vector3(s.x * 1.02, 0.07, 0.07), pos + Vector3(0, 0.1, s.z * 0.5), strip, false, rot_y, false)
	box(root, Vector3(0.07, s.y, 0.07), pos + Vector3(s.x * 0.5, s.y * 0.5, s.z * 0.5), strip, false, rot_y, false)
	box(root, Vector3(0.07, s.y, 0.07), pos + Vector3(-s.x * 0.5, s.y * 0.5, s.z * 0.5), strip, false, rot_y, false)

func barrel(pos: Vector3, tint: Color = Color(0.35, 0.18, 0.09)) -> void:
	var mat := mats.metal(tint)
	cyl(root, 0.32, 0.95, pos + Vector3(0, 0.475, 0), mat, Vector3.ZERO, true, 14)
	for y in [0.2, 0.5, 0.8]:
		cyl(root, 0.335, 0.045, pos + Vector3(0, y, 0), mats.metal_dark(), Vector3.ZERO, false, 14)

func dumpster(pos: Vector3, rot_y: float = 0.0) -> void:
	var body := mats.metal(Color(0.18, 0.32, 0.28))
	box(root, Vector3(2.0, 1.15, 1.1), pos + Vector3(0, 0.62, 0), body, true, rot_y)
	box(root, Vector3(2.05, 0.12, 1.15), pos + Vector3(0, 1.22, 0), mats.metal_dark(), false, rot_y)
	box(root, Vector3(0.45, 0.06, 0.7), pos + Vector3(0.6, 1.29, 0), mats.rubber(), false, rot_y, false)
	for x in [-0.72, 0.72]:
		for z in [-0.4, 0.4]:
			cyl(root, 0.09, 0.1, pos + Vector3(x, 0.09, z), mats.rubber(), Vector3(PI * 0.5, 0, 0), false, 8)

func container(pos: Vector3, rot_y: float = 0.0, tint: Color = Color(0.16, 0.25, 0.38), stacked: bool = false) -> void:
	var size := Vector3(6.0, 2.6, 2.45)
	var mat := mats.container(tint)
	box(root, size, pos + Vector3(0, size.y * 0.5, 0), mat, true, rot_y)
	# 门框与锁杆
	var door := mats.metal_dark()
	var offset := Vector3(0, 0, size.z * 0.5 + 0.01)
	var b := Basis(Vector3.UP, rot_y)
	for i in 3:
		var lx := -1.6 + float(i) * 1.6
		var p := pos + b * (offset + Vector3(lx, size.y * 0.5, 0))
		box(root, Vector3(0.08, size.y * 0.92, 0.06), p, door, false, rot_y, false)
	box(root, Vector3(size.x * 0.98, 0.12, 0.06), pos + b * (offset + Vector3(0, size.y - 0.18, 0)), door, false, rot_y, false)
	if stacked:
		box(root, Vector3(size.x * 0.9, 0.1, size.z * 0.9), pos + Vector3(0, size.y + 0.05, 0), mats.metal_dark(), false, rot_y, false)

func ac_unit(pos: Vector3, rot_y: float = 0.0, collide: bool = false) -> void:
	var body := mats.metal(Color(0.45, 0.47, 0.5))
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	root.add_child(holder)
	box(holder, Vector3(0.9, 0.7, 0.55), Vector3(0, 0.35, 0), body, collide)
	cyl(holder, 0.22, 0.05, Vector3(0, 0.35, 0.29), mats.metal_dark(), Vector3(PI * 0.5, 0, 0), false, 14)
	for i in 5:
		box(holder, Vector3(0.7, 0.02, 0.02), Vector3(0, 0.12 + i * 0.1, 0.285), mats.metal_dark(), false, 0, false)

func pipe_h(pos: Vector3, length: float, radius: float = 0.09, mat: Material = null, rot_y: float = 0.0) -> void:
	var m := mat if mat != null else mats.metal(Color(0.32, 0.28, 0.24))
	var mi := cyl(root, radius, length, pos, m, Vector3(0, 0, PI * 0.5), false, 10)
	mi.rotation = Vector3(0, rot_y, PI * 0.5)
	for i in 3:
		var t := -0.5 + float(i) * 0.5
		if absf(t) < 0.45:
			var b := Basis(Vector3.UP, rot_y) * Vector3(t * length, 0, 0)
			cyl(root, radius * 1.35, 0.08, pos + b, m, Vector3(0, rot_y, PI * 0.5), false, 10)

func pipe_v(pos: Vector3, height: float, radius: float = 0.1) -> void:
	var m := mats.metal(Color(0.32, 0.28, 0.24))
	cyl(root, radius, height, pos + Vector3(0, height * 0.5, 0), m, Vector3.ZERO, false, 10)
	for i in 2:
		cyl(root, radius * 1.4, 0.07, pos + Vector3(0, height * (0.3 + i * 0.4), 0), m, Vector3.ZERO, false, 10)

func cable(p0: Vector3, p1: Vector3, sag: float = 1.2, radius: float = 0.025) -> void:
	var mat := mats.rubber()
	var steps := 7
	var prev := p0
	for i in range(1, steps + 1):
		var t := float(i) / float(steps)
		var p := p0.lerp(p1, t)
		p.y -= sin(t * PI) * sag
		var mid := (prev + p) * 0.5
		var dir := (p - prev)
		var length := dir.length()
		if length < 0.001:
			continue
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = length
		cm.radial_segments = 5
		cm.rings = 1
		mi.mesh = cm
		mi.material_override = mat
		var y := dir.normalized()
		var x := y.cross(Vector3.UP)
		if x.length() < 0.01:
			x = y.cross(Vector3.RIGHT)
		x = x.normalized()
		var z := x.cross(y).normalized()
		mi.transform = Transform3D(Basis(x, y, z), mid)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		prev = p

func text_sign(pos: Vector3, normal: Vector3, text: String, color: Color, font_size: int = 110, pixel: float = 0.011) -> void:
	var n := normal.normalized()
	var right := Vector3.UP.cross(n).normalized()
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(right, Vector3.UP, n), pos)
	root.add_child(holder)
	var l := Label3D.new()
	l.text = text
	l.font = SystemFont.new()
	(l.font as SystemFont).font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "sans-serif"])
	(l.font as SystemFont).font_weight = 700
	l.font_size = font_size
	l.pixel_size = pixel
	l.modulate = Color(minf(2.2, color.r * 1.8), minf(2.2, color.g * 1.8), minf(2.2, color.b * 1.8), 1.0)
	l.outline_size = 18
	l.outline_modulate = Color(0.01, 0.015, 0.02, 0.95)
	l.shaded = false
	l.double_sided = false
	l.no_depth_test = false
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = Vector3(0, 0, 0.03)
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
	l2.double_sided = false
	l2.no_depth_test = false
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l2.position = Vector3(0, 0, -0.03)
	l2.rotation.y = PI
	holder.add_child(l2)
	# 背板
	var w := float(font_size) * pixel * float(text.length()) * 0.55 + 0.8
	var h := float(font_size) * pixel * 1.45
	var back := box(holder, Vector3(w, h, 0.12), Vector3(0, 0, -0.06), mats.metal_dark(), false, 0, false)
	# 霓虹弯管框
	var tube := mats.neon_material(color, 3.0, 0.12)
	box(holder, Vector3(w, 0.05, 0.05), Vector3(0, h * 0.5, 0.0), tube, false, 0, false)
	box(holder, Vector3(w, 0.05, 0.05), Vector3(0, -h * 0.5, 0.0), tube, false, 0, false)
	omni(pos + n * 0.9, color, 1.4, 6.0, false)
	glow(holder, Vector3(0, 0, 0.2), color, h * 1.6, 0.5)

func light_cone(pos: Vector3, color: Color, height: float = 6.0, radius: float = 1.6, alpha: float = 0.055) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 18
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	mi.material_override = m
	mi.position = pos + Vector3(0, -height * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

func barricade(pos: Vector3, rot_y: float = 0.0) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	root.add_child(holder)
	var m := mats.metal_dark()
	for x in [-1.0, 1.0]:
		box(holder, Vector3(0.1, 1.0, 0.7), Vector3(x, 0.5, 0), m, true)
		box(holder, Vector3(0.7, 0.1, 0.6), Vector3(x, 0.05, 0), m, false)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.2, 0.38)
	q.mesh = qm
	q.material_override = mats.sign_material("caution_stripes.png", Color(1.0, 0.9, 0.5), 0.5)
	q.position = Vector3(0, 1.0, 0)
	holder.add_child(q)
	var q2 := q.duplicate() as MeshInstance3D
	q2.position.z = 0.01
	holder.add_child(q2)

func bollard(pos: Vector3, color: Color = Color(0.3, 0.9, 1.0)) -> void:
	cyl(root, 0.13, 0.95, pos + Vector3(0, 0.475, 0), mats.metal_dark(), Vector3.ZERO, false, 10)
	var band := mats.neon_material(color, 2.4, 0.1)
	cyl(root, 0.135, 0.06, pos + Vector3(0, 0.82, 0), band, Vector3.ZERO, false, 10)
	glow(root, pos + Vector3(0, 0.85, 0), color, 0.6, 0.7)

func street_lamp(pos: Vector3, rot_y: float = 0.0, color: Color = Color(1.0, 0.62, 0.3), shadows: bool = false) -> void:
	var pole := mats.metal_dark()
	cyl(root, 0.11, 5.2, pos + Vector3(0, 2.6, 0), pole, Vector3.ZERO, true, 10)
	cyl(root, 0.28, 0.12, pos + Vector3(0, 0.06, 0), pole, Vector3.ZERO, false, 12)
	var arm_dir := Basis(Vector3.UP, rot_y) * Vector3(0, 0, -1)
	var arm_end := pos + Vector3(0, 5.2, 0) + arm_dir * 1.7
	# 灯臂
	var arm := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07
	cm.bottom_radius = 0.07
	cm.height = 1.8
	cm.radial_segments = 8
	arm.mesh = cm
	arm.material_override = pole
	arm.transform = Transform3D(Basis.looking_at(arm_dir, Vector3.UP), pos + Vector3(0, 5.1, 0) + arm_dir * 0.85)
	arm.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	root.add_child(arm)
	var head := box(root, Vector3(0.55, 0.12, 0.9), arm_end, mats.metal_dark(), false, rot_y, false)
	var lamp_mat := mats.emissive(color, 5.0)
	box(root, Vector3(0.45, 0.03, 0.75), arm_end + Vector3(0, -0.075, 0), lamp_mat, false, rot_y, false)
	glow(root, arm_end + Vector3(0, -0.1, 0), color, 1.05, 1.3)
	spot(arm_end + Vector3(0, -0.1, 0), arm_end + Vector3(0, -9, 0), color, 9.0, 18.0, 52.0, shadows)
	light_pool(pos + arm_dir * 1.7, color, 9.0, 0.13)
	light_cone(arm_end + Vector3(0, -0.1, 0), color, 5.0, 1.7, 0.05)

func neon_sign_vertical(pos: Vector3, normal: Vector3, tex_name: String, color: Color,
		size: Vector2 = Vector2(1.1, 4.2), energy: float = 2.2) -> void:
	var n := normal.normalized()
	var right := Vector3.UP.cross(n).normalized()
	# 框架
	var frame_mat := mats.metal_dark()
	var b := Basis(right, Vector3.UP, n)
	var holder := Node3D.new()
	holder.transform = Transform3D(b, pos)
	root.add_child(holder)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	q.mesh = qm
	q.material_override = mats.sign_material(tex_name, color, energy)
	q.position = Vector3(0, 0, 0.02)
	holder.add_child(q)
	box(holder, Vector3(size.x + 0.1, 0.08, 0.1), Vector3(0, size.y * 0.5, 0), frame_mat, false, 0, false)
	box(holder, Vector3(size.x + 0.1, 0.08, 0.1), Vector3(0, -size.y * 0.5, 0), frame_mat, false, 0, false)
	# 霓虹管边框
	var tube := mats.neon_material(color, 3.5, 0.15)
	box(holder, Vector3(0.045, size.y, 0.045), Vector3(-size.x * 0.5, 0, 0.06), tube, false, 0, false)
	box(holder, Vector3(0.045, size.y, 0.045), Vector3(size.x * 0.5, 0, 0.06), tube, false, 0, false)
	# 溢光
	var lp := pos + n * 0.5
	omni(lp, color, 2.2, 6.5, false)
	glow(holder, Vector3(0, 0, 0.1), color, size.x * 2.4, 0.9)
	if pos.y < 8.5:
		light_smear(Vector3(pos.x, 0.02, pos.z) + n * 1.2, color, size.x * 1.4, 7.0, atan2(n.x, n.z), 0.14)

func neon_sign_horizontal(pos: Vector3, normal: Vector3, tex_name: String, color: Color,
		size: Vector2 = Vector2(4.0, 1.0), energy: float = 2.0) -> void:
	var n := normal.normalized()
	var right := Vector3.UP.cross(n).normalized()
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(right, Vector3.UP, n), pos)
	root.add_child(holder)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	q.mesh = qm
	q.material_override = mats.sign_material(tex_name, color, energy)
	q.position = Vector3(0, 0, 0.02)
	holder.add_child(q)
	box(holder, Vector3(size.x + 0.12, 0.09, 0.1), Vector3(0, size.y * 0.5, 0), mats.metal_dark(), false, 0, false)
	box(holder, Vector3(size.x + 0.12, 0.09, 0.1), Vector3(0, -size.y * 0.5, 0), mats.metal_dark(), false, 0, false)
	omni(pos + n * 0.6, color, 2.0, 7.0, false)
	glow(holder, Vector3(0, 0, 0.12), color, size.y * 2.0, 0.8)

func billboard(pos: Vector3, normal: Vector3, tex_name: String, size: Vector2 = Vector2(8, 5),
		energy: float = 1.5, frame_color: Color = Color(1, 0.2, 0.5)) -> void:
	var n := normal.normalized()
	var right := Vector3.UP.cross(n).normalized()
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(right, Vector3.UP, n), pos)
	root.add_child(holder)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	q.mesh = qm
	q.material_override = mats.sign_material(tex_name, Color.WHITE, energy * 0.72)
	q.position = Vector3(0, 0, 0.04)
	holder.add_child(q)
	var fm := mats.metal_dark()
	box(holder, Vector3(size.x + 0.35, 0.18, 0.25), Vector3(0, size.y * 0.5 + 0.1, 0), fm, false, 0, true)
	box(holder, Vector3(size.x + 0.35, 0.18, 0.25), Vector3(0, -size.y * 0.5 - 0.1, 0), fm, false, 0, true)
	box(holder, Vector3(0.18, size.y + 0.35, 0.25), Vector3(-size.x * 0.5 - 0.1, 0, 0), fm, false, 0, true)
	box(holder, Vector3(0.18, size.y + 0.35, 0.25), Vector3(size.x * 0.5 + 0.1, 0, 0), fm, false, 0, true)
	var tube := mats.neon_material(frame_color, 4.0, 0.08)
	box(holder, Vector3(size.x + 0.4, 0.05, 0.06), Vector3(0, size.y * 0.5 + 0.24, 0.05), tube, false, 0, false)
	box(holder, Vector3(size.x + 0.4, 0.05, 0.06), Vector3(0, -size.y * 0.5 - 0.24, 0.05), tube, false, 0, false)
	omni(pos + n * 1.8, frame_color, 3.0, 12.0, false)

func vending(pos: Vector3, rot_y: float = 0.0, tint: Color = Color(0.1, 0.8, 0.9)) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	root.add_child(holder)
	box(holder, Vector3(1.0, 2.0, 0.8), Vector3(0, 1.0, 0), mats.metal_dark(), true)
	var screen := mats.emissive(tint, 2.2)
	box(holder, Vector3(0.78, 1.35, 0.03), Vector3(0, 1.22, 0.41), screen, false, 0, false)
	for i in 4:
		box(holder, Vector3(0.62, 0.06, 0.02), Vector3(0, 0.72 + i * 0.32, 0.43), mats.plastic(Color(0.03, 0.05, 0.06)), false, 0, false)
	box(holder, Vector3(0.7, 0.18, 0.04), Vector3(0, 0.3, 0.42), mats.metal_grey(), false, 0, false)
	glow(holder, Vector3(0, 1.2, 0.5), tint, 2.2, 0.8)
	omni(pos + Vector3(0, 1.2, 0.8), tint, 1.2, 3.5, false)

func stall(pos: Vector3, rot_y: float = 0.0, tint: Color = Color(0.75, 0.12, 0.22)) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	root.add_child(holder)
	var wood := mats.wood()
	box(holder, Vector3(2.6, 0.12, 1.1), Vector3(0, 1.05, 0), wood, true)
	for x in [-1.15, 1.15]:
		box(holder, Vector3(0.1, 2.5, 0.1), Vector3(x, 1.25, -0.45), mats.metal_dark(), false)
		box(holder, Vector3(0.1, 2.5, 0.1), Vector3(x, 1.25, 0.45), mats.metal_dark(), false)
	# 雨棚
	var awning := StandardMaterial3D.new()
	awning.albedo_color = tint
	awning.roughness = 0.85
	awning.cull_mode = BaseMaterial3D.CULL_DISABLED
	var aw := box(holder, Vector3(2.9, 0.06, 1.5), Vector3(0, 2.55, 0.1), awning, false, 0, true)
	aw.rotation.x = -0.12
	# 吊灯
	for i in 3:
		var p := Vector3(-0.9 + float(i) * 0.9, 2.3, 0.05)
		cyl(holder, 0.03, 0.3, p, mats.rubber(), Vector3.ZERO, false, 6)
		sphere(p + Vector3(0, -0.16, 0), 0.09, mats.emissive(Color(1.0, 0.68, 0.32), 5.0), holder)
	# 台面杂物
	for i in 4:
		var c := Color(0.8, 0.4, 0.2) if i % 2 == 0 else Color(0.2, 0.6, 0.5)
		box(holder, Vector3(0.22, 0.12, 0.16), Vector3(-0.9 + i * 0.55, 1.17, 0.2), mats.plastic(c), false, 0, false)
	omni(pos + Vector3(0, 2.2, 0.4), Color(1.0, 0.6, 0.3), 1.6, 4.5, false)

func planter(pos: Vector3, size: float = 1.6) -> void:
	box(root, Vector3(size, 0.6, size), pos + Vector3(0, 0.3, 0), mats.concrete_dark(), true)
	var soil := mats.plastic(Color(0.05, 0.04, 0.03))
	box(root, Vector3(size * 0.85, 0.08, size * 0.85), pos + Vector3(0, 0.62, 0), soil, false, 0, false)
	# 枯树
	cyl(root, 0.09, 2.6, pos + Vector3(0, 1.9, 0), mats.wood(), Vector3(0, 0, 0.12), false, 7)
	for i in 4:
		var a := float(i) * 1.57 + rng.randf() * 0.6
		var bp := pos + Vector3(cos(a) * 0.2, 2.2 + float(i) * 0.25, sin(a) * 0.2)
		var mi := cyl(root, 0.035, 1.0, bp, mats.wood(), Vector3(0, a, 1.1), false, 5)

func trash(pos: Vector3) -> void:
	for i in 3:
		var p := pos + Vector3(rng.randf_range(-0.5, 0.5), 0.03, rng.randf_range(-0.5, 0.5))
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(rng.randf_range(0.2, 0.45), rng.randf_range(0.2, 0.45))
		mi.mesh = qm
		var m := mats.plastic(Color(0.45, 0.42, 0.36))
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.position = p
		mi.rotation = Vector3(-PI * 0.5, rng.randf() * TAU, 0)
		root.add_child(mi)

func chair(pos: Vector3, rot_y: float = 0.0) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	root.add_child(holder)
	var m := mats.plastic(Color(0.5, 0.12, 0.18))
	box(holder, Vector3(0.42, 0.06, 0.42), Vector3(0, 0.45, 0), m, false, 0, false)
	box(holder, Vector3(0.42, 0.45, 0.05), Vector3(0, 0.68, -0.2), m, false, 0, false)
	for x in [-0.16, 0.16]:
		for z in [-0.16, 0.16]:
			box(holder, Vector3(0.04, 0.45, 0.04), Vector3(x, 0.22, z), mats.metal_dark(), false, 0, false)

func steam_vent(pos: Vector3, size: float = 1.0) -> void:
	# 地面格栅
	box(root, Vector3(1.2 * size, 0.04, 1.2 * size), pos + Vector3(0, 0.03, 0), mats.metal_dark(), false, 0, false)
	var p := GPUParticles3D.new()
	p.position = pos + Vector3(0, 0.1, 0)
	p.amount = 26
	p.lifetime = 3.2
	p.preprocess = 1.5
	p.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.5 * size
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0.15, 0.35, 0.05)
	pm.scale_min = 0.8
	pm.scale_max = 2.0
	pm.damping_min = 0.1
	pm.damping_max = 0.4
	pm.color = Color(0.55, 0.63, 0.72, 0.22)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.5
	pm.turbulence_noise_scale = 2.0
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(2.2, 2.2) * size
	var mm := mats.smoke_material(Color(0.6, 0.68, 0.78), 0.22)
	q.material = mm
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 10, 12))
	root.add_child(p)
	emitters.append(p)

func holo_panel(pos: Vector3, normal: Vector3, tex_name: String, size: Vector2 = Vector2(6, 9),
		color: Color = Color(0.3, 0.9, 1.0)) -> void:
	var n := normal.normalized()
	var right := Vector3.UP.cross(n).normalized()
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(right, Vector3.UP, n), pos)
	root.add_child(holder)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	q.mesh = qm
	q.material_override = mats.hologram_material(tex_name, color, 0.9)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(q)
	omni(pos + n * 2.0, color, 2.4, 10.0, false)

func crane(pos: Vector3, rot_y: float = 0.0) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	root.add_child(holder)
	var m := mats.metal(Color(0.55, 0.42, 0.18))
	for x in [-2.0, 2.0]:
		for z in [-2.0, 2.0]:
			box(holder, Vector3(0.22, 22.0, 0.22), Vector3(x, 11.0, z), m, true)
	for y in range(2, 22, 3):
		box(holder, Vector3(4.2, 0.12, 0.12), Vector3(0, y, -2.0), m, false)
		box(holder, Vector3(4.2, 0.12, 0.12), Vector3(0, y, 2.0), m, false)
		box(holder, Vector3(0.12, 0.12, 4.2), Vector3(-2.0, y, 0), m, false)
		box(holder, Vector3(0.12, 0.12, 4.2), Vector3(2.0, y, 0), m, false)
	box(holder, Vector3(0.6, 1.2, 0.6), Vector3(0, 22.2, 0), m, false)
	box(holder, Vector3(18.0, 0.45, 0.6), Vector3(6.5, 22.0, 0), m, false)
	box(holder, Vector3(0.08, 4.5, 0.08), Vector3(14.0, 19.8, 0), mats.rubber(), false)
	box(holder, Vector3(1.4, 0.5, 1.4), Vector3(14.0, 17.5, 0), mats.metal_dark(), false)
	var beacon := mats.neon_material(Color(1.0, 0.15, 0.1), 5.0, 0.6)
	sphere(pos + Vector3(0, 23.0, 0), 0.22, beacon)

func train_car(pos: Vector3, rot_y: float = 0.0) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	root.add_child(holder)
	var body := mats.metal(Color(0.55, 0.58, 0.64))
	box(holder, Vector3(16.0, 3.0, 3.0), Vector3(0, 1.9, 0), body, true)
	box(holder, Vector3(15.6, 0.35, 3.1), Vector3(0, 3.5, 0), mats.metal_dark(), false)
	# 车窗
	var win := mats.emissive(Color(0.55, 0.8, 1.0), 0.8)
	for i in 6:
		var x := -6.0 + float(i) * 2.4
		box(holder, Vector3(1.8, 0.85, 0.04), Vector3(x, 2.4, 1.52), win, false, 0, false)
		box(holder, Vector3(1.8, 0.85, 0.04), Vector3(x, 2.4, -1.52), win, false, 0, false)
	# 车门
	box(holder, Vector3(1.1, 2.3, 0.05), Vector3(5.0, 1.75, 1.53), mats.metal_dark(), false, 0, false)
	# 车头灯
	sphere(pos + holder.basis * Vector3(-8.1, 1.4, 1.0), 0.18, mats.emissive(Color(1, 0.9, 0.7), 8.0))
	omni(pos + holder.basis * Vector3(-8.4, 1.4, 0), Color(0.7, 0.85, 1.0), 1.2, 6.0, false)
