class_name Player
extends CharacterBody3D
## 第一人称控制器：移动、视角、生命/护甲、武器、手电、受伤反馈。

signal died
signal hitmarker(kill: bool, head: bool)
signal ammo_changed(mag: int, reserve: int)
signal weapon_changed(index: int)
signal health_changed(hp: float, armor: float)
signal reload_started
signal damaged(from_pos: Vector3, amount: float)
signal perk_gained(id: String)

var cam: Camera3D
var head: Node3D
var weapon: WeaponSystem
var fx: FX
var flashlight: SpotLight3D
var muzzle_light: OmniLight3D
var fill_light: OmniLight3D

var hp := 100.0
var max_hp := 100.0
var armor := 50.0
var max_armor := 50.0
var dead := false
var active := false
var pitch := 0.0
var yaw := 0.0
var recoil_pitch := 0.0
var recoil_yaw := 0.0
var crouching := false
var sprinting := false
var ads := 0.0
var hurt_flash := 0.0
var shake := 0.0
var shake_t := 0.0
var land_dip := 0.0
var roll := 0.0
var flashlight_on := true
var last_hurt := -999.0
var foot_dist := 0.0
var bob_t := 0.0
var low_hp_t := 0.0

# 升级加成
var damage_mult := 1.0
var fire_rate_mult := 1.0
var reload_mult := 1.0
var mag_mult := 1.0
var move_mult := 1.0
var crit_chance := 0.0
var lifesteal := 0.0
var regen_rate := 9.0
var regen_delay := 6.0
var spread_mult := 1.0
var damage_taken_mult := 1.0
var perks: Dictionary = {}

var _capsule: CollisionShape3D
var _shape: CapsuleShape3D
var _eye := 1.62
var _crouch_amt := 0.0
var _was_on_floor := true
var _coyote := 0.0
var _jump_buffer := 0.0
var _side_in := 0.0
var _mouse_sens := 1.0
var _time := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(52.0)
	up_direction = Vector3.UP
	_shape = CapsuleShape3D.new()
	_shape.radius = 0.34
	_shape.height = 1.8
	_capsule = CollisionShape3D.new()
	_capsule.shape = _shape
	_capsule.position.y = 0.9
	add_child(_capsule)

	head = Node3D.new()
	head.name = "Head"
	head.position.y = 1.62
	add_child(head)
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.fov = 80.0
	cam.near = 0.035
	cam.far = 450.0
	cam.current = false
	head.add_child(cam)

	weapon = WeaponSystem.new()
	weapon.name = "WeaponSystem"
	cam.add_child(weapon)
	weapon.setup(self)

	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(0.72, 0.84, 1.0)
	flashlight.light_energy = 5.0
	flashlight.spot_range = 42.0
	flashlight.spot_angle = 31.0
	flashlight.spot_angle_attenuation = 1.4
	flashlight.light_size = 0.06
	flashlight.shadow_enabled = true
	flashlight.light_cull_mask = 0x7FFFF
	flashlight.position = Vector3(0.18, -0.12, 0.0)
	cam.add_child(flashlight)

	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.72, 0.4)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 12.0
	muzzle_light.shadow_enabled = false
	cam.add_child(muzzle_light)

	fill_light = OmniLight3D.new()
	fill_light.light_color = Color(1.0, 0.86, 0.72)
	fill_light.light_energy = 0.3
	fill_light.omni_range = 2.2
	fill_light.light_cull_mask = 1 << 19
	fill_light.position = Vector3(0.22, 0.2, 0.32)
	cam.add_child(fill_light)

func reset(spawn: Vector3) -> void:
	global_position = spawn + Vector3(0, 0.1, 0)
	velocity = Vector3.ZERO
	hp = max_hp
	armor = max_armor
	dead = false
	active = true
	pitch = 0.0
	yaw = 0.0
	recoil_pitch = 0.0
	recoil_yaw = 0.0
	crouching = false
	sprinting = false
	ads = 0.0
	hurt_flash = 0.0
	shake = 0.0
	land_dip = 0.0
	roll = 0.0
	last_hurt = -999.0
	foot_dist = 0.0
	_crouch_amt = 0.0
	_shape.height = 1.8
	_capsule.position.y = 0.9
	_eye = 1.62
	head.position = Vector3(0, _eye, 0)
	head.rotation = Vector3(0, 0, 0)
	weapon.reset()
	weapon.view_root.visible = true
	if flashlight:
		flashlight_on = true
	emit_signal("health_changed", hp, armor)
	emit_signal("ammo_changed", weapon.mags[0], weapon.reserves[0])

func reset_perks() -> void:
	max_hp = 100.0
	max_armor = 50.0
	damage_mult = 1.0
	fire_rate_mult = 1.0
	reload_mult = 1.0
	mag_mult = 1.0
	move_mult = 1.0
	crit_chance = 0.0
	lifesteal = 0.0
	regen_rate = 9.0
	regen_delay = 6.0
	spread_mult = 1.0
	damage_taken_mult = 1.0
	perks.clear()

func apply_perk(id: String) -> void:
	perks[id] = int(perks.get(id, 0)) + 1
	match id:
		"dmg":
			damage_mult += 0.15
		"rate":
			fire_rate_mult += 0.12
		"reload":
			reload_mult *= 0.78
		"mag":
			mag_mult += 0.3
			weapon.top_up_mags()
		"move":
			move_mult += 0.09
		"hp":
			max_hp += 25.0
			hp = minf(max_hp, hp + 35.0)
		"armor":
			max_armor += 30.0
			armor = max_armor
		"crit":
			crit_chance += 0.12
		"leech":
			lifesteal += 3.0
		"regen":
			regen_rate += 6.0
			regen_delay = maxf(1.5, regen_delay - 1.5)
		"spread":
			spread_mult *= 0.82
		"plating":
			damage_taken_mult *= 0.88
	emit_signal("perk_gained", id)
	emit_signal("health_changed", hp, armor)

func _unhandled_input(event: InputEvent) -> void:
	if not active or dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := 0.0022 * GameState.mouse_sens * (1.0 - ads * 0.28)
		var rel: Vector2 = event.relative
		yaw -= rel.x * sens
		pitch -= rel.y * sens * (-1.0 if GameState.invert_y else 1.0)
		pitch = clampf(pitch, -1.45, 1.42)
		weapon.mouse_dx += rel.x
		weapon.mouse_dy += rel.y
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			weapon.switch_to((weapon.current - 1 + WeaponSystem.DATA.size()) % WeaponSystem.DATA.size())
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			weapon.switch_to((weapon.current + 1) % WeaponSystem.DATA.size())

func _physics_process(delta: float) -> void:
	if dead:
		velocity.y -= 22.0 * delta
		move_and_slide()
		return
	if not active:
		return
	_time += delta
	var k_crouch := Input.is_action_pressed("crouch")
	var want_sprint := Input.is_action_pressed("sprint") and Input.is_action_pressed("move_forward") \
		and not k_crouch and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var firing := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	sprinting = want_sprint and not firing and weapon.ads < 0.4
	crouching = k_crouch and is_on_floor()

	var fwd := 0.0
	var side := 0.0
	if Input.is_action_pressed("move_forward"):
		fwd += 1.0
	if Input.is_action_pressed("move_back"):
		fwd -= 1.0
	if Input.is_action_pressed("move_left"):
		side -= 1.0
	if Input.is_action_pressed("move_right"):
		side += 1.0
	_side_in = side
	var l := sqrt(fwd * fwd + side * side)
	if l > 0.01:
		fwd /= l
		side /= l

	var speed := 5.4 * move_mult
	if crouching:
		speed = 2.6 * move_mult
	elif sprinting:
		speed = 8.6 * move_mult
	if weapon.ads > 0.5:
		speed *= 0.72

	var sy := sin(yaw)
	var cy := cos(yaw)
	var wish := Vector3(-sy * fwd + cy * side, 0.0, -cy * fwd - sy * side) * speed
	var accel := 55.0 if is_on_floor() else 10.0
	if l < 0.01:
		accel = 42.0 if is_on_floor() else 2.0
	velocity.x = move_toward(velocity.x, wish.x, accel * delta)
	velocity.z = move_toward(velocity.z, wish.z, accel * delta)

	# 跳跃 / 土狼时间
	if is_on_floor():
		_coyote = 0.12
	else:
		_coyote = maxf(0.0, _coyote - delta)
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = 0.14
	else:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = 6.6
		_jump_buffer = 0.0
		_coyote = 0.0
		Audio.sfx("sfx_jump", -10.0, randf_range(0.95, 1.05))
	velocity.y -= 22.0 * delta
	if velocity.y < -32.0:
		velocity.y = -32.0

	_was_on_floor = is_on_floor()
	move_and_slide()
	if not _was_on_floor and is_on_floor():
		if velocity.y < -3.0:
			land_dip = clampf(-velocity.y / 22.0, 0.0, 1.0) * 0.13
			Audio.sfx("sfx_land", -8.0, randf_range(0.92, 1.05))
			add_shake(0.16, 0.12)
		velocity.y = 0.0

	# 脚步
	var hs := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hs > 1.0:
		foot_dist += hs * delta
		var stride := 1.05 if sprinting else (0.75 if crouching else 0.92)
		if foot_dist > stride:
			foot_dist = 0.0
			var n := randi_range(1, 3)
			Audio.sfx_at("sfx_step_wet%d" % n, global_position + Vector3(randf_range(-0.15, 0.15), 0.05, randf_range(-0.15, 0.15)),
				-14.0 if crouching else -10.0, randf_range(0.92, 1.08), 22.0)

	# 蹲伏高度
	_crouch_amt = move_toward(_crouch_amt, 1.0 if crouching else 0.0, delta * 7.0)
	var cap_h := lerpf(1.8, 1.2, _crouch_amt)
	_shape.height = cap_h
	_capsule.position.y = cap_h * 0.5
	_eye = lerpf(1.62, 1.12, _crouch_amt)

	# 脱战回血
	var t := Time.get_ticks_msec() / 1000.0
	if t - last_hurt > regen_delay and hp < max_hp and not dead:
		hp = minf(max_hp, hp + regen_rate * delta)
		if int(t * 3.0) % 3 == 0:
			emit_signal("health_changed", hp, armor)

func _process(delta: float) -> void:
	if dead:
		head.position.y = move_toward(head.position.y, 0.42, delta * 2.2)
		head.rotation.z = move_toward(head.rotation.z, 0.72, delta * 1.6)
		return
	if not active:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var firing := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var aiming := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if Input.is_action_just_pressed("reload"):
		weapon.start_reload()
	if Input.is_action_just_pressed("weapon_1"):
		weapon.switch_to(0)
	if Input.is_action_just_pressed("weapon_2"):
		weapon.switch_to(1)
	if Input.is_action_just_pressed("weapon_3"):
		weapon.switch_to(2)
	if Input.is_action_just_pressed("weapon_4"):
		weapon.switch_to(3)
	if Input.is_action_just_pressed("flashlight"):
		flashlight_on = not flashlight_on
		Audio.sfx("sfx_ui_click", -8.0, 1.6)

	weapon.tick(delta, firing, aiming, sprinting, Vector2(velocity.x, velocity.z).length(), crouching, is_on_floor())
	ads = weapon.ads

	var target_fov := GameState.fov + weapon.sprint_pose * 5.0 - ads * 26.0
	cam.fov = lerpf(cam.fov, target_fov, clampf(delta * 12.0, 0.0, 1.0))

	# 头部：呼吸 / 走动 / 落地下沉 / 摇摆
	var hs := Vector2(velocity.x, velocity.z).length()
	var amp := clampf(hs / 8.6, 0.0, 1.0) * (1.0 - ads * 0.8)
	bob_t += delta * (5.0 + hs * 0.9)
	var bob_y := sin(bob_t * 2.0) * 0.016 * amp
	var bob_x := cos(bob_t) * 0.012 * amp
	roll = lerpf(roll, -_side_in * 0.018 * (1.0 - ads * 0.5), clampf(delta * 6.0, 0, 1))
	land_dip = move_toward(land_dip, 0.0, delta * 5.0)
	shake = move_toward(shake, 0.0, delta * 2.6)
	var sh := shake * 0.01
	head.position = Vector3(bob_x, _eye + bob_y - land_dip, 0.0)
	head.rotation = Vector3(
		pitch + recoil_pitch * 0.18 + sin(t * 41.0) * sh,
		yaw + recoil_yaw * 0.18 + cos(t * 37.0) * sh,
		roll + sin(t * 23.0) * sh * 0.5
	)

	flashlight.light_energy = 5.0 if flashlight_on else 0.0
	muzzle_light.light_energy = move_toward(muzzle_light.light_energy, 0.0, delta * 90.0)
	recoil_pitch = move_toward(recoil_pitch, 0.0, delta * 1.4)
	recoil_yaw = move_toward(recoil_yaw, 0.0, delta * 4.0)
	hurt_flash = move_toward(hurt_flash, 0.0, delta * 2.4)

	# 低血量心跳
	if hp < 30.0 and not dead:
		low_hp_t -= delta
		if low_hp_t <= 0.0:
			low_hp_t = 0.95
			Audio.sfx("sfx_heartbeat", -12.0, 1.0)

func add_shake(amount: float, duration: float = 0.2) -> void:
	shake = minf(1.0, shake + amount)
	shake_t = maxf(shake_t, duration)

func take_damage(amount: float, from_pos: Vector3 = Vector3.ZERO) -> void:
	if dead or amount <= 0.0:
		return
	var applied := amount * damage_taken_mult
	var absorbed := minf(armor, applied * 0.62)
	armor -= absorbed
	applied -= absorbed
	hp -= applied
	last_hurt = Time.get_ticks_msec() / 1000.0
	hurt_flash = 1.0
	add_shake(0.35, 0.25)
	Audio.sfx("sfx_hurt", -5.0, randf_range(0.94, 1.04))
	emit_signal("damaged", from_pos, amount)
	emit_signal("health_changed", hp, armor)
	if hp <= 0.0:
		hp = 0.0
		_die()

func _die() -> void:
	if dead:
		return
	dead = true
	active = false
	weapon.view_root.visible = false
	Audio.sfx("sfx_defeat", -6.0, 1.0)
	emit_signal("died")

func heal(amount: float) -> void:
	if amount <= 0.0:
		return
	var before := hp
	hp = minf(max_hp, hp + amount)
	if hp != before:
		emit_signal("health_changed", hp, armor)

func add_armor(amount: float) -> void:
	armor = minf(max_armor, armor + amount)
	emit_signal("health_changed", hp, armor)

func refill_ammo(fraction: float) -> void:
	weapon.add_ammo(fraction)

func get_speed_ratio() -> float:
	return clampf(Vector2(velocity.x, velocity.z).length() / 8.6, 0.0, 1.0)

func is_head_point(_p: Vector3) -> bool:
	return false

func is_dead() -> bool:
	return dead
