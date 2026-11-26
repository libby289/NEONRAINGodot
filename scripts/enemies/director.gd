class_name Director
extends Node
## 波次导演：敌群编成、Boss、干扰塔、拾取物、升级节奏。

signal wave_started(wave: int, total: int)
signal wave_cleared(wave: int)
signal boss_spawned(boss: Boss)
signal boss_cleared
signal objective_changed(text: String)
signal toast(text: String)
signal enemy_killed(kind: String, headshot: bool)
signal victory
signal state_changed

const TOTAL_WAVES := 10

var player: Player
var fx: FX
var root: Node3D
var world: Dictionary
var mats: MatLib

var wave := 0
var max_wave := TOTAL_WAVES
var active := false
var intermission := false
var countdown := 0.0
var enemies: Array = []
var boss: Boss = null
var jammer: Jammer = null
var spawn_points: Array[Vector3] = []
var pickup_points: Array[Vector3] = []
var spawning_done := true
var awaiting_upgrade := false
var endless := false

var _spawn_queue: Array[Dictionary] = []
var _spawn_timer := 0.0
var _first := true

func setup(p_player: Player, p_fx: FX, p_root: Node3D, p_world: Dictionary, p_mats: MatLib) -> void:
	player = p_player
	fx = p_fx
	root = p_root
	world = p_world
	mats = p_mats
	spawn_points = world.get("spawn_points", [])
	pickup_points = world.get("pickups_spots", [])

func reset() -> void:
	active = false
	intermission = false
	countdown = 0.0
	wave = 0
	max_wave = TOTAL_WAVES
	awaiting_upgrade = false
	endless = false
	_spawn_queue.clear()
	_spawn_timer = 0.0
	_first = true
	for e in enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	if boss and is_instance_valid(boss):
		boss.queue_free()
	boss = null
	if jammer and is_instance_valid(jammer):
		jammer.queue_free()
	jammer = null
	for p in get_tree().get_nodes_in_group("pickups"):
		p.queue_free()
	state_changed.emit()

func start() -> void:
	reset()
	active = true
	intermission = true
	countdown = 4.5
	_first = true
	objective_changed.emit("准备部署 · 扫描敌对信号")
	Audio.sfx("sfx_wave", -4.0, 1.0)

func continue_endless() -> void:
	endless = true
	max_wave = 999
	active = true
	awaiting_upgrade = false
	intermission = true
	countdown = 6.0
	toast.emit("无尽协议启动 · 敌人将持续增强")

func _process(delta: float) -> void:
	if not active:
		return
	if boss and not boss.alive:
		pass
	# 倒计时
	if intermission:
		countdown -= delta
		if countdown <= 0.0:
			intermission = false
			_start_wave()
		return
	# 出兵
	if not spawning_done:
		_spawn_timer += delta
		while not _spawn_queue.is_empty() and float(_spawn_queue[0]["delay"]) <= _spawn_timer:
			var s: Dictionary = _spawn_queue.pop_front()
			_spawn_kind(String(s["kind"]))
		if _spawn_queue.is_empty():
			spawning_done = true
	# 清场判定
	if spawning_done and enemies.is_empty() and boss == null and jammer == null:
		_clear_wave()

func _start_wave() -> void:
	wave += 1
	if wave > max_wave:
		victory.emit()
		active = false
		return
	var comp := _composition(wave)
	_spawn_queue.clear()
	_spawn_timer = 0.0
	spawning_done = false
	for i in comp.size():
		_spawn_queue.append({"kind": comp[i], "delay": 0.18 * float(i)})
	wave_started.emit(wave, comp.size())
	Audio.sfx("sfx_wave", -3.0, 1.0)
	if wave == 5 or (wave > 5 and wave % 5 == 0):
		_spawn_boss()
		Audio.music("music_boss", 0.9)
	elif wave >= 6 and wave % 5 != 0:
		_spawn_jammer()
	objective_changed.emit(_objective_text())
	toast.emit("第 %d 波 · 敌对信号 %d" % [wave, comp.size()])

func _composition(w: int) -> Array[String]:
	var out: Array[String] = []
	if w == 1:
		out = ["scout", "scout", "scout"]
	elif w == 2:
		out = ["scout", "scout", "scout", "scout", "gunner"]
	elif w == 3:
		out = ["scout", "scout", "scout", "scout", "scout", "gunner", "gunner", "sniper"]
	elif w == 4:
		out = ["scout", "scout", "scout", "scout", "scout", "scout", "gunner", "gunner", "sniper", "sniper", "kamikaze", "kamikaze", "hound", "hound"]
	elif w == 5:
		out = ["scout", "scout", "scout"]
	elif w == 10:
		out = ["scout", "scout", "scout", "scout", "gunner", "gunner", "sniper"]
	else:
		var add := w - 5
		for i in 4 + add:
			out.append("scout")
		for i in 1 + int(add * 0.6):
			out.append("gunner")
		for i in 1 + int(add * 0.5):
			out.append("sniper")
		for i in int(add * 0.8):
			out.append("kamikaze")
		for i in int(add * 0.6):
			out.append("hound")
	return out

func _objective_text() -> String:
	if jammer and is_instance_valid(jammer):
		return "摧毁干扰塔 · 解除敌方增益"
	if boss and is_instance_valid(boss):
		return "击破守夜人 · WARDEN"
	return "清除所有敌对单位"

func _spawn_boss() -> void:
	if boss and is_instance_valid(boss):
		return
	var b := Boss.new()
	var pos := Vector3(0, 10.0, -8.0)
	if player:
		pos = Vector3(0, 10.0, -10.0)
	b.setup(pos, player, fx, self, wave)
	root.add_child(b)
	b.died.connect(_on_boss_died)
	b.health_changed.connect(func(hp: float, mx: float) -> void:
		if boss == b:
			pass
	)
	boss = b
	boss_spawned.emit(b)
	objective_changed.emit(_objective_text())
	if fx:
		fx.ring(pos, Color(1.0, 0.15, 0.1), 24.0, 1.4)
	Audio.sfx("sfx_boss_roar", 0.0, 0.9)

func _spawn_jammer() -> void:
	if jammer and is_instance_valid(jammer):
		return
	var pts: Array[Vector3] = []
	for p in spawn_points:
		if player and p.distance_to(player.global_position) > 16.0:
			pts.append(p)
	if pts.is_empty():
		return
	var pos: Vector3 = pts[randi() % pts.size()]
	pos.y = 0.05
	var j := Jammer.new()
	j.setup(pos, fx)
	root.add_child(j)
	j.destroyed.connect(_on_jammer_destroyed)
	jammer = j
	objective_changed.emit(_objective_text())
	toast.emit("检测到干扰塔 · 敌方火力增强")

func spawn_adds(count: int, around: Vector3) -> void:
	for i in count:
		var a := randf() * TAU
		var r := randf_range(4.0, 8.0)
		var pos := around + Vector3(cos(a) * r, randf_range(-1.0, 2.0), sin(a) * r)
		_spawn_kind("scout", pos)
		if fx:
			fx.ring(pos, Color(0.3, 0.7, 1.0), 2.5, 0.4)

func _spawn_kind(kind: String, forced: Vector3 = Vector3.INF) -> void:
	var pos := forced
	if forced == Vector3.INF:
		pos = _pick_spawn(20.0 if kind != "hound" else 16.0)
	if kind == "hound":
		var h := Hound.new()
		var ground := Vector3(pos.x, 0.15, pos.z)
		h.setup(ground, player, fx)
		root.add_child(h)
		h.died.connect(_on_enemy_died)
		enemies.append(h)
		_spawn_fx(ground, Color(1.0, 0.4, 0.1))
	else:
		var y := 4.5
		match kind:
			"gunner": y = 5.4
			"sniper": y = 7.4
			"kamikaze": y = 3.4
		var d := Drone.new()
		var p := Vector3(pos.x, y + randf_range(-0.4, 0.8), pos.z)
		d.setup(kind, p, player, fx, self)
		root.add_child(d)
		d.died.connect(_on_enemy_died)
		enemies.append(d)
		_spawn_fx(p, Color(0.25, 0.65, 1.0))
		if endless and wave > 10:
			var scale_up := 1.0 + float(wave - 10) * 0.10
			d.max_hp *= scale_up
			d.hp = d.max_hp
			d.speed *= 1.0 + float(wave - 10) * 0.02

func _spawn_fx(pos: Vector3, color: Color) -> void:
	if fx:
		fx.ring(pos, color, 2.6, 0.5)
		fx.spark_burst(pos, Vector3.UP, color, 14, 5.0)
	Audio.sfx_at("sfx_ui_click", pos, -8.0, 0.5, 30.0)

func _pick_spawn(min_dist: float) -> Vector3:
	var tries := 0
	while tries < 24:
		tries += 1
		if spawn_points.is_empty():
			break
		var p: Vector3 = spawn_points[randi() % spawn_points.size()]
		if player == null or p.distance_to(player.global_position) > min_dist:
			return p
	if player:
		var a := randf() * TAU
		return player.global_position + Vector3(cos(a) * 34.0, 0, sin(a) * 34.0)
	return Vector3(0, 0, 0)

func _on_enemy_died(e: Node) -> void:
	enemies.erase(e)
	if player:
		player.heal(2.0)
	var k := "hound"
	if e is Drone:
		k = (e as Drone).kind
	var hs := false
	if "killed_by_headshot" in e:
		hs = bool(e.get("killed_by_headshot"))
	enemy_killed.emit(k, hs)
	# 掉落
	if randf() < 0.22 and e is Node3D:
		_spawn_pickup_at(e.global_position, true)
	state_changed.emit()

func _on_boss_died(b: Boss) -> void:
	if boss == b:
		boss = null
	boss_cleared.emit()
	GameState.add_score(1500)
	toast.emit("守夜人已击破")
	Audio.music("music_loop", 0.8)
	objective_changed.emit(_objective_text())
	state_changed.emit()

func _on_jammer_destroyed(j: Jammer) -> void:
	if jammer == j:
		jammer = null
	toast.emit("干扰塔已摧毁 · 敌方增益解除")
	if player:
		player.refill_ammo(0.25)
	objective_changed.emit(_objective_text())
	state_changed.emit()

func _clear_wave() -> void:
	active = false
	awaiting_upgrade = true
	wave_cleared.emit(wave)
	GameState.waves_cleared = maxi(GameState.waves_cleared, wave)
	state_changed.emit()
	Audio.sfx("sfx_upgrade", -4.0, 1.0)

func continue_after_upgrade() -> void:
	awaiting_upgrade = false
	active = true
	intermission = true
	countdown = 7.5
	if player:
		player.heal(28.0)
		player.add_armor(12.0)
		player.refill_ammo(0.35)
	_spawn_pickups()
	objective_changed.emit("下一波即将抵达 · 补充弹药")
	toast.emit("补给已投放 · 准备下一波")
	state_changed.emit()

func _spawn_pickups() -> void:
	if pickup_points.is_empty():
		return
	var existing := get_tree().get_nodes_in_group("pickups").size()
	if existing >= 4:
		return
	var count := 3
	var pool: Array[Vector3] = pickup_points.duplicate()
	pool.shuffle()
	for i in mini(count, pool.size()):
		var p := pool[i]
		var kind := "health"
		if player and player.hp < 55.0:
			kind = "health"
		elif player and player.armor < 20.0:
			kind = "armor"
		else:
			kind = ["ammo", "data", "health", "armor"][randi() % 4]
		_spawn_pickup_at(Vector3(p.x, p.y, p.z), false, kind)

func _spawn_pickup_at(pos: Vector3, dropped: bool, forced_kind: String = "") -> void:
	var resolved := pos
	if dropped:
		# 掉落物落到地面
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 1.0, 0), pos + Vector3(0, -6.0, 0), 1)
		var hit := root.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			resolved = hit["position"]
	resolved.y = maxf(0.1, resolved.y)
	var kind := forced_kind
	if kind == "":
		kind = ["health", "armor", "ammo", "data"][randi() % 4]
	var p := Pickup.new()
	p.setup(kind, resolved, player)
	root.add_child(p)
	p.collected.connect(func(k: String, label: String) -> void: toast.emit(label))
	if fx:
		fx.ring(resolved, Color(0.3, 1.0, 0.6), 1.6, 0.4)

func get_status() -> Dictionary:
	return {
		"wave": wave,
		"max_wave": max_wave,
		"alive": enemies.size() + (1 if boss else 0),
		"intermission": intermission,
		"countdown": countdown,
		"boss": boss,
		"jammer": jammer,
		"objective": _objective_text(),
		"spawning": not spawning_done,
		"active": active,
		"awaiting_upgrade": awaiting_upgrade,
	}
