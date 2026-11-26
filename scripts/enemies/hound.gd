class_name Hound
extends CharacterBody3D
## 地面猎犬机甲：冲刺、扑咬、被击退。

signal died(hound: Hound)

var kind := "hound"
var player: Player
var fx: FX
var alive := true
var hp := 140.0
var max_hp := 140.0
var speed := 7.2
var damage := 18.0
var score_value := 170
var model: Dictionary
var model_root: Node3D
var legs: Array[Node3D] = []
var eye: MeshInstance3D
var eye_mat: StandardMaterial3D
var _time := 0.0
var _attack_cd := 1.0
var _hit_flash := 0.0
var _dead_t := 0.0
var _jump_cd := 0.0
var _health_bar: Node3D
var _health_fill: MeshInstance3D
var _health_mat: StandardMaterial3D
var killed_by_headshot := false

func setup(pos: Vector3, p_player: Player, p_fx: FX) -> void:
	position = pos
	player = p_player
	fx = p_fx
	add_to_group("enemies")

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(55.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 1.3
	cs.shape = cap
	cs.position.y = 0.75
	add_child(cs)
	model = EnemyModels.hound()
	model_root = model["root"]
	add_child(model_root)
	legs = model["legs"]
	eye = model["eye"]
	eye_mat = model["eye_mat"]
	_build_health()
	Audio.sfx_at("sfx_drone_hum", global_position, -16.0, 0.55, 15.0)

func _build_health() -> void:
	_health_bar = Node3D.new()
	_health_bar.position = Vector3(0, 1.9, 0)
	add_child(_health_bar)
	var bg := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 0.1)
	bg.mesh = q
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.02, 0.02, 0.03, 0.8)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg.material_override = bm
	_health_bar.add_child(bg)
	var fill := MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(0.94, 0.055)
	fill.mesh = q2
	_health_mat = StandardMaterial3D.new()
	_health_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_health_mat.albedo_color = Color(1.0, 0.3, 0.2, 0.95)
	_health_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_health_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fill.material_override = _health_mat
	_health_bar.add_child(fill)
	_health_fill = fill
	_health_bar.visible = false

func _physics_process(delta: float) -> void:
	_time += delta
	if not alive:
		_dead_t += delta
		model_root.rotation.z += delta * 3.0
		model_root.position.y -= delta * 0.3
		if _dead_t > 0.7:
			queue_free()
		return
	_hit_flash = move_toward(_hit_flash, 0.0, delta * 9.0)
	if eye_mat:
		eye_mat.emission_energy_multiplier = 7.0 + sin(_time * 8.0) * 1.5

	if player == null or player.dead:
		velocity.x = move_toward(velocity.x, 0, delta * 8)
		velocity.z = move_toward(velocity.z, 0, delta * 8)
		velocity.y -= 22.0 * delta
		move_and_slide()
		return

	var to_p := player.global_position - global_position
	to_p.y = 0
	var dist := to_p.length()
	var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD

	# 前方障碍检测 → 绕行 / 跳
	var fwd_from := global_position + Vector3(0, 0.7, 0)
	var q := PhysicsRayQueryParameters3D.create(fwd_from, fwd_from + dir * 1.7, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and dist > 2.0:
		var n: Vector3 = hit["normal"]
		var side := n.cross(Vector3.UP).normalized()
		if side.dot(dir) < 0.0:
			side = -side
		dir = (dir * 0.35 + side * 0.85).normalized()
		_jump_cd -= delta
		if _jump_cd <= 0.0:
			_jump_cd = 1.4
			velocity.y = 6.0

	var want := dir * speed
	velocity.x = move_toward(velocity.x, want.x, delta * 26.0)
	velocity.z = move_toward(velocity.z, want.z, delta * 26.0)
	velocity.y -= 22.0 * delta
	move_and_slide()
	if is_on_wall() and is_on_floor():
		velocity.y = 5.5

	# 朝向
	if dist > 0.1:
		var yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 9.0, 0, 1))
	# 腿部奔跑动画
	var sp := Vector2(velocity.x, velocity.z).length()
	for i in legs.size():
		var leg := legs[i]
		var ph := _time * (6.0 + sp * 1.2) + float(i) * 1.6
		leg.rotation.x = sin(ph) * 0.55 * clampf(sp / 6.0, 0.0, 1.0)
	# 身体起伏
	model_root.position.y = absf(sin(_time * 10.0)) * 0.04 * clampf(sp / 6.0, 0, 1)

	# 攻击
	_attack_cd -= delta
	if dist < 2.5 and _attack_cd <= 0.0:
		_attack_cd = 1.15
		player.take_damage(damage, global_position)
		velocity += dir * 6.0
		if fx:
			fx.spark_burst(player.global_position + Vector3(0, 1.0, 0), Vector3.UP, Color(1.0, 0.2, 0.1), 12, 4.0)
		Audio.sfx_at("sfx_hit", global_position, -3.0, 0.7, 30.0)

	if _health_bar:
		var pct := clampf(hp / max_hp, 0.0, 1.0)
		_health_bar.visible = pct < 0.999
		_health_fill.scale.x = maxf(0.001, pct)
		_health_fill.position.x = -(1.0 - pct) * 0.47
		_health_mat.albedo_color = Color(1.0, 0.25, 0.2, 0.95) if pct < 0.35 else Color(1.0, 0.7, 0.2, 0.95)

func take_damage(amount: float, point: Vector3, headshot: bool = false, dir: Vector3 = Vector3.ZERO) -> void:
	if not alive:
		return
	hp -= amount
	_hit_flash = 1.0
	velocity += dir * 2.2
	if fx and randf() < 0.6:
		fx.spark_burst(point, dir, Color(1.0, 0.8, 0.45), 6, 4.0)
	if hp <= 0.0:
		_die(headshot)

func _die(headshot: bool) -> void:
	if not alive:
		return
	alive = false
	killed_by_headshot = headshot
	GameState.add_score(score_value + (50 if headshot else 0))
	GameState.kills += 1
	if headshot:
		GameState.headshots += 1
	if fx:
		fx.explosion(global_position + Vector3(0, 0.8, 0), 1.0, Color(1.0, 0.4, 0.12))
	Audio.sfx_at("sfx_explosion", global_position, -3.0, 1.3, 55.0)
	emit_signal("died", self)

func is_head_point(p: Vector3) -> bool:
	return p.y > global_position.y + 1.15 and p.distance_to(global_position + Vector3(0, 1.3, 0)) < 0.75

func is_dead() -> bool:
	return not alive
