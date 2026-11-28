extends Node
## 全局状态 / 设置 / 存档。autoload: GameState

signal settings_changed

enum Quality { LOW, MEDIUM, HIGH, ULTRA }

const SAVE_PATH := "user://neon_rain.cfg"
const VERSION := "1.0.0"

# ---- settings ----
var quality: int = Quality.HIGH
var render_scale: float = 0.9
var mouse_sens: float = 1.0
var fov: float = 80.0
var invert_y: bool = false
var master_volume: float = 0.85
var sfx_volume: float = 1.0
var music_volume: float = 0.7
var show_fps: bool = false
var map_id: String = "city"

# ---- run stats ----
var score: int = 0
var kills: int = 0
var headshots: int = 0
var shots: int = 0
var hits: int = 0
var waves_cleared: int = 0
var run_time: float = 0.0
var best_wave: int = 1
var best_score: int = 0
var deaths: int = 0
var victories: int = 0

var endless_unlocked: bool = false

func _ready() -> void:
	load_settings()
	process_mode = Node.PROCESS_MODE_ALWAYS

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	quality = int(cfg.get_value("video", "quality", quality))
	render_scale = float(cfg.get_value("video", "render_scale", render_scale))
	fov = float(cfg.get_value("video", "fov", fov))
	mouse_sens = float(cfg.get_value("input", "sensitivity", mouse_sens))
	invert_y = bool(cfg.get_value("input", "invert_y", invert_y))
	master_volume = float(cfg.get_value("audio", "master", master_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx", sfx_volume))
	music_volume = float(cfg.get_value("audio", "music", music_volume))
	show_fps = bool(cfg.get_value("video", "show_fps", show_fps))
	map_id = String(cfg.get_value("game", "map_id", map_id)).strip_edges()
	if map_id == "":
		map_id = "city"
	best_wave = int(cfg.get_value("record", "best_wave", best_wave))
	best_score = int(cfg.get_value("record", "best_score", best_score))
	deaths = int(cfg.get_value("record", "deaths", deaths))
	victories = int(cfg.get_value("record", "victories", victories))
	endless_unlocked = bool(cfg.get_value("record", "endless", endless_unlocked))
	quality = clampi(quality, 0, 3)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "quality", quality)
	cfg.set_value("video", "render_scale", render_scale)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("video", "show_fps", show_fps)
	cfg.set_value("game", "map_id", map_id)
	cfg.set_value("input", "sensitivity", mouse_sens)
	cfg.set_value("input", "invert_y", invert_y)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("record", "best_wave", best_wave)
	cfg.set_value("record", "best_score", best_score)
	cfg.set_value("record", "deaths", deaths)
	cfg.set_value("record", "victories", victories)
	cfg.set_value("record", "endless", endless_unlocked)
	cfg.save(SAVE_PATH)

func quality_name(q: int = -1) -> String:
	var v := quality if q < 0 else q
	match v:
		Quality.LOW: return "低"
		Quality.MEDIUM: return "中"
		Quality.HIGH: return "高"
		Quality.ULTRA: return "极致"
	return "高"

func quality_scale(q: int = -1) -> float:
	var v := quality if q < 0 else q
	match v:
		Quality.LOW: return 0.65
		Quality.MEDIUM: return 0.72
		Quality.HIGH: return 0.72
		Quality.ULTRA: return 1.0
	return 0.92

func reset_run() -> void:
	score = 0
	kills = 0
	headshots = 0
	shots = 0
	hits = 0
	waves_cleared = 0
	run_time = 0.0

func add_score(v: int) -> void:
	score += v
	if score > best_score:
		best_score = score

func accuracy() -> float:
	if shots <= 0:
		return 0.0
	return clampf(float(hits) / float(shots), 0.0, 1.0)

func time_string(t: float) -> String:
	var m := int(t) / 60
	var s := int(t) % 60
	return "%02d:%02d" % [m, s]

func record_run(victory: bool, wave: int) -> void:
	best_wave = maxi(best_wave, wave)
	if victory:
		victories += 1
	save_settings()

func register_death() -> void:
	deaths += 1
	save_settings()
