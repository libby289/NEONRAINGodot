class_name MatLib
extends RefCounted
## 材质库：PBR 表面、程序化立面、霓虹、全息、粒子。

const TEX_DIR := "res://assets/textures/"

var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _sh_facade: Shader
var _sh_ground: Shader
var _sh_neon: Shader
var _sh_sign: Shader
var _sh_holo: Shader
var _sh_sky: Shader

func _init() -> void:
	_sh_facade = load("res://scripts/shaders/facade.gdshader")
	_sh_ground = load("res://scripts/shaders/wet_ground.gdshader")
	_sh_neon = load("res://scripts/shaders/neon.gdshader")
	_sh_sign = load("res://scripts/shaders/sign.gdshader")
	_sh_holo = load("res://scripts/shaders/hologram.gdshader")
	_sh_sky = load("res://scripts/shaders/sky_neon.gdshader")

func tex(name: String) -> Texture2D:
	if _tex_cache.has(name):
		return _tex_cache[name]
	var path := TEX_DIR + name
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_tex_cache[name] = t
	return t

func has_tex(name: String) -> bool:
	return tex(name) != null

# ---------------------------------------------------------------- surfaces

func surface(albedo_name: String, normal_name: String, orm_name: String, tiling: Vector3,
		tint: Color = Color.WHITE, rough_mul: float = 1.0, metal_mul: float = 1.0,
		triplanar: bool = true) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s|%.2f|%.2f|%s" % [albedo_name, normal_name, orm_name, str(tiling), tint.to_html(), rough_mul, metal_mul, str(triplanar)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = clampf(0.72 * rough_mul, 0.03, 1.0)
	m.metallic = clampf(0.12 * metal_mul, 0.0, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var a := tex(albedo_name)
	if a != null:
		m.albedo_texture = a
	var n := tex(normal_name)
	if n != null:
		m.normal_enabled = true
		m.normal_texture = n
		m.normal_scale = 0.85
	var o := tex(orm_name)
	if o != null:
		m.roughness_texture = o
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = o
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.ao_enabled = true
		m.ao_texture = o
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.35
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_scale = tiling
	else:
		m.uv1_scale = tiling
	_mat_cache[key] = m
	return m

func asphalt() -> StandardMaterial3D:
	var m := surface("asphalt_albedo.png", "asphalt_normal.png", "asphalt_orm.png",
		Vector3(0.16, 0.16, 0.16), Color(0.82, 0.85, 0.92), 1.0, 0.6)
	m.roughness = 0.55
	m.metallic = 0.18
	return m

func concrete(tint: Color = Color(0.72, 0.73, 0.78)) -> StandardMaterial3D:
	return surface("concrete_albedo.png", "concrete_normal.png", "concrete_orm.png",
		Vector3(0.22, 0.22, 0.22), tint, 1.0, 0.4)

func concrete_dark() -> StandardMaterial3D:
	var m := concrete(Color(0.38, 0.39, 0.43))
	m.roughness = 0.92
	return m

func metal(tint: Color = Color(0.62, 0.67, 0.78)) -> StandardMaterial3D:
	var m := surface("metal_albedo.png", "metal_normal.png", "metal_orm.png",
		Vector3(0.5, 0.5, 0.5), tint, 1.0, 1.2)
	m.roughness = 0.42
	m.metallic = 0.78
	return m

func metal_dark() -> StandardMaterial3D:
	if _mat_cache.has("metal_dark"):
		return _mat_cache["metal_dark"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.08, 0.085, 0.095)
	m.metallic = 0.9
	m.roughness = 0.38
	_mat_cache["metal_dark"] = m
	return m

func metal_grey() -> StandardMaterial3D:
	if _mat_cache.has("metal_grey"):
		return _mat_cache["metal_grey"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.34, 0.36, 0.39)
	m.metallic = 0.85
	m.roughness = 0.45
	_mat_cache["metal_grey"] = m
	return m

func rust() -> StandardMaterial3D:
	var m := surface("rust_albedo.png", "rust_normal.png", "rust_orm.png",
		Vector3(0.45, 0.45, 0.45), Color(0.95, 0.9, 0.85), 1.0, 0.7)
	m.roughness = 0.85
	m.metallic = 0.35
	return m

func brick() -> StandardMaterial3D:
	return surface("brick_albedo.png", "brick_normal.png", "brick_orm.png",
		Vector3(0.3, 0.3, 0.3), Color(0.9, 0.86, 0.82), 1.0, 0.3)

func tile() -> StandardMaterial3D:
	return surface("tile_albedo.png", "tile_normal.png", "tile_orm.png",
		Vector3(0.35, 0.35, 0.35), Color(0.92, 0.95, 1.0), 1.0, 0.3)

func wet_tile() -> StandardMaterial3D:
	var m := surface("tile_albedo.png", "tile_normal.png", "tile_orm.png",
		Vector3(0.55, 0.55, 0.55), Color(0.46, 0.5, 0.55), 1.0, 0.7)
	m.roughness = 0.4
	m.metallic = 0.24
	return m

func container(tint: Color) -> StandardMaterial3D:
	var m := surface("container_albedo.png", "container_normal.png", "container_orm.png",
		Vector3(0.5, 0.5, 0.5), tint, 1.0, 0.8)
	m.roughness = 0.62
	m.metallic = 0.55
	return m

func wood() -> StandardMaterial3D:
	var m := surface("wood_albedo.png", "wood_normal.png", "wood_orm.png",
		Vector3(0.8, 0.8, 0.8), Color(0.82, 0.72, 0.6), 1.0, 0.1)
	m.roughness = 0.82
	return m

func rubber() -> StandardMaterial3D:
	if _mat_cache.has("rubber"):
		return _mat_cache["rubber"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.035, 0.036, 0.04)
	m.roughness = 0.92
	_mat_cache["rubber"] = m
	return m

func plastic(tint: Color = Color(0.08, 0.09, 0.1)) -> StandardMaterial3D:
	var key := "plastic_" + tint.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.55
	m.metallic = 0.05
	_mat_cache[key] = m
	return m

func glass(tint: Color = Color(0.06, 0.11, 0.14)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.06
	m.metallic = 0.55
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func emissive(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var key := "em_%s_%.2f" % [color.to_html(), energy]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color * 0.4
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.5
	_mat_cache[key] = m
	return m

func unshaded(color: Color) -> StandardMaterial3D:
	var key := "un_" + color.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	_mat_cache[key] = m
	return m

# ---------------------------------------------------------------- shaders

func ground_material(tint: Color = Color(0.82, 0.86, 0.95), wetness: float = 1.0,
		tex_scale: float = 0.14) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _sh_ground
	m.set_shader_parameter("albedo_tex", tex("asphalt_albedo.png"))
	m.set_shader_parameter("normal_tex", tex("asphalt_normal.png"))
	m.set_shader_parameter("orm_tex", tex("asphalt_orm.png"))
	m.set_shader_parameter("puddle_tex", tex("puddle_mask.png"))
	m.set_shader_parameter("tex_scale", tex_scale)
	m.set_shader_parameter("puddle_scale", 0.016)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("wetness", wetness)
	return m

func facade(seed: float, wall: Color, lit: float = 0.34, cell: Vector2 = Vector2(2.6, 3.2),
		energy: float = 2.2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _sh_facade
	m.set_shader_parameter("wall_color", wall)
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("lit_ratio", lit)
	m.set_shader_parameter("cell_size", cell)
	m.set_shader_parameter("window_energy", energy)
	m.set_shader_parameter("grunge", tex("noise.png"))
	m.set_shader_parameter("grunge_scale", 0.05)
	return m

func neon_material(color: Color, energy: float = 5.0, flicker: float = 0.0, pulse: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _sh_neon
	m.set_shader_parameter("neon_color", color)
	m.set_shader_parameter("energy", energy * 0.68)
	m.set_shader_parameter("flicker", flicker)
	m.set_shader_parameter("pulse", pulse)
	m.set_shader_parameter("seed", randf() * 10.0)
	return m

func sign_material(tex_name: String, tint: Color = Color.WHITE, energy: float = 1.6) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _sh_sign
	m.set_shader_parameter("tex", tex(tex_name))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("energy", energy * 0.32)
	return m

func hologram_material(tex_name: String, color: Color, opacity: float = 0.8) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _sh_holo
	m.set_shader_parameter("holo_tex", tex(tex_name))
	m.set_shader_parameter("holo_color", color)
	m.set_shader_parameter("opacity", opacity)
	return m

func sky_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _sh_sky
	return m

# ---------------------------------------------------------------- particles

func glow_material(color: Color, energy: float = 2.0, additive: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex("glow.png")
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.disable_receive_shadows = true
	m.no_depth_test = false
	return m

func rain_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex("rain_streak.png")
	m.albedo_color = Color(0.62, 0.75, 0.9, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_receive_shadows = true
	return m

func smoke_material(color: Color, alpha: float = 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex("smoke.png")
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.disable_receive_shadows = true
	return m

func spark_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex("spark.png")
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	return m
