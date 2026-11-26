class_name WeaponSystem
extends Node3D
## 武器状态机：四把武器、弹药、后坐力、换弹、开镜、视图模型动画。

const DATA := [
	{
		"id": "rifle", "name": "KR-7 突击步枪", "en": "KR-7 // ASSAULT", "type": "全自动",
		"dmg": 33.0, "head": 2.5, "rpm": 720.0, "mag": 30, "reserve": 240, "reserve_max": 420,
		"reload": 1.85, "spread_hip": 1.15, "spread_ads": 0.13, "pellets": 1, "recoil": 1.0,
		"auto": true, "range": 130.0, "sound": "sfx_rifle", "pierce": 0, "charge": 0.0,
		"color": Color(0.35, 0.9, 1.0), "sight": 0.113
	},
	{
		"id": "smg", "name": "V-9 蜂刺冲锋枪", "en": "V-9 // STINGER", "type": "全自动",
		"dmg": 18.0, "head": 2.0, "rpm": 1020.0, "mag": 40, "reserve": 300, "reserve_max": 480,
		"reload": 1.45, "spread_hip": 1.65, "spread_ads": 0.42, "pellets": 1, "recoil": 0.52,
		"auto": true, "range": 90.0, "sound": "sfx_smg", "pierce": 0, "charge": 0.0,
		"color": Color(1.0, 0.55, 0.2), "sight": 0.086
	},
	{
		"id": "shotgun", "name": "M-12 破门者", "en": "M-12 // BREACHER", "type": "泵动",
		"dmg": 13.0, "head": 1.6, "rpm": 78.0, "mag": 7, "reserve": 56, "reserve_max": 84,
		"reload": 2.55, "spread_hip": 4.6, "spread_ads": 2.9, "pellets": 10, "recoil": 2.1,
		"auto": false, "range": 45.0, "sound": "sfx_shotgun", "pierce": 0, "charge": 0.0,
		"color": Color(1.0, 0.72, 0.25), "sight": 0.075
	},
	{
		"id": "rail", "name": "RG-1 雷线轨道炮", "en": "RG-1 // RAILGUN", "type": "充能穿透",
		"dmg": 150.0, "head": 2.2, "rpm": 60.0, "mag": 5, "reserve": 30, "reserve_max": 45,
		"reload": 2.35, "spread_hip": 0.65, "spread_ads": 0.03, "pellets": 1, "recoil": 2.6,
		"auto": false, "range": 160.0, "sound": "sfx_rail", "pierce": 3, "charge": 0.55,
		"color": Color(0.25, 0.95, 1.0), "sight": 0.145
	}
]

var player: Player
var models: Array[Dictionary] = []
var view_root: Node3D
var current: int = 0
var mags: Array[int] = [30, 40, 7, 5]
var reserves: Array[int] = [240, 300, 56, 30]
var fire_cd := 0.0
var reloading := false
var reload_t := 0.0
var switch_t := 0.0
var ads := 0.0
var kick := 0.0
var trigger_down := false
var trigger_prev := false
var sprint_pose := 0.0
var sway := Vector2.ZERO
var mouse_dx := 0.0
var mouse_dy := 0.0
var charge_t := 0.0
var charging := false
var bob_t := 0.0
var landed := 0.0
var shots_fired := 0
var reload_events_done := 0
var last_shot_time := 0.0
var spread_vis := 0.0

func setup(p: Player) -> void:
	player = p
	view_root = Node3D.new()
	view_root.name = "ViewModel"
	view_root.scale = Vector3.ONE * 0.64
	add_child(view_root)
	for i in DATA.size():
		var d: Dictionary = DATA[i]
		var m := WeaponModels.build(d["id"])
		var root: Node3D = m["root"]
		root.visible = false
		view_root.add_child(root)
		_set_layers(root)
		m["sight"] = d["sight"]
		m["mag_rest"] = (m["mag"] as Node3D).position
		models.append(m)
	_restore_ammo()
	switch_to(0, true)

func _set_layers(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).layers = 1 << 19
	for c in n.get_children():
		_set_layers(c)

func _restore_ammo() -> void:
	for i in DATA.size():
		mags[i] = int(DATA[i]["mag"])
		reserves[i] = int(DATA[i]["reserve"])

func reset() -> void:
	_restore_ammo()
	current = 0
	reloading = false
	reload_t = 0.0
	switch_t = 0.0
	ads = 0.0
	kick = 0.0
	charge_t = 0.0
	charging = false
	for i in models.size():
		models[i]["root"].visible = i == 0

func weapon_data() -> Dictionary:
	return DATA[current]

func current_name() -> String:
	return DATA[current]["name"]

func mag_size() -> int:
	return _mag_size_for(current)

func _mag_size_for(i: int) -> int:
	return int(round(float(DATA[i]["mag"]) * player.mag_mult))

func top_up_mags() -> void:
	for i in DATA.size():
		mags[i] = maxi(mags[i], _mag_size_for(i))
	player.emit_signal("ammo_changed", mags[current], reserves[current])

func reload_time() -> float:
	return float(DATA[current]["reload"]) * player.reload_mult

func switch_to(i: int, instant: bool = false) -> void:
	if i < 0 or i >= DATA.size():
		return
	if i == current and not instant:
		return
	if reloading:
		reloading = false
		reload_t = 0.0
	for m in models:
		m["root"].visible = false
	current = i
	models[current]["root"].visible = true
	switch_t = 1.0 if not instant else 0.0
	charge_t = 0.0
	charging = false
	if not instant:
		Audio.sfx("sfx_ui_click", -10.0, 1.5)
	player.emit_signal("weapon_changed", current)

func tick(delta: float, firing: bool, aiming: bool, sprinting: bool, speed: float, crouching: bool, on_floor: bool) -> void:
	if player == null:
		return
	fire_cd = maxf(0.0, fire_cd - delta)
	switch_t = move_toward(switch_t, 0.0, delta * 4.2)
	reload_t = minf(reload_t, reload_time())
	sprint_pose = move_toward(sprint_pose, 1.0 if sprinting and not aiming else 0.0, delta * 6.0)
	ads = move_toward(ads, 1.0 if aiming and not sprinting and not reloading and switch_t < 0.2 else 0.0, delta * 9.0)
	landed = move_toward(landed, 0.0, delta * 7.0)
	kick = move_toward(kick, 0.0, delta * 9.0)
	spread_vis = move_toward(spread_vis, current_spread(), delta * 10.0)

	# 后坐力回复
	player.recoil_pitch = move_toward(player.recoil_pitch, 0.0, delta * 2.6)
	player.recoil_yaw = move_toward(player.recoil_yaw, 0.0, delta * 6.0)

	# 换弹
	if reloading:
		reload_t += delta
		var p := clampf(reload_t / reload_time(), 0.0, 1.0)
		if p >= 1.0:
			var need := mag_size() - mags[current]
			var take := mini(need, reserves[current])
			mags[current] += take
			reserves[current] -= take
			reloading = false
			reload_t = 0.0
			Audio.sfx("sfx_ui_click", -8.0, 1.4)
			player.emit_signal("ammo_changed", mags[current], reserves[current])
		elif p > 0.8 and reload_events_done < 1:
			reload_events_done = 1
			Audio.sfx("sfx_reload", -7.0, 1.0)
		elif p > 0.55 and reload_events_done < 2:
			reload_events_done = 2
			Audio.sfx("sfx_reload", -9.0, 1.15)

	# 充能
	var can_fire := not reloading and switch_t < 0.12 and not sprinting and player.hp > 0
	var d: Dictionary = DATA[current]
	if float(d["charge"]) > 0.0:
		if firing and can_fire:
			if mags[current] <= 0:
				if trigger_prev == false:
					Audio.sfx("sfx_dry", -6.0, 1.0)
					start_reload()
			else:
				charging = true
				charge_t += delta
				if charge_t >= float(d["charge"]):
					_do_fire()
					charge_t = 0.0
					charging = false
		else:
			charging = false
			charge_t = move_toward(charge_t, 0.0, delta * 3.0)
	else:
		if firing and can_fire:
			if bool(d["auto"]) or not trigger_prev:
				if mags[current] <= 0:
					if not trigger_prev:
						Audio.sfx("sfx_dry", -6.0, 1.0)
						start_reload()
				elif fire_cd <= 0.0:
					_do_fire()
	trigger_prev = firing

	# 武器晃动 / 呼吸
	bob_t += delta * (6.0 + speed * 0.7)
	var hspeed := clampf(speed / 8.6, 0.0, 1.0)
	var bob_scale := (1.0 - ads * 0.85) * hspeed
	var bob_x := sin(bob_t) * 0.012 * bob_scale
	var bob_y := absf(cos(bob_t)) * 0.009 * bob_scale
	sway = sway.lerp(Vector2(clampf(-mouse_dx * 0.00025, -0.02, 0.02), clampf(-mouse_dy * 0.00025, -0.02, 0.02)), clampf(delta * 8.0, 0, 1))
	mouse_dx = 0.0
	mouse_dy = 0.0

	var hip := Vector3(0.2, -0.235, -0.58)
	var sight_y: float = float(models[current]["sight"]) * 0.64
	var ads_pos := Vector3(0.0, -sight_y - 0.004, -0.42)
	var base := hip.lerp(ads_pos, ads)
	base += Vector3(bob_x + sway.x, bob_y + sway.y - sprint_pose * 0.11 - landed * 0.05, kick * 0.035)
	var rot := Vector3(
		kick * 0.09 + ads * 0.0 - sprint_pose * 0.22 + player.recoil_pitch * 0.35,
		sway.x * 1.2 + (1.0 - ads) * 0.035,
		sprint_pose * 0.26 + sway.x * 1.0
	)
	if reloading:
		var p := clampf(reload_t / reload_time(), 0.0, 1.0)
		var down := sin(clampf(p / 0.22, 0.0, 1.0) * PI * 0.5)
		var up := 1.0 - clampf((p - 0.84) / 0.16, 0.0, 1.0)
		var k := down * up
		base += Vector3(-0.04 * k, -0.12 * k, 0.02 * k)
		rot += Vector3(-0.45 * k, 0.15 * k, 0.5 * k)
		# 弹匣动作
		var m: Node3D = models[current]["mag"]
		if m:
			var mt := clampf((p - 0.15) / 0.5, 0.0, 1.0)
			var out := mt * 2.0 if mt < 0.5 else (1.0 - mt) * 2.0
			var rest: Vector3 = models[current]["mag_rest"]
			m.position = rest + Vector3(0, -out * 0.16, 0)
			m.rotation.z = out * 0.4
	else:
		var mreset: Node3D = models[current]["mag"]
		if mreset:
			mreset.position = models[current]["mag_rest"]
			mreset.rotation.z = 0.0
	if switch_t > 0.0:
		base.y -= switch_t * 0.16
		rot.x -= switch_t * 0.5
	view_root.position = base
	view_root.rotation = rot

func current_spread() -> float:
	var d: Dictionary = DATA[current]
	var base := lerpf(float(d["spread_hip"]), float(d["spread_ads"]), ads)
	var move := clampf(player.velocity.length() / 8.0, 0.0, 1.0) * 1.4
	if not player.is_on_floor():
		move += 1.6
	if player.crouching:
		move *= 0.55
	return (base + move) * player.spread_mult + kick * 0.9

func start_reload() -> void:
	if reloading or switch_t > 0.15:
		return
	if mags[current] >= mag_size() or reserves[current] <= 0:
		return
	reloading = true
	reload_t = 0.0
	reload_events_done = 0
	Audio.sfx("sfx_reload", -11.0, 0.9)
	player.emit_signal("reload_started")

func add_ammo(fraction: float) -> void:
	for i in DATA.size():
		var maxr: int = int(DATA[i]["reserve_max"])
		reserves[i] = mini(maxr, reserves[i] + int(float(maxr) * fraction))
	player.emit_signal("ammo_changed", mags[current], reserves[current])

func _do_fire() -> void:
	if player == null or player.hp <= 0:
		return
	var d: Dictionary = DATA[current]
	if mags[current] <= 0:
		return
	mags[current] -= 1
	fire_cd = 60.0 / (float(d["rpm"]) * player.fire_rate_mult)
	shots_fired += 1
	GameState.shots += 1
	var now := Time.get_ticks_msec() / 1000.0
	last_shot_time = now

	var cam := player.cam
	var origin := cam.global_position
	var forward := -cam.global_transform.basis.z
	var right := cam.global_transform.basis.x
	var up := cam.global_transform.basis.y
	var spread_deg := current_spread()
	var pellets: int = int(d["pellets"])
	var hit_any := false
	var killed := false
	var head_any := false
	var end_point := origin + forward * float(d["range"])
	var pierce_left: int = int(d["pierce"])

	# 枪口位置
	var muzzle_node: Node3D = models[current]["muzzle"]
	var muzzle_pos := muzzle_node.global_position

	for p in pellets:
		var dir := forward
		if pellets > 1 or spread_deg > 0.001:
			var ang := randf() * TAU
			var rad := sqrt(randf()) * deg_to_rad(spread_deg) * (0.6 if pellets > 1 else 1.0)
			dir = (forward + right * cos(ang) * rad + up * sin(ang) * rad).normalized()
		var excluded: Array[RID] = []
		var res := _trace(origin, dir, float(d["range"]), excluded)
		var point: Vector3 = res.get("position", origin + dir * float(d["range"]))
		if res.is_empty():
			point = origin + dir * float(d["range"])
		end_point = point
		if not res.is_empty():
			var col = res["collider"]
			if col and col.has_method("take_damage"):
				var hs := false
				if col.has_method("is_head_point"):
					hs = col.is_head_point(point)
				var dmg := float(d["dmg"]) * player.damage_mult
				if hs:
					dmg *= float(d["head"])
				if randf() < player.crit_chance:
					dmg *= 2.0
					GameState.add_score(5)
				dmg *= _falloff(origin.distance_to(point))
				col.take_damage(dmg, point, hs, dir)
				hit_any = true
				if hs:
					head_any = true
				if col.has_method("is_dead") and col.is_dead():
					killed = true
				player.heal(player.lifesteal * (2.0 if hs else 1.0))
				if not hs:
					player.emit_signal("hitmarker", false, false)
				else:
					player.emit_signal("hitmarker", false, true)
				fx_impact(point, res.get("normal", -dir), "metal")
				# 穿透
				if pierce_left > 0:
					var from2 := point + dir * 0.12
					if col is CollisionObject3D:
						excluded.append((col as CollisionObject3D).get_rid())
					for k in pierce_left:
						var r2 := _trace(from2, dir, float(d["range"]), excluded)
						if r2.is_empty():
							break
						var c2 = r2["collider"]
						if c2 and c2.has_method("take_damage"):
							c2.take_damage(float(d["dmg"]) * 0.75 * player.damage_mult, r2["position"], false, dir)
							if c2 is CollisionObject3D:
								excluded.append((c2 as CollisionObject3D).get_rid())
							fx_impact(r2["position"], r2.get("normal", -dir), "metal")
							if c2.has_method("is_dead") and c2.is_dead():
								killed = true
						else:
							fx_impact(r2["position"], r2.get("normal", -dir), "concrete")
							break
			else:
				fx_impact(point, res.get("normal", -dir), "wet" if res.get("normal", Vector3.UP).y > 0.6 else "concrete")
		# 曳光
		if p < 4:
			player.fx.tracer(muzzle_pos, point, Color(1.0, 0.78, 0.48), 0.9 if pellets == 1 else 0.6)

	if hit_any:
		GameState.hits += 1
		Audio.sfx("sfx_hit", -9.0, randf_range(0.94, 1.06))
		if head_any:
			Audio.sfx("sfx_headshot", -6.0, 1.0)
	if killed:
		player.emit_signal("hitmarker", true, false)
		Audio.sfx("sfx_kill", -6.0, 1.0)

	# 视觉/听觉
	Audio.sfx(String(d["sound"]), -3.0, randf_range(0.96, 1.04))
	player.fx.muzzle_flash(muzzle_pos, forward, 1.1 if current != 2 else 1.6)
	player.muzzle_light.global_position = muzzle_pos
	player.muzzle_light.light_energy = 8.0
	player.fx.shell(origin + right * 0.16 + up * (-0.04) + forward * 0.3, right + up * 0.4)
	if current == 2:
		# 泵动
		kick = 1.4
		player.add_shake(0.22, 0.12)
	else:
		kick = minf(1.6, kick + 0.55 * float(d["recoil"]))
	# 后坐力上跳
	var rp := deg_to_rad(0.55 * float(d["recoil"])) * (1.0 - ads * 0.3)
	var ry := deg_to_rad(randf_range(-0.28, 0.28) * float(d["recoil"])) * (1.0 - ads * 0.4)
	player.pitch = clampf(player.pitch + rp, -1.45, 1.42)
	player.yaw += ry
	player.recoil_pitch += rp * 0.5
	player.recoil_yaw += ry
	player.add_shake(0.06 * float(d["recoil"]), 0.1)
	player.emit_signal("ammo_changed", mags[current], reserves[current])

func _falloff(dist: float) -> float:
	var d: Dictionary = DATA[current]
	if current == 1:
		return lerpf(1.0, 0.72, clampf((dist - 18.0) / 40.0, 0.0, 1.0))
	if current == 2:
		return lerpf(1.0, 0.35, clampf((dist - 8.0) / 28.0, 0.0, 1.0))
	if current == 3:
		return 1.0
	return lerpf(1.0, 0.82, clampf((dist - 40.0) / 60.0, 0.0, 1.0))

func _trace(from: Vector3, dir: Vector3, range_m: float, excluded: Array[RID]) -> Dictionary:
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * range_m, 0b101)
	q.collide_with_areas = false
	q.exclude = excluded
	var r := space.intersect_ray(q)
	return r

func fx_impact(pos: Vector3, normal: Vector3, kind: String) -> void:
	if player and player.fx:
		player.fx.impact(pos, normal, kind)

func get_hud() -> Dictionary:
	var d: Dictionary = DATA[current]
	return {
		"name": d["name"], "en": d["en"], "type": d["type"],
		"ammo": mags[current], "mag": mag_size(), "reserve": reserves[current],
		"reloading": reloading, "reload_p": (reload_t / reload_time()) if reloading else 0.0,
		"ads": ads, "index": current, "charge": (charge_t / float(d["charge"])) if float(d["charge"]) > 0.0 else 0.0,
		"color": d["color"], "spread": spread_vis, "sprint": sprint_pose
	}
