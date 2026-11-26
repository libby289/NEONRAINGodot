extends Node
## 程序化音频资产播放器。autoload: Audio

const DIR := "res://assets/audio/"
const SFX_NAMES := [
	"sfx_rifle", "sfx_shotgun", "sfx_smg", "sfx_rail", "sfx_reload", "sfx_dry",
	"sfx_hit", "sfx_headshot", "sfx_kill", "sfx_explosion", "sfx_enemy_shot",
	"sfx_boss_roar", "sfx_hurt", "sfx_heartbeat", "sfx_step_wet1", "sfx_step_wet2",
	"sfx_step_wet3", "sfx_jump", "sfx_land", "sfx_ui_hover", "sfx_ui_click",
	"sfx_pickup", "sfx_upgrade", "sfx_wave", "sfx_alarm", "sfx_thunder1",
	"sfx_thunder2", "sfx_victory", "sfx_defeat", "sfx_drone_hum"
]

var _cache: Dictionary = {}
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _amb_a: AudioStreamPlayer
var _amb_b: AudioStreamPlayer
var _music_target: float = -80.0
var _music_cur: float = -80.0
var _amb_target: float = -80.0
var _amb_cur: float = -80.0
var _active_music := true
var _music_name := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_a = _make_player("MusicA")
	_music_b = _make_player("MusicB")
	_amb_a = _make_player("AmbA")
	_amb_b = _make_player("AmbB")
	_apply_volumes()

func _make_player(n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = n
	p.bus = "Master"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	return p

func _stream(name: String, loop: bool = false) -> AudioStream:
	if _cache.has(name):
		return _cache[name]
	var path := DIR + name + ".wav"
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStream = load(path)
	if s is AudioStreamWAV and loop:
		var w: AudioStreamWAV = (s as AudioStreamWAV).duplicate()
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * float(w.mix_rate))
		s = w
	_cache[name] = s
	return s

func _apply_volumes() -> void:
	var master := clampf(GameState.master_volume, 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, master)))
	_music_target = linear_to_db(maxf(0.0001, GameState.music_volume * GameState.master_volume))

func refresh_volumes() -> void:
	_apply_volumes()
	if _music_a.playing:
		_music_target = linear_to_db(maxf(0.0001, GameState.music_volume * GameState.master_volume))

func _process(delta: float) -> void:
	var speed := 3.2 * delta
	_music_cur = move_toward(_music_cur, _music_target, speed * 28.0)
	_amb_cur = move_toward(_amb_cur, _amb_target, speed * 28.0)
	if _music_a.playing:
		_music_a.volume_db = _music_cur
	if _music_b.playing:
		_music_b.volume_db = _music_cur
	if _amb_a.playing:
		_amb_a.volume_db = _amb_cur
	if _amb_b.playing:
		_amb_b.volume_db = _amb_cur

func sfx(name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var s := _stream(name)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = volume_db + linear_to_db(maxf(0.0001, GameState.sfx_volume))
	p.pitch_scale = clampf(pitch, 0.2, 3.0)
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

func sfx_at(name: String, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0, max_dist: float = 55.0) -> void:
	var s := _stream(name)
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume_db + linear_to_db(maxf(0.0001, GameState.sfx_volume))
	p.pitch_scale = clampf(pitch, 0.2, 3.0)
	p.max_distance = max_dist
	p.unit_size = 8.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	var scene := get_tree().current_scene
	if scene == null:
		return
	scene.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)

func music(name: String, volume_scale: float = 1.0) -> void:
	var s := _stream(name, true)
	if s == null:
		return
	if _music_name == name and (_music_a.playing or _music_b.playing):
		return
	_music_name = name
	var old := _music_a
	var nxt := _music_b
	if _music_b.playing:
		old = _music_b
		nxt = _music_a
	old.stop()
	nxt.stream = s
	nxt.volume_db = -80.0
	nxt.play()
	_music_cur = -80.0
	_music_target = linear_to_db(maxf(0.0001, GameState.music_volume * GameState.master_volume * volume_scale))
	# 旧音轨淡出
	var fade := create_tween()
	fade.tween_property(old, "volume_db", -80.0, 1.4)
	fade.tween_callback(func() -> void:
		if is_instance_valid(old):
			old.stop()
	)

func stop_music() -> void:
	_music_target = -80.0
	_music_name = ""

func ambience(name_a: String, name_b: String = "") -> void:
	var s := _stream(name_a, true)
	if s != null:
		_amb_a.stream = s
		_amb_a.volume_db = -80.0
		_amb_a.play()
	if name_b != "":
		var s2 := _stream(name_b, true)
		if s2 != null:
			_amb_b.stream = s2
			_amb_b.volume_db = -80.0
			_amb_b.play()
	_amb_cur = -80.0
	_amb_target = linear_to_db(maxf(0.0001, GameState.sfx_volume * GameState.master_volume * 0.55))

func stop_ambience() -> void:
	_amb_target = -80.0

func ui_click() -> void:
	sfx("sfx_ui_click", -6.0, randf_range(0.96, 1.05))

func ui_hover() -> void:
	sfx("sfx_ui_hover", -16.0, randf_range(0.98, 1.04))
