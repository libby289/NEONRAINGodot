class_name WorldBuilder
extends RefCounted
## 程序化生成「旧城 · 第九街区」：广场、霓虹市场、轻轨站、集装箱码头、娱乐街。

const BOUND := 88.0
const GROUND_SIZE := 300.0

var root: Node3D
var mats: MatLib
var kit: PropKit
var rng := RandomNumberGenerator.new()
var buildings: Array[Dictionary] = []
var obstacles: Array[Rect2] = []
var spawn_points: Array[Vector3] = []
var pickups_spots: Array[Vector3] = []
var lights: Array[Light3D] = []
var spin_nodes: Array[Dictionary] = []
var rain: GPUParticles3D
var splash: GPUParticles3D
var world_env: WorldEnvironment
var env: Environment
var sky_mat: ShaderMaterial
var moon: DirectionalLight3D
var player_spawn := Vector3(0.0, 0.15, 32.0)
var player_yaw := 0.0
var reflection_probes: Array[ReflectionProbe] = []
var lamp_lights: Array[Light3D] = []
var quality_level: int = 2

# ---- 多地图 / 主题 ----
var map_id := "city"
var theme: Dictionary = {}
var map_name := "霓虹雨夜"
var map_name_en := "NEON RAIN"
var menu_cam_pos := Vector3(20, 5.6, 24)
var menu_cam_target := Vector3(0, 7.0, 0)
var ambience: Array = ["amb_rain", "amb_city"]
var music_id := "music_loop"

func _map_theme(id: String) -> Dictionary:
	var t := {
		"name": "霓虹雨夜", "name_en": "NEON RAIN",
		"zenith": Color(0.045, 0.058, 0.1), "horizon": Color(0.17, 0.14, 0.2),
		"glow1": Color(1.0, 0.28, 0.42), "glow2": Color(0.18, 0.75, 1.0),
		"cloud_dark": Color(0.03, 0.04, 0.062), "cloud_lit": Color(0.28, 0.25, 0.34),
		"ambient_color": Color(0.32, 0.42, 0.62), "ambient_energy": 0.43,
		"fog_color": Color(0.25, 0.31, 0.46), "fog_energy": 1.5, "fog_density": 0.021,
		"moon_color": Color(0.58, 0.7, 1.0), "moon_energy": 0.46, "moon_rot": Vector3(-52, 138, 0),
		"rim_color": Color(1.0, 0.34, 0.5), "rim_energy": 0.08,
		"exposure": 1.12, "glow_intensity": 0.92,
		"ground_tint": Color(0.82, 0.86, 0.95), "wetness": 1.0,
		"rain_scale": 1.0, "rain_color": Color(0.55, 0.68, 0.85, 0.55),
		"menu_pos": Vector3(20, 5.6, 24), "menu_target": Vector3(0, 7.0, 0), "minimap_size": 180.0,
		"ambience": ["amb_rain", "amb_city"], "music": "music_loop",
	}
	match id:
		"campus":
			t.merge({
				"name": "雨夜校园", "name_en": "RAIN CAMPUS",
				"zenith": Color(0.025, 0.045, 0.075), "horizon": Color(0.1, 0.13, 0.16),
				"glow1": Color(1.0, 0.55, 0.22), "glow2": Color(0.22, 0.75, 0.85),
				"cloud_dark": Color(0.025, 0.035, 0.055), "cloud_lit": Color(0.18, 0.2, 0.24),
				"ambient_color": Color(0.3, 0.4, 0.5), "ambient_energy": 0.38,
				"fog_color": Color(0.2, 0.26, 0.31), "fog_energy": 1.3, "fog_density": 0.016,
				"moon_color": Color(0.55, 0.68, 0.95), "moon_energy": 0.34, "moon_rot": Vector3(-46, 132, 0),
				"rim_color": Color(1.0, 0.55, 0.28), "rim_energy": 0.06,
				"exposure": 1.15, "glow_intensity": 0.8,
				"ground_tint": Color(0.72, 0.76, 0.74), "wetness": 0.8,
				"rain_scale": 0.55, "rain_color": Color(0.55, 0.7, 0.85, 0.42),
				"menu_pos": Vector3(-18, 6.5, 34), "menu_target": Vector3(0, 4.0, -4), "minimap_size": 160.0,
			}, true)
		"hospital":
			t.merge({
				"name": "隔离病院", "name_en": "QUARANTINE WARD",
				"zenith": Color(0.02, 0.035, 0.055), "horizon": Color(0.08, 0.11, 0.14),
				"glow1": Color(0.3, 0.85, 1.0), "glow2": Color(1.0, 0.15, 0.15),
				"cloud_dark": Color(0.02, 0.03, 0.045), "cloud_lit": Color(0.16, 0.19, 0.22),
				"ambient_color": Color(0.32, 0.42, 0.5), "ambient_energy": 0.42,
				"fog_color": Color(0.22, 0.28, 0.34), "fog_energy": 1.4, "fog_density": 0.022,
				"moon_color": Color(0.6, 0.72, 0.95), "moon_energy": 0.3, "moon_rot": Vector3(-56, 148, 0),
				"rim_color": Color(0.2, 0.8, 1.0), "rim_energy": 0.07,
				"exposure": 1.2, "glow_intensity": 0.9,
				"ground_tint": Color(0.78, 0.83, 0.86), "wetness": 0.9,
				"rain_scale": 0.75, "rain_color": Color(0.6, 0.75, 0.9, 0.48),
				"menu_pos": Vector3(24, 7.0, 36), "menu_target": Vector3(0, 8.0, 0), "minimap_size": 150.0,
			}, true)
		"port":
			t.merge({
				"name": "雾港集装箱码头", "name_en": "FOG HARBOR",
				"zenith": Color(0.04, 0.06, 0.09), "horizon": Color(0.16, 0.19, 0.22),
				"glow1": Color(1.0, 0.45, 0.15), "glow2": Color(0.2, 0.65, 0.9),
				"cloud_dark": Color(0.035, 0.045, 0.06), "cloud_lit": Color(0.2, 0.22, 0.25),
				"ambient_color": Color(0.34, 0.4, 0.46), "ambient_energy": 0.9,
				"fog_color": Color(0.26, 0.31, 0.35), "fog_energy": 1.3, "fog_density": 0.018,
				"moon_color": Color(0.55, 0.65, 0.85), "moon_energy": 0.72, "moon_rot": Vector3(-40, 120, 0),
				"rim_color": Color(1.0, 0.5, 0.2), "rim_energy": 0.12,
				"exposure": 1.24, "glow_intensity": 0.9,
				"ground_tint": Color(0.68, 0.72, 0.72), "wetness": 0.85,
				"rain_scale": 0.85, "rain_color": Color(0.6, 0.7, 0.85, 0.5),
				"menu_pos": Vector3(26, 9.0, 38), "menu_target": Vector3(0, 8.0, -4), "minimap_size": 176.0,
			}, true)
	return t

func build(parent: Node3D, quality: int = 2, p_map_id: String = "city") -> Dictionary:
	quality_level = quality
	map_id = p_map_id
	theme = _map_theme(map_id)
	map_name = String(theme.get("name", map_name))
	map_name_en = String(theme.get("name_en", map_name_en))
	menu_cam_pos = theme.get("menu_pos", menu_cam_pos)
	menu_cam_target = theme.get("menu_target", menu_cam_target)
	ambience = theme.get("ambience", ambience)
	music_id = String(theme.get("music", music_id))

	root = Node3D.new()
	root.name = "Map_" + map_id
	parent.add_child(root)
	mats = MatLib.new()
	rng.seed = 20261125
	kit = PropKit.new(root, mats, rng)
	kit.obstacles = obstacles

	_build_environment(theme)
	_build_ground(theme)
	_build_bounds()
	match map_id:
		"city":
			_build_plaza()
			_build_north_market()
			_build_east_station()
			_build_south_docks()
			_build_west_strip()
			_build_corner_blocks()
			_build_skyline()
		_:
			var path := "res://scripts/world/maps/%s.gd" % map_id
			if ResourceLoader.exists(path):
				var scr = load(path)
				if scr != null:
					scr.call("build", self)
			else:
				push_error("Unknown map: " + map_id)
	_build_rain(theme)

	var skip: Array = []
	for s in spin_nodes:
		if s.has("node"):
			skip.append(s["node"])
	var saved := WorldBatcher.bake(root, skip)

	for b in buildings:
		var r: Rect2 = b["rect"]
		obstacles.append(r)
	# 保证出生点不被占
	if not _inside_any(player_spawn, 1.2):
		spawn_points.append(player_spawn)
	return {
		"root": root,
		"env": env,
		"world_env": world_env,
		"sky_mat": sky_mat,
		"moon": moon,
		"buildings": buildings,
		"obstacles": obstacles,
		"spawn_points": spawn_points,
		"pickups_spots": pickups_spots,
		"player_spawn": player_spawn,
		"player_yaw": player_yaw,
		"rain": rain,
		"splash": splash,
		"spin_nodes": spin_nodes,
		"reflection_probes": reflection_probes,
		"lights": lights,
		"mats": mats,
		"map_id": map_id,
		"map_name": map_name,
		"map_name_en": map_name_en,
		"minimap_size": float(theme.get("minimap_size", 180.0)),
		"menu_cam_pos": menu_cam_pos,
		"menu_cam_target": menu_cam_target,
		"ambience": ambience,
		"music": music_id,
	}

# ------------------------------------------------------------------ 环境

func _build_environment(t: Dictionary) -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = mats.sky_material()
	sky_mat.set_shader_parameter("zenith_color", t.get("zenith", Color(0.045, 0.058, 0.1)))
	sky_mat.set_shader_parameter("horizon_color", t.get("horizon", Color(0.17, 0.14, 0.2)))
	sky_mat.set_shader_parameter("city_glow", t.get("glow1", Color(1.0, 0.28, 0.42)))
	sky_mat.set_shader_parameter("city_glow2", t.get("glow2", Color(0.18, 0.75, 1.0)))
	sky_mat.set_shader_parameter("cloud_dark", t.get("cloud_dark", Color(0.03, 0.04, 0.062)))
	sky_mat.set_shader_parameter("cloud_lit", t.get("cloud_lit", Color(0.28, 0.25, 0.34)))
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.ambient_light_color = t.get("ambient_color", Color(0.32, 0.42, 0.62))
	env.ambient_light_energy = float(t.get("ambient_energy", 0.43))
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(t.get("exposure", 1.12))
	env.tonemap_white = 6.0

	env.glow_enabled = true
	env.glow_intensity = float(t.get("glow_intensity", 0.92))
	env.glow_strength = 0.95
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 1.08
	env.set("glow_hdr_scale", 2.0)
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.set("glow_levels/2", 0.45)
	env.set("glow_levels/3", 0.62)
	env.set("glow_levels/4", 0.45)
	env.set("glow_levels/5", 0.25)

	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.15

	env.ssil_enabled = false
	env.ssil_radius = 5.0
	env.ssil_intensity = 0.8

	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.2
	env.ssr_depth_tolerance = 0.25

	env.fog_enabled = true
	env.fog_light_color = t.get("fog_color", Color(0.25, 0.31, 0.46))
	env.fog_light_energy = float(t.get("fog_energy", 1.5))
	env.fog_density = float(t.get("fog_density", 0.021))
	env.fog_aerial_perspective = 1.0
	env.fog_sky_affect = 0.45
	env.set("fog_height", 2.0)
	env.set("fog_height_density", 0.06)

	env.volumetric_fog_enabled = false
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color(0.5, 0.62, 0.8)
	env.volumetric_fog_emission = Color(0.05, 0.05, 0.09)
	env.volumetric_fog_emission_energy = 0.4
	env.volumetric_fog_gi_inject = 0.6
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_length = 90.0

	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.06

	env.sdfgi_enabled = false
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = true
	env.sdfgi_energy = 0.9
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.35

	world_env = WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)

	moon = DirectionalLight3D.new()
	moon.rotation_degrees = t.get("moon_rot", Vector3(-52.0, 138.0, 0.0))
	moon.light_color = t.get("moon_color", Color(0.58, 0.7, 1.0))
	moon.light_energy = float(t.get("moon_energy", 0.46))
	moon.light_specular = 0.6
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	moon.directional_shadow_max_distance = 110.0
	moon.directional_shadow_split_1 = 0.08
	moon.directional_shadow_split_2 = 0.22
	moon.directional_shadow_split_3 = 0.5
	moon.shadow_bias = 0.04
	moon.shadow_blur = 1.4
	moon.light_angular_distance = 0.8
	root.add_child(moon)
	lights.append(moon)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18.0, -42.0, 0.0)
	rim.light_color = t.get("rim_color", Color(1.0, 0.34, 0.5))
	rim.light_energy = float(t.get("rim_energy", 0.08))
	rim.light_specular = 0.4
	rim.shadow_enabled = false
	root.add_child(rim)

	# 反射探针：城市用三处，其余地图用中心大探针即可（地图脚本可追加）
	var probe_cfgs: Array = t.get("probes", [
		{"pos": Vector3(0, 8, 0), "size": Vector3(88, 26, 88)},
		{"pos": Vector3(0, 7, -72), "size": Vector3(60, 22, 52)},
		{"pos": Vector3(0, 7, 74), "size": Vector3(80, 22, 50)},
	])
	for cfg in probe_cfgs:
		var p := ReflectionProbe.new()
		p.position = cfg["pos"]
		p.size = cfg["size"]
		p.box_projection = true
		p.update_mode = ReflectionProbe.UPDATE_ONCE
		p.blend_distance = 4.0
		p.max_distance = 120.0
		p.cull_mask = 0xFFFFF
		p.enable_shadows = false
		root.add_child(p)
		reflection_probes.append(p)

func apply_quality(q: int) -> void:
	quality_level = q
	if env == null:
		return
	var f := float(theme.get("fog_density", 0.021))
	var rs := float(theme.get("rain_scale", 1.0))
	match q:
		0:
			env.ssao_enabled = false
			env.ssr_enabled = false
			env.volumetric_fog_enabled = false
			env.fog_density = f * 0.65
			env.sdfgi_enabled = false
			if rain:
				rain.amount = int(3500.0 * rs)
		1:
			env.ssao_enabled = true
			env.ssao_intensity = 1.3
			env.ssr_enabled = false
			env.volumetric_fog_enabled = false
			env.fog_density = f * 0.85
			if rain:
				rain.amount = int(6000.0 * rs)
		2:
			env.ssao_enabled = true
			env.ssao_intensity = 1.7
			env.ssr_enabled = true
			env.ssr_max_steps = 20
			env.volumetric_fog_enabled = false
			env.fog_density = f
			if rain:
				rain.amount = int(7500.0 * rs)
		3:
			env.ssao_enabled = true
			env.ssao_intensity = 2.2
			env.ssr_enabled = true
			env.ssr_max_steps = 64
			env.volumetric_fog_enabled = true
			env.fog_density = f * 1.1
			if rain:
				rain.amount = int(14000.0 * rs)
	if moon:
		moon.directional_shadow_max_distance = 55.0 if q == 0 else 70.0 if q == 1 else 85.0
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q <= 1 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	for p in reflection_probes:
		p.update_mode = ReflectionProbe.UPDATE_ONCE if q < 3 else ReflectionProbe.UPDATE_ALWAYS

# ------------------------------------------------------------------ 地面

func _build_ground(t: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(GROUND_SIZE, GROUND_SIZE)
	pm.subdivide_width = 0
	pm.subdivide_depth = 0
	mi.mesh = pm
	mi.material_override = mats.ground_material(t.get("ground_tint", Color(0.82, 0.86, 0.95)), float(t.get("wetness", 1.0)))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(0, -1.0, 0)
	root.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(GROUND_SIZE, 2.0, GROUND_SIZE)
	cs.shape = bs
	body.add_child(cs)

	# 主干道路面标线
	var line_mat := mats.unshaded(Color(0.5, 0.55, 0.6))
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_mat.albedo_color.a = 0.28
	for i in range(-9, 10):
		if absi(i) < 2:
			continue
		var z := float(i) * 7.0
		for j in [-1, 1]:
			kit.box(root, Vector3(3.2, 0.01, 0.12), Vector3(float(j) * 10.0, 0.012, z), line_mat, false, 0.0, false)
		var x := float(i) * 7.0
		for j in [-1, 1]:
			kit.box(root, Vector3(0.12, 0.01, 3.2), Vector3(x, 0.012, float(j) * 10.0), line_mat, false, 0.0, false)
	# 斑马线：广场四向
	for side in 4:
		var base := Vector3(0, 0.013, -24.0) if side == 0 else Vector3(0, 0.013, 24.0) if side == 1 else Vector3(-24.0, 0.013, 0) if side == 2 else Vector3(24.0, 0.013, 0)
		for i in 6:
			var off := float(i) * 0.9 - 2.25
			if side < 2:
				kit.box(root, Vector3(0.55, 0.01, 3.0), base + Vector3(off, 0, 0), line_mat, false, 0, false)
			else:
				kit.box(root, Vector3(3.0, 0.01, 0.55), base + Vector3(0, 0, off), line_mat, false, 0, false)

func _build_bounds() -> void:
	for s in 4:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		# 南北墙沿 X 展开，东西墙沿 Z 展开（此前尺寸写反，导致四面墙横穿地图中心）
		bs.size = Vector3(BOUND * 2.0 + 4.0, 40.0, 2.0) if s < 2 else Vector3(2.0, 40.0, BOUND * 2.0 + 4.0)
		cs.shape = bs
		body.add_child(cs)
		body.position = Vector3(0, 20, -BOUND - 1) if s == 0 else Vector3(0, 20, BOUND + 1) if s == 1 else Vector3(-BOUND - 1, 20, 0) if s == 2 else Vector3(BOUND + 1, 20, 0)
		root.add_child(body)

# ------------------------------------------------------------------ 建筑

func _facade_style(style: String) -> Dictionary:
	match style:
		"tower":
			return {"wall": Color(0.075, 0.09, 0.115), "lit": 0.16, "cell": Vector2(1.9, 2.6), "energy": 1.7}
		"apartment":
			return {"wall": Color(0.13, 0.105, 0.09), "lit": 0.26, "cell": Vector2(1.5, 2.1), "energy": 1.45}
		"shop":
			return {"wall": Color(0.10, 0.11, 0.13), "lit": 0.27, "cell": Vector2(2.1, 2.7), "energy": 1.6}
		"industrial":
			return {"wall": Color(0.095, 0.10, 0.105), "lit": 0.1, "cell": Vector2(3.0, 3.4), "energy": 1.5}
		"station":
			return {"wall": Color(0.105, 0.13, 0.155), "lit": 0.33, "cell": Vector2(1.6, 2.4), "energy": 1.7}
		"market":
			return {"wall": Color(0.12, 0.10, 0.09), "lit": 0.29, "cell": Vector2(1.7, 2.3), "energy": 1.5}
		"campus":
			return {"wall": Color(0.16, 0.14, 0.12), "lit": 0.24, "cell": Vector2(2.0, 2.8), "energy": 1.5}
		"hospital":
			return {"wall": Color(0.22, 0.24, 0.26), "lit": 0.45, "cell": Vector2(2.2, 3.0), "energy": 2.0}
		"port":
			return {"wall": Color(0.10, 0.11, 0.12), "lit": 0.07, "cell": Vector2(4.0, 4.2), "energy": 1.2}
		"warehouse":
			return {"wall": Color(0.09, 0.10, 0.11), "lit": 0.05, "cell": Vector2(6.0, 5.0), "energy": 1.0}
	return {"wall": Color(0.11, 0.12, 0.14), "lit": 0.3, "cell": Vector2(2.6, 3.2), "energy": 2.2}

func add_building(rect: Rect2, h: float, style: String = "tower", seed: float = 1.0,
		roof_props: bool = true, shopfront: bool = false, sign_side: int = -1) -> Node3D:
	var st := _facade_style(style)
	var center := rect.get_center()
	var size := rect.size
	var mat := mats.facade(seed, st["wall"], st["lit"], st["cell"], st["energy"])

	# 建筑主体
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(center.x, h * 0.5, center.y)
	root.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size.x, h, size.y)
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x, h, size.y)
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(mi)

	# 基座 / 人行道
	var plinth := kit.box(root, Vector3(size.x + 1.4, 0.16, size.y + 1.4),
		Vector3(center.x, 0.08, center.y), mats.concrete_dark(), false, 0, false)
	plinth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 屋顶女儿墙 + 顶板
	var parapet := mats.metal_dark()
	var top := h + 0.35
	kit.box(root, Vector3(size.x + 0.4, 0.7, 0.24), Vector3(center.x, top, rect.position.y - 0.1), parapet, false, 0, true)
	kit.box(root, Vector3(size.x + 0.4, 0.7, 0.24), Vector3(center.x, top, rect.position.y + size.y + 0.1), parapet, false, 0, true)
	kit.box(root, Vector3(0.24, 0.7, size.y + 0.4), Vector3(rect.position.x - 0.1, top, center.y), parapet, false, 0, true)
	kit.box(root, Vector3(0.24, 0.7, size.y + 0.4), Vector3(rect.position.x + size.x + 0.1, top, center.y), parapet, false, 0, true)
	kit.box(root, Vector3(size.x + 0.3, 0.22, size.y + 0.3), Vector3(center.x, h + 0.1, center.y), mats.concrete_dark(), false, 0, false)

	if roof_props:
		_roof_details(rect, h, seed)
	_facade_details(rect, h, style, seed)
	if shopfront:
		_add_shopfront(rect, style, seed)
	if sign_side >= 0:
		_add_building_sign(rect, h, sign_side, seed)

	buildings.append({"rect": rect, "h": h, "style": style})
	return body

func _facade_details(rect: Rect2, h: float, style: String, seed: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(seed * 441.0) + 31
	var faces := [
		{"n": Vector3(0, 0, 1), "p": Vector3(rect.get_center().x, 0, rect.end.y), "rot": 0.0},
		{"n": Vector3(0, 0, -1), "p": Vector3(rect.get_center().x, 0, rect.position.y), "rot": PI},
		{"n": Vector3(1, 0, 0), "p": Vector3(rect.end.x, 0, rect.get_center().y), "rot": PI * 0.5},
		{"n": Vector3(-1, 0, 0), "p": Vector3(rect.position.x, 0, rect.get_center().y), "rot": -PI * 0.5},
	]
	for f in faces:
		var n: Vector3 = f["n"]
		var base: Vector3 = f["p"]
		var rot: float = f["rot"]
		var width := (rect.size.x if absf(n.z) > 0.5 else rect.size.y)
		# 空调外机
		if r.randf() < 0.8:
			for i in r.randi_range(1, 3):
				var y := r.randf_range(3.0, maxf(4.0, h - 2.0))
				var lateral := r.randf_range(-width * 0.4, width * 0.4)
				var right := n.cross(Vector3.UP).normalized()
				kit.ac_unit(base + n * 0.45 + right * lateral + Vector3(0, y, 0), rot, false)
		# 立管
		if r.randf() < 0.65:
			var right2 := n.cross(Vector3.UP).normalized()
			var pipe_pos := base + n * 0.22 + right2 * width * 0.42
			kit.cyl(root, 0.07, h * 0.85, pipe_pos + Vector3(0, h * 0.43, 0), mats.metal_dark(), Vector3.ZERO, false, 6)
		# 阳台（公寓）
		if style == "apartment" and r.randf() < 0.8:
			for i in r.randi_range(1, 2):
				var y2 := r.randf_range(4.0, maxf(5.0, h - 2.0))
				var right3 := n.cross(Vector3.UP).normalized()
				var bp := base + n * 0.55 + right3 * r.randf_range(-width * 0.3, width * 0.3) + Vector3(0, y2, 0)
				var slab := kit.box(root, Vector3(2.4, 0.12, 1.1) if absf(n.z) > 0.5 else Vector3(1.1, 0.12, 2.4), bp, mats.concrete_dark(), false, 0, false)
				for j in 3:
					var off := -1.0 + float(j)
					var rp := bp + right3 * off + Vector3(0, 0.45, 0) + n * 0.45
					kit.box(root, Vector3(0.05, 0.9, 0.05) if absf(n.z) > 0.5 else Vector3(0.05, 0.9, 0.05), rp, mats.metal_dark(), false, 0, false)
				kit.box(root, Vector3(2.4, 0.06, 0.06) if absf(n.z) > 0.5 else Vector3(0.06, 0.06, 2.4), bp + Vector3(0, 0.9, 0) + n * 0.45, mats.metal_dark(), false, 0, false)
	# 墙面霓虹腰线
	if r.randf() < 0.32:
		var face: Dictionary = faces[r.randi_range(0, 3)]
		var n2: Vector3 = face["n"]
		var p2: Vector3 = face["p"]
		var w2 := (rect.size.x if absf(n2.z) > 0.5 else rect.size.y) * 0.7
		var y3 := r.randf_range(3.2, minf(7.0, h - 2.0))
		var col := Color(0.2, 0.9, 1.0) if r.randf() < 0.5 else Color(1.0, 0.2, 0.5)
		kit.box(root, Vector3(w2, 0.06, 0.08) if absf(n2.z) > 0.5 else Vector3(0.08, 0.06, w2),
			p2 + n2 * 0.12 + Vector3(0, y3, 0), mats.neon_material(col, 3.2, 0.15), false, 0, false)
		kit.omni(p2 + n2 * 0.8 + Vector3(0, y3, 0), col, 1.2, 6.0, false)

func _roof_details(rect: Rect2, h: float, seed: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(seed * 1000.0) + 77
	var n := r.randi_range(2, 5)
	for i in n:
		var x := rect.position.x + r.randf_range(1.4, maxf(1.6, rect.size.x - 1.4))
		var z := rect.position.y + r.randf_range(1.4, maxf(1.6, rect.size.y - 1.4))
		kit.ac_unit(Vector3(x, h + 0.2, z), r.randf() * TAU, false)
	# 水箱
	if r.randf() < 0.55 and rect.size.x > 8:
		var wp := Vector3(rect.position.x + rect.size.x * 0.7, h + 0.2, rect.position.y + rect.size.y * 0.3)
		for a in 4:
			var ox := cos(float(a) * PI * 0.5) * 1.0
			var oz := sin(float(a) * PI * 0.5) * 1.0
			kit.cyl(root, 0.12, 1.4, wp + Vector3(ox, 0.7, oz), mats.metal_dark(), Vector3.ZERO, false, 6)
		kit.cyl(root, 1.15, 2.2, wp + Vector3(0, 2.4, 0), mats.metal(Color(0.4, 0.4, 0.42)), Vector3.ZERO, false, 16)
		kit.cyl(root, 1.2, 0.12, wp + Vector3(0, 3.5, 0), mats.metal_dark(), Vector3.ZERO, false, 16)
	# 天线 + 航空障碍灯
	if h > 18 and r.randf() < 0.8:
		var ap := Vector3(rect.position.x + rect.size.x * 0.5, h, rect.position.y + rect.size.y * 0.5)
		kit.cyl(root, 0.08, 5.5 + r.randf() * 4.0, ap + Vector3(0, 2.75, 0), mats.metal_dark(), Vector3.ZERO, false, 6)
		var beacon := kit.sphere(ap + Vector3(0, 5.6 + r.randf() * 3.0, 0), 0.16, mats.neon_material(Color(1.0, 0.12, 0.08), 6.0, 0.9))
		spin_nodes.append({"node": beacon, "type": "pulse", "speed": 1.2 + r.randf(), "phase": r.randf() * 6.28})
	# 屋顶广告牌
	if r.randf() < 0.22 and rect.size.x > 12:
		var tex := "poster_%d.png" % (1 + int(r.randf() * 3.0))
		var bp := Vector3(rect.position.x + rect.size.x * 0.5, h + 4.2, rect.position.y + 1.2)
		kit.billboard(bp, Vector3(0, 0, -1), tex, Vector2(minf(8.0, rect.size.x * 0.5), 4.2), 1.3, Color(1.0, 0.2, 0.5))

func _add_shopfront(rect: Rect2, style: String, seed: float) -> void:
	# 朝向广场/街道的一面加底层商铺：玻璃、卷帘门、雨棚、暖光
	var r := RandomNumberGenerator.new()
	r.seed = int(seed * 331.0) + 19
	var faces := [
		{"n": Vector3(0, 0, 1), "p": Vector3(rect.get_center().x, 0, rect.end.y)},
		{"n": Vector3(0, 0, -1), "p": Vector3(rect.get_center().x, 0, rect.position.y)},
		{"n": Vector3(1, 0, 0), "p": Vector3(rect.end.x, 0, rect.get_center().y)},
		{"n": Vector3(-1, 0, 0), "p": Vector3(rect.position.x, 0, rect.get_center().y)},
	]
	var face: Dictionary = faces[r.randi_range(0, 3)]
	var n: Vector3 = face["n"]
	var p: Vector3 = face["p"]
	var width := (rect.size.x if absf(n.z) > 0.5 else rect.size.y) - 2.0
	var right := n.cross(Vector3.UP).normalized()
	var base := Vector3(p.x, 0, p.z) + n * 0.06
	var glass := mats.emissive(Color(1.0, 0.66, 0.32), 0.9)
	if r.randf() < 0.4:
		glass = mats.emissive(Color(0.25, 0.75, 1.0), 0.9)
	kit.box(root, Vector3(width, 2.6, 0.08) if absf(n.z) > 0.5 else Vector3(0.08, 2.6, width),
		base + Vector3(0, 1.5, 0), glass, false, 0, false)
	# 卷帘门
	kit.box(root, Vector3(1.6, 2.0, 0.1) if absf(n.z) > 0.5 else Vector3(0.1, 2.0, 1.6),
		base + Vector3(0, 1.0, 0) + right * (width * 0.25), mats.metal(Color(0.32, 0.32, 0.34)), false, 0, false)
	# 雨棚
	var aw := kit.box(root, Vector3(width * 0.72, 0.08, 1.2) if absf(n.z) > 0.5 else Vector3(1.2, 0.08, width * 0.72),
		base + n * 0.55 + Vector3(0, 2.95, 0), mats.plastic(Color(0.22, 0.08, 0.1)), false, 0, true)
	if absf(n.z) > 0.5:
		aw.rotation.x = 0.14 if n.z > 0 else -0.14
	# 门口灯
	kit.omni(base + n * 0.9 + Vector3(0, 2.4, 0), Color(1.0, 0.62, 0.3), 1.5, 4.2, false)
	kit.glow(root, base + n * 0.2 + Vector3(0, 2.4, 0), Color(1.0, 0.62, 0.3), 1.6, 0.6)
	# 招牌
	var sn: Vector3 = n
	var sp: Vector3 = base + Vector3(0, 3.55, 0)
	var mat := mats.neon_material(Color(1.0, 0.2, 0.5) if r.randf() < 0.5 else Color(0.2, 0.9, 1.0), 4.0, 0.2)
	var sw := width * 0.55
	kit.box(root, Vector3(sw, 0.7, 0.12) if absf(n.z) > 0.5 else Vector3(0.12, 0.7, sw), sp, mat, false, 0, false)
	kit.glow(root, sp + sn * 0.2, Color(1.0, 0.3, 0.55), 2.2, 1.0)

func _add_building_sign(rect: Rect2, h: float, side: int, seed: float) -> void:
	# side: 0=+z 1=-z 2=+x 3=-x
	var r := RandomNumberGenerator.new()
	r.seed = int(seed * 977.0) + 5
	var n: Vector3
	var p: Vector3
	match side:
		0:
			n = Vector3(0, 0, 1); p = Vector3(rect.get_center().x + r.randf_range(-3, 3), 0, rect.end.y)
		1:
			n = Vector3(0, 0, -1); p = Vector3(rect.get_center().x + r.randf_range(-3, 3), 0, rect.position.y)
		2:
			n = Vector3(1, 0, 0); p = Vector3(rect.end.x, 0, rect.get_center().y + r.randf_range(-3, 3))
		_:
			n = Vector3(-1, 0, 0); p = Vector3(rect.position.x, 0, rect.get_center().y + r.randf_range(-3, 3))
	var y := r.randf_range(4.5, minf(h - 4.0, 16.0))
	var tex := "sign_vertical_1.png" if r.randf() < 0.5 else "sign_vertical_2.png"
	var col := Color(1.0, 0.18, 0.5) if r.randf() < 0.5 else Color(0.2, 0.9, 1.0)
	kit.neon_sign_vertical(p + n * 0.35 + Vector3(0, y, 0), n, tex, col, Vector2(1.2, 4.6), 2.3)
	# 空调外机与管道
	for i in r.randi_range(1, 3):
		var off := Vector3(r.randf_range(-3, 3), r.randf_range(2.2, 3.0) if absf(n.z) > 0.5 else r.randf_range(2.2, 5.0), 0)
		if absf(n.z) < 0.5:
			off = Vector3(0, r.randf_range(2.2, 5.0), r.randf_range(-3, 3))
		kit.ac_unit(p + n * 0.42 + off, atan2(n.x, n.z) + PI * 0.5, false)

# ------------------------------------------------------------------ 广场

func _build_plaza() -> void:
	# 中央数据方尖碑
	var ob := Node3D.new()
	ob.position = Vector3(0, 0, 0)
	root.add_child(ob)
	kit.box(ob, Vector3(7.0, 0.9, 7.0), Vector3(0, 0.45, 0), mats.concrete_dark(), true)
	kit.box(ob, Vector3(5.2, 0.5, 5.2), Vector3(0, 1.15, 0), mats.metal_dark(), true)
	kit.box(ob, Vector3(2.4, 15.0, 2.4), Vector3(0, 8.9, 0), mats.metal_dark(), true)
	obstacles.append(Rect2(-3.7, -3.7, 7.4, 7.4))
	# 广场铺装：圆形石台 + 放射导引线
	var disc := MeshInstance3D.new()
	var dcm := CylinderMesh.new()
	dcm.top_radius = 14.0
	dcm.bottom_radius = 14.0
	dcm.height = 0.05
	dcm.radial_segments = 64
	disc.mesh = dcm
	disc.material_override = mats.wet_tile()
	disc.position = Vector3(0, 0.025, 0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 13.7
	ring_mesh.outer_radius = 13.82
	ring_mesh.rings = 64
	ring_mesh.ring_segments = 4
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ring_mesh
	ring_mi.material_override = mats.neon_material(Color(0.2, 0.85, 1.0), 2.0, 0.1)
	ring_mi.position = Vector3(0, 0.06, 0)
	ring_mi.rotation.x = PI * 0.5
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring_mi)
	for i in 12:
		var a := float(i) * TAU / 12.0
		var mi := kit.box(root, Vector3(0.07, 0.012, 7.0), Vector3(cos(a) * 9.5, 0.055, sin(a) * 9.5), mats.neon_material(Color(0.2, 0.85, 1.0), 1.4, 0.2), false, 0, false)
		mi.rotation.y = -a
	# 地灯
	for i in 6:
		var a2 := float(i) * TAU / 6.0 + 0.26
		kit.light_pool(Vector3(cos(a2) * 11.0, 0.02, sin(a2) * 11.0), Color(0.2, 0.8, 1.0), 4.0, 0.1)
	# 碑体霓虹棱线
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			kit.box(ob, Vector3(0.08, 14.6, 0.08), Vector3(sx * 1.2, 8.9, sz * 1.2), mats.neon_material(Color(0.2, 0.9, 1.0), 4.5, 0.05), false, 0, false)
	# 横向数据环
	for i in 4:
		var y := 3.0 + float(i) * 3.2
		kit.box(ob, Vector3(2.5, 0.05, 2.5), Vector3(0, y, 0), mats.neon_material(Color(1.0, 0.15, 0.45) if i % 2 == 0 else Color(0.2, 0.9, 1.0), 3.0, 0.1), false, 0, false)
	# 悬浮环
	for i in 3:
		var tm := TorusMesh.new()
		tm.inner_radius = 3.0 + float(i) * 0.9
		tm.outer_radius = 3.12 + float(i) * 0.9
		tm.rings = 48
		tm.ring_segments = 8
		var tmi := MeshInstance3D.new()
		tmi.mesh = tm
		tmi.material_override = mats.neon_material(Color(0.2, 0.9, 1.0), 3.5, 0.2)
		tmi.position = Vector3(0, 11.5 + float(i) * 1.1, 0)
		tmi.rotation = Vector3(0.3 * float(i), 0, 0.15 * float(i))
		tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ob.add_child(tmi)
		spin_nodes.append({"node": tmi, "type": "spin", "speed": 0.25 + float(i) * 0.12, "phase": float(i)})
	kit.omni(Vector3(0, 17, 0), Color(0.25, 0.85, 1.0), 4.0, 15.0, true)
	kit.omni(Vector3(0, 2.5, 0), Color(0.35, 0.8, 1.0), 2.4, 16.0, false)
	kit.glow(root, Vector3(0, 17, 0), Color(0.3, 0.9, 1.0), 6.0, 1.2)
	kit.light_smear(Vector3(0, 0.02, 0), Color(0.25, 0.85, 1.0), 5.0, 16.0, 0.0, 0.16)
	kit.light_smear(Vector3(0, 0.02, 6.0), Color(1.0, 0.2, 0.5), 3.0, 10.0, 0.0, 0.12)
	# 楼体洗墙灯
	kit.spot(Vector3(-17, 0.4, 16), Vector3(-30, 20, 30), Color(0.18, 0.82, 1.0), 4.5, 46.0, 22.0, false)
	kit.spot(Vector3(17, 0.4, 16), Vector3(30, 20, 30), Color(1.0, 0.48, 0.16), 5.0, 46.0, 22.0, false)
	kit.spot(Vector3(-17, 0.4, -16), Vector3(-30, 20, -30), Color(0.2, 0.55, 1.0), 5.0, 46.0, 22.0, false)
	kit.spot(Vector3(17, 0.4, -16), Vector3(30, 20, -30), Color(1.0, 0.45, 0.15), 6.0, 46.0, 22.0, false)
	# 全息广告
	kit.holo_panel(Vector3(0, 7.4, 1.3), Vector3(0, 0, 1), "poster_1.png", Vector2(5.2, 9.2), Color(1.0, 0.3, 0.6))
	spin_nodes.append({"node": ob, "type": "none", "speed": 0.0, "phase": 0.0})

	# 坠毁的巡逻飞行器
	var sp := Node3D.new()
	sp.position = Vector3(-13.0, 0.0, 7.0)
	sp.rotation = Vector3(0.12, 0.7, -0.16)
	root.add_child(sp)
	kit.box(sp, Vector3(4.6, 1.5, 2.6), Vector3(0, 1.2, 0), mats.metal(Color(0.2, 0.24, 0.3)), true)
	kit.box(sp, Vector3(2.2, 0.9, 3.8), Vector3(0.4, 1.35, 0), mats.metal_dark(), false)
	kit.box(sp, Vector3(1.2, 0.5, 1.2), Vector3(-1.4, 1.9, 0), mats.glass(Color(0.1, 0.3, 0.38)), false)
	for sx in [-1, 1]:
		kit.cyl(sp, 0.55, 0.12, Vector3(2.2, 1.0, sx * 1.7), mats.metal_dark(), Vector3(PI * 0.5, 0, 0), false, 16)
		kit.cyl(sp, 0.35, 0.16, Vector3(2.3, 1.0, sx * 1.7), mats.rubber(), Vector3(PI * 0.5, 0, 0), false, 12)
	# 警灯
	var red := mats.neon_material(Color(1.0, 0.1, 0.1), 6.0, 0.5)
	var blue := mats.neon_material(Color(0.1, 0.4, 1.0), 6.0, 0.5)
	kit.sphere(Vector3(0.2, 1.95, 0.9), 0.14, red, sp)
	kit.sphere(Vector3(0.2, 1.95, -0.9), 0.14, blue, sp)
	kit.omni(Vector3(-13, 2.6, 7), Color(1.0, 0.15, 0.2), 2.2, 7.0, false)
	# 烟雾
	var smoke := GPUParticles3D.new()
	smoke.position = Vector3(-12.0, 1.6, 7.0)
	smoke.amount = 28
	smoke.lifetime = 4.0
	smoke.preprocess = 2.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.2, 1, 0)
	pm.spread = 18.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.1
	pm.gravity = Vector3(0.2, 0.35, 0)
	pm.scale_min = 1.0
	pm.scale_max = 2.8
	pm.color = Color(0.12, 0.12, 0.14, 0.35)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.0
	smoke.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(2.4, 2.4)
	q.material = mats.smoke_material(Color(0.1, 0.1, 0.12), 0.4)
	smoke.draw_pass_1 = q
	smoke.visibility_aabb = AABB(Vector3(-10, -2, -10), Vector3(20, 14, 20))
	root.add_child(smoke)

	# 广场掩体与街具
	for p in [Vector2(11, -11), Vector2(-11, -12), Vector2(13, 12), Vector2(-14, 13)]:
		kit.planter(Vector3(p.x, 0, p.y), 2.0)
	kit.crate(Vector3(7.5, 0, -15.0), Vector3(1.6, 1.3, 1.4), 0.4)
	kit.crate(Vector3(9.0, 0, -14.2), Vector3(1.2, 1.0, 1.2), -0.2)
	kit.crate(Vector3(-16.0, 0, -3.0), Vector3(1.4, 1.5, 1.4), 0.7)
	kit.crate(Vector3(-16.8, 0, -1.6), Vector3(1.0, 0.9, 1.0), 0.1)
	kit.barrel(Vector3(16.0, 0, 5.0))
	kit.barrel(Vector3(16.9, 0, 4.6), Color(0.1, 0.28, 0.22))
	kit.dumpster(Vector3(-18.0, 0, 18.0), 0.5)
	kit.vending(Vector3(-20.5, 0, 12.0), PI * 0.5, Color(0.95, 0.15, 0.45))
	kit.vending(Vector3(20.5, 0, -12.0), -PI * 0.5, Color(0.15, 0.85, 0.95))
	kit.steam_vent(Vector3(5.0, 0, 10.5), 1.1)
	kit.steam_vent(Vector3(-7.0, 0, -16.0), 0.9)
	# 空间叙事：路口招牌、摊档、路障
	kit.text_sign(Vector3(29.55, 7.2, -12.0), Vector3(-1, 0, 0), "义体诊所", Color(1.0, 0.22, 0.55), 130, 0.012)
	kit.text_sign(Vector3(-29.55, 6.4, 16.0), Vector3(1, 0, 0), "第九街区", Color(0.25, 0.9, 1.0), 120, 0.012)
	kit.text_sign(Vector3(0, 6.0, 29.7), Vector3(0, 0, -1), "N E O N   R A I N", Color(0.85, 0.25, 0.8), 86, 0.012)
	kit.barricade(Vector3(-5.2, 0, 10.8), 0.08)
	kit.barricade(Vector3(5.2, 0, 10.8), -0.08)
	kit.stall(Vector3(-8.2, 0, 13.2), 0.15, Color(0.65, 0.1, 0.2))
	kit.stall(Vector3(8.4, 0, 12.6), -0.1, Color(0.1, 0.35, 0.45))
	kit.vending(Vector3(18.5, 0, 25.0), -PI * 0.5, Color(0.95, 0.2, 0.5))
	kit.crate(Vector3(-4.0, 0, 7.0), Vector3(1.2, 1.1, 1.2), 0.3)
	kit.crate(Vector3(4.4, 0, 7.4), Vector3(1.0, 0.9, 1.0), -0.2)
	kit.trash(Vector3(2.0, 0, 18.0))
	kit.trash(Vector3(-3.0, 0, 18.5))
	for i in 4:
		kit.bollard(Vector3(-18.0 + float(i) * 12.0, 0, 22.6), Color(0.25, 0.9, 1.0))
		kit.bollard(Vector3(-18.0 + float(i) * 12.0, 0, -22.6), Color(1.0, 0.3, 0.6))
	# 广场人行道边缘
	for side in 4:
		var p := Vector3(0, 0.06, 23.2) if side == 0 else Vector3(0, 0.06, -23.2) if side == 1 else Vector3(23.2, 0.06, 0) if side == 2 else Vector3(-23.2, 0.06, 0)
		var sz := Vector3(48.0, 0.12, 2.2) if side < 2 else Vector3(2.2, 0.12, 48.0)
		kit.box(root, sz, p, mats.concrete(Color(0.42, 0.44, 0.48)), false, 0, false)
	# 长椅
	for p in [Vector3(-11, 0, 20), Vector3(11, 0, -20)]:
		kit.box(root, Vector3(2.6, 0.12, 0.6), p + Vector3(0, 0.48, 0), mats.wood(), true)
		kit.box(root, Vector3(2.6, 0.5, 0.1), p + Vector3(0, 0.75, -0.25), mats.wood(), false)
		for x in [-1.0, 1.0]:
			kit.box(root, Vector3(0.1, 0.45, 0.5), p + Vector3(x, 0.22, 0), mats.metal_dark(), false)
	# 小吃车
	var cart := Node3D.new()
	cart.position = Vector3(14.5, 0, 15.5)
	cart.rotation.y = -0.6
	root.add_child(cart)
	kit.box(cart, Vector3(2.2, 1.1, 1.1), Vector3(0, 0.85, 0), mats.metal(Color(0.3, 0.25, 0.2)), true)
	kit.box(cart, Vector3(2.4, 0.08, 1.25), Vector3(0, 1.45, 0), mats.wood(), false)
	kit.box(cart, Vector3(2.2, 1.4, 0.08), Vector3(0, 2.2, -0.5), mats.plastic(Color(0.45, 0.1, 0.12)), false)
	for x in [-0.8, 0.8]:
		kit.cyl(cart, 0.28, 0.14, Vector3(x, 0.28, 0.62), mats.rubber(), Vector3(PI * 0.5, 0, 0), false, 12)
	kit.omni(Vector3(14.5, 2.2, 15.0), Color(1.0, 0.55, 0.25), 2.3, 6.0, false)
	kit.glow(root, Vector3(14.5, 2.0, 15.0), Color(1.0, 0.55, 0.25), 2.0, 1.0)

	# 街角小店
	_kiosk(Vector3(-24.5, 0, -5.0), Vector3(1, 0, 0), Color(1.0, 0.5, 0.2), "夜  食")
	_kiosk(Vector3(24.5, 0, 5.0), Vector3(-1, 0, 0), Color(0.2, 0.85, 1.0), "义体维修")
	_kiosk(Vector3(-10.0, 0, -24.5), Vector3(0, 0, 1), Color(1.0, 0.25, 0.55), "当  铺")
	# 头顶电缆与灯笼
	for i in 3:
		var z := -9.0 + float(i) * 9.0
		var p0 := Vector3(-26.0, 9.0 + float(i) * 0.6, z)
		var p1 := Vector3(26.0, 9.4 + float(i) * 0.4, z + 5.0)
		kit.cable(p0, p1, 1.6, 0.03)
		for k in 3:
			var t := 0.18 + float(k) * 0.16
			var lp := p0.lerp(p1, t)
			lp.y -= sin(t * PI) * 1.6 + 0.5
			var col := Color(1.0, 0.4, 0.15) if (k + i) % 2 == 0 else Color(1.0, 0.2, 0.5)
			kit.sphere(lp, 0.16, mats.emissive(col, 2.2))
			kit.glow(root, lp, col, 0.55, 0.3)
		if i == 1:
			kit.omni(Vector3(0, 8.0, z), Color(1.0, 0.4, 0.2), 2.4, 12.0, false)

	# 广场四周的招牌与霓虹
	kit.neon_sign_horizontal(Vector3(0, 4.2, 22.6), Vector3(0, 0, 1), "sign_horizontal_1.png", Color(0.25, 0.9, 1.0), Vector2(6.5, 1.4), 2.0)
	kit.neon_sign_vertical(Vector3(-22.6, 6.0, 6.0), Vector3(1, 0, 0), "sign_vertical_2.png", Color(1.0, 0.2, 0.55), Vector2(1.3, 5.0), 2.2)
	kit.text_sign(Vector3(-22.55, 5.4, -8.0), Vector3(1, 0, 0), "当  铺", Color(1.0, 0.65, 0.2), 140, 0.012)
	kit.neon_sign_vertical(Vector3(22.6, 7.0, -6.0), Vector3(-1, 0, 0), "sign_vertical_1.png", Color(1.0, 0.65, 0.2), Vector2(1.3, 5.0), 2.2)

	spawn_points.append(Vector3(0, 0.2, 30))
	spawn_points.append(Vector3(-16, 0.2, 16))
	spawn_points.append(Vector3(16, 0.2, 16))
	spawn_points.append(Vector3(-16, 0.2, -16))
	spawn_points.append(Vector3(16, 0.2, -16))
	pickups_spots.append(Vector3(-5, 0.2, 4))
	pickups_spots.append(Vector3(5, 0.2, -5))
	pickups_spots.append(Vector3(-17, 0.2, 10))
	pickups_spots.append(Vector3(17, 0.2, -10))

func _kiosk(pos: Vector3, normal: Vector3, color: Color, text: String) -> void:
	var n := normal.normalized()
	var right := Vector3.UP.cross(n).normalized()
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(right, Vector3.UP, n), pos)
	root.add_child(holder)
	var metal := mats.metal(Color(0.12, 0.13, 0.15))
	# 主体（局部 +Z 为店面朝向）
	box_static(holder, Vector3(5.6, 3.2, 2.6), Vector3(0, 1.6, -1.3), metal)
	# 玻璃与门
	var glass := mats.emissive(color, 1.05)
	kit.box(holder, Vector3(4.6, 1.9, 0.06), Vector3(-0.2, 1.35, 0.02), glass, false, 0, false)
	kit.box(holder, Vector3(1.2, 2.1, 0.08), Vector3(1.7, 1.15, 0.04), mats.metal_dark(), false, 0, false)
	# 门框/窗棂
	for i in 4:
		kit.box(holder, Vector3(0.07, 2.0, 0.07), Vector3(-2.0 + float(i) * 1.15, 1.35, 0.06), mats.metal_dark(), false, 0, false)
	# 雨棚
	var aw := kit.box(holder, Vector3(5.2, 0.08, 1.3), Vector3(0, 2.95, 0.6), mats.plastic(Color(0.18, 0.06, 0.08)), false, 0, false)
	aw.rotation.x = 0.12
	# 招牌
	kit.text_sign(pos + n * 0.12 + Vector3(0, 3.9, 0), n, text, color, 110, 0.014)
	kit.omni(pos + Vector3(0, 2.4, 0) + n * 1.0, color, 3.2, 9.0, false)
	kit.light_smear(pos + n * 1.6 + Vector3(0, 0.02, 0), color, 3.0, 11.0, atan2(n.x, n.z), 0.15)
	kit.light_cone(pos + n * 0.6 + Vector3(0, 3.0, 0), color, 6.0, 1.2, 0.04)
	obstacles.append(Rect2(pos.x - 3.2, pos.z - 1.8, 6.4, 3.6))

func box_static(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	parent.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)

# ------------------------------------------------------------------ 北 · 霓虹市场

func _build_north_market() -> void:
	# 两侧楼体
	add_building(Rect2(-46, -88, 32, 22), 15.0, "market", 11.3, true, true, 2)
	add_building(Rect2(14, -88, 28, 22), 19.0, "market", 12.7, true, true, 3)
	add_building(Rect2(-88, -88, 40, 20), 32.0, "tower", 21.1, true, false, 2)
	add_building(Rect2(46, -88, 42, 22), 36.0, "tower", 22.4, true, false, 3)
	# 市场摊位
	var zs := [-70.0, -74.0, -78.0, -82.0]
	for i in zs.size():
		var z: float = zs[i]
		var tint := Color(0.72, 0.1, 0.2) if i % 2 == 0 else Color(0.1, 0.45, 0.4)
		kit.stall(Vector3(-10.0, 0, z), -PI * 0.5, tint)
		kit.stall(Vector3(10.0, 0, z - 1.5), PI * 0.5, Color(0.15, 0.3, 0.55) if i % 2 == 0 else Color(0.6, 0.35, 0.1))
	# 横跨巷道的霓虹招牌与灯笼
	for i in 5:
		var z := -68.0 - float(i) * 4.0
		var col := Color(1.0, 0.18, 0.45) if i % 2 == 0 else Color(0.2, 0.9, 1.0)
		kit.neon_sign_horizontal(Vector3(0, 6.2 + float(i % 2), z), Vector3(0, 0, 1), "sign_horizontal_1.png", col, Vector2(7.0, 1.0), 1.6)
		kit.cable(Vector3(-11, 7.0, z - 1.0), Vector3(11, 7.2, z - 1.0), 0.5, 0.02)
	for i in 8:
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(side * 11.2, 4.6 + float(i % 3) * 0.35, -66.0 - float(i) * 2.4)
		kit.sphere(p, 0.22, mats.emissive(Color(1.0, 0.35, 0.15), 3.0))
		kit.glow(root, p, Color(1.0, 0.35, 0.12), 1.2, 0.7)
	# 拉面店门头
	var shop := Vector3(-15.0, 0, -72.0)
	kit.box(root, Vector3(0.3, 4.0, 8.0), shop + Vector3(0, 2.0, 0), mats.metal_dark(), false)
	var warm := mats.emissive(Color(1.0, 0.55, 0.22), 1.4)
	kit.box(root, Vector3(0.06, 2.2, 4.2), shop + Vector3(0.2, 1.3, 0), warm, false, 0, false)
	kit.box(root, Vector3(1.8, 0.12, 4.6), shop + Vector3(0.75, 2.7, 0), mats.plastic(Color(0.5, 0.08, 0.1)), false)
	kit.neon_sign_vertical(shop + Vector3(0.6, 4.1, -2.4), Vector3(1, 0, 0), "sign_vertical_1.png", Color(1.0, 0.35, 0.15), Vector2(1.1, 3.6), 2.4)
	kit.text_sign(Vector3(-14.2, 4.8, -62.0), Vector3(1, 0, 0), "拉  面", Color(1.0, 0.45, 0.18), 150, 0.012)
	kit.omni(shop + Vector3(1.2, 2.0, 0), Color(1.0, 0.5, 0.22), 3.2, 8.0, true)
	for i in 4:
		kit.chair(shop + Vector3(1.4, 0, -1.8 + float(i) * 1.2), -PI * 0.5)
		kit.box(root, Vector3(0.6, 0.75, 0.6), shop + Vector3(2.2, 0.38, -1.8 + float(i) * 1.2), mats.wood(), false)
	# 杂物、蒸汽、水洼
	kit.crate(Vector3(4.5, 0, -68.0), Vector3(1.3, 1.2, 1.3), 0.3)
	kit.crate(Vector3(5.6, 0, -67.0), Vector3(0.9, 0.9, 0.9), -0.4)
	kit.barrel(Vector3(-6.0, 0, -85.0))
	kit.barrel(Vector3(6.2, 0, -85.0), Color(0.12, 0.3, 0.25))
	kit.dumpster(Vector3(8.0, 0, -72.0), PI * 0.5)
	kit.steam_vent(Vector3(2.0, 0, -75.0), 0.9)
	kit.trash(Vector3(-8.0, 0, -80.0))
	kit.trash(Vector3(7.5, 0, -79.0))
	kit.cable(Vector3(-14, 8.0, -66.0), Vector3(-14, 8.5, -86.0), 0.8, 0.03)
	kit.cable(Vector3(14, 7.6, -66.0), Vector3(14, 8.2, -86.0), 0.9, 0.03)
	# 悬挂全息鱼
	var fish := Node3D.new()
	fish.position = Vector3(0, 5.6, -83.0)
	root.add_child(fish)
	kit.holo_panel(fish.position, Vector3(0, 0, 1), "poster_2.png", Vector2(3.2, 4.6), Color(0.3, 0.9, 1.0))
	spin_nodes.append({"node": fish, "type": "bob", "speed": 1.2, "phase": 1.0})
	for p in [Vector3(0, 0.2, -66), Vector3(-8, 0.2, -80), Vector3(8, 0.2, -70), Vector3(0, 0.2, -86)]:
		spawn_points.append(p)
	pickups_spots.append(Vector3(-5, 0.2, -76))
	pickups_spots.append(Vector3(5, 0.2, -84))

# ------------------------------------------------------------------ 东 · 轻轨站

func _build_east_station() -> void:
	add_building(Rect2(66, -42, 22, 26), 17.0, "station", 31.2, true, false, 3)
	add_building(Rect2(66, 16, 22, 26), 28.0, "tower", 32.8, true, true, 3)
	# 高架站台
	var deck_rect := Rect2(46, -14, 20, 28)
	var deck_y := 4.2
	kit.box(root, Vector3(deck_rect.size.x, 0.5, deck_rect.size.y), Vector3(deck_rect.get_center().x, deck_y, deck_rect.get_center().y), mats.concrete(Color(0.55, 0.58, 0.62)), true)
	# 站台铺装
	kit.box(root, Vector3(19.4, 0.06, 27.4), Vector3(56, deck_y + 0.28, 0), mats.tile(), false, 0, false)
	# 支撑柱
	for x in [48.0, 64.0]:
		for z in [-11.0, 11.0]:
			kit.cyl(root, 0.55, deck_y, Vector3(x, deck_y * 0.5, z), mats.concrete_dark(), Vector3.ZERO, true, 12)
	# 顶棚
	kit.box(root, Vector3(20.0, 0.25, 28.0), Vector3(56, 9.4, 0), mats.metal_dark(), false)
	for x in [48.0, 56.0, 64.0]:
		for z in [-12.0, 12.0]:
			kit.cyl(root, 0.12, 5.0, Vector3(x, 6.9, z), mats.metal_dark(), Vector3.ZERO, false, 8)
	kit.box(root, Vector3(20.4, 0.6, 0.3), Vector3(56, 9.0, -13.9), mats.metal_dark(), false)
	kit.box(root, Vector3(20.4, 0.6, 0.3), Vector3(56, 9.0, 13.9), mats.metal_dark(), false)
	# 站台灯带
	for z in [-8.0, 0.0, 8.0]:
		kit.box(root, Vector3(16.0, 0.06, 0.12), Vector3(56, 9.15, z), mats.neon_material(Color(0.4, 0.9, 1.0), 3.0, 0.1), false, 0, false)
		kit.omni(Vector3(56, 8.2, z), Color(0.45, 0.8, 1.0), 1.8, 9.0, false)
	# 列车
	kit.train_car(Vector3(51.0, deck_y + 0.3, -4.0), PI * 0.5)
	# 坡道（视觉台阶 + 可行走斜坡）
	var ramp_start := Vector3(37.0, 0.0, 6.0)
	var ramp_end := Vector3(46.0, deck_y, 6.0)
	_add_ramp(ramp_start, ramp_end, 4.6, mats.concrete(Color(0.5, 0.52, 0.56)))
	# 坡道台阶纹理
	for i in 10:
		var t := float(i) / 9.0
		var p := ramp_start.lerp(ramp_end, t)
		kit.box(root, Vector3(0.45, 0.05, 4.5), p + Vector3(0, 0.16, 0), mats.metal_dark(), false, 0, false)
	# 扶手
	for z in [3.6, 8.4]:
		kit.cable(ramp_start + Vector3(0, 1.0, z - 6.0), ramp_end + Vector3(0, 1.0, z - 6.0), 0.1, 0.04)
	# 站台围栏
	for z in [-13.2, 13.2]:
		for i in 9:
			kit.box(root, Vector3(0.05, 1.1, 0.05), Vector3(47.0 + float(i) * 2.2, deck_y + 0.85, z), mats.metal_dark(), false, 0, false)
		kit.box(root, Vector3(19.0, 0.05, 0.05), Vector3(56, deck_y + 1.35, z), mats.metal_dark(), false, 0, false)
	# 售票机 / 长椅
	for i in 2:
		var p := Vector3(58.0, deck_y + 0.3, -10.0 + float(i) * 5.0)
		kit.box(root, Vector3(0.8, 1.8, 0.6), p + Vector3(0, 0.9, 0), mats.metal_dark(), true)
		kit.box(root, Vector3(0.6, 0.8, 0.04), p + Vector3(0, 1.2, 0.32), mats.emissive(Color(0.2, 0.8, 1.0), 1.3), false, 0, false)
	kit.box(root, Vector3(2.4, 0.12, 0.5), Vector3(60, deck_y + 0.75, 8), mats.wood(), true)
	# 站牌
	kit.neon_sign_horizontal(Vector3(56, deck_y + 2.6, 13.6), Vector3(0, 0, -1), "sign_horizontal_1.png", Color(0.2, 0.9, 1.0), Vector2(6.0, 1.1), 2.0)
	kit.text_sign(Vector3(65.7, 7.0, 2.0), Vector3(-1, 0, 0), "轻轨  09", Color(0.25, 0.9, 1.0), 120, 0.012)
	# 站下暗巷道具
	kit.dumpster(Vector3(50.0, 0, 16.5), 0.2)
	kit.crate(Vector3(61.0, 0, 12.0), Vector3(1.5, 1.2, 1.5), 0.4)
	kit.crate(Vector3(61.2, 0, 10.4), Vector3(1.0, 1.0, 1.0), -0.2)
	kit.vending(Vector3(44.5, 0, 12.5), PI, Color(0.2, 0.9, 0.7))
	kit.steam_vent(Vector3(52.0, 0, 0.0), 0.8)
	kit.trash(Vector3(57.0, deck_y + 0.3, 2.0))
	for p in [Vector3(56, 0.2, 24), Vector3(70, 0.2, 0), Vector3(43, 0.2, -8), Vector3(56, deck_y + 0.4, 10)]:
		spawn_points.append(p)
	pickups_spots.append(Vector3(56, deck_y + 0.4, -9))
	pickups_spots.append(Vector3(50, 0.2, 10))

# ------------------------------------------------------------------ 南 · 集装箱码头

func _build_south_docks() -> void:
	add_building(Rect2(-64, 66, 18, 22), 13.0, "industrial", 41.3, true, false, 0)
	add_building(Rect2(48, 66, 16, 22), 13.0, "industrial", 42.1, true, false, 1)
	add_building(Rect2(-88, 64, 24, 24), 30.0, "tower", 43.5, true, false, 0)
	add_building(Rect2(66, 64, 22, 24), 26.0, "tower", 44.8, true, false, 1)
	# 仓库卷帘门 + 装卸灯
	for b in [Rect2(-64, 66, 18, 22), Rect2(48, 66, 16, 22)]:
		var p := Vector3(b.get_center().x, 0, b.position.y)
		for i in 3:
			kit.box(root, Vector3(3.2, 3.4, 0.1), p + Vector3(-4.0 + float(i) * 4.0, 1.7, 0.06), mats.metal(Color(0.28, 0.3, 0.32)), false, 0, false)
			kit.omni(p + Vector3(-4.0 + float(i) * 4.0, 4.0, 1.5), Color(1.0, 0.65, 0.3), 2.0, 6.0, false)
	# 集装箱迷宫
	var containers := [
		[Vector3(-30, 0, 52), 0.0, Color(0.18, 0.3, 0.42)],
		[Vector3(-23, 0, 55), 0.1, Color(0.42, 0.16, 0.14)],
		[Vector3(-30, 0, 52), 0.0, Color(0.18, 0.3, 0.42)],
		[Vector3(-15, 0, 60), 0.0, Color(0.16, 0.34, 0.26)],
		[Vector3(-8, 0, 53), 0.2, Color(0.36, 0.28, 0.12)],
		[Vector3(2, 0, 62), 0.0, Color(0.2, 0.3, 0.45)],
		[Vector3(9, 0, 55), -0.12, Color(0.38, 0.18, 0.16)],
		[Vector3(18, 0, 63), 0.0, Color(0.16, 0.3, 0.28)],
		[Vector3(25, 0, 52), 0.15, Color(0.3, 0.26, 0.12)],
		[Vector3(33, 0, 60), 0.0, Color(0.18, 0.28, 0.42)],
		[Vector3(-36, 0, 66), 0.0, Color(0.4, 0.16, 0.14)],
		[Vector3(39, 0, 68), 0.0, Color(0.16, 0.34, 0.26)],
	]
	for c in containers:
		kit.container(c[0], c[1], c[2])
		var cp: Vector3 = c[0]
		obstacles.append(Rect2(cp.x - 3.2, cp.z - 1.5, 6.4, 3.0))
	# 叠箱（第二层）
	kit.container(Vector3(-30, 2.6, 52), 0.0, Color(0.24, 0.22, 0.16))
	kit.container(Vector3(9, 2.6, 55), -0.12, Color(0.14, 0.26, 0.4))
	# 龙门吊
	kit.crane(Vector3(30, 0, 78), 0.0)
	# 叉车
	var f := Node3D.new()
	f.position = Vector3(-10, 0, 70)
	f.rotation.y = 0.7
	root.add_child(f)
	kit.box(f, Vector3(1.4, 1.3, 2.0), Vector3(0, 0.9, 0), mats.metal(Color(0.6, 0.45, 0.1)), true)
	kit.box(f, Vector3(1.0, 0.7, 1.0), Vector3(0, 1.7, -0.3), mats.metal_dark(), false)
	kit.box(f, Vector3(0.2, 2.4, 0.2), Vector3(0, 1.2, 1.3), mats.metal_dark(), false)
	kit.box(f, Vector3(1.2, 0.1, 0.7), Vector3(0, 0.15, 1.5), mats.metal_dark(), false)
	for x in [-0.7, 0.7]:
		for z in [-0.6, 0.6]:
			kit.cyl(f, 0.32, 0.16, Vector3(x, 0.32, z), mats.rubber(), Vector3(PI * 0.5, 0, 0), false, 10)
	# 地面油桶、托盘、灯
	kit.barrel(Vector3(20, 0, 68))
	kit.barrel(Vector3(21, 0, 69), Color(0.14, 0.26, 0.4))
	kit.barrel(Vector3(-38, 0, 74), Color(0.4, 0.3, 0.1))
	kit.crate(Vector3(12, 0, 72), Vector3(1.4, 1.2, 1.4), 0.2)
	kit.crate(Vector3(13.5, 0, 72.5), Vector3(1.0, 1.0, 1.0), -0.3)
	kit.street_lamp(Vector3(-40, 0, 60), 0.0, Color(0.85, 0.9, 1.0), true)
	kit.street_lamp(Vector3(42, 0, 62), PI, Color(0.85, 0.9, 1.0), false)
	kit.street_lamp(Vector3(0, 0, 44), 0.0, Color(1.0, 0.55, 0.25), false)
	kit.steam_vent(Vector3(-2, 0, 58), 1.2)
	kit.steam_vent(Vector3(26, 0, 72), 1.0)
	kit.neon_sign_vertical(Vector3(-46.2, 6.0, 58.0), Vector3(1, 0, 0), "sign_vertical_2.png", Color(1.0, 0.2, 0.5), Vector2(1.2, 4.4), 2.2)
	for p in [Vector3(0, 0.2, 42), Vector3(-20, 0.2, 64), Vector3(20, 0.2, 70), Vector3(38, 0.2, 50), Vector3(-34, 0.2, 58)]:
		spawn_points.append(p)
	pickups_spots.append(Vector3(-6, 0.2, 57))
	pickups_spots.append(Vector3(24, 0.2, 66))

# ------------------------------------------------------------------ 西 · 娱乐街

func _build_west_strip() -> void:
	add_building(Rect2(-88, -42, 22, 26), 23.0, "shop", 51.2, true, true, 2)
	add_building(Rect2(-88, 16, 22, 26), 27.0, "shop", 52.6, true, true, 2)
	add_building(Rect2(-88, -88, 24, 46), 34.0, "tower", 53.1, true, false, 2)
	add_building(Rect2(-88, 42, 24, 24), 22.0, "apartment", 54.9, true, false, 2)
	# 街机厅门头
	var arc := Vector3(-66.0, 0, 6.0)
	kit.box(root, Vector3(0.4, 5.2, 12.0), arc + Vector3(0, 2.6, 0), mats.metal_dark(), false)
	for i in 3:
		var p := arc + Vector3(0.25, 1.4 + float(i) * 0.9, -3.0)
		kit.box(root, Vector3(0.08, 0.5, 2.6), p, mats.emissive(Color(0.9, 0.2, 0.7) if i % 2 == 0 else Color(0.2, 0.9, 1.0), 1.8), false, 0, false)
	kit.neon_sign_vertical(arc + Vector3(0.4, 4.2, 4.8), Vector3(1, 0, 0), "sign_vertical_1.png", Color(0.9, 0.2, 0.8), Vector2(1.4, 5.4), 2.6)
	kit.neon_sign_horizontal(arc + Vector3(0.5, 5.6, -3.0), Vector3(1, 0, 0), "sign_horizontal_1.png", Color(0.2, 0.9, 1.0), Vector2(5.0, 1.2), 2.0)
	kit.omni(arc + Vector3(1.4, 2.5, 0), Color(0.9, 0.15, 0.7), 3.4, 9.0, true)
	# 酒吧
	var bar := Vector3(-66.0, 0, 22.0)
	kit.box(root, Vector3(0.35, 3.6, 9.0), bar + Vector3(0, 1.8, 0), mats.metal_dark(), false)
	kit.box(root, Vector3(0.06, 2.2, 2.0), bar + Vector3(0.2, 1.2, 1.2), mats.emissive(Color(1.0, 0.3, 0.6), 1.2), false, 0, false)
	kit.box(root, Vector3(1.2, 0.1, 2.4), bar + Vector3(0.6, 2.8, 1.2), mats.plastic(Color(0.4, 0.05, 0.12)), false)
	kit.neon_sign_horizontal(bar + Vector3(0.4, 3.9, 2.0), Vector3(1, 0, 0), "sign_horizontal_1.png", Color(1.0, 0.2, 0.55), Vector2(4.4, 1.0), 2.0)
	kit.omni(bar + Vector3(1.0, 2.2, 1.0), Color(1.0, 0.2, 0.45), 2.0, 6.0, false)
	# 自动贩卖机 / 街机
	for i in 4:
		kit.vending(Vector3(-64.0, 0, -8.0 + float(i) * 3.0), PI * 0.5, Color(0.9, 0.2, 0.5) if i % 2 == 0 else Color(0.2, 0.85, 1.0))
	for i in 2:
		var p := Vector3(-72.0, 0, -6.0 + float(i) * 4.0)
		kit.box(root, Vector3(0.8, 1.9, 0.8), p + Vector3(0, 0.95, 0), mats.metal_dark(), true)
		kit.box(root, Vector3(0.6, 0.6, 0.04), p + Vector3(0, 1.35, 0.42), mats.emissive(Color(0.3, 0.9, 1.0), 1.6), false, 0, false)
	# 街边小吃 / 桌子
	for i in 3:
		kit.chair(Vector3(-70.0, 0, -10.0 + float(i) * 2.0), 0.4 * float(i))
	kit.planter(Vector3(-70.0, 0, -14.0), 1.6)
	kit.dumpster(Vector3(-68.0, 0, 14.0), PI * 0.5)
	kit.trash(Vector3(-73.0, 0, 4.0))
	kit.steam_vent(Vector3(-74.0, 0, 0.0), 0.8)
	kit.cable(Vector3(-64.0, 7.0, -12.0), Vector3(-64.0, 7.4, 14.0), 1.2, 0.03)
	kit.cable(Vector3(-88.0, 8.0, 2.0), Vector3(-64.0, 7.2, 2.0), 1.0, 0.03)
	for p in [Vector3(-40, 0.2, 0), Vector3(-58, 0.2, -6), Vector3(-62, 0.2, 6), Vector3(-80, 0.2, 0)]:
		spawn_points.append(p)
	pickups_spots.append(Vector3(-70, 0.2, 6))
	pickups_spots.append(Vector3(-78, 0.2, -4))

# ------------------------------------------------------------------ 街区四角

func _build_corner_blocks() -> void:
	# 西北
	add_building(Rect2(-64, -64, 34, 18), 26.0, "tower", 61.1, true, false, 0)
	add_building(Rect2(-64, -42, 34, 12), 18.0, "apartment", 62.4, true, true, 0)
	kit.neon_sign_vertical(Vector3(-29.8, 7.0, -38.0), Vector3(-1, 0, 0), "sign_vertical_1.png", Color(1.0, 0.25, 0.55), Vector2(1.2, 4.8), 2.2)
	kit.street_lamp(Vector3(-24, 0, -34), -PI * 0.5, Color(1.0, 0.6, 0.28), true)
	kit.cable(Vector3(-64, 6.0, -30), Vector3(-30, 6.4, -30), 1.6, 0.04)
	kit.steam_vent(Vector3(-40, 0, -36), 0.9)
	# 东北
	add_building(Rect2(30, -64, 16, 34), 34.0, "tower", 63.7, true, true, 0)
	add_building(Rect2(50, -64, 14, 34), 22.0, "industrial", 64.2, true, false, 0)
	kit.neon_sign_vertical(Vector3(30.2, 8.0, -50.0), Vector3(1, 0, 0), "sign_vertical_2.png", Color(0.2, 0.9, 1.0), Vector2(1.2, 5.0), 2.2)
	kit.billboard(Vector3(38, 9.0, -29.6), Vector3(0, 0, 1), "poster_3.png", Vector2(9.0, 6.0), 1.4, Color(0.2, 0.9, 1.0))
	kit.street_lamp(Vector3(28, 0, -40), PI * 0.5, Color(0.4, 0.85, 1.0), false)
	kit.cable(Vector3(46, 6.2, -30), Vector3(64, 6.8, -30), 1.2, 0.04)
	# 西南
	add_building(Rect2(-64, 30, 18, 34), 24.0, "shop", 65.9, true, true, 1)
	add_building(Rect2(-42, 30, 12, 34), 16.0, "apartment", 66.3, true, true, 1)
	kit.neon_sign_horizontal(Vector3(-38, 4.6, 29.7), Vector3(0, 0, -1), "sign_horizontal_1.png", Color(1.0, 0.3, 0.6), Vector2(5.0, 1.2), 2.0)
	kit.street_lamp(Vector3(-34, 0, 30), 0.0, Color(1.0, 0.55, 0.25), false)
	kit.dumpster(Vector3(-34, 0, 36), 0.2)
	kit.steam_vent(Vector3(-50, 0, 40), 0.9)
	# 东南
	add_building(Rect2(30, 30, 16, 34), 28.0, "tower", 67.8, true, true, 1)
	add_building(Rect2(50, 30, 14, 34), 20.0, "industrial", 68.1, true, false, 1)
	kit.neon_sign_vertical(Vector3(30.2, 7.0, 40.0), Vector3(1, 0, 0), "sign_vertical_1.png", Color(1.0, 0.55, 0.2), Vector2(1.2, 4.6), 2.2)
	kit.street_lamp(Vector3(26, 0, 36), -PI * 0.5, Color(0.5, 0.85, 1.0), true)
	kit.cable(Vector3(30, 5.8, 64), Vector3(64, 6.4, 64), 1.4, 0.04)
	kit.crate(Vector3(43, 0, 26), Vector3(1.4, 1.3, 1.4), 0.4)
	kit.barrel(Vector3(44, 0, 24.5))
	for p in [Vector3(-36, 0.2, -52), Vector3(40, 0.2, -52), Vector3(-36, 0.2, 40), Vector3(40, 0.2, 48), Vector3(0, 0.2, -56), Vector3(0, 0.2, 56)]:
		spawn_points.append(p)
	pickups_spots.append(Vector3(-40, 0.2, -50))
	pickups_spots.append(Vector3(40, 0.2, 40))

# ------------------------------------------------------------------ 远景天际线

func _build_skyline() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 99071
	var specs := []
	for i in 34:
		var a := float(i) / 34.0 * TAU + r.randf_range(-0.05, 0.05)
		var radius := r.randf_range(108.0, 168.0)
		var w := r.randf_range(14.0, 30.0)
		var d := r.randf_range(14.0, 30.0)
		var h := r.randf_range(34.0, 105.0)
		specs.append([Vector2(cos(a) * radius, sin(a) * radius), w, d, h, r.randf()])
	for s in specs:
		var pos: Vector2 = s[0]
		var w: float = s[1]
		var d: float = s[2]
		var h: float = s[3]
		var sd: float = s[4]
		var rect := Rect2(pos.x - w * 0.5, pos.y - d * 0.5, w, d)
		var style := "tower" if sd < 0.7 else "apartment"
		var st := _facade_style(style)
		var mat := mats.facade(100.0 + float(specs.find(s)), st["wall"], 0.28, st["cell"], 2.8)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, d)
		mi.mesh = bm
		mi.material_override = mat
		mi.position = Vector3(rect.get_center().x, h * 0.5, rect.get_center().y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		# 顶部红色障碍灯
		if h > 55:
			var beacon := kit.sphere(Vector3(rect.get_center().x, h + 1.0, rect.get_center().y), 0.6, mats.neon_material(Color(1.0, 0.08, 0.05), 8.0, 0.9), root)
			beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 母巢塔
	var mot := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(38, 190, 38)
	mot.mesh = bm2
	mot.material_override = mats.facade(999.0, Color(0.05, 0.06, 0.08), 0.18, Vector2(2.2, 2.8), 3.0)
	mot.position = Vector3(0, 95, -150)
	mot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mot)
	kit.sphere(Vector3(0, 168, -130), 6.0, mats.neon_material(Color(1.0, 0.1, 0.35), 12.0, 0.4))
	kit.glow(root, Vector3(0, 168, -126), Color(1.0, 0.1, 0.35), 40.0, 0.9)
	kit.holo_panel(Vector3(0, 110, -130.8), Vector3(0, 0, 1), "poster_2.png", Vector2(34.0, 60.0), Color(1.0, 0.18, 0.4))

func _build_airship() -> void:
	var g := Node3D.new()
	g.name = "Airship"
	g.position = Vector3(8, 52, -58)
	root.add_child(g)
	var hull := mats.metal(Color(0.12, 0.13, 0.15))
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 4.0
	sm.height = 8.0
	sm.radial_segments = 24
	sm.rings = 16
	body.mesh = sm
	body.material_override = hull
	body.scale = Vector3(1.5, 0.62, 3.4)
	g.add_child(body)
	var gondola := kit.box(g, Vector3(3.2, 1.6, 7.0), Vector3(0, -3.2, 0.5), mats.metal_dark(), false, 0, false)
	for i in 4:
		var win := kit.box(g, Vector3(0.8, 0.5, 0.04), Vector3(-1.2 + float(i) * 0.8, -3.0, 3.55), mats.emissive(Color(1.0, 0.72, 0.35), 1.2), false, 0, false)
	for s in [-1.0, 1.0]:
		kit.box(g, Vector3(0.2, 3.0, 4.0), Vector3(s * 5.2, 0, 5.5), hull, false, 0, false)
	kit.box(g, Vector3(1.0, 4.0, 4.0), Vector3(0, 3.0, 8.0), hull, false, 0, false)
	# 侧舷广告
	kit.billboard(g.position + Vector3(-6.2, 0, 0), Vector3(-1, 0, 0), "poster_3.png", Vector2(8.0, 3.2), 1.2, Color(0.2, 0.9, 1.0))
	kit.billboard(g.position + Vector3(6.2, 0, 0), Vector3(1, 0, 0), "poster_1.png", Vector2(8.0, 3.2), 1.2, Color(1.0, 0.2, 0.5))
	# 正面广告屏
	var ad := MeshInstance3D.new()
	var aq := QuadMesh.new()
	aq.size = Vector2(7.0, 3.6)
	ad.mesh = aq
	ad.material_override = mats.sign_material("poster_2.png", Color.WHITE, 1.6)
	ad.position = g.position + Vector3(0, -0.2, 13.6)
	ad.rotation.y = 0.0
	ad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ad)
	kit.glow(root, g.position + Vector3(0, -0.2, 14.0), Color(1.0, 0.35, 0.6), 10.0, 0.5)
	# 探照灯
	for s in [-1.0, 1.0]:
		kit.spot(Vector3(g.position.x + s * 2.0, g.position.y - 2.0, g.position.z), Vector3(g.position.x + s * 18.0, 0, g.position.z + 12.0), Color(0.7, 0.82, 1.0), 20.0, 70.0, 18.0, false)
		kit.light_cone(Vector3(g.position.x + s * 2.0, g.position.y - 2.0, g.position.z), Color(0.55, 0.7, 1.0), 40.0, 5.0, 0.02)
	# 航行灯 / 舷灯带
	kit.omni(g.position + Vector3(0, -1.0, 0), Color(1.0, 0.45, 0.2), 6.0, 24.0, false)
	kit.omni(g.position + Vector3(0, 1.0, 0), Color(0.25, 0.7, 1.0), 4.0, 20.0, false)
	for i in 6:
		kit.box(g, Vector3(0.12, 0.06, 6.0), Vector3(-4.0 + float(i) * 1.6, -0.2, 0), mats.neon_material(Color(1.0, 0.55, 0.2), 2.0, 0.2), false, 0, false)
	kit.sphere(g.position + Vector3(0, 3.0, 0), 0.5, mats.neon_material(Color(1.0, 0.1, 0.1), 8.0, 0.8))
	kit.sphere(g.position + Vector3(-6.4, 0, 0), 0.35, mats.neon_material(Color(0.2, 1.0, 0.4), 6.0, 0.6))
	g.rotation.y = -0.15

# ------------------------------------------------------------------ 雨

func _build_rain(t: Dictionary) -> void:
	var rain_mat := mats.rain_material()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.018, 0.7)
	quad.material = rain_mat
	rain = GPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = int(6500.0 * float(t.get("rain_scale", 1.0)))
	rain.lifetime = 1.8
	rain.preprocess = 1.2
	rain.local_coords = false
	rain.visibility_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 60, 120))
	rain.draw_pass_1 = quad
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(45, 12, 45)
	pm.direction = Vector3(0.06, -1.0, 0.03)
	pm.spread = 2.5
	pm.initial_velocity_min = 20.0
	pm.initial_velocity_max = 30.0
	pm.gravity = Vector3(0, -9.0, 0)
	pm.scale_min = 0.7
	pm.scale_max = 1.5
	pm.color = t.get("rain_color", Color(0.55, 0.68, 0.85, 0.55))
	pm.lifetime_randomness = 0.35
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.3
	pm.turbulence_noise_scale = 3.0
	rain.process_material = pm
	rain.position = Vector3(0, 12, 0)
	root.add_child(rain)

	var splash_quad := QuadMesh.new()
	splash_quad.size = Vector2(0.12, 0.12)
	splash_quad.material = mats.glow_material(Color(0.55, 0.75, 1.0), 1.0)
	splash = GPUParticles3D.new()
	splash.name = "Splash"
	splash.amount = int(700.0 * clampf(float(t.get("rain_scale", 1.0)), 0.3, 1.0))
	splash.lifetime = 0.35
	splash.preprocess = 0.3
	splash.local_coords = false
	splash.visibility_aabb = AABB(Vector3(-25, -2, -25), Vector3(50, 8, 50))
	splash.draw_pass_1 = splash_quad
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(20, 0.05, 20)
	spm.direction = Vector3(0, 1, 0)
	spm.spread = 35.0
	spm.initial_velocity_min = 0.8
	spm.initial_velocity_max = 2.6
	spm.gravity = Vector3(0, -12, 0)
	spm.scale_min = 0.4
	spm.scale_max = 1.1
	spm.color = Color(0.55, 0.7, 0.9, 0.45)
	splash.process_material = spm
	splash.position = Vector3(0, 0.06, 0)
	root.add_child(splash)

func update_rain(player_pos: Vector3) -> void:
	if rain:
		rain.position = Vector3(player_pos.x, player_pos.y + 11.0, player_pos.z)
	if splash:
		splash.position = Vector3(player_pos.x, 0.06, player_pos.z)

# ------------------------------------------------------------------ 工具

func _add_ramp(a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var mid := (a + b) * 0.5
	var d := b - a
	var length := d.length()
	var angle := atan2(d.y, Vector2(d.x, d.z).length())
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = mid
	body.rotation.z = angle
	root.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length, 0.5, width)
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, 0.5, width)
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)

func _inside_any(p: Vector3, pad: float) -> bool:
	for r in obstacles:
		if p.x > r.position.x - pad and p.x < r.end.x + pad and p.z > r.position.y - pad and p.z < r.end.y + pad:
			return true
	return false

func spawn_candidates() -> Array[Vector3]:
	return spawn_points

func pickup_candidates() -> Array[Vector3]:
	return pickups_spots
