class_name Pickup
extends Node3D
## 战场拾取物：医疗、护甲、弹药、数据碎片。

signal collected(kind: String, label: String)

var kind := "health"
var player: Player
var _time := 0.0
var _base_y := 0.0
var _glow: MeshInstance3D
var _mat: StandardMaterial3D
var _light: OmniLight3D
var _taken := false

func setup(p_kind: String, pos: Vector3, p_player: Player) -> void:
	kind = p_kind
	position = pos
	player = p_player
	_base_y = pos.y

func _ready() -> void:
	add_to_group("pickups")
	var col := Color(0.3, 1.0, 0.6)
	var glyph := "＋"
	match kind:
		"armor":
			col = Color(0.35, 0.7, 1.0)
			glyph = "▣"
		"ammo":
			col = Color(1.0, 0.7, 0.25)
			glyph = "▤"
		"data":
			col = Color(1.0, 0.35, 0.85)
			glyph = "◆"
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = col * 0.4
	_mat.emission_enabled = true
	_mat.emission = col
	_mat.emission_energy_multiplier = 3.0
	_mat.metallic = 0.4
	_mat.roughness = 0.25
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.34, 0.34, 0.34)
	mi.mesh = bm
	mi.material_override = _mat
	mi.rotation = Vector3(0.6, 0.6, 0.0)
	mi.position.y = 0.5
	add_child(mi)
	# 图标
	var label := Label3D.new()
	label.text = glyph
	label.font_size = 96
	label.pixel_size = 0.004
	label.modulate = Color(1, 1, 1, 0.95)
	label.outline_size = 12
	label.outline_modulate = Color(0, 0, 0, 0.8)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	label.position.y = 1.15
	add_child(label)
	# 光柱
	_glow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.4, 1.4)
	_glow.mesh = q
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(col.r * 1.6, col.g * 1.6, col.b * 1.6, 0.45)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_glow.material_override = gm
	_glow.position.y = 0.6
	add_child(_glow)
	_light = OmniLight3D.new()
	_light.light_color = col
	_light.light_energy = 1.6
	_light.omni_range = 4.5
	_light.position.y = 0.8
	add_child(_light)

func _process(delta: float) -> void:
	if _taken:
		return
	_time += delta
	position.y = _base_y + 0.12 + sin(_time * 2.2) * 0.12
	if _glow:
		_glow.rotation.y += delta * 1.2
	if _mat:
		_mat.emission_energy_multiplier = 2.4 + sin(_time * 4.0) * 0.8
	if player == null or player.dead:
		return
	if global_position.distance_to(player.global_position + Vector3(0, 0.9, 0)) < 1.55:
		_collect()

func _collect() -> void:
	_taken = true
	var label := ""
	match kind:
		"health":
			player.heal(35.0)
			label = "医疗包 +35"
		"armor":
			player.add_armor(30.0)
			label = "护甲板 +30"
		"ammo":
			player.refill_ammo(0.28)
			label = "弹药补给"
		"data":
			GameState.add_score(150)
			label = "数据碎片 +150"
	Audio.sfx("sfx_pickup", -5.0, randf_range(0.96, 1.08))
	emit_signal("collected", kind, label)
	queue_free()
