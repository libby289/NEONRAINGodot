class_name MenuUI
extends CanvasLayer
## 主菜单 / 暂停 / 设置 / 死亡 / 胜利 / 升级 / 启动画面。

signal start_game
signal resume_game
signal pause_requested
signal restart_game
signal quit_to_menu
signal quit_app
signal quality_changed(q: int)
signal settings_changed
signal upgrade_chosen(id: String)
signal continue_endless

var font_cn: SystemFont
var font_bold: SystemFont
var font_mono: SystemFont
var root: Control
var screens: Dictionary = {}
var current := "main"

const MAPS := [
	{"id": "city", "name": "霓虹雨夜", "en": "NEON RAIN", "tag": "雨夜 · 霓虹 · 旧城", "color": Color(0.3, 0.9, 1.0),
		"desc": "雨下了十一年。旧城第九街区的巡逻无人机今晚全部失控，你是唯一还在值班的清道夫。"},
	{"id": "campus", "name": "雨夜校园", "en": "RAIN CAMPUS", "tag": "校园 · 操场 · 宿舍", "color": Color(0.45, 1.0, 0.7),
		"desc": "晚自习的灯还亮着，操场却空了。失控的巡逻机掠过头顶，把整座校园变成了封锁区。"},
	{"id": "hospital", "name": "隔离病院", "en": "QUARANTINE WARD", "tag": "医院 · 急诊 · 隔离区", "color": Color(1.0, 0.45, 0.45),
		"desc": "急诊楼的灯忽明忽暗，广播循环播放着撤离通知。隔离区里，还有什么东西在走动。"},
	{"id": "port", "name": "雾港码头", "en": "FOG HARBOR", "tag": "港口 · 集装箱 · 龙门吊", "color": Color(1.0, 0.65, 0.3),
		"desc": "雾从海面压进集装箱迷宫，龙门吊在头顶缓慢移动。第九码头的货，今晚不该被打开。"},
]

var map_buttons: Dictionary = {}
var map_desc_label: Label
var map_selected_label: Label
var loading: Control
var loading_label: Label

var quality_opt: OptionButton
var sens_slider: HSlider
var fov_slider: HSlider
var vol_slider: HSlider
var invert_check: CheckButton
var fps_check: CheckButton
var settings_back := "main"

var _upgrade_cards: HBoxContainer
var _upgrade_ids: Array[String] = []
var _upgrade_visible := false

var death_labels: Dictionary = {}
var victory_labels: Dictionary = {}
var main_record: Label
var main_quality: OptionButton

var boot_ui: Control
var boot_bar: ColorRect
var boot_label: Label
var boot_pct: Label

func _ready() -> void:
	layer = 20
	font_cn = SystemFont.new()
	font_cn.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])
	font_bold = SystemFont.new()
	font_bold.font_names = font_cn.font_names
	font_bold.font_weight = 700
	font_mono = SystemFont.new()
	font_mono.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "monospace"])
	font_mono.font_weight = 700
	_build_root()
	_build_boot()
	_build_main()
	_build_map_select()
	_build_loading()
	_build_pause()
	_build_settings()
	_build_result("death", "信号丢失", "S I G N A L   L O S T", Color(1.0, 0.4, 0.45), false)
	_build_result("victory", "区域已净化", "S E C T O R   C L E A R", Color(0.4, 1.0, 0.7), true)
	_build_upgrade()
	root.move_child(loading, root.get_child_count() - 1)
	show_main()

func _build_root() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.32)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

func _build_boot() -> void:
	boot_ui = Control.new()
	boot_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	boot_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(boot_ui)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.005, 0.008, 0.012, 1.0)
	boot_ui.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	boot_ui.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.custom_minimum_size = Vector2(420, 0)
	center.add_child(vb)
	var kicker := _label("TACTICAL SIMULATION // SECTOR 09", 10, Color(0.3, 0.85, 1.0, 0.75), false, font_mono)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(kicker)
	var title := _label("霓虹雨夜", 46, Color(0.94, 0.98, 1.0), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var en := _label("N E O N   R A I N", 11, Color(0.5, 0.68, 0.8), false, font_mono)
	en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(en)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	vb.add_child(spacer)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0.06, 0.1, 0.13, 1.0)
	bar_bg.custom_minimum_size = Vector2(420, 3)
	vb.add_child(bar_bg)
	boot_bar = ColorRect.new()
	boot_bar.color = Color(0.3, 0.9, 1.0)
	boot_bar.position = Vector2(0, 0)
	boot_bar.size = Vector2(0, 3)
	bar_bg.add_child(boot_bar)
	boot_label = _label("正在初始化战术链路…", 11, Color(0.55, 0.7, 0.8), false, font_mono)
	boot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(boot_label)
	boot_pct = _label("0%", 10, Color(0.3, 0.85, 1.0, 0.8), false, font_mono)
	boot_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(boot_pct)

func set_boot(p: float, text: String) -> void:
	if boot_ui == null:
		return
	boot_bar.size.x = 420.0 * clampf(p, 0.0, 1.0)
	boot_label.text = text
	boot_pct.text = "%d%%" % int(clampf(p, 0, 1) * 100.0)

func hide_boot() -> void:
	if boot_ui:
		var tw := create_tween()
		tw.tween_property(boot_ui, "modulate:a", 0.0, 0.8)
		tw.tween_callback(func() -> void: boot_ui.visible = false)

# ------------------------------------------------------------------ 通用组件

func _label(text: String, size_px: int, color: Color, bold: bool = false, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if font != null else (font_bold if bold else font_cn))
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l

func _style(bg: Color, border: Color, bw: int = 1, radius: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = bw
	s.border_width_top = bw
	s.border_width_right = bw
	s.border_width_bottom = bw
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s

func _button(text: String, cb: Callable, width: float = 320.0, height: float = 52.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, height)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", font_bold)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color(0.78, 0.92, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(0.5, 0.9, 1.0))
	b.add_theme_stylebox_override("normal", _style(Color(0.015, 0.03, 0.045, 0.86), Color(0.2, 0.5, 0.6, 0.55)))
	b.add_theme_stylebox_override("hover", _style(Color(0.04, 0.11, 0.15, 0.95), Color(0.35, 0.9, 1.0, 0.85)))
	b.add_theme_stylebox_override("pressed", _style(Color(0.02, 0.05, 0.07, 1.0), Color(1.0, 0.3, 0.6, 0.8)))
	b.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), Color(1.0, 0.3, 0.6, 0.6)))
	b.pressed.connect(cb)
	b.mouse_entered.connect(func() -> void: Audio.ui_hover())
	return b

func _panel(bg: Color = Color(0.008, 0.016, 0.026, 0.9), border: Color = Color(0.2, 0.55, 0.68, 0.4)) -> PanelContainer:
	var p := PanelContainer.new()
	var s := _style(bg, border, 1, 2)
	s.content_margin_left = 36
	s.content_margin_right = 36
	s.content_margin_top = 30
	s.content_margin_bottom = 30
	s.shadow_color = Color(0.0, 0.4, 0.6, 0.15)
	s.shadow_size = 24
	p.add_theme_stylebox_override("panel", s)
	return p

func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

func _hbar() -> HSeparator:
	var h := HSeparator.new()
	var s := StyleBoxLine.new()
	s.color = Color(0.2, 0.5, 0.6, 0.4)
	s.thickness = 1
	h.add_theme_stylebox_override("separator", s)
	return h

# ------------------------------------------------------------------ 主菜单

func _build_main() -> void:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	screens["main"] = c

	var left := PanelContainer.new()
	left.anchor_left = 0.0
	left.anchor_top = 0.0
	left.anchor_right = 0.0
	left.anchor_bottom = 1.0
	left.offset_right = 720.0
	left.offset_bottom = 0.0
	left.mouse_filter = Control.MOUSE_FILTER_STOP
	var ls := _style(Color(0.006, 0.012, 0.02, 0.86), Color(0.18, 0.5, 0.6, 0.25), 0, 0)
	ls.content_margin_left = 64
	ls.content_margin_right = 48
	ls.content_margin_top = 56
	ls.content_margin_bottom = 40
	left.add_theme_stylebox_override("panel", ls)
	c.add_child(left)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	left.add_child(vb)

	var kicker := _label("TACTICAL SIMULATION // NIGHT SHIFT // 2077", 10, Color(0.3, 0.85, 1.0, 0.8), false, font_mono)
	vb.add_child(kicker)
	var title := _label("霓虹雨夜", 76, Color(0.96, 0.99, 1.0), true)
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.08, 1.0))
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_shadow_color", Color(0.2, 0.8, 1.0, 0.25))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 0)
	title.add_theme_constant_override("shadow_outline_size", 26)
	vb.add_child(title)
	var en := _label("N E O N   R A I N", 12, Color(0.45, 0.62, 0.72), false, font_mono)
	vb.add_child(en)
	vb.add_child(_spacer(16))
	var tag := _label("雨下了十一年。旧城第九街区的巡逻无人机今晚全部失控。\n你是今晚唯一还在值班的清道夫。", 13, Color(0.62, 0.74, 0.82))
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.custom_minimum_size = Vector2(500, 0)
	vb.add_child(tag)
	vb.add_child(_spacer(26))

	var start := _button("选择作战区域    SELECT SECTOR", func() -> void:
		Audio.ui_click()
		show_map_select()
	)
	start.add_theme_color_override("font_color", Color(0.75, 1.0, 1.0))
	vb.add_child(start)
	var settings := _button("作战设置    SETTINGS", func() -> void:
		Audio.ui_click()
		show_settings("main")
	)
	vb.add_child(settings)
	var quit := _button("退出    EXIT", func() -> void:
		Audio.ui_click()
		quit_app.emit()
	)
	vb.add_child(quit)
	vb.add_child(_spacer(20))
	main_quality = OptionButton.new()
	main_quality.add_item("画质：低", 0)
	main_quality.add_item("画质：中", 1)
	main_quality.add_item("画质：高", 2)
	main_quality.add_item("画质：极致", 3)
	main_quality.selected = GameState.quality
	main_quality.custom_minimum_size = Vector2(190, 36)
	main_quality.add_theme_font_override("font", font_cn)
	main_quality.add_theme_font_size_override("font_size", 12)
	main_quality.add_theme_color_override("font_color", Color(0.65, 0.82, 0.9))
	main_quality.item_selected.connect(func(i: int) -> void:
		GameState.quality = i
		GameState.save_settings()
		quality_changed.emit(i)
		if quality_opt:
			quality_opt.selected = i
	)
	vb.add_child(main_quality)

	vb.add_child(_spacer(18))
	vb.add_child(_hbar())
	vb.add_child(_spacer(10))
	var keys := GridContainer.new()
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 28)
	keys.add_theme_constant_override("v_separation", 6)
	var binds := [
		["WASD", "移动"], ["SHIFT", "冲刺"], ["CTRL", "蹲伏"], ["SPACE", "跳跃"],
		["鼠标左键", "射击"], ["鼠标右键", "开镜"], ["R", "换弹"], ["1-4 / 滚轮", "切换武器"],
		["F", "手电"], ["ESC", "暂停"],
	]
	for b in binds:
		var k := _label(String(b[0]), 10, Color(0.55, 0.85, 1.0), false, font_mono)
		k.custom_minimum_size = Vector2(92, 0)
		keys.add_child(k)
		keys.add_child(_label(String(b[1]), 11, Color(0.5, 0.62, 0.72)))
	vb.add_child(keys)
	vb.add_child(_spacer(14))
	main_record = _label("", 10, Color(0.35, 0.5, 0.6), false, font_mono)
	vb.add_child(main_record)

# ------------------------------------------------------------------ 暂停

func _build_map_select() -> void:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(c)
	c.visible = false
	screens["map"] = c

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.004, 0.009, 0.016, 0.62)
	c.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(center)
	var panel := _panel()
	panel.custom_minimum_size = Vector2(1120, 0)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var kicker := _label("SECTOR SELECT // 2077", 10, Color(0.3, 0.85, 1.0, 0.8), false, font_mono)
	vb.add_child(kicker)
	var title := _label("选择作战区域", 34, Color(0.94, 0.99, 1.0), true)
	vb.add_child(title)
	var sub := _label("不同区域拥有独立的地形、光照与敌人刷新点；部署后可在暂停菜单重新部署。", 12, Color(0.55, 0.7, 0.8))
	vb.add_child(sub)
	vb.add_child(_spacer(8))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	vb.add_child(grid)
	for m in MAPS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(520, 104)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%s\n%s\n%s" % [m["name"], m["en"], m["tag"]]
		b.add_theme_font_override("font", font_bold)
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_color", Color(0.8, 0.92, 1.0))
		b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		b.add_theme_color_override("font_pressed_color", Color(0.55, 0.95, 1.0))
		b.set_meta("map_id", m["id"])
		b.pressed.connect(_on_map_card.bind(String(m["id"])))
		grid.add_child(b)
		map_buttons[String(m["id"])] = b

	vb.add_child(_spacer(6))
	map_desc_label = _label("", 12, Color(0.62, 0.76, 0.84))
	map_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_desc_label.custom_minimum_size = Vector2(1050, 44)
	vb.add_child(map_desc_label)
	map_selected_label = _label("", 11, Color(0.35, 0.9, 1.0, 0.9), false, font_mono)
	vb.add_child(map_selected_label)
	vb.add_child(_spacer(8))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	var deploy := _button("部署    DEPLOY", func() -> void:
		Audio.ui_click()
		start_game.emit()
	, 320, 54)
	deploy.add_theme_color_override("font_color", Color(0.75, 1.0, 1.0))
	row.add_child(deploy)
	row.add_child(_button("返回    BACK", func() -> void:
		Audio.ui_click()
		show_main()
	, 240, 54))

func _build_loading() -> void:
	loading = Control.new()
	loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(loading)
	loading.visible = false
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.004, 0.008, 0.014, 0.96)
	loading.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	center.add_child(vb)
	var t := _label("构 筑 作 战 区 域", 26, Color(0.9, 0.98, 1.0), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	loading_label = _label("正在生成地形与灯光…", 12, Color(0.45, 0.75, 0.85))
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(loading_label)

func show_loading(text: String = "正在构筑作战区域…") -> void:
	loading_label.text = text
	loading.visible = true

func hide_loading() -> void:
	loading.visible = false

func _on_map_card(id: String) -> void:
	Audio.ui_click()
	GameState.map_id = id
	GameState.save_settings()
	_update_map_selection()

func _update_map_selection() -> void:
	var cur := GameState.map_id
	var found := false
	for m in MAPS:
		if String(m["id"]) == cur:
			found = true
		var id := String(m["id"])
		var b: Button = map_buttons.get(id)
		if b == null:
			continue
		var col: Color = m["color"]
		if id == cur:
			b.add_theme_stylebox_override("normal", _style(Color(0.035, 0.085, 0.1, 0.96), col, 2, 2))
			b.add_theme_stylebox_override("hover", _style(Color(0.05, 0.12, 0.14, 1.0), col, 2, 2))
		else:
			b.add_theme_stylebox_override("normal", _style(Color(0.012, 0.024, 0.036, 0.9), Color(0.2, 0.5, 0.6, 0.35), 1, 2))
			b.add_theme_stylebox_override("hover", _style(Color(0.03, 0.07, 0.09, 0.96), Color(col.r, col.g, col.b, 0.75), 1, 2))
		if id == cur:
			var mname := String(m["name"])
			var men := String(m["en"])
			map_desc_label.text = String(m["desc"])
			map_selected_label.text = "已选择 // %s · %s" % [mname, men]
	if not found:
		GameState.map_id = "city"
		_update_map_selection()

func show_map_select() -> void:
	show_only("map")
	_update_map_selection()

func _build_pause() -> void:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(c)
	c.visible = false
	screens["pause"] = c
	var p := _panel()
	p.custom_minimum_size = Vector2(520, 0)
	c.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	var t := _label("行动暂停", 32, Color(0.94, 0.99, 1.0), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var sub := _label("S T A N D B Y", 10, Color(0.4, 0.7, 0.8), false, font_mono)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	vb.add_child(_spacer(12))
	vb.add_child(_button("继续行动    RESUME", func() -> void:
		Audio.ui_click()
		resume_game.emit()
	, 440, 50))
	vb.add_child(_button("作战设置    SETTINGS", func() -> void:
		Audio.ui_click()
		show_settings("pause")
	, 440, 50))
	vb.add_child(_button("重新部署    RESTART", func() -> void:
		Audio.ui_click()
		restart_game.emit()
	, 440, 50))
	vb.add_child(_button("返回主菜单    ABORT", func() -> void:
		Audio.ui_click()
		quit_to_menu.emit()
	, 440, 50))

# ------------------------------------------------------------------ 设置

func _build_settings() -> void:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(c)
	c.visible = false
	screens["settings"] = c
	var p := _panel()
	p.custom_minimum_size = Vector2(620, 0)
	c.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)
	var t := _label("作战设置", 28, Color(0.95, 0.99, 1.0), true)
	vb.add_child(t)
	vb.add_child(_label("SYSTEM CONFIGURATION", 9, Color(0.4, 0.7, 0.8), false, font_mono))
	vb.add_child(_spacer(8))

	vb.add_child(_label("画质预设", 12, Color(0.6, 0.78, 0.88)))
	quality_opt = OptionButton.new()
	quality_opt.add_item("低 — 流畅优先", 0)
	quality_opt.add_item("中 — 平衡", 1)
	quality_opt.add_item("高 — 推荐（湿地面反射 / SSAO / 雨）", 2)
	quality_opt.add_item("极致 — 体积雾 / 更多雨与粒子", 3)
	quality_opt.selected = GameState.quality
	quality_opt.add_theme_font_override("font", font_cn)
	quality_opt.add_theme_font_size_override("font_size", 13)
	quality_opt.add_theme_color_override("font_color", Color(0.8, 0.92, 1.0))
	quality_opt.item_selected.connect(func(i: int) -> void:
		GameState.quality = i
		GameState.save_settings()
		quality_changed.emit(i)
		if main_quality:
			main_quality.selected = i
	)
	vb.add_child(quality_opt)

	vb.add_child(_label("鼠标灵敏度", 12, Color(0.6, 0.78, 0.88)))
	sens_slider = HSlider.new()
	sens_slider.min_value = 0.3
	sens_slider.max_value = 2.5
	sens_slider.step = 0.05
	sens_slider.value = GameState.mouse_sens
	sens_slider.custom_minimum_size = Vector2(520, 20)
	sens_slider.value_changed.connect(func(v: float) -> void:
		GameState.mouse_sens = v
		GameState.save_settings()
	)
	vb.add_child(sens_slider)

	vb.add_child(_label("视野 FOV", 12, Color(0.6, 0.78, 0.88)))
	fov_slider = HSlider.new()
	fov_slider.min_value = 70
	fov_slider.max_value = 100
	fov_slider.step = 1
	fov_slider.value = GameState.fov
	fov_slider.custom_minimum_size = Vector2(520, 20)
	fov_slider.value_changed.connect(func(v: float) -> void:
		GameState.fov = v
		GameState.save_settings()
	)
	vb.add_child(fov_slider)

	vb.add_child(_label("主音量", 12, Color(0.6, 0.78, 0.88)))
	vol_slider = HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.0
	vol_slider.step = 0.01
	vol_slider.value = GameState.master_volume
	vol_slider.custom_minimum_size = Vector2(520, 20)
	vol_slider.value_changed.connect(func(v: float) -> void:
		GameState.master_volume = v
		GameState.save_settings()
		Audio.refresh_volumes()
	)
	vb.add_child(vol_slider)

	invert_check = CheckButton.new()
	invert_check.text = "反转 Y 轴"
	invert_check.button_pressed = GameState.invert_y
	invert_check.add_theme_font_override("font", font_cn)
	invert_check.add_theme_font_size_override("font_size", 13)
	invert_check.toggled.connect(func(v: bool) -> void:
		GameState.invert_y = v
		GameState.save_settings()
	)
	vb.add_child(invert_check)
	fps_check = CheckButton.new()
	fps_check.text = "显示帧率"
	fps_check.button_pressed = GameState.show_fps
	fps_check.add_theme_font_override("font", font_cn)
	fps_check.add_theme_font_size_override("font_size", 13)
	fps_check.toggled.connect(func(v: bool) -> void:
		GameState.show_fps = v
		GameState.save_settings()
	)
	vb.add_child(fps_check)
	vb.add_child(_spacer(10))
	vb.add_child(_button("返回    BACK", func() -> void:
		Audio.ui_click()
		show_only(settings_back)
	, 520, 48))

# ------------------------------------------------------------------ 死亡 / 胜利

func _build_result(name: String, title: String, sub: String, color: Color, victory: bool) -> void:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(c)
	c.visible = false
	screens[name] = c
	var p := _panel(Color(0.01, 0.014, 0.022, 0.94), Color(color.r, color.g, color.b, 0.35))
	p.custom_minimum_size = Vector2(640, 0)
	c.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	p.add_child(vb)
	var t := _label(title, 40, color, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var s := _label(sub, 10, Color(color.r, color.g, color.b, 0.7), false, font_mono)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(s)
	vb.add_child(_spacer(10))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 12)
	for pair in [["存活波次", "wave"], ["击杀", "kills"], ["命中率", "acc"], ["得分", "score"]]:
		var box := VBoxContainer.new()
		box.add_child(_label(String(pair[0]), 10, Color(0.5, 0.65, 0.75), false, font_mono))
		var val := _label("0", 26, Color(0.94, 0.99, 1.0), true, font_mono)
		box.add_child(val)
		grid.add_child(box)
		if victory:
			victory_labels[pair[1]] = val
		else:
			death_labels[pair[1]] = val
	vb.add_child(grid)
	vb.add_child(_spacer(12))
	if victory:
		vb.add_child(_button("继续无尽作战    ENDLESS", func() -> void:
			Audio.ui_click()
			continue_endless.emit()
		, 560, 50))
	else:
		vb.add_child(_button("重新部署    REDEPLOY", func() -> void:
			Audio.ui_click()
			restart_game.emit()
		, 560, 50))
	vb.add_child(_button("返回主菜单    MAIN MENU", func() -> void:
		Audio.ui_click()
		quit_to_menu.emit()
	, 560, 50))

# ------------------------------------------------------------------ 升级

func _build_upgrade() -> void:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(c)
	c.visible = false
	screens["upgrade"] = c
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.008, 0.015, 0.55)
	c.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	center.add_child(vb)
	var t := _label("选择强化", 34, Color(0.95, 0.99, 1.0), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var sub := _label("SELECT ONE UPGRADE // 数字键 1-3 亦可选择", 9, Color(0.4, 0.72, 0.82), false, font_mono)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	_upgrade_cards = HBoxContainer.new()
	_upgrade_cards.add_theme_constant_override("separation", 18)
	vb.add_child(_upgrade_cards)

func show_upgrade(cards: Array[Dictionary]) -> void:
	_hide_all()
	screens["upgrade"].visible = true
	_upgrade_visible = true
	current = "upgrade"
	for ch in _upgrade_cards.get_children():
		ch.queue_free()
	_upgrade_ids.clear()
	for i in cards.size():
		var card: Dictionary = cards[i]
		_upgrade_ids.append(String(card["id"]))
		var col: Color = card["color"]
		var b := Button.new()
		b.custom_minimum_size = Vector2(290, 240)
		b.add_theme_stylebox_override("normal", _style(Color(0.012, 0.025, 0.038, 0.94), Color(col.r, col.g, col.b, 0.5), 1, 2))
		b.add_theme_stylebox_override("hover", _style(Color(0.03, 0.06, 0.08, 0.98), Color(col.r, col.g, col.b, 0.95), 2, 2))
		b.add_theme_stylebox_override("pressed", _style(Color(0.02, 0.04, 0.06, 1.0), Color(1, 1, 1, 0.7), 2, 2))
		b.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), Color(col.r, col.g, col.b, 0.6), 1, 2))
		b.pressed.connect(func() -> void:
			Audio.ui_click()
			_choose(String(card["id"]))
		)
		b.mouse_entered.connect(func() -> void: Audio.ui_hover())
		_upgrade_cards.add_child(b)
		var inner := VBoxContainer.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 24
		inner.offset_top = 24
		inner.offset_right = -24
		inner.offset_bottom = -20
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override("separation", 8)
		b.add_child(inner)
		var glyph := _label(String(card["glyph"]), 44, Color(col.r, col.g, col.b, 0.95), true)
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(glyph)
		var nm := _label(String(card["name"]), 20, Color(0.95, 0.99, 1.0), true)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(nm)
		var en := _label(String(card["en"]), 9, Color(col.r, col.g, col.b, 0.7), false, font_mono)
		en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(en)
		var desc := _label(String(card["desc"]), 12, Color(0.62, 0.76, 0.85))
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(230, 50)
		inner.add_child(desc)
		var hk := _label("[ %d ]" % (i + 1), 10, Color(0.5, 0.7, 0.8), false, font_mono)
		hk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(hk)

func _choose(id: String) -> void:
	if not _upgrade_visible:
		return
	_upgrade_visible = false
	upgrade_chosen.emit(id)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if current == "pause":
			resume_game.emit()
			get_viewport().set_input_as_handled()
			return
		elif current == "settings":
			show_only(settings_back)
			get_viewport().set_input_as_handled()
			return
		elif current == "map":
			show_main()
			get_viewport().set_input_as_handled()
			return
		elif current == "upgrade":
			# 升级三选一界面允许 ESC 打开暂停，继续后仍回到三选一
			pause_requested.emit()
			get_viewport().set_input_as_handled()
			return
		elif current == "death" or current == "victory":
			quit_to_menu.emit()
			get_viewport().set_input_as_handled()
			return
	if not _upgrade_visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1 and _upgrade_ids.size() > 0:
			_choose(_upgrade_ids[0])
		elif event.keycode == KEY_2 and _upgrade_ids.size() > 1:
			_choose(_upgrade_ids[1])
		elif event.keycode == KEY_3 and _upgrade_ids.size() > 2:
			_choose(_upgrade_ids[2])

# ------------------------------------------------------------------ 状态切换

func _hide_all() -> void:
	for k in screens:
		screens[k].visible = false
	root.visible = true

func show_only(name: String) -> void:
	_hide_all()
	if screens.has(name):
		screens[name].visible = true
	current = name
	# 只有升级界面响应 1/2/3；切到暂停后必须关掉，否则热键会误吞卡牌
	_upgrade_visible = (name == "upgrade")
	if name == "main":
		_update_record()

func show_main() -> void:
	_hide_all()
	screens["main"].visible = true
	current = "main"
	_update_record()

func show_pause() -> void:
	show_only("pause")

func show_settings(back: String) -> void:
	settings_back = back
	show_only("settings")

func show_death(wave: int, kills: int, acc: float, score: int) -> void:
	show_only("death")
	death_labels["wave"].text = str(wave)
	death_labels["kills"].text = str(kills)
	death_labels["acc"].text = "%d%%" % int(round(acc * 100.0))
	death_labels["score"].text = str(score)

func show_victory(wave: int, kills: int, acc: float, score: int) -> void:
	show_only("victory")
	victory_labels["wave"].text = str(wave)
	victory_labels["kills"].text = str(kills)
	victory_labels["acc"].text = "%d%%" % int(round(acc * 100.0))
	victory_labels["score"].text = str(score)

func hide_all() -> void:
	_hide_all()
	for k in screens:
		screens[k].visible = false
	root.visible = false
	_upgrade_visible = false

func _update_record() -> void:
	if main_record:
		main_record.text = "BEST // WAVE %02d   SCORE %06d   DEATHS %02d   CLEARS %02d" % [GameState.best_wave, GameState.best_score, GameState.deaths, GameState.victories]
	if main_quality:
		main_quality.selected = GameState.quality
	if quality_opt:
		quality_opt.selected = GameState.quality
	if sens_slider:
		sens_slider.value = GameState.mouse_sens
	if fov_slider:
		fov_slider.value = GameState.fov
	if vol_slider:
		vol_slider.value = GameState.master_volume
	if invert_check:
		invert_check.button_pressed = GameState.invert_y
	if fps_check:
		fps_check.button_pressed = GameState.show_fps
