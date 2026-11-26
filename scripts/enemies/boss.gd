class_name Boss
extends CharacterBody3D
## 区域守夜人 WARDEN：多阶段 Boss，光束 / 导弹 / 召唤 / 冲击波。

signal died(boss: Boss)
signal health_changed(hp: float, max_hp: float)

var player: Player
var fx: FX
var director: Node
var alive := true
var hp := 2800.0
var max_hp := 2800.0
var phase := 1
var display_name := "守夜人 · WARDEN"
var model: Dictionary
var model_root: Node3D
var eye: MeshInstance3D
var eye_mat: StandardMaterial3D
var ring1: MeshInstance3D
var ring2: MeshInstance3D
var ring3: MeshInstance3D
var shell_mats: Array = []
var _time := 0.0
var _attack_cd := 3.0
var _attack_i := 0
var _charge := 0.0
var _beam_t := 0.0
var _beam_active := false
var _beam_node: MeshInstance3D
var _beam_target := Vector3.ZERO
var _beam_sweep := 0.0
var _rings: Array[Dictionary] = []
var _hit_flash := 0.0
var _dead_t := 0.0
var _death_burst := 0.0
var _orbit := 0.0
var _spawn_t := 0.0
var _base_y := 9.0
var _eye_local := Vector3(0, 0.05, -1.5)

func setup(pos: Vector3, p_player: Player, p_fx: FX, p_director: Node, wave: int = 5) -> void:
	position = pos
	player = p_player
	fx = p_fx
	director = p_director
	max_hp = 2800.0 if wave <= 5 else 5200.0
	hp = max_hp
	if wave > 5:
		display_name = "母巢代行者 · MOTHER'S HAND"
		_base_y = 10.0
	add_to_group("enemies")
	add_to_group("boss")

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 3.0
	cs.shape = sp
	add_child(cs)
	model = EnemyModels.boss()
	model_root = model["root"]
	add_child(model_root)
	eye = model["eye"]
	eye_mat = model["eye_mat"]
	ring1 = model["ring1"]
	ring2 = model["ring2"]
	ring3 = model["ring3"]
	shell_mats = model["shell_mats"]
	model_root.scale = Vector3.ONE * 0.05
	var tw := create_tween()
	tw.tween_property(model_root, "scale", Vector3.ONE * 1.55, 1.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_build_beam()
	var core_light := OmniLight3D.new()
	core_light.light_color = Color(1.0, 0.12, 0.06)
	core_light.light_energy = 10.0
	core_light.omni_range = 22.0
	core_light.shadow_enabled = false
	core_light.position = Vector3(0, 0, -1.0)
	add_child(core_light)
	var back_light := OmniLight3D.new()
	back_light.light_color = Color(0.2, 0.7, 1.0)
	back_light.light_energy = 5.0
	back_light.omni_range = 16.0
	back_light.shadow_enabled = false
	back_light.position = Vector3(0, 0, 1.5)
	add_child(back_light)
	if player:
		look_at(player.global_position + Vector3(0, 1.0, 0), Vector3.UP)
	Audio.sfx_at("sfx_boss_roar", global_position, 4.0, 0.85, 120.0)
	if fx:
		fx.ring(global_position, Color(1.0, 0.15, 0.1), 16.0, 1.2)

func _build_beam() -> void:
	_beam_node = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.35
	cm.bottom_radius = 0.35
	cm.height = 1.0
	cm.radial_segments = 10
	_beam_node.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(4.0, 0.3, 0.1, 0.85)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.15, 0.05)
	m.emission_energy_multiplier = 4.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_node.material_override = m
	_beam_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_node.visible = false
	get_parent().add_child(_beam_node)
	_beam_node.top_level = true

func _physics_process(delta: float) -> void:
	_time += delta
	if not alive:
		_death_update(delta)
		return
	_spawn_t += delta
	_hit_flash = move_toward(_hit_flash, 0.0, delta * 7.0)
	for m in shell_mats:
		var sm := m as StandardMaterial3D
		if _hit_flash > 0.01:
			sm.emission_enabled = true
			sm.emission = Color(1.0, 0.4, 0.1)
			sm.emission_energy_multiplier = _hit_flash * 1.8
		else:
			sm.emission_enabled = false
	if ring1: ring1.rotation.z += delta * 0.6
	if ring2: ring2.rotation.x += delta * 0.9
	if ring3: ring3.rotation.y += delta * 0.4
	if eye_mat:
		eye_mat.emission_energy_multiplier = 8.0 + sin(_time * 3.2) * 2.0 + (6.0 if phase == 2 else 0.0)

	if player == null or player.dead:
		return
	# 移动：缓慢环绕广场
	_orbit += delta * 0.09
	var target := Vector3(cos(_orbit) * 15.0, _base_y + sin(_time * 0.6) * 1.0, sin(_orbit) * 15.0)
	var desired := target - global_position
	velocity = velocity.lerp(desired * 0.55, clampf(delta * 0.8, 0, 1))
	move_and_slide()
	var to_p := player.global_position + Vector3(0, 1.2, 0) - global_position
	if to_p.length() > 0.1:
		var want := Basis.looking_at(to_p.normalized(), Vector3.UP)
		quaternion = quaternion.slerp(Quaternion(want), clampf(delta * 2.4, 0, 1))

	# 阶段
	if phase == 1 and hp < max_hp * 0.5:
		phase = 2
		_attack_cd = 1.5
		Audio.sfx_at("sfx_boss_roar", global_position, 4.0, 1.15, 120.0)
		if fx:
			fx.ring(global_position, Color(1.0, 0.6, 0.2), 20.0, 1.2)
		if eye_mat:
			eye_mat.emission = Color(0.9, 0.9, 1.0)

	# 攻击
	if _beam_active:
		_update_beam(delta)
		return
	if _charge > 0.0:
		_charge -= delta
		if _charge <= 0.0:
			_fire_beam()
		return
	_attack_cd -= delta
	if _attack_cd <= 0.0 and _spawn_t > 2.0:
		_do_attack()

	_update_rings(delta)

func _do_attack() -> void:
	_attack_i = (_attack_i + 1) % 4
	var fast := 1.0 if phase == 1 else 0.72
	match _attack_i:
		0:
			_start_beam_charge()
			_attack_cd = 5.0 * fast
		1:
			_launch_missiles(8 if phase == 1 else 12)
			_attack_cd = 4.2 * fast
		2:
			_summon()
			_attack_cd = 5.0 * fast
		3:
			_shockwaves()
			_attack_cd = 4.6 * fast

func _start_beam_charge() -> void:
	_charge = 1.3 if phase == 1 else 1.0
	_beam_target = player.global_position + Vector3(0, 1.0, 0)
	Audio.sfx_at("sfx_rail", global_position, 0.0, 0.45, 80.0)

func _fire_beam() -> void:
	_beam_active = true
	_beam_t = 2.2 if phase == 1 else 2.8
	_beam_sweep = 0.0
	if _beam_node:
		_beam_node.visible = true
	Audio.sfx_at("sfx_rail", global_position, 2.0, 0.8, 90.0)
	add_shake(0.5)

func _update_beam(delta: float) -> void:
	_beam_t -= delta
	_beam_sweep += delta * (1.1 if phase == 1 else 1.7)
	var eye_pos := eye.global_position
	var base_target := player.global_position + Vector3(0, 1.0, 0)
	var sweep := Vector3(cos(_beam_sweep * 2.0) * 3.0, sin(_beam_sweep) * 1.2, sin(_beam_sweep * 2.0) * 3.0)
	var want := base_target + sweep
	# 射线截断
	var q := PhysicsRayQueryParameters3D.create(eye_pos, want, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end := want
	if not hit.is_empty():
		end = hit["position"]
	if _beam_node:
		var d := end - eye_pos
		var length := d.length()
		_beam_node.global_position = eye_pos + d * 0.5
		_beam_node.look_at(end, Vector3.UP)
		_beam_node.scale = Vector3(1, length, 1)
		var m := _beam_node.material_override as StandardMaterial3D
		m.albedo_color = Color(4.0, 0.35, 0.12, 0.7 + 0.3 * sin(_time * 40.0))
	# 伤害判定
	var pc := player.global_position + Vector3(0, 1.0, 0)
	var closest := Geometry3D.get_closest_point_to_segment(pc, eye_pos, end)
	if closest.distance_to(pc) < 1.25:
		player.take_damage(48.0 * delta, eye_pos)
		if fx and randf() < 0.3:
			fx.spark_burst(pc, Vector3.UP, Color(1.0, 0.3, 0.1), 4, 3.0)
	if _beam_t <= 0.0:
		_beam_active = false
		if _beam_node:
			_beam_node.visible = false
		_attack_cd = 1.2

func _launch_missiles(count: int) -> void:
	Audio.sfx_at("sfx_enemy_shot", global_position, 3.0, 0.7, 90.0)
	var eye_pos := eye.global_position
	for i in count:
		var a := float(i) / float(count) * TAU
		var offset := Vector3(cos(a) * 2.2, randf_range(-0.8, 0.8), sin(a) * 2.2)
		var from := global_position + offset
		var dir := (player.global_position + Vector3(0, 1.2, 0) - from).normalized()
		dir += Vector3(randf_range(-0.15, 0.15), randf_range(0.1, 0.35), randf_range(-0.15, 0.15))
		var p := Projectile.new()
		p.setup(from, dir.normalized(), 17.0, 13.0, Color(1.0, 0.45, 0.1), 0.55, player)
		get_parent().add_child(p)
		if fx:
			fx.spark_burst(from, Vector3.UP, Color(1.0, 0.5, 0.15), 8, 5.0)

func _summon() -> void:
	if director == null:
		return
	if director.has_method("spawn_adds"):
		director.spawn_adds(2 if phase == 1 else 3, global_position)
	Audio.sfx_at("sfx_boss_roar", global_position, 0.0, 1.3, 90.0)

func _shockwaves() -> void:
	var pc := player.global_position
	for i in 3:
		_rings.append({"center": Vector3(pc.x, 0.05, pc.z), "t": -float(i) * 0.35, "dur": 0.85, "max": 9.0, "hit": false})
	Audio.sfx_at("sfx_explosion", player.global_position, 0.0, 0.6, 70.0)
	add_shake(0.35)

func _update_rings(delta: float) -> void:
	for i in range(_rings.size() - 1, -1, -1):
		var r: Dictionary = _rings[i]
		r["t"] += delta
		if r["t"] < 0.0:
			continue
		var p := clampf(float(r["t"]) / float(r["dur"]), 0.0, 1.0)
		var radius: float = float(r["max"]) * p
		if not bool(r["hit"]) and player and not player.dead:
			var pc := player.global_position
			var d := Vector2(pc.x - float(r["center"].x), pc.z - float(r["center"].z)).length()
			if pc.y < 1.6 and absf(d - radius) < 1.1:
				r["hit"] = true
				player.take_damage(32.0, r["center"])
		if p >= 1.0:
			_rings.remove_at(i)
	# 地面冲击波可视化用 FX 环（一次性）
	if _rings.size() > 0 and randf() < 0.5:
		var r2: Dictionary = _rings[0]
		if float(r2["t"]) >= 0.0 and float(r2["t"]) < 0.05:
			if fx:
				fx.ring(r2["center"], Color(1.0, 0.35, 0.1), float(r2["max"]), float(r2["dur"]), 0.4)

func add_shake(a: float) -> void:
	if player:
		player.add_shake(a, 0.3)

func take_damage(amount: float, point: Vector3, headshot: bool = false, dir: Vector3 = Vector3.ZERO) -> void:
	if not alive:
		return
	hp -= amount
	_hit_flash = 1.0
	emit_signal("health_changed", hp, max_hp)
	if fx and randf() < 0.6:
		fx.spark_burst(point, dir, Color(1.0, 0.7, 0.35), 8, 5.0)
	if hp <= 0.0:
		_die()

func _die() -> void:
	if not alive:
		return
	alive = false
	GameState.add_score(2500)
	GameState.kills += 1
	_beam_active = false
	if _beam_node:
		_beam_node.visible = false
	_dead_t = 0.0
	Audio.sfx_at("sfx_explosion", global_position, 6.0, 0.6, 150.0)
	add_shake(0.9)
	Engine.time_scale = 0.45
	emit_signal("died", self)

func _death_update(delta: float) -> void:
	_dead_t += delta
	_death_burst += delta
	if _death_burst > 0.16:
		_death_burst = 0.0
		if fx:
			var off := Vector3(randf_range(-3, 3), randf_range(-2, 3), randf_range(-3, 3))
			fx.explosion(global_position + off, randf_range(0.6, 1.4), Color(1.0, 0.4, 0.1))
		Audio.sfx_at("sfx_explosion", global_position, -2.0, randf_range(0.8, 1.2), 100.0)
	model_root.rotation.z += delta * 1.4
	model_root.rotation.y += delta * 0.7
	global_position.y -= delta * 1.6
	if _dead_t > 2.2:
		Engine.time_scale = 1.0
		queue_free()

func is_head_point(p: Vector3) -> bool:
	if eye == null:
		return false
	return p.distance_to(eye.global_position) < 1.3

func is_dead() -> bool:
	return not alive

func _exit_tree() -> void:
	if _beam_node and is_instance_valid(_beam_node):
		_beam_node.queue_free()
	Engine.time_scale = 1.0
