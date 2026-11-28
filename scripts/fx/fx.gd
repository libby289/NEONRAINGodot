class_name FX
extends Node3D
## 战斗特效：火花、曳光、弹孔、爆炸、光束、弹壳、震屏。

var mats: MatLib
var cam: Camera3D
var world_root: Node3D
var player: Player

var _sparks: Array[GPUParticles3D] = []
var _spark_i := 0
var _tracers: Array[MeshInstance3D] = []
var _tracer_i := 0
var _decals: Array[Decal] = []
var _decal_i := 0
var _flashes: Array[MeshInstance3D] = []
var _flash_tweens: Array[Tween] = []
var _flash_i := 0
var _shells: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _beams: Array[Dictionary] = []

func setup(p_mats: MatLib, p_cam: Camera3D, p_world: Node3D, p_player: Player) -> void:
	mats = p_mats
	cam = p_cam
	world_root = p_world
	player = p_player
	_build_pools()

func _build_pools() -> void:
	var spark_quad := QuadMesh.new()
	spark_quad.size = Vector2(0.09, 0.09)
	spark_quad.material = mats.spark_material(Color(1.0, 0.8, 0.5))
	for i in 10:
		var p := GPUParticles3D.new()
		p.amount = 18
		p.lifetime = 0.5
		p.one_shot = true
		p.explosiveness = 1.0
		p.local_coords = false
		p.emitting = false
		p.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
		p.draw_pass_1 = spark_quad
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.08
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 80.0
		pm.initial_velocity_min = 2.0
		pm.initial_velocity_max = 8.0
		pm.gravity = Vector3(0, -14, 0)
		pm.scale_min = 0.6
		pm.scale_max = 1.6
		pm.damping_min = 2.0
		pm.damping_max = 6.0
		pm.color = Color(1.0, 0.75, 0.4, 1.0)
		p.process_material = pm
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_sparks.append(p)

	for i in 16:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.018, 0.018, 1.0)
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.85, 0.6, 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.no_depth_test = false
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_tracers.append(mi)

	for i in 36:
		var d := Decal.new()
		d.size = Vector3(0.16, 0.4, 0.16)
		d.texture_albedo = mats.tex("decal_hole.png")
		d.modulate = Color(1, 1, 1, 1)
		d.upper_fade = 0.2
		d.lower_fade = 0.2
		d.distance_fade_enabled = true
		d.distance_fade_begin = 22.0
		d.distance_fade_length = 6.0
		d.visible = false
		world_root.add_child(d)
		_decals.append(d)

	for i in 4:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.34, 0.34)
		mi.mesh = qm
		var m := mats.glow_material(Color(1.0, 0.75, 0.4), 2.2)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_flashes.append(mi)
		_flash_tweens.append(null)

func spark_burst(pos: Vector3, normal: Vector3, color: Color = Color(1.0, 0.75, 0.4), count: int = 18, speed: float = 7.0) -> void:
	if _sparks.is_empty():
		return
	var p := _sparks[_spark_i]
	_spark_i = (_spark_i + 1) % _sparks.size()
	p.global_position = pos
	p.amount = maxi(4, count)
	p.process_material.set("color", color)
	p.visible = true
	p.restart()
	p.emitting = true

func impact(pos: Vector3, normal: Vector3, kind: String = "concrete") -> void:
	var col := Color(1.0, 0.75, 0.4)
	var n := 14
	match kind:
		"wet":
			col = Color(0.55, 0.75, 1.0)
			n = 10
		"metal":
			col = Color(1.0, 0.85, 0.55)
			n = 18
		"energy":
			col = Color(1.0, 0.35, 0.15)
			n = 20
		"concrete":
			col = Color(1.0, 0.72, 0.42)
			n = 14
	spark_burst(pos, normal, col, n, 7.0)
	if kind != "energy" and randf() < 0.55:
		var d := _decals[_decal_i]
		_decal_i = (_decal_i + 1) % _decals.size()
		d.visible = true
		d.global_transform = Transform3D(_basis_from_normal(normal), pos + normal * 0.02)
		d.modulate = Color(0.85, 0.82, 0.78, 1.0)
		d.scale = Vector3.ONE * randf_range(0.7, 1.2)

func _basis_from_normal(n: Vector3) -> Basis:
	var y := n.normalized()
	var x := y.cross(Vector3.UP)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)

func tracer(from: Vector3, to: Vector3, color: Color = Color(1.0, 0.75, 0.4), width: float = 1.0) -> void:
	if _tracers.is_empty():
		return
	var mi := _tracers[_tracer_i]
	_tracer_i = (_tracer_i + 1) % _tracers.size()
	var d := to - from
	var length := d.length()
	if length < 0.1:
		return
	var y := d / length
	var x := y.cross(Vector3.UP)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	mi.global_transform = Transform3D(Basis(x, y, z).scaled(Vector3(width, width, length)), (from + to) * 0.5)
	mi.visible = true
	var m := mi.material_override as StandardMaterial3D
	m.albedo_color = Color(color.r, color.g, color.b, 0.95)
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.09)
	tw.tween_callback(mi.hide)

func muzzle_flash(pos: Vector3, dir: Vector3, scale_f: float = 1.0) -> void:
	var i := _flash_i
	_flash_i = (_flash_i + 1) % _flashes.size()
	var mi := _flashes[i]
	# 同一槽位复用时先掐掉上一次的淡出，避免旧 Tween 把新闪光提前隐藏
	if _flash_tweens[i] != null and _flash_tweens[i].is_valid():
		_flash_tweens[i].kill()
	mi.global_position = pos
	mi.scale = Vector3.ONE * randf_range(0.75, 1.05) * scale_f
	mi.visible = true
	mi.rotation = Vector3(0, 0, randf() * TAU)
	var m := mi.material_override as StandardMaterial3D
	if m != null:
		m.albedo_color.a = 1.0
	var tw := create_tween()
	if m != null:
		tw.tween_property(m, "albedo_color:a", 0.0, 0.055)
	else:
		tw.tween_interval(0.055)
	tw.tween_callback(mi.hide)
	_flash_tweens[i] = tw
	light_flash(pos, Color(1.0, 0.72, 0.4), 2.2, 6.0, 0.05)

func light_flash(pos: Vector3, color: Color, energy: float, range_m: float, duration: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = range_m
	l.shadow_enabled = false
	add_child(l)
	l.global_position = pos
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, duration)
	tw.tween_callback(l.queue_free)

func shell(pos: Vector3, dir: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.008
	cm.bottom_radius = 0.008
	cm.height = 0.055
	cm.radial_segments = 6
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.55, 0.22)
	m.metallic = 0.9
	m.roughness = 0.3
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos
	_shells.append({
		"node": mi,
		"vel": dir * randf_range(2.2, 4.0) + Vector3(randf_range(-0.4, 0.4), randf_range(1.0, 2.4), randf_range(-0.4, 0.4)),
		"rot": Vector3(randf() * 12, randf() * 12, randf() * 12),
		"life": 2.0,
	})

func explosion(pos: Vector3, scale_f: float = 1.0, color: Color = Color(1.0, 0.45, 0.15)) -> void:
	spark_burst(pos, Vector3.UP, color, 60, 14.0)
	light_flash(pos, color, 12.0 * scale_f, 18.0 * scale_f, 0.45)
	# 烟
	var p := GPUParticles3D.new()
	p.amount = 26
	p.lifetime = 1.8
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-12, -12, -12), Vector3(24, 24, 24))
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0) * scale_f
	q.material = mats.smoke_material(Color(0.14, 0.13, 0.13), 0.55)
	p.draw_pass_1 = q
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.5 * scale_f
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 60.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, 0.8, 0)
	pm.scale_min = 0.8
	pm.scale_max = 2.2
	pm.damping_min = 1.0
	pm.damping_max = 2.5
	pm.color = Color(0.18, 0.16, 0.15, 0.5)
	p.process_material = pm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = pos
	p.restart()
	ring(pos, color, 4.0 * scale_f, 0.6)
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_callback(p.queue_free)
	if player:
		player.add_shake(0.45 * clampf(scale_f, 0.5, 2.0), 0.35)

func ring(pos: Vector3, color: Color, max_r: float, duration: float = 0.7, start_r: float = 0.3) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 6
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, 0.85)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 4.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * start_r
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * max_r, duration).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, duration)
	tw.chain().tween_callback(func() -> void: mi.queue_free())

func beam(from: Vector3, to: Vector3, color: Color, width: float = 0.12, duration: float = 0.18) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = width
	cm.bottom_radius = width
	cm.height = 1.0
	cm.radial_segments = 8
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r * 3.0, color.g * 3.0, color.b * 3.0, 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var d := to - from
	var length := d.length()
	if length < 0.01:
		mi.queue_free()
		return
	var y := d / length
	var x := y.cross(Vector3.UP)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	mi.global_transform = Transform3D(Basis(x, y, z).scaled(Vector3.ONE).rotated(Vector3.RIGHT, 0.0), from + d * 0.5)
	mi.scale = Vector3(1, length, 1)
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, duration)
	tw.tween_callback(mi.queue_free)

func projectile_impact(pos: Vector3, color: Color = Color(1.0, 0.4, 0.15)) -> void:
	spark_burst(pos, Vector3.UP, color, 16, 5.0)
	light_flash(pos, color, 2.0, 4.0, 0.12)

func _process(delta: float) -> void:
	for i in range(_shells.size() - 1, -1, -1):
		var s: Dictionary = _shells[i]
		var node: MeshInstance3D = s["node"]
		if not is_instance_valid(node):
			_shells.remove_at(i)
			continue
		s["life"] -= delta
		var v: Vector3 = s["vel"]
		v.y -= 18.0 * delta
		s["vel"] = v
		node.global_position += v * delta
		var r: Vector3 = s["rot"]
		node.rotation += r * delta
		if node.global_position.y < 0.03:
			node.global_position.y = 0.03
			s["vel"] = Vector3(v.x * 0.4, -v.y * 0.25, v.z * 0.4)
			s["rot"] = r * 0.4
		if s["life"] <= 0.0:
			node.queue_free()
			_shells.remove_at(i)
	# 简单环与光束无需额外更新（Tween 处理）
