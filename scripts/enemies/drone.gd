class_name Drone
extends CharacterBody3D
## 悬浮无人机：侦察 / 重炮 / 狙击 / 自爆。

signal died(drone: Drone)

var kind := "scout"
var player: Player
var fx: FX
var director: Node
var alive := true
var hp := 90.0
var max_hp := 90.0
var speed := 6.0
var scale_f := 1.0
var orbit_r := 10.0
var base_y := 4.0
var fire_interval := 1.8
var fire_cd := 1.0
var proj_speed := 26.0
var damage := 9.0
var score_value := 100
var radius := 0.55
var eye_local := Vector3(0, 0.02, -0.52)

var model: Dictionary
var model_root: Node3D
var eye: MeshInstance3D
var eye_mat: StandardMaterial3D
var ring1: MeshInstance3D
var ring2: MeshInstance3D
var muzzle: Node3D
var shell_mats: Array = []

var _time := 0.0
var _phase := 0.0
var _strafe := 0.0
var _strafe_dir := 1.0
var _strafe_t := 2.0
var _spawn_t := 0.0
var _hit_flash := 0.0
var _dead_t := 0.0
var _burst := 0
var _burst_t := 0.0
var _charge := 0.0
var _laser: MeshInstance3D
var _health_bar: Node3D
var _health_fill: MeshInstance3D
var _health_fill_mat: StandardMaterial3D
var _firing_los := false
var killed_by_headshot := false
var _desired := Vector3.ZERO

func setup(p_kind: String, pos: Vector3, p_player: Player, p_fx: FX, p_director: Node = null) -> void:
	kind = p_kind
	position = pos
	player = p_player
	fx = p_fx
	director = p_director
	_configure()
	add_to_group("enemies")

func _configure() -> void:
	match kind:
		"gunner":
			max_hp = 230.0
			speed = 3.8
			orbit_r = 12.0
			base_y = 4.8
			fire_interval = 2.9
			proj_speed = 22.0
			damage = 8.0
			score_value = 240
			scale_f = 1.5
			radius = 0.78
			eye_local = Vector3(0, 0.03, -0.78)
		"sniper":
			max_hp = 110.0
			speed = 4.8
			orbit_r = 22.0
			base_y = 6.4
			fire_interval = 3.6
			proj_speed = 58.0
			damage = 26.0
			score_value = 200
			scale_f = 1.15
			radius = 0.62
			eye_local = Vector3(0, 0.02, -1.18)
		"kamikaze":
			max_hp = 55.0
			speed = 11.0
			orbit_r = 0.0
			base_y = 3.2
			fire_interval = 99.0
			damage = 38.0
			score_value = 130
			scale_f = 0.92
			radius = 0.5
			eye_local = Vector3(0, 0.02, -0.5)
		_:
			max_hp = 90.0
			speed = 7.0
			orbit_r = 9.5
			base_y = 4.0
			fire_interval = 1.85
			proj_speed = 27.0
			damage = 9.0
			score_value = 110
			scale_f = 1.0
			radius = 0.55
	hp = max_hp
	_phase = randf() * TAU
	_strafe = randf() * TAU
	_strafe_t = randf_range(1.2, 3.2)
	_strafe_dir = 1.0 if randf() < 0.5 else -1.0
	fire_cd = randf_range(0.7, 1.8)

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = radius * scale_f
	cs.shape = sp
	add_child(cs)
	model = EnemyModels.drone(kind)
	model_root = model["root"]
	add_child(model_root)
	eye = model["eye"]
	eye_mat = model["eye_mat"]
	ring1 = model["ring1"]
	ring2 = model["ring2"]
	muzzle = model["muzzle"]
	shell_mats = model["shell_mats"]
	model_root.scale = Vector3.ONE * 0.02 * scale_f
	var tw := create_tween()
	tw.tween_property(model_root, "scale", Vector3.ONE * scale_f, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_build_health_bar()
	if kind == "sniper":
		_build_laser()
	if fx:
		fx.ring(global_position, Color(0.25, 0.75, 1.0), 3.0 * scale_f, 0.45)
		Audio.sfx_at("sfx_ui_click", global_position, -4.0, 0.6, 35.0)

func _build_health_bar() -> void:
	_health_bar = Node3D.new()
	_health_bar.position = Vector3(0, 1.15 * scale_f, 0)
	add_child(_health_bar)
	var bg := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.15, 0.12)
	bg.mesh = qm
	bg.material_override = _bar_mat(Color(0.02, 0.02, 0.03, 0.75))
	bg.position.z = 0.002
	_health_bar.add_child(bg)
	var fill := MeshInstance3D.new()
	var qm2 := QuadMesh.new()
	qm2.size = Vector2(1.08, 0.065)
	fill.mesh = qm2
	_health_fill_mat = _bar_mat(Color(0.3, 1.0, 0.55, 0.95))
	fill.material_override = _health_fill_mat
	fill.position.z = 0.004
	_health_bar.add_child(fill)
	_health_fill = fill
	_health_bar.visible = false

func _bar_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = false
	return m

func _build_laser() -> void:
	_laser = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.012, 0.012, 1.0)
	_laser.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(2.0, 0.1, 0.05, 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_laser.material_override = m
	_laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_laser.visible = false
	get_parent().add_child(_laser)
	_laser.top_level = true

func _physics_process(delta: float) -> void:
	_time += delta
	if not alive:
		_dead_t += delta
		global_position.y -= delta * 3.2
		model_root.rotation.z += delta * 6.0
		model_root.rotation.x += delta * 2.0
		model_root.scale = model_root.scale.lerp(Vector3.ONE * 0.01, delta * 6.0)
		if _dead_t > 0.5:
			queue_free()
		return

	_spawn_t += delta
	_hit_flash = move_toward(_hit_flash, 0.0, delta * 8.0)
	for m in shell_mats:
		var sm := m as StandardMaterial3D
		if _hit_flash > 0.01:
			sm.emission_enabled = true
			sm.emission = Color(1.0, 0.45, 0.1)
			sm.emission_energy_multiplier = _hit_flash * 1.6
		else:
			sm.emission_enabled = false
	if eye_mat:
		var charge_k := 0.0
		if kind == "sniper":
			charge_k = clampf(_charge / 1.25, 0.0, 1.0)
		eye_mat.emission_energy_multiplier = 6.0 + charge_k * 8.0 + sin(_time * 6.0 + _phase) * 0.8
	if ring1:
		ring1.rotation.z += delta * 2.4
	if ring2:
		ring2.rotation.x += delta * 1.7

	if player == null or player.dead:
		velocity = velocity.lerp(Vector3.ZERO, delta * 2.0)
		move_and_slide()
		if _laser:
			_laser.visible = false
		return

	var pcenter := player.global_position + Vector3(0, 1.15, 0)
	var to_p := pcenter - global_position
	var dist := to_p.length()

	# 目标点
	if kind == "kamikaze":
		_desired = (pcenter - global_position).normalized() * speed
		if dist < 3.3 and _spawn_t > 0.8:
			_explode()
			return
	else:
		_strafe_t -= delta
		if _strafe_t <= 0.0:
			_strafe_t = randf_range(1.4, 3.6)
			_strafe_dir *= -1.0
			orbit_r = clampf(orbit_r + randf_range(-1.4, 1.4), 7.0 if kind != "sniper" else 18.0, 13.0 if kind != "sniper" else 28.0)
		_strafe += delta * 0.55 * _strafe_dir
		var tx := player.global_position.x + cos(_strafe) * orbit_r
		var tz := player.global_position.z + sin(_strafe) * orbit_r
		var ty := base_y + sin(_time * 1.1 + _phase) * 0.55
		var target := Vector3(tx, ty, tz)
		_desired = (target - global_position)
		var dl := _desired.length()
		if dl > 0.01:
			_desired = _desired / dl * minf(speed, dl * 0.9)

	# 分离
	var _others = director.get("enemies") if director != null else null
	if _others is Array:
		for o in _others:
			if o == self or not is_instance_valid(o) or not o.alive:
				continue
			var dv: Vector3 = global_position - o.global_position
			var d2 := dv.length()
			if d2 < 2.4 and d2 > 0.01:
				_desired += dv / d2 * (2.4 - d2) * 2.2

	velocity = velocity.lerp(_desired, clampf(delta * 3.2, 0.0, 1.0))
	move_and_slide()
	global_position.x = clampf(global_position.x, -84.0, 84.0)
	global_position.z = clampf(global_position.z, -84.0, 84.0)
	global_position.y = clampf(global_position.y, 2.2, 13.0)

	# 朝向玩家
	if to_p.length() > 0.1:
		var want := Basis.looking_at(to_p.normalized(), Vector3.UP)
		var q := Quaternion(want)
		quaternion = quaternion.slerp(q, clampf(delta * 4.5, 0.0, 1.0))
	# 轻微侧倾
	model_root.rotation.z = lerp(model_root.rotation.z, -_strafe_dir * 0.12, clampf(delta * 3.0, 0, 1))

	# 视线
	var eye_pos := eye.global_position
	var q2 := PhysicsRayQueryParameters3D.create(eye_pos, pcenter, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q2)
	_firing_los = hit.is_empty()

	if kind == "sniper":
		_update_sniper(delta, pcenter, dist, eye_pos)
	elif kind == "gunner":
		_update_gunner(delta, eye_pos, dist)
	else:
		_update_scout(delta, eye_pos, dist)

	# 血条
	if _health_bar:
		var pct := clampf(hp / max_hp, 0.0, 1.0)
		_health_bar.visible = pct < 0.999
		if _health_fill:
			_health_fill.scale.x = maxf(0.001, pct)
			_health_fill.position.x = -(1.0 - pct) * 0.54
		if _health_fill_mat:
			_health_fill_mat.albedo_color = Color(1.0, 0.25, 0.2, 0.95) if pct < 0.3 else Color(1.0, 0.7, 0.2, 0.95) if pct < 0.6 else Color(0.3, 1.0, 0.55, 0.95)

func _update_scout(delta: float, eye_pos: Vector3, dist: float) -> void:
	if not _firing_los or dist > 30.0:
		fire_cd -= delta * 0.25
		return
	fire_cd -= delta
	if fire_cd <= 0.0:
		fire_cd = fire_interval + randf_range(-0.2, 0.2)
		_shoot(eye_pos, 1, 8.0)

func _update_gunner(delta: float, eye_pos: Vector3, dist: float) -> void:
	if _burst > 0:
		_burst_t -= delta
		if _burst_t <= 0.0:
			_burst -= 1
			_burst_t = 0.11
			_shoot(eye_pos, 1, 5.5, 3)
		return
	if not _firing_los or dist > 34.0:
		fire_cd -= delta * 0.25
		return
	fire_cd -= delta
	if fire_cd <= 0.0:
		fire_cd = fire_interval + randf_range(-0.25, 0.25)
		_burst = 3
		_burst_t = 0.0

func _update_sniper(delta: float, pcenter: Vector3, dist: float, eye_pos: Vector3) -> void:
	if not _firing_los or dist > 42.0:
		_charge = maxf(0.0, _charge - delta * 2.0)
		if _laser:
			_laser.visible = false
		return
	_charge += delta
	fire_cd -= delta
	if _laser:
		_laser.visible = true
		var d := pcenter - eye_pos
		var length := d.length()
		_laser.global_position = eye_pos + d * 0.5
		_laser.look_at(pcenter, Vector3.UP)
		_laser.scale = Vector3(1, 1, length)
		var lm := _laser.material_override as StandardMaterial3D
		lm.albedo_color = Color(2.4, 0.08, 0.03, 0.55 + 0.45 * clampf(_charge / 1.25, 0, 1))
	if _charge >= 1.25 and fire_cd <= 0.0:
		_charge = 0.0
		fire_cd = fire_interval
		if _laser:
			_laser.visible = false
		_shoot(eye_pos, 1, 0.5, 1, true)

func _shoot(eye_pos: Vector3, count: int, spread_deg: float, burst: int = 1, powerful: bool = false) -> void:
	if player == null or player.dead:
		return
	var target := player.global_position + Vector3(0, 1.1, 0)
	var base_dir := (target - eye_pos).normalized()
	for i in count:
		var dir := base_dir
		var rad := deg_to_rad(spread_deg)
		dir = (dir + Vector3(randf_range(-rad, rad), randf_range(-rad, rad), randf_range(-rad, rad))).normalized()
		var p := Projectile.new()
		var col := Color(1.0, 0.28, 0.08) if not powerful else Color(1.0, 0.08, 0.05)
		if kind == "gunner":
			col = Color(1.0, 0.55, 0.15)
		p.setup(eye_pos + base_dir * 0.5, dir, proj_speed, damage, col, 0.0, player)
		get_parent().add_child(p)
	Audio.sfx_at("sfx_enemy_shot", eye_pos, -4.0, 1.1 if kind == "sniper" else 1.35, 45.0)
	if fx:
		fx.muzzle_flash(eye_pos + base_dir * 0.3, base_dir, 0.45)

func _explode() -> void:
	if not alive:
		return
	alive = false
	if fx:
		fx.explosion(global_position, 1.3, Color(1.0, 0.3, 0.08))
	if player and not player.dead:
		var d := global_position.distance_to(player.global_position + Vector3(0, 1, 0))
		if d < 4.5:
			player.take_damage(damage * (1.0 - d / 6.0), global_position)
	Audio.sfx_at("sfx_explosion", global_position, -2.0, 1.2, 60.0)
	emit_signal("died", self)
	_dead_t = 0.25
	hp = 0.0

func take_damage(amount: float, point: Vector3, headshot: bool = false, dir: Vector3 = Vector3.ZERO) -> void:
	if not alive:
		return
	hp -= amount
	_hit_flash = 1.0
	velocity += dir * 1.6
	if fx and randf() < 0.5:
		fx.spark_burst(point, dir, Color(1.0, 0.8, 0.45), 5, 4.0)
	if hp <= 0.0:
		_die(headshot)

func _die(headshot: bool) -> void:
	if not alive:
		return
	alive = false
	hp = 0.0
	killed_by_headshot = headshot
	var bonus := score_value + (60 if headshot else 0)
	GameState.add_score(bonus)
	GameState.kills += 1
	if headshot:
		GameState.headshots += 1
	if fx:
		fx.explosion(global_position, scale_f * 1.1, Color(1.0, 0.45, 0.15))
	Audio.sfx_at("sfx_explosion", global_position, -1.0, randf_range(0.95, 1.1), 70.0)
	if _laser:
		_laser.queue_free()
	emit_signal("died", self)

func is_head_point(p: Vector3) -> bool:
	if eye == null:
		return false
	return p.distance_to(eye.global_position) < 0.42 * scale_f

func is_dead() -> bool:
	return not alive

func _exit_tree() -> void:
	if _laser and is_instance_valid(_laser):
		_laser.queue_free()
