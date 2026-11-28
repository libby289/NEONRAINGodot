extends Node3D
## NEON RAIN — 主控：启动流程、状态机、世界/玩家/导演/UI 装配。

enum State { BOOT, MENU, PLAYING, PAUSED, UPGRADE, DEAD, VICTORY }

var state := State.BOOT
var world: Dictionary
var mats: MatLib
var world_builder: WorldBuilder
var player: Player
var fx: FX
var director: Director
var hud: HUD
var hud_layer: CanvasLayer
var menu: MenuUI
var post: PostFX
var menu_cam: Camera3D

var _menu_t := 0.0
var _run_time := 0.0
var _lightning_t := 9.0
var _flash := 0.0
var _death_pending := false
var _resume_to_upgrade := false
var _shot_path := ""
var _shot_state := "menu"
var _shot_delay := 1.2
var _autotest := false
var _autotest_full := false
var _autotest_weapon := false
var _autotest_boss := false
var _autotest_walkmap := false
var _force_map := ""
var _built_map := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_parse_args()
	if GameState.map_id not in ["city", "campus", "hospital", "port"]:
		GameState.map_id = "city"
	post = PostFX.new()
	post.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(post)
	menu = MenuUI.new()
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu)
	menu.set_boot(0.04, "初始化战术链路…")
	await get_tree().process_frame
	await get_tree().process_frame

	menu.set_boot(0.15, "生成湿沥青 / 混凝土 / 霓虹贴图…")
	await get_tree().process_frame
	world_builder = WorldBuilder.new()
	menu.set_boot(0.35, "构筑旧城第九街区…")
	await get_tree().process_frame
	var boot_map := GameState.map_id
	if _force_map != "":
		boot_map = _force_map
		GameState.map_id = boot_map
	world = world_builder.build(self, GameState.quality, boot_map)
	_built_map = boot_map
	mats = world["mats"]
	menu.set_boot(0.62, "部署清道夫外骨骼…")
	await get_tree().process_frame

	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.global_position = world["player_spawn"]
	player.active = false
	player.visible = false

	fx = FX.new()
	fx.name = "FX"
	add_child(fx)
	fx.setup(mats, player.cam, world["root"], player)
	player.fx = fx
	fx.add_to_group("fx")

	director = Director.new()
	director.name = "Director"
	add_child(director)
	director.setup(player, fx, self, world, mats)

	menu_cam = Camera3D.new()
	menu_cam.name = "MenuCamera"
	menu_cam.fov = 62.0
	menu_cam.near = 0.08
	menu_cam.far = 450.0
	add_child(menu_cam)
	menu_cam.global_position = world.get("menu_cam_pos", Vector3(20, 5.6, 24))
	menu_cam.look_at(world.get("menu_cam_target", Vector3(0, 7.0, 0)), Vector3.UP)
	menu_cam.make_current()

	hud_layer = CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	hud = HUD.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	hud_layer.add_child(hud)
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.bind(player, director, world, mats)
	hud.visible = false

	_connect_signals()
	_apply_quality(GameState.quality)
	menu.set_boot(0.86, "校准雨幕与霓虹反射…")
	await get_tree().process_frame
	var amb: Array = world.get("ambience", ["amb_rain", "amb_city"])
	Audio.ambience(String(amb[0]), String(amb[1]))
	Audio.music(String(world.get("music", "music_loop")), 0.55)
	menu.set_boot(1.0, "就绪")
	await get_tree().create_timer(0.35).timeout
	menu.hide_boot()
	menu.show_main()
	state = State.MENU
	menu_cam.make_current()
	GameState.reset_run()

	if _autotest_boss:
		await _run_boss_test()
	elif _autotest_weapon:
		await _run_weapon_test()
	elif _autotest_full:
		await _run_full_test()
	elif _autotest:
		await _run_autotest()
	elif _shot_path != "":
		await _run_shot()

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot_path = a.substr(7)
		elif a.begins_with("--shot-state="):
			_shot_state = a.substr(13)
		elif a.begins_with("--shot-delay="):
			_shot_delay = float(a.substr(13))
		elif a == "--autotest":
			_autotest = true
		elif a == "--autotest-full":
			_autotest_full = true
		elif a == "--autotest-weapon":
			_autotest_weapon = true
		elif a == "--autotest-boss":
			_autotest_boss = true
		elif a.begins_with("--quality="):
			GameState.quality = clampi(int(a.substr(10)), 0, 3)
		elif a.begins_with("--map="):
			_force_map = a.substr(6)

func _connect_signals() -> void:
	menu.start_game.connect(_start_run)
	menu.resume_game.connect(_resume)
	menu.restart_game.connect(_restart)
	menu.quit_to_menu.connect(_to_menu)
	menu.quit_app.connect(func() -> void: get_tree().quit())
	menu.quality_changed.connect(_apply_quality)
	menu.upgrade_chosen.connect(_on_upgrade_chosen)
	menu.pause_requested.connect(_pause_from_upgrade)
	menu.continue_endless.connect(_on_endless)
	player.died.connect(_on_player_died)
	player.damaged.connect(_on_player_damaged)
	director.wave_cleared.connect(_on_wave_cleared)
	director.victory.connect(_on_victory)
	director.boss_spawned.connect(_on_boss_spawned)

# ------------------------------------------------------------------ 状态

func _start_run() -> void:
	if GameState.map_id != _built_map:
		await _ensure_map(GameState.map_id)
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameState.reset_run()
	_run_time = 0.0
	_death_pending = false
	_resume_to_upgrade = false
	player.reset_perks()
	player.reset(world["player_spawn"])
	player.yaw = float(world.get("player_yaw", 0.0))
	player.head.rotation = Vector3(0, player.yaw, 0)
	player.visible = true
	player.active = true
	player.cam.make_current()
	menu.hide_all()
	hud.visible = true
	state = State.PLAYING
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	director.reset()
	director.setup(player, fx, self, world, mats)
	director.start()
	for p in get_tree().get_nodes_in_group("projectiles"):
		p.queue_free()
	var amb: Array = world.get("ambience", ["amb_rain", "amb_city"])
	Audio.ambience(String(amb[0]), String(amb[1]))
	Audio.music(String(world.get("music", "music_loop")), 0.8)
	post.damage = 0.0
	post.low_hp = 0.0
	post.droplet_amount = 1.0

func _ensure_map(id: String) -> void:
	if id == _built_map:
		return
	menu.show_loading("正在构筑作战区域…")
	await get_tree().process_frame
	player.active = false
	player.visible = false
	director.reset()
	if fx != null:
		fx.queue_free()
		fx = null
	var old_root: Node3D = world.get("root") if world else null
	if old_root != null and is_instance_valid(old_root):
		old_root.queue_free()
	await get_tree().process_frame

	world_builder = WorldBuilder.new()
	world = world_builder.build(self, GameState.quality, id)
	mats = world["mats"]
	_built_map = id

	fx = FX.new()
	fx.name = "FX"
	add_child(fx)
	fx.setup(mats, player.cam, world["root"], player)
	player.fx = fx
	fx.add_to_group("fx")
	director.setup(player, fx, self, world, mats)
	hud.rebind_world(world, mats)

	menu_cam.global_position = world.get("menu_cam_pos", Vector3(20, 5.6, 24))
	menu_cam.look_at(world.get("menu_cam_target", Vector3(0, 7.0, 0)), Vector3.UP)
	player.global_position = world.get("player_spawn", Vector3(0, 0.2, 0))
	player.yaw = float(world.get("player_yaw", 0.0))
	player.head.rotation = Vector3(0, player.yaw, 0)
	_apply_quality(GameState.quality)
	GameState.save_settings()
	menu.hide_loading()

func _restart() -> void:
	if state == State.PAUSED or state == State.DEAD or state == State.VICTORY:
		get_tree().paused = false
	_start_run()

func _resume() -> void:
	if state != State.PAUSED:
		return
	# 从升级界面按 ESC 打开的暂停：继续后回到三选一，而不是直接开打
	if _resume_to_upgrade:
		_resume_to_upgrade = false
		state = State.UPGRADE
		menu.show_only("upgrade")
		return
	get_tree().paused = false
	state = State.PLAYING
	menu.hide_all()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.active = true

func _pause_from_upgrade() -> void:
	if state != State.UPGRADE:
		return
	_resume_to_upgrade = true
	state = State.PAUSED
	menu.show_pause()

func _pause() -> void:
	if state != State.PLAYING:
		return
	_resume_to_upgrade = false
	state = State.PAUSED
	player.active = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show_pause()

func _to_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	_resume_to_upgrade = false
	state = State.MENU
	player.active = false
	player.visible = false
	player.cam.current = false
	menu_cam.make_current()
	director.reset()
	for p in get_tree().get_nodes_in_group("projectiles"):
		p.queue_free()
	hud.visible = false
	menu.show_main()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var amb: Array = world.get("ambience", ["amb_rain", "amb_city"])
	Audio.ambience(String(amb[0]), String(amb[1]))
	Audio.music(String(world.get("music", "music_loop")), 0.55)
	GameState.reset_run()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k == KEY_ESCAPE:
			if state == State.PLAYING:
				_pause()
				get_viewport().set_input_as_handled()
		elif k == KEY_F11:
			var mode := DisplayServer.window_get_mode()
			if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	if event is InputEventMouseButton and event.pressed and state == State.PLAYING:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ------------------------------------------------------------------ 回调

func _on_player_died() -> void:
	if state != State.PLAYING or _death_pending:
		return
	_death_pending = true
	await get_tree().create_timer(1.35, true, false, true).timeout
	if state == State.MENU:
		return
	state = State.DEAD
	Engine.time_scale = 1.0
	GameState.register_death()
	GameState.record_run(false, director.wave)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show_death(director.wave, GameState.kills, GameState.accuracy(), GameState.score)
	hud.visible = false
	Audio.music("music_loop", 0.25)
	Audio.sfx("sfx_defeat", -3.0, 0.9)

func _on_player_damaged(from_pos: Vector3, _amount: float) -> void:
	if player == null:
		return
	var d := player.global_position - from_pos
	d.y = 0.0
	if d.length() > 0.1:
		var nd := d.normalized()
		post.set_hurt_dir(nd.x, nd.z)
	post.add_flash(0.18)

func _on_wave_cleared(wave: int) -> void:
	if state != State.PLAYING or player.dead:
		return
	if wave >= 10 and not director.endless:
		_on_victory()
		return
	state = State.UPGRADE
	player.active = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.visible = true
	var cards := Perks.random_three(player)
	menu.show_upgrade(cards)
	Audio.sfx("sfx_upgrade", -4.0, 1.0)

func _on_upgrade_chosen(id: String) -> void:
	if state != State.UPGRADE:
		return
	player.apply_perk(id)
	menu.hide_all()
	get_tree().paused = false
	state = State.PLAYING
	player.active = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	director.continue_after_upgrade()
	hud.visible = true

func _on_victory() -> void:
	if state == State.VICTORY:
		return
	state = State.VICTORY
	Engine.time_scale = 1.0
	player.active = false
	director.active = false
	GameState.endless_unlocked = true
	GameState.record_run(true, director.wave)
	GameState.save_settings()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show_victory(director.wave, GameState.kills, GameState.accuracy(), GameState.score)
	hud.visible = false
	Audio.music("music_loop", 0.2)
	Audio.sfx("sfx_victory", -2.0, 1.0)

func _on_endless() -> void:
	if state != State.VICTORY:
		return
	get_tree().paused = false
	state = State.PLAYING
	player.active = true
	menu.hide_all()
	hud.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	director.continue_endless()

func _on_boss_spawned(_b: Boss) -> void:
	post.add_flash(0.35)
	Audio.sfx("sfx_boss_roar", 0.0, 0.9)

# ------------------------------------------------------------------ 每帧

func _process(delta: float) -> void:
	if state == State.MENU:
		_menu_t += delta
		# 围绕每张地图自己的机位做轻微漂移，而不是固定绕城市中心转
		var base: Vector3 = world.get("menu_cam_pos", Vector3(20, 5.6, 24))
		var look: Vector3 = world.get("menu_cam_target", Vector3(0, 7.0, 0))
		var rel := base - look
		var radius := Vector2(rel.x, rel.z).length()
		var ang := atan2(rel.z, rel.x) + sin(_menu_t * 0.07) * 0.035
		var drift := look + Vector3(cos(ang) * radius, rel.y + sin(_menu_t * 0.17) * 0.25, sin(ang) * radius)
		menu_cam.global_position = menu_cam.global_position.lerp(drift, clampf(delta * 1.5, 0, 1))
		menu_cam.look_at(look, Vector3.UP)
		world_builder.update_rain(menu_cam.global_position)
		_animate_world(delta)
	elif state == State.PLAYING:
		_run_time += delta
		world_builder.update_rain(player.global_position)
		_animate_world(delta)
		_update_post(delta)
	elif state == State.UPGRADE or state == State.DEAD or state == State.VICTORY:
		_update_post(delta)

func _update_post(delta: float) -> void:
	post.time += 0.0
	var hp_ratio := clampf(player.hp / player.max_hp, 0.0, 1.0)
	post.damage = clampf(player.hurt_flash * 0.55, 0.0, 1.0)
	post.low_hp = clampf((0.34 - hp_ratio) * 3.2, 0.0, 1.0)
	post.aberration = 0.0011 + post.damage * 0.0035
	post.droplet_amount = 1.0
	var vp := get_viewport().get_visible_rect().size
	post.mat.set_shader_parameter("aberration", post.aberration)

func _animate_world(delta: float) -> void:
	# 霓虹环 / 浮标
	for item in world["spin_nodes"]:
		var n = item["node"]
		if not is_instance_valid(n):
			continue
		var typ := String(item["type"])
		var spd: float = item["speed"]
		if typ == "spin":
			n.rotate_y(delta * spd)
			n.rotate_x(delta * spd * 0.4)
		elif typ == "bob":
			n.position.y += sin(Time.get_ticks_msec() * 0.001 * spd + float(item["phase"])) * delta * 0.12
		elif typ == "pulse":
			var s := 1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.001 * spd + float(item["phase"]))
			n.scale = Vector3.ONE * s
	# 闪电
	_lightning_t -= delta
	if _lightning_t <= 0.0:
		_lightning_t = randf_range(11.0, 26.0)
		_flash = 1.0
		Audio.sfx("sfx_thunder%d" % randi_range(1, 2), -8.0, randf_range(0.85, 1.1))
	_flash = move_toward(_flash, 0.0, delta * 2.2)
	if world.has("sky_mat") and world["sky_mat"] != null:
		world["sky_mat"].set_shader_parameter("flash", _flash * 0.9)

func _apply_quality(q: int) -> void:
	if world_builder:
		world_builder.apply_quality(q)
	var vp := get_viewport()
	vp.scaling_3d_scale = GameState.quality_scale(q)
	if q >= 1:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.msaa_3d = Viewport.MSAA_2X if q >= 3 else Viewport.MSAA_DISABLED
	if player:
		player.flashlight.shadow_enabled = q >= 3
	if post and post.mat:
		post.mat.set_shader_parameter("grain_amount", 0.028 if q >= 2 else 0.02)
		post.mat.set_shader_parameter("droplet_amount", 1.0 if q >= 2 else 0.5)

# ------------------------------------------------------------------ 测试 / 截图

func _spawn_showcase() -> void:
	director.wave = 5
	director.active = true
	director._spawn_kind("scout", Vector3(-7, 0, 2))
	director._spawn_kind("scout", Vector3(8, 0, 4))
	director._spawn_kind("gunner", Vector3(3, 0, -6))
	director._spawn_kind("sniper", Vector3(-10, 0, -12))
	director._spawn_kind("hound", Vector3(6, 0, 6))
	director._spawn_boss()

func _run_shot() -> void:
	await get_tree().create_timer(0.8).timeout
	if _shot_state == "game_nogun":
		_start_run()
		player.global_position = Vector3(0, 0.2, 30)
		player.yaw = 0.0
		player.pitch = -0.03
		player.head.rotation = Vector3(player.pitch, player.yaw, 0)
		player.weapon.view_root.visible = false
		menu.hide_all()
		hud.visible = true
		await get_tree().create_timer(_shot_delay).timeout
	elif _shot_state == "game" or _shot_state == "boss":
		_start_run()
		player.global_position = world.get("player_spawn", Vector3(0, 0.2, 30))
		player.yaw = float(world.get("player_yaw", 0.0))
		player.pitch = -0.03
		player.head.rotation = Vector3(player.pitch, player.yaw, 0)
		player.weapon.switch_to(0, true)
		if _shot_state == "boss":
			player.global_position = Vector3(16, 0.2, 21)
			player.yaw = 0.55
			player.pitch = 0.18
			player.head.rotation = Vector3(player.pitch, player.yaw, 0)
			_spawn_showcase()
		else:
			for i in 4:
				director._spawn_kind("scout", Vector3(-8 + i * 5, 0, 2 + i * 2))
		menu.hide_all()
		hud.visible = true
		await get_tree().create_timer(_shot_delay).timeout
		player._process(0.016)
		director._process(0.016)
	elif _shot_state == "mapselect":
		menu.show_map_select()
		await get_tree().create_timer(_shot_delay).timeout
	elif _shot_state == "mapview":
		menu.hide_all()
		hud.visible = false
		await get_tree().create_timer(_shot_delay).timeout
	elif _shot_state == "menu":
		menu.show_main()
		await get_tree().create_timer(_shot_delay).timeout
	elif _shot_state == "settings":
		menu.show_settings("main")
		await get_tree().create_timer(_shot_delay).timeout
	elif _shot_state == "pause":
		_start_run()
		await get_tree().create_timer(0.4).timeout
		_pause()
		await get_tree().create_timer(_shot_delay).timeout
	elif _shot_state == "upgrade":
		_start_run()
		await get_tree().create_timer(0.4).timeout
		_on_wave_cleared(1)
		await get_tree().create_timer(_shot_delay).timeout
	elif _shot_state == "death":
		_start_run()
		await get_tree().create_timer(0.4).timeout
		player.take_damage(9999.0, player.global_position + Vector3(0, 0, -4))
		await get_tree().create_timer(2.2).timeout
	elif _shot_state == "victory":
		_start_run()
		director.wave = 10
		await get_tree().create_timer(0.4).timeout
		_on_victory()
		await get_tree().create_timer(_shot_delay).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(_shot_path)
	print("SHOT_SAVED err=", err, " path=", _shot_path, " size=", img.get_size())
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()

func _run_boss_test() -> void:
	_start_run()
	await get_tree().create_timer(0.6).timeout
	director.wave = 5
	director.active = true
	director._spawn_boss()
	director.objective_changed.emit("测试守夜人")
	for i in 4:
		director._spawn_kind("scout", Vector3(-8 + i * 5, 0, -6))
	await get_tree().create_timer(14.0).timeout
	print("BOSSTEST state=", state, " hp=", player.hp, " boss_alive=", director.boss != null, " enemies=", director.enemies.size(), " projectiles=", get_tree().get_nodes_in_group("projectiles").size())
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()

func _run_weapon_test() -> void:
	_start_run()
	await get_tree().create_timer(0.6).timeout
	var d := Drone.new()
	d.setup("scout", Vector3(0, 2.0, 6.0), player, fx, director)
	add_child(d)
	await get_tree().physics_frame
	await get_tree().physics_frame
	d.set_physics_process(false)
	d.set_process(false)
	d.max_hp = 400.0
	d.hp = 400.0
	player.global_position = Vector3(0, 0.2, 12)
	player.yaw = 0.0
	player.pitch = 0.0
	player.head.rotation = Vector3.ZERO
	await get_tree().physics_frame
	await get_tree().process_frame
	d.global_position = player.cam.global_position + Vector3(0, 0.15, -6.0)
	await get_tree().physics_frame
	print("WEAPONTEST cam=", player.cam.global_position, " fwd=", -player.cam.global_transform.basis.z, " drone=", d.global_position, " layer=", d.collision_layer, " kids=", d.get_child_count())
	var q := PhysicsRayQueryParameters3D.create(player.cam.global_position, player.cam.global_position + (-player.cam.global_transform.basis.z) * 50.0, 0b101)
	var rr := get_world_3d().direct_space_state.intersect_ray(q)
	print("WEAPONTEST ray=", rr)
	var q2 := PhysicsRayQueryParameters3D.create(player.cam.global_position, player.cam.global_position + (-player.cam.global_transform.basis.z) * 50.0, 4)
	print("WEAPONTEST ray_enemy=", get_world_3d().direct_space_state.intersect_ray(q2))
	d.collision_layer = 0xFFFFFFFF
	d.collision_mask = 0
	var q3 := PhysicsRayQueryParameters3D.create(player.cam.global_position, player.cam.global_position + (-player.cam.global_transform.basis.z) * 50.0, 0xFFFFFFFF)
	print("WEAPONTEST ray_all=", get_world_3d().direct_space_state.intersect_ray(q3))
	print("WEAPONTEST player_pos=", player.global_position, " shape=", d.get_child(0), " disabled=", (d.get_child(0) as CollisionShape3D).disabled)
	var before := d.hp
	player.weapon._do_fire()
	await get_tree().physics_frame
	print("WEAPONTEST rifle_dmg=", before - d.hp, " ammo=", player.weapon.mags[0])
	for i in 20:
		player.weapon._do_fire()
		await get_tree().physics_frame
	print("WEAPONTEST drone_alive=", d.alive, " hp=", d.hp, " kills=", GameState.kills, " shots=", GameState.shots, " hits=", GameState.hits)
	player.weapon.switch_to(2, true)
	await get_tree().physics_frame
	player.weapon._do_fire()
	await get_tree().physics_frame
	print("WEAPONTEST shotgun_ammo=", player.weapon.mags[2])
	player.weapon.switch_to(3, true)
	await get_tree().physics_frame
	player.weapon._do_fire()
	await get_tree().physics_frame
	print("WEAPONTEST rail_ammo=", player.weapon.mags[3])
	player.weapon.start_reload()
	for i in 150:
		await get_tree().physics_frame
	print("WEAPONTEST reloaded_ammo=", player.weapon.mags[3])
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()

func _run_full_test() -> void:
	_start_run()
	await get_tree().create_timer(0.8).timeout
	var steps := 0
	var last_wave := 0
	while steps < 900 and state != State.VICTORY and state != State.DEAD:
		steps += 1
		if director.wave != last_wave:
			last_wave = director.wave
			print("FULLTEST wave=", director.wave, " state=", state)
		for e in director.enemies.duplicate():
			if is_instance_valid(e) and e.has_method("take_damage"):
				e.take_damage(99999.0, e.global_position, false, Vector3.ZERO)
		if director.jammer and is_instance_valid(director.jammer):
			director.jammer.take_damage(99999.0, director.jammer.global_position)
		if director.boss and is_instance_valid(director.boss):
			director.boss.take_damage(99999.0, director.boss.global_position)
		if state == State.UPGRADE:
			_on_upgrade_chosen(["dmg", "rate", "mag", "armor"][steps % 4])
		await get_tree().create_timer(0.45).timeout
	print("FULLTEST_DONE state=", state, " wave=", director.wave, " kills=", GameState.kills, " score=", GameState.score, " steps=", steps)
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()

func _run_autotest() -> void:
	_start_run()
	await get_tree().create_timer(0.5).timeout
	for i in 6:
		director._spawn_kind("scout", Vector3(-8 + i * 3, 0, 0))
	await get_tree().create_timer(6.0).timeout
	print("AUTOTEST state=", state, " wave=", director.wave, " enemies=", director.enemies.size(), " hp=", player.hp, " fps=", Engine.get_frames_per_second())
	print("PERF draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prim=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " nodes=", get_tree().get_node_count(), " scale=", get_viewport().scaling_3d_scale, " q=", GameState.quality)
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
