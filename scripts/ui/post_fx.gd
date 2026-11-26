class_name PostFX
extends CanvasLayer
## 全屏后期：色差、暗角、颗粒、扫描线、镜头雨滴、受伤红晕。

var rect: ColorRect
var mat: ShaderMaterial
var time := 0.0
var damage := 0.0
var low_hp := 0.0
var flash := 0.0
var hurt_x := 0.0
var hurt_y := 0.0
var aberration := 0.0012
var droplet_amount := 1.0

func _ready() -> void:
	layer = 2
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color.WHITE
	add_child(rect)
	mat = ShaderMaterial.new()
	mat.shader = load("res://scripts/shaders/post_fx.gdshader")
	rect.material = mat
	set_process(true)

func _process(delta: float) -> void:
	time += delta
	flash = move_toward(flash, 0.0, delta * 5.0)
	var vp := get_viewport().get_visible_rect().size
	mat.set_shader_parameter("time", time)
	mat.set_shader_parameter("res", vp)
	mat.set_shader_parameter("damage", damage)
	mat.set_shader_parameter("low_hp", low_hp)
	mat.set_shader_parameter("flash", flash)
	mat.set_shader_parameter("aberration", aberration)
	mat.set_shader_parameter("droplet_amount", droplet_amount)
	mat.set_shader_parameter("hurt_dir_x", hurt_x)
	mat.set_shader_parameter("hurt_dir_y", hurt_y)

func add_flash(v: float) -> void:
	flash = clampf(flash + v, 0.0, 1.0)

func set_hurt_dir(x: float, y: float) -> void:
	hurt_x = x
	hurt_y = y
