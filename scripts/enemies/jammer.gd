class_name Jammer
extends StaticBody3D
## 干扰塔：波次目标，摧毁后解除敌方增益。

signal destroyed(jammer: Jammer)

var hp := 600.0
var max_hp := 600.0
var alive := true
var fx: FX
var _time := 0.0
var _model_root: Node3D
var _core_mat: StandardMaterial3D
var _ring: MeshInstance3D
var _hit_flash := 0.0
var _bar: Node3D
var _bar_fill: MeshInstance3D
var _light: OmniLight3D

func setup(pos: Vector3, p_fx: FX) -> void:
	position = pos
	fx = p_fx
	collision_layer = 5
	collision_mask = 0

func _ready() -> void:
	add_to_group("enemies")
	add_to_group("jammer")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 6.5, 1.8)
	cs.shape = bs
	cs.position.y = 3.2
	add_child(cs)
	_model_root = Node3D.new()
	add_child(_model_root)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.08, 0.09, 0.1)
	metal.metallic = 0.9
	metal.roughness = 0.35
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.032, 0.036)
	dark.roughness = 0.6
	# 底座
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.3
	cm.height = 0.8
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = metal
	mi.position.y = 0.4
	_model_root.add_child(mi)
	# 立柱
	for i in 3:
		var a := float(i) * TAU / 3.0
		var mi2 := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.16, 5.2, 0.16)
		mi2.mesh = bm
		mi2.material_override = metal
		mi2.position = Vector3(cos(a) * 0.7, 3.0, sin(a) * 0.7)
		_model_root.add_child(mi2)
	# 核心
	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = Color(0.3, 0.02, 0.02)
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(1.0, 0.08, 0.04)
	_core_mat.emission_energy_multiplier = 6.0
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	sm.radial_segments = 18
	sm.rings = 12
	core.mesh = sm
	core.material_override = _core_mat
	core.position.y = 4.4
	_model_root.add_child(core)
	# 环
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.4
	tm.outer_radius = 1.48
	tm.rings = 40
	tm.ring_segments = 6
	_ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(3.0, 0.2, 0.1, 1.0)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring.material_override = rm
	_ring.position.y = 4.4
	_ring.rotation.x = PI * 0.5
	_model_root.add_child(_ring)
	# 天线
	var an := MeshInstance3D.new()
	var cm2 := CylinderMesh.new()
	cm2.top_radius = 0.02
	cm2.bottom_radius = 0.06
	cm2.height = 3.0
	an.mesh = cm2
	an.material_override = metal
	an.position.y = 6.4
	_model_root.add_child(an)
	var beacon := MeshInstance3D.new()
	var bs2 := SphereMesh.new()
	bs2.radius = 0.14
	bs2.height = 0.28
	beacon.mesh = bs2
	beacon.material_override = _core_mat
	beacon.position.y = 7.9
	_model_root.add_child(beacon)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.12, 0.06)
	_light.light_energy = 6.0
	_light.omni_range = 14.0
	_light.position.y = 4.4
	add_child(_light)
	# 血条
	_bar = Node3D.new()
	_bar.position.y = 8.4
	add_child(_bar)
	var bg := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 0.12)
	bg.mesh = q
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.02, 0.02, 0.03, 0.8)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg.material_override = bm
	_bar.add_child(bg)
	var fill := MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(1.92, 0.07)
	fill.mesh = q2
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.2, 0.1, 0.95)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fill.material_override = fm
	_bar.add_child(fill)
	_bar_fill = fill
	Audio.sfx_at("sfx_alarm", global_position, -2.0, 0.8, 60.0)

func _process(delta: float) -> void:
	_time += delta
	if not alive:
		return
	if _ring:
		_ring.rotation.z += delta * 1.4
		_ring.rotation.y += delta * 0.7
		_ring.position.y = 4.4 + sin(_time * 1.4) * 0.15
	if _core_mat:
		_core_mat.emission_energy_multiplier = 5.0 + sin(_time * 5.0) * 1.8
	if _light:
		_light.light_energy = 5.0 + sin(_time * 5.0) * 1.0
	_hit_flash = move_toward(_hit_flash, 0.0, delta * 8.0)
	if _model_root:
		_model_root.rotation.y += delta * 0.15
	if _bar and _bar_fill and max_hp > 0.0:
		var pct := clampf(hp / max_hp, 0.0, 1.0)
		_bar.visible = pct < 0.999
		_bar_fill.scale.x = maxf(0.001, pct)
		_bar_fill.position.x = -(1.0 - pct) * 0.96

func take_damage(amount: float, point: Vector3, headshot: bool = false, dir: Vector3 = Vector3.ZERO) -> void:
	if not alive:
		return
	hp -= amount
	_hit_flash = 1.0
	if fx:
		fx.spark_burst(point, dir, Color(1.0, 0.45, 0.2), 8, 5.0)
	if hp <= 0.0:
		_destroy()

func _destroy() -> void:
	if not alive:
		return
	alive = false
	GameState.add_score(600)
	if fx:
		fx.explosion(global_position + Vector3(0, 3.0, 0), 2.2, Color(1.0, 0.35, 0.1))
		fx.ring(global_position + Vector3(0, 0.2, 0), Color(1.0, 0.2, 0.1), 18.0, 1.0)
	Audio.sfx_at("sfx_explosion", global_position, 5.0, 0.7, 120.0)
	emit_signal("destroyed", self)
	queue_free()

func is_head_point(_p: Vector3) -> bool:
	return false

func is_dead() -> bool:
	return not alive
