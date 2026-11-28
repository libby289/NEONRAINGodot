class_name HUD
extends Control
## 全自绘 HUD：生命/护甲、弹药、波次、小地图、准心、命中反馈、Boss 血条。

var player: Player
var director: Director
var world: Dictionary
var mat_lib: MatLib

var font_cn: SystemFont
var font_bold: SystemFont
var font_mono: SystemFont

var _time := 0.0
var _hit_t := 0.0
var _hit_kill := false
var _hit_head := false
var _banner_title := ""
var _banner_sub := ""
var _banner_t := 0.0
var _banner_dur := 2.0
var _killfeed: Array[Dictionary] = []
var _toasts: Array[Dictionary] = []
var _damage: Array[Dictionary] = []
var _weapon_flash := 0.0
var _fps := 60.0
var _low_ammo_pulse := 0.0
var _boss_intro := 0.0

const CYAN := Color(0.28, 0.9, 1.0)
const PINK := Color(1.0, 0.25, 0.55)
const AMBER := Color(1.0, 0.72, 0.32)
const WHITE := Color(0.92, 0.97, 1.0)
const DIM := Color(0.42, 0.55, 0.65)
const GREEN := Color(0.35, 1.0, 0.65)
const RED := Color(1.0, 0.3, 0.35)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	font_cn = SystemFont.new()
	font_cn.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])
	font_bold = SystemFont.new()
	font_bold.font_names = font_cn.font_names
	font_bold.font_weight = 700
	font_mono = SystemFont.new()
	font_mono.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "SF Mono", "monospace"])
	font_mono.font_weight = 700

func bind(p_player: Player, p_director: Director, p_world: Dictionary, p_mats: MatLib) -> void:
	player = p_player
	director = p_director
	world = p_world
	mat_lib = p_mats
	player.hitmarker.connect(_on_hitmarker)
	player.damaged.connect(_on_damaged)
	player.weapon_changed.connect(_on_weapon_changed)
	player.perk_gained.connect(_on_perk)
	director.toast.connect(add_toast)
	director.wave_started.connect(_on_wave)
	director.wave_cleared.connect(_on_wave_clear)
	director.boss_spawned.connect(_on_boss)
	director.enemy_killed.connect(_on_enemy_killed)

func rebind_world(p_world: Dictionary, p_mats: MatLib) -> void:
	world = p_world
	mat_lib = p_mats

func _process(delta: float) -> void:
	_time += delta
	_fps = lerpf(_fps, Engine.get_frames_per_second(), 0.05)
	_hit_t = maxf(0.0, _hit_t - delta)
	_banner_t = maxf(0.0, _banner_t - delta)
	_weapon_flash = maxf(0.0, _weapon_flash - delta)
	_boss_intro = maxf(0.0, _boss_intro - delta)
	_low_ammo_pulse += delta
	for k in _killfeed:
		k["t"] -= delta
	for i in range(_killfeed.size() - 1, -1, -1):
		if _killfeed[i]["t"] <= 0.0:
			_killfeed.remove_at(i)
	for t in _toasts:
		t["t"] -= delta
	while _toasts.size() > 4:
		_toasts.pop_front()
	for d in _damage:
		d["t"] -= delta
	for i in range(_damage.size() - 1, -1, -1):
		if _damage[i]["t"] <= 0.0:
			_damage.remove_at(i)
	queue_redraw()

func _on_hitmarker(kill: bool, head: bool) -> void:
	_hit_t = 0.28 if kill else 0.14
	_hit_kill = kill
	_hit_head = head

func _on_damaged(from_pos: Vector3, _amount: float) -> void:
	if player == null:
		return
	var d := from_pos - player.global_position
	var ang := atan2(-d.x, -d.z) - player.yaw
	_damage.append({"ang": ang, "t": 1.2})

func _on_weapon_changed(_i: int) -> void:
	_weapon_flash = 0.5

func _on_perk(_id: String) -> void:
	pass

func _on_wave(wave: int, total: int) -> void:
	var names := {1: "接触", 2: "压迫", 3: "猎杀", 4: "围城", 5: "守夜人", 10: "母巢之手"}
	var t := "第 %d 波" % wave
	var sub := "%d 个敌对信号" % total
	if names.has(wave):
		sub = String(names[wave]) + " // " + sub
	if wave == 5:
		t = "守夜人 · WARDEN"
		sub = "SECTOR BOSS // 击破核心"
	elif wave == 10:
		t = "母巢代行者"
		sub = "FINAL BOSS // 结束这场雨"
	show_banner(t, sub, 2.6)

func _on_wave_clear(wave: int) -> void:
	show_banner("区域清空", "WAVE %02d CLEARED" % wave, 1.8)

func _on_boss(b: Boss) -> void:
	_boss_intro = 4.0
	show_banner("守夜人 · WARDEN", "P R O T O C O L   B R E A C H", 3.0)

func _on_enemy_killed(kind: String, headshot: bool) -> void:
	var names := {"scout": ["哨兵", "游隼", "蜂群"], "gunner": ["重炮", "铁蝗", "蓝隼"], "sniper": ["猎眼", "长钉"], "kamikaze": ["爆蜂", "火种"], "hound": ["猎犬", "獠牙"], "boss": ["守夜人"]}
	var pool: Array = names.get(kind, ["目标"])
	var nm: String = pool[randi() % pool.size()]
	var suffix := "-%02d" % randi_range(10, 99)
	var txt := "%s%s 已击毁" % [nm, suffix]
	if headshot:
		txt += "  · 爆头"
	_killfeed.append({"text": txt, "t": 4.2, "head": headshot})
	while _killfeed.size() > 5:
		_killfeed.pop_front()

func show_banner(title: String, sub: String, dur: float = 2.2) -> void:
	_banner_title = title
	_banner_sub = sub
	_banner_t = dur
	_banner_dur = dur

func add_toast(text: String) -> void:
	_toasts.append({"text": text, "t": 3.4})
	if _toasts.size() > 4:
		_toasts.pop_front()

# ------------------------------------------------------------------ 绘制

func _draw() -> void:
	if player == null or director == null:
		return
	var vp := get_viewport_rect().size
	var w := vp.x
	var h := vp.y
	_draw_vignette_lines(w, h)
	_draw_objective(w, h)
	_draw_top_right(w, h)
	_draw_vitals(w, h)
	_draw_ammo(w, h)
	_draw_crosshair(w, h)
	_draw_damage(w, h)
	_draw_markers(w, h)
	_draw_killfeed(w, h)
	_draw_toasts(w, h)
	_draw_banner(w, h)
	_draw_boss(w, h)
	if GameState.show_fps:
		_text(Vector2(24, h - 18), "%d FPS" % int(_fps), 13, Color(0.6, 0.75, 0.85, 0.5), font_mono)

func _draw_vignette_lines(w: float, h: float) -> void:
	# 四角装饰线
	var c := Color(0.3, 0.85, 1.0, 0.18)
	var m := 18.0
	var l := 26.0
	draw_line(Vector2(m, m), Vector2(m + l, m), c, 1.0)
	draw_line(Vector2(m, m), Vector2(m, m + l), c, 1.0)
	draw_line(Vector2(w - m, m), Vector2(w - m - l, m), c, 1.0)
	draw_line(Vector2(w - m, m), Vector2(w - m, m + l), c, 1.0)
	draw_line(Vector2(m, h - m), Vector2(m + l, h - m), c, 1.0)
	draw_line(Vector2(m, h - m), Vector2(m, h - m - l), c, 1.0)
	draw_line(Vector2(w - m, h - m), Vector2(w - m - l, h - m), c, 1.0)
	draw_line(Vector2(w - m, h - m), Vector2(w - m, h - m - l), c, 1.0)

func _draw_objective(w: float, h: float) -> void:
	var st := director.get_status()
	var x := 38.0
	var y := 34.0
	draw_line(Vector2(x, y - 6), Vector2(x, y + 84), Color(0.3, 0.9, 1.0, 0.8), 2.0)
	_text(Vector2(x + 12, y + 2), "OPERATION // " + String(world.get("map_name_en", "NEON RAIN")), 11, Color(0.45, 0.7, 0.8, 0.9), font_mono)
	_text(Vector2(x + 12, y + 28), String(st["objective"]), 16, WHITE, font_bold)
	var wave: int = st["wave"]
	var mx: int = st["max_wave"]
	if mx > 99:
		_text(Vector2(x + 12, y + 52), "WAVE %02d  ·  无尽" % wave, 20, CYAN, font_mono)
	else:
		_text(Vector2(x + 12, y + 52), "WAVE %02d / %02d" % [wave, mx], 20, CYAN, font_mono)
	var alive: int = st["alive"]
	var sub := "敌对目标 %d" % alive
	if st["jammer"] != null:
		sub = "干扰塔在线 · 敌对目标 %d" % alive
	_text(Vector2(x + 12, y + 72), sub, 12, Color(0.55, 0.68, 0.78), font_cn)
	if st["intermission"] and float(st["countdown"]) > 0.0:
		var cd: float = maxf(0.0, st["countdown"])
		_text(Vector2(x + 12, y + 92), "下一波 %04.1f s" % cd, 13, AMBER, font_mono)
	# 波次进度条
	var pct := clampf(float(wave) / float(maxi(1, mini(mx, 10))), 0.0, 1.0)
	draw_rect(Rect2(x + 12, y + 100, 220, 2), Color(0.15, 0.25, 0.32, 0.8), true)
	draw_rect(Rect2(x + 12, y + 100, 220 * pct, 2), Color(0.3, 0.9, 1.0, 0.9), true)
	# 干扰塔血条
	if st["jammer"] != null and is_instance_valid(st["jammer"]):
		var j: Jammer = st["jammer"]
		var jp := clampf(j.hp / j.max_hp, 0.0, 1.0)
		draw_rect(Rect2(x + 12, y + 110, 220, 3), Color(0.1, 0.05, 0.05, 0.9), true)
		draw_rect(Rect2(x + 12, y + 110, 220 * jp, 3), Color(1.0, 0.25, 0.15, 0.95), true)

func _draw_top_right(w: float, h: float) -> void:
	var s := 168.0
	var px := w - s - 40.0
	var py := 34.0
	# 小地图
	draw_rect(Rect2(px - 4, py - 4, s + 8, s + 8), Color(0.01, 0.02, 0.035, 0.7), true)
	draw_rect(Rect2(px - 4, py - 4, s + 8, s + 8), Color(0.25, 0.8, 1.0, 0.3), false, 1.0)
	draw_rect(Rect2(px, py, s, s), Color(0.015, 0.03, 0.05, 0.85), true)
	# 道路与广场
	var world_size := float(world.get("minimap_size", 180.0))
	var k := s / world_size
	var half := world_size * 0.5
	if String(world.get("map_id", "city")) == "city":
		draw_rect(Rect2(px + half * k - 12.0 * k, py, 24.0 * k, s), Color(0.05, 0.075, 0.095, 0.9), true)
		draw_rect(Rect2(px, py + half * k - 12.0 * k, s, 24.0 * k), Color(0.05, 0.075, 0.095, 0.9), true)
		draw_rect(Rect2(px + (half - 24.0) * k, py + (half - 24.0) * k, 48.0 * k, 48.0 * k), Color(0.07, 0.1, 0.12, 0.95), true)
	for gx in range(1, 6):
		draw_line(Vector2(px + float(gx) * s / 6.0, py), Vector2(px + float(gx) * s / 6.0, py + s), Color(0.15, 0.3, 0.36, 0.2), 1.0)
		draw_line(Vector2(px, py + float(gx) * s / 6.0), Vector2(px + s, py + float(gx) * s / 6.0), Color(0.15, 0.3, 0.36, 0.2), 1.0)
	# 建筑
	if world.has("buildings"):
		for b in world["buildings"]:
			var r: Rect2 = b["rect"]
			var rr := Rect2(px + (r.position.x + half) * k, py + (r.position.y + half) * k, r.size.x * k, r.size.y * k)
			draw_rect(rr, Color(0.12, 0.18, 0.24, 0.9), true)
	# 拾取物
	for p in get_tree().get_nodes_in_group("pickups"):
		if p is Node3D:
			var pp: Vector3 = p.global_position
			draw_circle(Vector2(px + (pp.x + half) * k, py + (pp.z + half) * k), 1.6, Color(0.3, 1.0, 0.6, 0.9))
	# 干扰塔
	var st := director.get_status()
	if st["jammer"] != null and is_instance_valid(st["jammer"]):
		var jp: Vector3 = st["jammer"].global_position
		var mp := Vector2(px + (jp.x + half) * k, py + (jp.z + half) * k)
		draw_rect(Rect2(mp - Vector2(3, 3), Vector2(6, 6)), Color(1.0, 0.3, 0.1, 1.0), true)
	# 敌人
	for e in director.enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var ep: Vector3 = e.global_position
		var col := Color(1.0, 0.25, 0.25, 0.95)
		if e.kind == "sniper": col = Color(1.0, 0.55, 0.2, 0.95)
		elif e.kind == "kamikaze": col = Color(1.0, 0.1, 0.55, 0.95)
		draw_circle(Vector2(px + (ep.x + half) * k, py + (ep.z + half) * k), 2.4, col)
	if director.boss and is_instance_valid(director.boss):
		var bp: Vector3 = director.boss.global_position
		draw_circle(Vector2(px + (bp.x + half) * k, py + (bp.z + half) * k), 5.0, Color(1.0, 0.1, 0.1, 1.0))
	# 玩家
	var pl: Vector3 = player.global_position
	var pp2 := Vector2(px + (pl.x + half) * k, py + (pl.z + half) * k)
	var fwd := Vector2(-sin(player.yaw), -cos(player.yaw))
	var right := Vector2(cos(player.yaw), -sin(player.yaw))
	var tri := PackedVector2Array([pp2 + fwd * 6.0, pp2 - fwd * 3.0 + right * 4.0, pp2 - fwd * 3.0 - right * 4.0])
	draw_colored_polygon(tri, Color(0.4, 0.95, 1.0, 1.0))
	# 视野扇形
	draw_arc(pp2, 18.0, player.yaw - PI * 0.5 - 0.55, player.yaw - PI * 0.5 + 0.55, 14, Color(0.3, 0.9, 1.0, 0.16), 6.0)
	# N 标记
	_text(Vector2(px + s - 12, py + 14), "N", 10, Color(0.5, 0.7, 0.8), font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 12)
	# 分数
	var sy := py + s + 26.0
	_text(Vector2(px - 4, sy), "SCORE", 10, DIM, font_mono)
	_text(Vector2(px - 4, sy + 24), "%06d" % GameState.score, 24, WHITE, font_mono)
	_text(Vector2(px - 4, sy + 44), "KILLS %03d  ·  HS %03d" % [GameState.kills, GameState.headshots], 10, Color(0.45, 0.6, 0.7), font_mono)

func _draw_vitals(w: float, h: float) -> void:
	var x := 38.0
	var y := h - 96.0
	var hp := clampf(player.hp / player.max_hp, 0.0, 1.0)
	var ar := clampf(player.armor / maxf(1.0, player.max_armor), 0.0, 1.0)
	_text(Vector2(x, y - 26), "VITALS // 生命维持", 10, DIM, font_mono)
	_text(Vector2(x, y + 20), "%03d" % int(ceil(player.hp)), 40, WHITE if hp > 0.3 else RED, font_mono)
	_text(Vector2(x + 92, y + 18), "HP", 11, DIM, font_mono)
	# 生命条
	var bw := 250.0
	draw_rect(Rect2(x, y + 34, bw, 7), Color(0.02, 0.04, 0.05, 0.85), true)
	draw_rect(Rect2(x, y + 34, bw, 7), Color(0.1, 0.2, 0.22, 0.9), false, 1.0)
	var hc := Color(0.3, 1.0, 0.7) if hp > 0.55 else Color(1.0, 0.75, 0.3) if hp > 0.28 else Color(1.0, 0.28, 0.32)
	draw_rect(Rect2(x, y + 34, bw * hp, 7), hc, true)
	for i in range(1, 4):
		draw_line(Vector2(x + bw * 0.25 * i, y + 34), Vector2(x + bw * 0.25 * i, y + 41), Color(0, 0, 0, 0.45), 1.0)
	# 护甲
	draw_rect(Rect2(x, y + 48, bw, 4), Color(0.02, 0.04, 0.06, 0.85), true)
	draw_rect(Rect2(x, y + 48, bw * ar, 4), Color(0.35, 0.7, 1.0, 0.95), true)
	_text(Vector2(x, y + 66), "ARMOR %03d" % int(ceil(player.armor)), 11, Color(0.45, 0.68, 0.88), font_mono)
	# 低血量警告
	if hp < 0.3 and player.hp > 0:
		var a := 0.45 + 0.35 * sin(_time * 6.0)
		_text(Vector2(x, y - 46), "⚠ 生命体征危急", 12, Color(1.0, 0.3, 0.35, a), font_bold)
	# 准心下方弹药提示
	var wd := player.weapon.get_hud()
	if int(wd["ammo"]) <= int(wd["mag"]) / 4:
		var a2 := 0.5 + 0.5 * sin(_low_ammo_pulse * 6.0)
		_text(Vector2(w / 2.0 - 80, h * 0.5 + 56), "按 R 换弹", 12, Color(1.0, 0.6, 0.3, 0.5 + a2 * 0.4), font_cn)

func _draw_ammo(w: float, h: float) -> void:
	var x := w - 38.0
	var y := h - 88.0
	var wd := player.weapon.get_hud()
	var col: Color = wd["color"]
	_text(Vector2(x - 320, y - 58), String(wd["en"]), 10, Color(col.r, col.g, col.b, 0.7), font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 320)
	_text(Vector2(x - 320, y - 34), String(wd["name"]), 18, WHITE, font_bold, HORIZONTAL_ALIGNMENT_RIGHT, 320)
	_text(Vector2(x - 320, y - 13), String(wd["type"]), 10, DIM, font_cn, HORIZONTAL_ALIGNMENT_RIGHT, 320)
	var ammo := int(wd["ammo"])
	var reserve := int(wd["reserve"])
	_text(Vector2(x - 196, y + 48), "%02d" % ammo, 52, Color(1, 0.55, 0.25) if ammo <= int(wd["mag"]) / 5 else WHITE, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 92)
	_text(Vector2(x - 96, y + 46), "/ %03d" % reserve, 16, DIM, font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 96)
	# 换弹条
	var rp: float = wd["reload_p"]
	if bool(wd["reloading"]):
		draw_rect(Rect2(x - 210, y + 54, 210, 2), Color(0.1, 0.1, 0.1, 0.8), true)
		draw_rect(Rect2(x - 210, y + 54, 210 * rp, 2), AMBER, true)
		_text(Vector2(x - 210, y + 70), "RELOADING", 9, AMBER, font_mono)
	# 武器槽
	for i in 4:
		var sx := x - 168 + float(i) * 26.0
		var sy := y + 54
		var active := i == player.weapon.current
		draw_rect(Rect2(sx, sy, 20, 14), Color(0.02, 0.04, 0.05, 0.85), true)
		draw_rect(Rect2(sx, sy, 20, 14), Color(0.3, 0.9, 1.0, 0.9) if active else Color(0.2, 0.3, 0.35, 0.7), false, 1.0)
		_text(Vector2(sx, sy + 11), str(i + 1), 9, Color(0.4, 0.9, 1.0) if active else DIM, font_mono, HORIZONTAL_ALIGNMENT_CENTER, 20)
	# 充能
	var ch: float = wd["charge"]
	if ch > 0.01:
		draw_arc(Vector2(w / 2.0, h / 2.0), 28.0, -PI * 0.5, -PI * 0.5 + TAU * ch, 32, Color(0.3, 0.95, 1.0, 0.95), 3.0)

func _draw_crosshair(w: float, h: float) -> void:
	var c := Vector2(w / 2.0, h / 2.0)
	var wd := player.weapon.get_hud()
	var spread: float = wd["spread"]
	var ads: float = wd["ads"]
	var gap := clampf(5.0 + spread * 4.2 + float(wd["sprint"]) * 10.0, 5.0, 32.0)
	var col := Color(0.92, 0.99, 1.0, 0.95)
	if ads > 0.55:
		draw_circle(c, 1.8, Color(1.0, 0.4, 0.3, 0.95))
		draw_arc(c, 12.0, 0, TAU, 24, Color(0.8, 0.95, 1.0, 0.25), 1.0)
	else:
		var l := 8.0
		var shadow := Color(0, 0, 0, 0.55)
		draw_line(c + Vector2(-gap - l + 1, 1), c + Vector2(-gap + 1, 1), shadow, 2.0)
		draw_line(c + Vector2(gap + 1, 1), c + Vector2(gap + l + 1, 1), shadow, 2.0)
		draw_line(c + Vector2(1, -gap - l + 1), c + Vector2(1, -gap + 1), shadow, 2.0)
		draw_line(c + Vector2(1, gap + 1), c + Vector2(1, gap + l + 1), shadow, 2.0)
		draw_line(c + Vector2(-gap - l, 0), c + Vector2(-gap, 0), col, 2.0)
		draw_line(c + Vector2(gap, 0), c + Vector2(gap + l, 0), col, 2.0)
		draw_line(c + Vector2(0, -gap - l), c + Vector2(0, -gap), col, 2.0)
		draw_line(c + Vector2(0, gap), c + Vector2(0, gap + l), col, 2.0)
		draw_circle(c, 1.6, PINK)
	# 命中标记
	if _hit_t > 0:
		var a := clampf(_hit_t / 0.28, 0.0, 1.0)
		var hc := PINK if _hit_kill else (Color(1.0, 0.9, 0.4) if _hit_head else Color(1, 1, 1))
		hc.a = a
		var r1 := 5.0
		var r2 := 12.0
		for ang in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
			draw_line(c + Vector2(cos(ang), sin(ang)) * r1, c + Vector2(cos(ang), sin(ang)) * r2, hc, 1.8)
	# 换弹提示
	if bool(wd["reloading"]):
		var rp: float = wd["reload_p"]
		draw_arc(c, 24.0, -PI * 0.5, -PI * 0.5 + TAU * rp, 28, Color(1.0, 0.7, 0.3, 0.75), 2.0)

func _draw_markers(w: float, h: float) -> void:
	if player == null:
		return
	var cam := player.cam
	var marks: Array[Dictionary] = []
	if director.jammer != null and is_instance_valid(director.jammer):
		marks.append({"pos": director.jammer.global_position + Vector3(0, 7.0, 0), "label": "干扰塔", "color": Color(1.0, 0.45, 0.15)})
	if director.boss != null and is_instance_valid(director.boss):
		marks.append({"pos": director.boss.global_position, "label": "WARDEN", "color": Color(1.0, 0.25, 0.25)})
	for m in marks:
		var wp: Vector3 = m["pos"]
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		var d := player.global_position.distance_to(wp)
		var c: Color = m["color"]
		var s := 7.0
		var pts := PackedVector2Array([sp + Vector2(0, -s), sp + Vector2(s, 0), sp + Vector2(0, s), sp + Vector2(-s, 0)])
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, Color(c.r, c.g, c.b, 0.85), 1.5)
		_text(sp + Vector2(12, 4), "%s  %dm" % [String(m["label"]), int(d)], 10, c, font_mono)

func _draw_damage(w: float, h: float) -> void:
	var c := Vector2(w / 2.0, h / 2.0)
	for d in _damage:
		var t: float = d["t"] / 1.2
		var ang: float = float(d["ang"]) - PI * 0.5
		var col := Color(1.0, 0.15, 0.18, 0.65 * t)
		draw_arc(c, 92.0, ang - 0.28, ang + 0.28, 12, col, 7.0)
		draw_arc(c, 104.0, ang - 0.2, ang + 0.2, 10, Color(col.r, col.g, col.b, col.a * 0.5), 3.0)

func _draw_killfeed(w: float, h: float) -> void:
	var x := 38.0
	var y := h - 150.0
	for i in range(_killfeed.size()):
		var k: Dictionary = _killfeed[i]
		var a := clampf(float(k["t"]) / 1.0, 0.0, 1.0) * 0.9
		var txt: String = k["text"]
		var col := Color(0.85, 0.92, 1.0, a)
		if bool(k["head"]):
			col = Color(1.0, 0.45, 0.55, a)
		_text(Vector2(x, y - float(i) * 18.0), txt, 11, col, font_cn)
		draw_line(Vector2(x - 8, y - float(i) * 18.0 - 4), Vector2(x - 8, y - float(i) * 18.0 + 3), Color(0.3, 0.9, 1.0, a * 0.5), 1.0)

func _draw_toasts(w: float, h: float) -> void:
	var base := h * 0.78
	for i in range(_toasts.size()):
		var t: Dictionary = _toasts[i]
		var a := clampf(float(t["t"]) / 0.6, 0.0, 1.0)
		var txt: String = t["text"]
		var tw := font_cn.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var y := base - float(_toasts.size() - 1 - i) * 24.0
		draw_rect(Rect2(w / 2.0 - tw / 2.0 - 12, y - 16, tw + 24, 22), Color(0.01, 0.02, 0.03, 0.55 * a), true)
		draw_rect(Rect2(w / 2.0 - tw / 2.0 - 12, y - 16, 2, 22), Color(0.3, 0.9, 1.0, 0.6 * a), true)
		_text(Vector2(w / 2.0 - tw / 2.0, y), txt, 13, Color(0.85, 0.95, 1.0, a), font_cn)

func _draw_banner(w: float, h: float) -> void:
	if _banner_t <= 0.0:
		return
	var elapsed := _banner_dur - _banner_t
	var a := clampf(minf(elapsed / 0.25, _banner_t / 0.4), 0.0, 1.0)
	var y := h * 0.28
	_text(Vector2(0, y), _banner_title, 34, Color(1, 1, 1, a), font_bold, HORIZONTAL_ALIGNMENT_CENTER, w)
	if _banner_sub != "":
		_text(Vector2(0, y + 24), _banner_sub, 11, Color(0.55, 0.8, 0.9, a * 0.9), font_mono, HORIZONTAL_ALIGNMENT_CENTER, w)
	draw_line(Vector2(w / 2.0 - 170, y + 36), Vector2(w / 2.0 + 170, y + 36), Color(0.3, 0.9, 1.0, a * 0.4), 1.0)

func _draw_boss(w: float, h: float) -> void:
	if director.boss == null or not is_instance_valid(director.boss):
		return
	var b: Boss = director.boss
	if not b.alive:
		return
	var bw := 560.0
	var x := (w - bw) * 0.5
	var y := 34.0
	_text(Vector2(0, y), b.display_name, 18, Color(1.0, 0.75, 0.7), font_bold, HORIZONTAL_ALIGNMENT_CENTER, w)
	_text(Vector2(0, y + 16), "SECTOR WARDEN // 击破核心", 9, Color(0.8, 0.4, 0.4), font_mono, HORIZONTAL_ALIGNMENT_CENTER, w)
	var pct := clampf(b.hp / b.max_hp, 0.0, 1.0)
	draw_rect(Rect2(x, y + 28, bw, 9), Color(0.02, 0.02, 0.03, 0.85), true)
	draw_rect(Rect2(x, y + 28, bw, 9), Color(0.35, 0.15, 0.15, 0.9), false, 1.0)
	var col := Color(1.0, 0.25, 0.2) if b.phase == 1 else Color(1.0, 0.55, 0.2)
	draw_rect(Rect2(x, y + 28, bw * pct, 9), col, true)
	for i in range(1, 20):
		draw_line(Vector2(x + bw / 20.0 * i, y + 28), Vector2(x + bw / 20.0 * i, y + 37), Color(0, 0, 0, 0.5), 1.0)
	_text(Vector2(x, y + 52), "PHASE %d" % b.phase, 9, Color(1.0, 0.6, 0.5), font_mono)
	_text(Vector2(x + bw - 60, y + 52), "%d%%" % int(pct * 100), 9, Color(1.0, 0.6, 0.5), font_mono, HORIZONTAL_ALIGNMENT_RIGHT, 60)

func _text(pos: Vector2, text: String, size_px: int, color: Color, font: Font = null,
		align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	if font == null:
		font = font_cn
	draw_string(font, pos, text, align, width, size_px, color)
