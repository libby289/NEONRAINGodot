extends RefCounted
## 地图：雾港码头 FOG HARBOR
## 北侧双仓库 → 中部集装箱堆场（双龙门吊）→ 南侧泊位与货轮；西侧调度塔、东侧办公楼。
## 地面 y=0，岸线 z≈62，水面在岸墙之外。

const SHORE_Z := 62.0
const YARD_ROWS: Array = [-36.0, -25.0, -14.0, -3.0, 8.0, 19.0]

static func build(ctx) -> void:
	ctx.player_spawn = Vector3(0.0, 0.2, -62.0)
	ctx.player_yaw = PI
	ctx.menu_cam_pos = Vector3(32.0, 14.0, 44.0)
	ctx.menu_cam_target = Vector3(0.0, 8.0, 70.0)

	# 雾仍然浓，但保证 100m 外的仓库能读出轮廓（同步 theme，避免画质切换时被覆盖）
	if ctx.env != null:
		ctx.env.fog_density = 0.015
	ctx.theme["fog_density"] = 0.015

	_water(ctx)
	_ground_marks(ctx)
	_warehouses(ctx)
	_side_buildings(ctx)
	_crane_line(ctx)
	_container_yard(ctx)
	_fences(ctx)
	_quay(ctx)
	_ship(ctx)
	_yard_props(ctx)
	_lighting(ctx)
	_spawns(ctx)

# ------------------------------------------------------------------ 水面

static func _water(ctx) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(340.0, 170.0)
	pm.subdivide_width = 6
	pm.subdivide_depth = 4
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.012, 0.022, 0.036)
	m.metallic = 0.64
	m.roughness = 0.1
	m.metallic_specular = 0.9
	var nm: Texture2D = ctx.mats.tex("puddle_normal.png")
	if nm != null:
		m.normal_enabled = true
		m.normal_texture = nm
		m.normal_scale = 0.5
	m.uv1_scale = Vector3(30.0, 30.0, 30.0)
	m.uv1_triplanar = false
	mi.material_override = m
	mi.position = Vector3(0.0, 0.08, 148.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ctx.root.add_child(mi)

	# 岸墙外侧的深色水带，制造落差感
	ctx.kit.box(ctx.root, Vector3(180.0, 0.02, 2.6), Vector3(0.0, 0.09, 64.0),
		ctx.mats.plastic(Color(0.008, 0.011, 0.016)), false, 0.0, false)

# ------------------------------------------------------------------ 地面标线 / 油污

static func _ground_marks(ctx) -> void:
	var yellow: Material = ctx.mats.emissive(Color(0.95, 0.7, 0.12), 0.55)
	# 岸沿警示线
	ctx.kit.box(ctx.root, Vector3(172.0, 0.02, 0.34), Vector3(0.0, 0.014, 60.4), yellow, false, 0.0, false)
	# 集卡通道中线（堆场三条纵向车道）
	for lx in [-39.5, -9.5, 25.5]:
		var x: float = lx
		for i in 12:
			ctx.kit.box(ctx.root, Vector3(0.16, 0.015, 3.0), Vector3(x, 0.012, -42.0 + float(i) * 7.5),
				ctx.mats.unshaded(Color(0.5, 0.52, 0.55)), false, 0.0, false)
	# 油污
	var oil: Material = ctx.mats.plastic(Color(0.015, 0.016, 0.02))
	for op in [Vector3(-30, 0, -40), Vector3(6, 0, -6), Vector3(-12, 0, 30), Vector3(28, 0, 44), Vector3(-48, 0, 16)]:
		var p: Vector3 = op
		var s: float = 2.6 + fmod(float(absi(int(p.x))), 3.0)
		var mi: MeshInstance3D = ctx.kit.box(ctx.root, Vector3(s, 0.008, s * 0.7), p + Vector3(0, 0.006, 0), oil, false, 0.4, false)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 堆场黄色区域框
	for bz in [-42.0, 22.0]:
		var z: float = bz
		ctx.kit.box(ctx.root, Vector3(104.0, 0.014, 0.2), Vector3(-10.0, 0.011, z), yellow, false, 0.0, false)

# ------------------------------------------------------------------ 仓库

static func _warehouses(ctx) -> void:
	ctx.add_building(Rect2(-66, -78, 48, 28), 17.0, "warehouse", 701.0, true, false, -1)
	ctx.add_building(Rect2(8, -78, 50, 28), 18.0, "warehouse", 702.0, true, false, -1)

	var wall: Material = ctx.mats.concrete(Color(0.5, 0.51, 0.54))
	var dark: Material = ctx.mats.metal_dark()
	var door: Material = ctx.mats.metal(Color(0.3, 0.32, 0.34))
	var cold: Color = Color(0.72, 0.84, 1.0)

	# A 仓库装卸平台
	ctx.kit.box(ctx.root, Vector3(22.0, 1.15, 4.4), Vector3(-46.0, 0.575, -48.0), wall, true, 0.0, true)
	ctx.kit.box(ctx.root, Vector3(22.0, 0.12, 0.5), Vector3(-46.0, 1.18, -45.9), ctx.mats.metal_grey(), false, 0.0, false)
	# 平台台阶（南侧下到堆场）
	for i in 3:
		var sy := 0.955 - float(i) * 0.38
		ctx.kit.box(ctx.root, Vector3(3.4, 0.38, 0.6), Vector3(-34.0, sy, -45.55 + float(i) * 0.6),
			wall, true, 0.0, false)
	# 卷帘门（A 仓库三扇，落在平台面上）
	for i in 3:
		var dx: float = -54.0 + float(i) * 8.0
		ctx.kit.box(ctx.root, Vector3(5.2, 3.8, 0.14), Vector3(dx, 3.05, -49.92), door, false, 0.0, false)
		for k in 7:
			ctx.kit.box(ctx.root, Vector3(5.1, 0.06, 0.05), Vector3(dx, 1.35 + float(k) * 0.5, -49.84), dark, false, 0.0, false)
		ctx.kit.box(ctx.root, Vector3(5.6, 0.4, 0.3), Vector3(dx, 5.15, -49.9), dark, false, 0.0, false)
	# 雨棚
	var canopy: MeshInstance3D = ctx.kit.box(ctx.root, Vector3(23.0, 0.14, 2.6), Vector3(-46.0, 6.0, -48.4), dark, false, 0.0, true)
	canopy.rotation.x = -0.1
	for i in 4:
		ctx.kit.cyl(ctx.root, 0.09, 2.0, Vector3(-55.0 + float(i) * 6.0, 6.9, -47.4), dark, Vector3.ZERO, false, 6)

	# B 仓库卷帘门（落地）
	for i in 4:
		var bx: float = 15.0 + float(i) * 12.0
		ctx.kit.box(ctx.root, Vector3(4.6, 4.4, 0.14), Vector3(bx, 2.2, -49.92), door, false, 0.0, false)
		for k in 8:
			ctx.kit.box(ctx.root, Vector3(4.5, 0.06, 0.05), Vector3(bx, 0.5 + float(k) * 0.52, -49.84), dark, false, 0.0, false)
		ctx.kit.box(ctx.root, Vector3(5.0, 0.4, 0.3), Vector3(bx, 4.65, -49.9), dark, false, 0.0, false)
		ctx.kit.omni(Vector3(bx, 5.1, -47.6), cold, 2.2, 9.0, false)
	# A 仓库门口冷白灯
	for i in 3:
		ctx.kit.omni(Vector3(-54.0 + float(i) * 8.0, 5.4, -46.4), cold, 2.0, 8.5, false)
	# 墙面贴字
	ctx.kit.text_sign(Vector3(-46.0, 8.4, -49.7), Vector3(0, 0, 1), "A 仓  重货", Color(0.35, 0.85, 1.0), 90, 0.018)

	# 北门钢架门洞
	var gate: Material = ctx.mats.metal(Color(0.34, 0.36, 0.4))
	for sx in [-17.4, 7.4]:
		var gx: float = sx
		ctx.kit.box(ctx.root, Vector3(1.0, 9.6, 1.0), Vector3(gx, 4.8, -71.6), gate, true, 0.0, true)
		ctx.obstacles.append(Rect2(gx - 0.7, -72.3, 1.4, 1.4))
	ctx.kit.box(ctx.root, Vector3(26.4, 0.9, 1.1), Vector3(-5.0, 10.0, -71.6), gate, false, 0.0, true)
	ctx.kit.box(ctx.root, Vector3(26.4, 0.16, 0.3), Vector3(-5.0, 9.4, -71.1), ctx.mats.neon_material(Color(0.25, 0.8, 1.0), 2.6, 0.1), false, 0.0, false)
	ctx.kit.text_sign(Vector3(-5.0, 7.6, -70.9), Vector3(0, 0, 1), "第九码头", Color(0.3, 0.9, 1.0), 150, 0.014)

# ------------------------------------------------------------------ 调度塔 / 办公楼

static func _side_buildings(ctx) -> void:
	# 西侧调度塔
	ctx.add_building(Rect2(-74, -20, 20, 22), 13.5, "station", 711.0, true, false, -1)
	var warm: Material = ctx.mats.emissive(Color(1.0, 0.7, 0.38), 1.2)
	for i in 3:
		ctx.kit.box(ctx.root, Vector3(0.1, 1.0, 16.0), Vector3(-53.9, 4.6 + float(i) * 3.2, -9.0), warm, false, 0.0, false)
	ctx.kit.omni(Vector3(-51.6, 7.0, -9.0), Color(1.0, 0.68, 0.36), 2.6, 14.0, false)
	# 塔顶设备 + 天线
	ctx.kit.box(ctx.root, Vector3(7.0, 2.0, 7.0), Vector3(-64.0, 14.6, -9.0), ctx.mats.metal_grey(), false, 0.0, true)
	ctx.kit.cyl(ctx.root, 0.12, 7.0, Vector3(-64.0, 19.0, -9.0), ctx.mats.metal_dark(), Vector3.ZERO, false, 6)
	var beacon: MeshInstance3D = ctx.kit.sphere(Vector3(-64.0, 22.6, -9.0), 0.2, ctx.mats.neon_material(Color(1.0, 0.12, 0.08), 6.0, 0.9))
	ctx.spin_nodes.append({"node": beacon, "type": "pulse", "speed": 1.1, "phase": 0.0})
	ctx.kit.neon_sign_vertical(Vector3(-53.6, 8.6, 1.8), Vector3(1, 0, 0), "sign_vertical_2.png", Color(0.2, 0.85, 1.0), Vector2(1.2, 4.2), 2.0)

	# 东侧办公楼
	ctx.add_building(Rect2(56, -34, 22, 24), 12.0, "port", 712.0, true, false, -1)
	var warm2: Material = ctx.mats.emissive(Color(1.0, 0.66, 0.34), 1.1)
	for i in 3:
		ctx.kit.box(ctx.root, Vector3(0.1, 0.9, 15.0), Vector3(55.94, 3.4 + float(i) * 2.9, -22.0), warm2, false, 0.0, false)
	ctx.kit.omni(Vector3(54.2, 4.6, -22.0), Color(1.0, 0.62, 0.32), 2.0, 11.0, false)
	ctx.kit.box(ctx.root, Vector3(4.0, 0.35, 4.0), Vector3(67.0, 12.2, -22.0), ctx.mats.metal_dark(), false, 0.0, false)

	# 西岸维修车间
	ctx.add_building(Rect2(-78, 32, 18, 14), 7.0, "industrial", 713.0, false, false, -1)

# ------------------------------------------------------------------ 龙门吊 + 轨道

static func _crane_line(ctx) -> void:
	var rail_mat: Material = ctx.mats.metal(Color(0.5, 0.52, 0.56))
	var tie_mat: Material = ctx.mats.wood()
	var ballast: Material = ctx.mats.concrete_dark()
	for rz in [-30.5, -8.5]:
		var z: float = rz
		ctx.kit.box(ctx.root, Vector3(106.0, 0.45, 2.6), Vector3(-10.0, 0.06, z), ballast, false, 0.0, false)
		for i in 36:
			ctx.kit.box(ctx.root, Vector3(0.3, 0.12, 2.3), Vector3(-61.0 + float(i) * 2.9, 0.19, z), tie_mat, false, 0.0, false)
		for sz in [-0.62, 0.62]:
			ctx.kit.box(ctx.root, Vector3(106.0, 0.16, 0.16), Vector3(-10.0, 0.33, z + sz), rail_mat, false, 0.0, false)
	_crane(ctx, -18.0, 27.0)
	_crane(ctx, 16.0, 29.5)

static func _crane(ctx, cx: float, h: float) -> void:
	var m: Material = ctx.mats.metal(Color(0.5, 0.4, 0.18))
	var dark: Material = ctx.mats.metal_dark()
	var z0 := -30.5
	var z1 := -8.5
	var cz := (z0 + z1) * 0.5
	var span := z1 - z0
	# 四条支腿（碰撞）
	for sx in [-1.5, 1.5]:
		for zz in [z0, z1]:
			var x: float = cx + float(sx)
			var z: float = zz
			ctx.kit.box(ctx.root, Vector3(1.2, h, 1.2), Vector3(x, h * 0.5, z), m, true, 0.0, true)
			ctx.kit.box(ctx.root, Vector3(2.4, 0.55, 3.0), Vector3(x, 0.28, z), dark, false, 0.0, true)
			ctx.obstacles.append(Rect2(x - 1.0, z - 1.0, 2.0, 2.0))
	# 侧向横撑
	for yy in [7.0, 13.5, 20.0, 25.0]:
		var y: float = yy
		if y > h - 3.0:
			continue
		ctx.kit.box(ctx.root, Vector3(0.35, 0.35, span), Vector3(cx - 1.5, y, cz), m, false, 0.0, false)
		ctx.kit.box(ctx.root, Vector3(0.35, 0.35, span), Vector3(cx + 1.5, y, cz), m, false, 0.0, false)
	# 主梁
	ctx.kit.box(ctx.root, Vector3(1.6, 1.5, span + 2.4), Vector3(cx - 1.5, h + 0.75, cz), m, false, 0.0, true)
	ctx.kit.box(ctx.root, Vector3(1.6, 1.5, span + 2.4), Vector3(cx + 1.5, h + 0.75, cz), m, false, 0.0, true)
	# 端部横梁
	for ez in [z0 - 1.0, z1 + 1.0]:
		var ezf: float = ez
		ctx.kit.box(ctx.root, Vector3(4.2, 0.7, 0.7), Vector3(cx, h + 0.4, ezf), dark, false, 0.0, false)
	# 小车 + 司机室
	var ty := h + 1.5
	var tz := cz + 3.5
	ctx.kit.box(ctx.root, Vector3(4.0, 1.1, 2.6), Vector3(cx, ty, tz), dark, false, 0.0, true)
	ctx.kit.box(ctx.root, Vector3(1.8, 1.7, 1.8), Vector3(cx - 2.6, ty - 0.9, tz), ctx.mats.metal_grey(), false, 0.0, false)
	ctx.kit.box(ctx.root, Vector3(1.5, 0.7, 0.06), Vector3(cx - 2.6, ty - 0.5, tz + 0.92), ctx.mats.emissive(Color(0.8, 0.9, 1.0), 0.9), false, 0.0, false)
	# 吊索 + 吊具
	var spread_y := h * 0.42
	for sx2 in [-2.0, 2.0]:
		for sz2 in [-1.0, 1.0]:
			ctx.kit.box(ctx.root, Vector3(0.06, ty - spread_y, 0.06), Vector3(cx + float(sx2), (ty + spread_y) * 0.5, tz + float(sz2)),
				ctx.mats.rubber(), false, 0.0, false)
	ctx.kit.box(ctx.root, Vector3(6.6, 0.45, 2.8), Vector3(cx, spread_y, tz), m, false, 0.0, true)
	ctx.kit.box(ctx.root, Vector3(6.0, 0.2, 0.4), Vector3(cx, spread_y + 0.3, tz - 1.2), dark, false, 0.0, false)
	# 顶灯 + 航空障碍灯
	ctx.kit.spot(Vector3(cx, h + 2.2, tz + 2.0), Vector3(cx, 0.0, tz + 8.0),
		Color(1.0, 0.85, 0.62), 8.0, 48.0, 36.0, false)
	var bcn: MeshInstance3D = ctx.kit.sphere(Vector3(cx, h + 2.8, z0), 0.26, ctx.mats.neon_material(Color(1.0, 0.12, 0.08), 6.0, 0.9))
	ctx.spin_nodes.append({"node": bcn, "type": "pulse", "speed": 1.3, "phase": cx})

# ------------------------------------------------------------------ 集装箱堆场

static func _container_yard(ctx) -> void:
	var rows_x: Array = [
		[-46.0, -33.0, 19.0, 32.0],
		[-46.0, -7.0, 6.0, 32.0],
		[-33.0, -20.0, 6.0, 19.0, 32.0],
		[-46.0, -33.0, 19.0, 32.0],
		[-46.0, -7.0, 6.0, 19.0],
		[-33.0, -20.0, 6.0, 32.0],
	]
	var tints: Array = [
		Color(0.15, 0.25, 0.4),
		Color(0.13, 0.3, 0.24),
		Color(0.4, 0.17, 0.14),
		Color(0.42, 0.32, 0.1),
		Color(0.19, 0.27, 0.33),
	]
	var idx := 0
	for r in 6:
		var z: float = YARD_ROWS[r]
		var xs: Array = rows_x[r]
		for xv in xs:
			var x: float = xv
			var tint: Color = tints[idx % tints.size()]
			var rot := 0.0
			if idx % 7 == 3:
				rot = 0.03
			ctx.kit.container(Vector3(x, 0.0, z), rot, tint)
			ctx.obstacles.append(Rect2(x - 3.25, z - 1.65, 6.5, 3.3))
			idx += 1
	# 第二层堆叠
	var stacks: Array = [
		Vector2(-46.0, -36.0), Vector2(-33.0, -3.0), Vector2(6.0, -14.0),
		Vector2(19.0, 19.0), Vector2(-7.0, 8.0), Vector2(32.0, -25.0), Vector2(19.0, -36.0),
	]
	for si in stacks.size():
		var sp: Vector2 = stacks[si]
		ctx.kit.container(Vector3(sp.x, 2.6, sp.y), 0.0, tints[(si + 2) % tints.size()])
	# 堆场散货
	ctx.kit.crate(Vector3(-24.0, 0.0, -40.6), Vector3(1.6, 1.2, 1.5), 0.2)
	ctx.kit.crate(Vector3(-22.2, 0.0, -40.4), Vector3(1.1, 0.9, 1.1), -0.3)
	ctx.kit.crate(Vector3(37.0, 0.0, 4.0), Vector3(1.4, 1.3, 1.4), 0.5)
	ctx.kit.barrel(Vector3(-15.0, 0.0, -40.2))
	ctx.kit.barrel(Vector3(-14.0, 0.0, -39.6), Color(0.12, 0.28, 0.24))
	ctx.kit.barrel(Vector3(38.4, 0.0, -30.0), Color(0.36, 0.28, 0.1))
	_pallet(ctx, Vector3(-24.0, 0.0, -42.8), 0.1)
	_pallet(ctx, Vector3(37.0, 0.0, 6.0), 0.4)

static func _pallet(ctx, pos: Vector3, rot_y: float) -> void:
	var w: Material = ctx.mats.wood()
	ctx.kit.box(ctx.root, Vector3(1.2, 0.05, 1.0), pos + Vector3(0, 0.16, 0), w, false, rot_y, false)
	ctx.kit.box(ctx.root, Vector3(1.2, 0.05, 1.0), pos + Vector3(0, 0.24, 0), w, false, rot_y, false)
	for i in 3:
		ctx.kit.box(ctx.root, Vector3(1.2, 0.12, 0.12), pos + Vector3(0, 0.06, -0.42 + float(i) * 0.42), w, false, rot_y, false)

# ------------------------------------------------------------------ 围栏

static func _fences(ctx) -> void:
	_fence(ctx, Vector3(-80.0, 0, -82.0), Vector3(80.0, 0, -82.0), 2.9)
	_fence(ctx, Vector3(-80.0, 0, -82.0), Vector3(-80.0, 0, 58.0), 2.9)
	_fence(ctx, Vector3(80.0, 0, -82.0), Vector3(80.0, 0, 58.0), 2.9)

static func _fence(ctx, a: Vector3, b: Vector3, h: float) -> void:
	var dx := b.x - a.x
	var dz := b.z - a.z
	var length := sqrt(dx * dx + dz * dz)
	if length < 0.5:
		return
	var rot := atan2(-dz, dx)
	var mid := (a + b) * 0.5
	var post: Material = ctx.mats.metal_dark()
	var n := maxi(2, int(length / 5.0))
	for i in n + 1:
		var t := float(i) / float(n)
		var p := a.lerp(b, t)
		ctx.kit.box(ctx.root, Vector3(0.14, h, 0.14), p + Vector3(0, h * 0.5, 0), post, false, 0.0, false)
	for k in 6:
		var y := 0.3 + float(k) * (h - 0.45) / 5.0
		ctx.kit.box(ctx.root, Vector3(length, 0.045, 0.045), Vector3(mid.x, y, mid.z), post, k == 1, rot, false)
	ctx.kit.box(ctx.root, Vector3(length, 0.07, 0.07), Vector3(mid.x, h + 0.12, mid.z), ctx.mats.metal_grey(), false, rot, false)
	ctx.obstacles.append(Rect2(minf(a.x, b.x) - 0.3, minf(a.z, b.z) - 0.3, absf(dx) + 0.6, absf(dz) + 0.6))

# ------------------------------------------------------------------ 岸线

static func _quay(ctx) -> void:
	var concrete: Material = ctx.mats.concrete(Color(0.46, 0.47, 0.5))
	var dark: Material = ctx.mats.concrete_dark()
	# 岸墙
	ctx.kit.box(ctx.root, Vector3(176.0, 0.95, 1.5), Vector3(0.0, 0.475, 62.3), concrete, true, 0.0, true)
	ctx.kit.box(ctx.root, Vector3(176.0, 0.12, 1.9), Vector3(0.0, 0.99, 62.3), dark, false, 0.0, true)
	ctx.obstacles.append(Rect2(-88.0, 61.3, 176.0, 2.0))
	# 岸线不可翻越的隐形护栏（防止跳入水面后"踩水"）
	var guard := StaticBody3D.new()
	guard.collision_layer = 1
	guard.collision_mask = 0
	guard.position = Vector3(0.0, 2.0, 63.6)
	ctx.root.add_child(guard)
	var gcs := CollisionShape3D.new()
	var gbs := BoxShape3D.new()
	gbs.size = Vector3(178.0, 5.0, 0.6)
	gcs.shape = gbs
	guard.add_child(gcs)
	# 系缆桩
	for i in 13:
		var x := -72.0 + float(i) * 12.0
		ctx.kit.cyl(ctx.root, 0.3, 0.8, Vector3(x, 0.4, 60.8), ctx.mats.metal_dark(), Vector3.ZERO, true, 10)
		ctx.kit.cyl(ctx.root, 0.42, 0.16, Vector3(x, 0.86, 60.8), ctx.mats.metal(Color(0.4, 0.4, 0.42)), Vector3.ZERO, false, 10)
	# 轮胎护舷
	for i in 12:
		var fx := -66.0 + float(i) * 12.0
		var tm := TorusMesh.new()
		tm.inner_radius = 0.34
		tm.outer_radius = 0.62
		tm.rings = 12
		tm.ring_segments = 6
		var tmi := MeshInstance3D.new()
		tmi.mesh = tm
		tmi.material_override = ctx.mats.rubber()
		tmi.position = Vector3(fx, 0.5, 63.3)
		tmi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ctx.root.add_child(tmi)
		ctx.kit.cyl(ctx.root, 0.05, 1.1, Vector3(fx, 0.85, 63.3), ctx.mats.metal_dark(), Vector3.ZERO, false, 4)
	# 泛光灯塔
	_light_tower(ctx, Vector3(-52.0, 0.0, 34.0), Vector3(-12.0, 0.0, 2.0))
	_light_tower(ctx, Vector3(-62.0, 0.0, -46.0), Vector3(-12.0, 0.0, -26.0))
	_light_tower(ctx, Vector3(44.0, 0.0, -46.0), Vector3(14.0, 0.0, -24.0))
	_light_tower(ctx, Vector3(72.0, 0.0, 26.0), Vector3(20.0, 0.0, 10.0))
	# 码头路灯
	ctx.kit.street_lamp(Vector3(-44.0, 0.0, 57.0), 0.0, Color(1.0, 0.55, 0.25), false)
	ctx.kit.street_lamp(Vector3(4.0, 0.0, 57.0), 0.0, Color(1.0, 0.58, 0.28), false)
	ctx.kit.street_lamp(Vector3(48.0, 0.0, 57.0), 0.0, Color(1.0, 0.52, 0.24), false)
	# 警示牌（立柱安装）
	var post_m: Material = ctx.mats.metal_dark()
	for sx in [33.2, 38.8]:
		ctx.kit.cyl(ctx.root, 0.09, 3.0, Vector3(float(sx), 1.5, 58.6), post_m, Vector3.ZERO, false, 6)
	ctx.kit.text_sign(Vector3(36.0, 3.4, 58.55), Vector3(0, 0, -1), "重型机械  禁止入内", Color(1.0, 0.72, 0.1), 74, 0.014)
	ctx.kit.barricade(Vector3(-8.0, 0.0, 59.2), 0.0)
	ctx.kit.barricade(Vector3(20.0, 0.0, 59.2), 0.0)

static func _light_tower(ctx, pos: Vector3, aim: Vector3) -> void:
	var m: Material = ctx.mats.metal_dark()
	ctx.kit.cyl(ctx.root, 0.26, 18.0, pos + Vector3(0, 9.0, 0), m, Vector3.ZERO, true, 8)
	ctx.kit.cyl(ctx.root, 0.7, 0.3, pos + Vector3(0, 0.15, 0), ctx.mats.concrete_dark(), Vector3.ZERO, false, 10)
	var head := pos + Vector3(0, 18.0, 0)
	ctx.kit.box(ctx.root, Vector3(3.4, 0.24, 0.24), head, m, false, 0.0, false)
	ctx.kit.box(ctx.root, Vector3(0.24, 0.24, 1.8), head, m, false, 0.0, false)
	var lamp: Material = ctx.mats.emissive(Color(1.0, 0.86, 0.62), 9.0)
	for sx in [-1.2, 1.2]:
		ctx.kit.box(ctx.root, Vector3(0.9, 0.34, 0.55), head + Vector3(float(sx), -0.3, 0.0), m, false, 0.0, false)
		ctx.kit.box(ctx.root, Vector3(0.78, 0.06, 0.42), head + Vector3(float(sx), -0.48, 0.0), lamp, false, 0.0, false)
	ctx.kit.glow(ctx.root, head + Vector3(0, -0.5, 0), Color(1.0, 0.78, 0.45), 5.0, 1.2)
	ctx.kit.spot(head + Vector3(0, -0.6, 0), aim, Color(1.0, 0.62, 0.3), 12.0, 62.0, 42.0, false)
	ctx.obstacles.append(Rect2(pos.x - 0.7, pos.z - 0.7, 1.4, 1.4))

# ------------------------------------------------------------------ 货轮

static func _ship(ctx) -> void:
	var cx := 6.0
	var hz := 70.5
	var hull: Material = ctx.mats.metal(Color(0.19, 0.23, 0.28))
	var dark: Material = ctx.mats.metal_dark()
	var deck: Material = ctx.mats.metal(Color(0.24, 0.23, 0.2))
	var rust: Material = ctx.mats.rust()
	# 船体
	ctx.kit.box(ctx.root, Vector3(64.0, 6.8, 13.0), Vector3(cx, 3.4, hz), hull, false, 0.0, true)
	# 船首（两块斜置钢板收尖）
	for sz in [-1.0, 1.0]:
		var szf: float = sz
		ctx.kit.box(ctx.root, Vector3(10.0, 6.8, 7.0), Vector3(cx + 32.5, 3.4, hz + szf * 3.4),
			hull, false, szf * 0.42, true)
	# 舷侧锈带与水线
	ctx.kit.box(ctx.root, Vector3(62.0, 1.2, 0.12), Vector3(cx, 5.4, hz - 6.55), rust, false, 0.0, false)
	ctx.kit.box(ctx.root, Vector3(62.0, 1.2, 0.12), Vector3(cx, 5.4, hz + 6.55), rust, false, 0.0, false)
	ctx.kit.box(ctx.root, Vector3(63.0, 0.5, 13.1), Vector3(cx, 0.3, hz), ctx.mats.plastic(Color(0.06, 0.07, 0.08)), false, 0.0, false)
	# 甲板 + 舷墙
	ctx.kit.box(ctx.root, Vector3(65.0, 0.4, 13.4), Vector3(cx, 6.9, hz), deck, false, 0.0, true)
	ctx.kit.box(ctx.root, Vector3(7.0, 0.4, 7.0), Vector3(cx + 32.5, 6.9, hz), deck, false, 0.0, false)
	ctx.kit.box(ctx.root, Vector3(65.0, 1.0, 0.28), Vector3(cx, 7.6, hz - 6.6), hull, false, 0.0, false)
	ctx.kit.box(ctx.root, Vector3(65.0, 1.0, 0.28), Vector3(cx, 7.6, hz + 6.6), hull, false, 0.0, false)
	# 舱口盖
	for hx in [-4.0, 12.0, 28.0]:
		ctx.kit.box(ctx.root, Vector3(14.0, 0.55, 9.2), Vector3(float(hx), 7.35, hz), ctx.mats.metal_grey(), false, 0.0, false)
	# 甲板集装箱
	var tints: Array = [Color(0.16, 0.26, 0.4), Color(0.4, 0.17, 0.14), Color(0.14, 0.3, 0.24), Color(0.4, 0.32, 0.1)]
	var ci := 0
	for i in 6:
		var px := -2.0 + float(i) * 6.4
		for pz in [hz - 2.6, hz + 2.6]:
			var z: float = pz
			ctx.kit.box(ctx.root, Vector3(6.0, 2.5, 2.4), Vector3(px, 8.9, z), ctx.mats.container(tints[ci % tints.size()]), false, 0.0, true)
			ci += 1
	# 驾驶楼（船尾）
	ctx.kit.box(ctx.root, Vector3(12.0, 7.0, 11.0), Vector3(cx - 20.0, 10.6, hz), ctx.mats.metal(Color(0.55, 0.57, 0.6)), false, 0.0, true)
	ctx.kit.box(ctx.root, Vector3(12.6, 0.5, 11.6), Vector3(cx - 20.0, 14.35, hz), dark, false, 0.0, true)
	# 驾驶室窗（暖光）
	var warm: Material = ctx.mats.emissive(Color(1.0, 0.74, 0.42), 1.5)
	ctx.kit.box(ctx.root, Vector3(11.0, 1.2, 0.1), Vector3(cx - 20.0, 12.6, hz - 5.55), warm, false, 0.0, false)
	ctx.kit.box(ctx.root, Vector3(11.0, 1.2, 0.1), Vector3(cx - 20.0, 12.6, hz + 5.55), warm, false, 0.0, false)
	for i in 3:
		ctx.kit.box(ctx.root, Vector3(0.1, 1.2, 3.2), Vector3(cx - 20.05, 12.6, hz - 3.4 + float(i) * 3.4), warm, false, 0.0, false)
	# 烟囱
	ctx.kit.cyl(ctx.root, 1.7, 7.0, Vector3(cx - 23.5, 17.5, hz), ctx.mats.metal(Color(0.34, 0.13, 0.1)), Vector3.ZERO, false, 12)
	ctx.kit.cyl(ctx.root, 1.75, 1.2, Vector3(cx - 23.5, 21.0, hz), dark, Vector3.ZERO, false, 12)
	# 桅杆 + 航行灯
	ctx.kit.cyl(ctx.root, 0.14, 8.0, Vector3(cx - 14.0, 18.0, hz), dark, Vector3.ZERO, false, 6)
	ctx.kit.sphere(Vector3(cx - 14.0, 22.2, hz), 0.3, ctx.mats.neon_material(Color(1.0, 0.95, 0.8), 6.0, 0.4))
	ctx.kit.sphere(Vector3(cx + 30.0, 8.4, hz + 6.4), 0.26, ctx.mats.neon_material(Color(0.15, 1.0, 0.35), 6.0, 0.5))
	ctx.kit.sphere(Vector3(cx + 30.0, 8.4, hz - 6.4), 0.26, ctx.mats.neon_material(Color(1.0, 0.15, 0.12), 6.0, 0.5))
	ctx.kit.glow(ctx.root, Vector3(cx + 30.0, 8.4, hz + 6.4), Color(0.2, 1.0, 0.4), 2.4, 0.8)
	ctx.kit.glow(ctx.root, Vector3(cx + 30.0, 8.4, hz - 6.4), Color(1.0, 0.2, 0.15), 2.4, 0.8)
	# 舷窗（暖光小方点，远看能读出船体轮廓）
	for wi in 12:
		ctx.kit.box(ctx.root, Vector3(1.0, 0.45, 0.08), Vector3(cx - 28.0 + float(wi) * 5.0, 4.6, hz - 6.54),
			warm, false, 0.0, false)
	# 水线红漆
	ctx.kit.box(ctx.root, Vector3(63.0, 1.1, 13.1), Vector3(cx, 1.2, hz), ctx.mats.metal(Color(0.32, 0.09, 0.08)), false, 0.0, false)
	# 岸上探照灯打亮船体
	ctx.kit.spot(Vector3(30.0, 15.0, 56.0), Vector3(cx, 4.5, hz), Color(1.0, 0.72, 0.42), 8.0, 42.0, 40.0, false)
	# 船名
	ctx.kit.text_sign(Vector3(cx + 4.0, 4.2, hz - 6.62), Vector3(0, 0, -1), "FOG HARBOR", Color(0.85, 0.88, 0.92), 96, 0.023)
	# 舱面照明
	ctx.kit.omni(Vector3(cx - 6.0, 10.2, hz), Color(1.0, 0.7, 0.38), 4.6, 26.0, false)
	ctx.kit.omni(Vector3(cx + 22.0, 10.2, hz), Color(1.0, 0.7, 0.38), 3.6, 22.0, false)
	ctx.kit.omni(Vector3(cx - 20.0, 13.0, hz), Color(1.0, 0.8, 0.5), 2.4, 18.0, false)
	# 舷梯
	var gy0 := 6.95
	for i in 9:
		var t := float(i) / 8.0
		var gx := 9.0
		var gz := 60.6 + t * 3.9
		var gyy := 1.0 + t * (gy0 - 1.0)
		ctx.kit.box(ctx.root, Vector3(1.6, 0.12, 0.6), Vector3(gx, gyy, gz), ctx.mats.metal_grey(), false, 0.0, false)
	for sx in [-0.85, 0.85]:
		ctx.kit.cable(Vector3(9.0 + float(sx), 2.0, 60.4), Vector3(9.0 + float(sx), 8.4, 64.9), 0.05, 0.035)
	# 缆绳
	ctx.kit.cable(Vector3(cx + 30.0, 7.6, hz - 6.0), Vector3(48.0, 0.95, 60.8), 0.4, 0.05)
	ctx.kit.cable(Vector3(cx - 26.0, 7.6, hz - 6.0), Vector3(-36.0, 0.95, 60.8), 0.5, 0.05)
	# 远处雾中船灯
	ctx.kit.sphere(Vector3(-84.0, 6.0, 158.0), 0.7, ctx.mats.neon_material(Color(1.0, 0.82, 0.6), 5.0, 0.3))
	ctx.kit.glow(ctx.root, Vector3(-84.0, 6.0, 158.0), Color(1.0, 0.8, 0.55), 14.0, 0.35)
	ctx.kit.sphere(Vector3(96.0, 9.0, 176.0), 0.8, ctx.mats.neon_material(Color(0.75, 0.88, 1.0), 5.0, 0.3))
	ctx.kit.glow(ctx.root, Vector3(96.0, 9.0, 176.0), Color(0.7, 0.85, 1.0), 16.0, 0.3)

# ------------------------------------------------------------------ 堆场道具

static func _yard_props(ctx) -> void:
	_forklift(ctx, Vector3(-30.0, 0.0, -43.0), 0.35)
	_forklift(ctx, Vector3(22.0, 0.0, 24.0), -1.2)
	# 栈板与货堆
	_pallet(ctx, Vector3(-52.0, 1.15, -47.4), 0.0)
	_pallet(ctx, Vector3(-50.6, 1.15, -47.6), 0.08)
	ctx.kit.crate(Vector3(-52.0, 1.15, -47.4), Vector3(1.3, 1.1, 1.1), 0.05)
	ctx.kit.crate(Vector3(30.0, 0.0, 40.0), Vector3(1.5, 1.3, 1.4), 0.3)
	ctx.kit.crate(Vector3(31.6, 0.0, 40.4), Vector3(1.1, 1.0, 1.1), -0.2)
	ctx.kit.barrel(Vector3(-58.0, 0.0, 44.0))
	ctx.kit.barrel(Vector3(-57.0, 0.0, 44.8), Color(0.12, 0.26, 0.36))
	ctx.kit.barrel(Vector3(50.0, 0.0, 20.0), Color(0.34, 0.28, 0.1))
	ctx.kit.dumpster(Vector3(-12.0, 0.0, 45.0), 0.4)
	# 蒸汽
	ctx.kit.steam_vent(Vector3(-2.0, 0.0, -40.0), 1.2)
	ctx.kit.steam_vent(Vector3(18.0, 0.0, 2.5), 0.9)
	# 电缆 / 软管
	ctx.kit.cable(Vector3(-18.0, 6.0, -52.0), Vector3(-18.0, 1.0, -46.0), 0.2, 0.04)
	ctx.kit.cable(Vector3(16.0, 6.0, -52.0), Vector3(16.0, 1.0, -47.0), 0.2, 0.04)
	# 反光地面拖影
	ctx.kit.light_smear(Vector3(-46.0, 0.0, -45.0), Color(1.0, 0.66, 0.34), 4.0, 10.0, 0.0, 0.1)
	ctx.kit.light_smear(Vector3(20.0, 0.0, -45.0), Color(0.7, 0.84, 1.0), 3.0, 9.0, 0.0, 0.09)
	ctx.kit.light_smear(Vector3(-40.0, 0.0, 54.0), Color(1.0, 0.58, 0.28), 3.0, 12.0, 0.0, 0.1)

static func _forklift(ctx, pos: Vector3, rot: float) -> void:
	var body_m: Material = ctx.mats.metal(Color(0.6, 0.42, 0.1))
	var dark: Material = ctx.mats.metal_dark()
	var b := Basis(Vector3.UP, rot)
	ctx.kit.box(ctx.root, Vector3(1.5, 1.25, 2.2), pos + b * Vector3(0, 0.95, 0.0), body_m, true, rot, true)
	ctx.kit.box(ctx.root, Vector3(1.1, 0.8, 1.0), pos + b * Vector3(0, 1.95, -0.45), dark, false, rot, false)
	ctx.kit.box(ctx.root, Vector3(1.15, 2.6, 0.2), pos + b * Vector3(0, 1.5, 1.15), dark, false, rot, false)
	ctx.kit.box(ctx.root, Vector3(1.0, 0.12, 1.5), pos + b * Vector3(0, 0.18, 1.75), dark, false, rot, false)
	ctx.kit.box(ctx.root, Vector3(0.55, 0.3, 0.1), pos + b * Vector3(0, 2.5, 0.1), ctx.mats.emissive(Color(1.0, 0.78, 0.35), 1.4), false, rot, false)
	for sx in [-0.66, 0.66]:
		for sz in [-0.72, 0.72]:
			var p: Vector3 = pos + b * Vector3(float(sx), 0.38, float(sz))
			ctx.kit.cyl(ctx.root, 0.36, 0.22, p, ctx.mats.rubber(), Vector3(0, rot, PI * 0.5), false, 10)

# ------------------------------------------------------------------ 补光（集中处理，控制光源数）

static func _lighting(ctx) -> void:
	# 北门与仓库前的补光，避免出生点一片死黑
	ctx.kit.omni(Vector3(0.0, 11.0, -56.0), Color(1.0, 0.62, 0.32), 3.6, 34.0, false)
	ctx.kit.omni(Vector3(0.0, 10.0, -22.0), Color(1.0, 0.6, 0.3), 2.6, 30.0, false)
	# 堆场中央的暖色泛光（从灯塔方向溢出）
	ctx.kit.omni(Vector3(-10.0, 12.0, -18.0), Color(1.0, 0.6, 0.3), 2.2, 34.0, false)
	ctx.kit.omni(Vector3(-8.0, 10.0, 14.0), Color(1.0, 0.58, 0.28), 1.6, 28.0, false)
	# 冷色边缘补光（仓库与水面交界）
	ctx.kit.omni(Vector3(0.0, 9.0, 50.0), Color(0.4, 0.6, 0.9), 1.4, 30.0, false)
	# 地面光斑
	ctx.kit.light_pool(Vector3(-10.0, 0.0, -18.0), Color(1.0, 0.6, 0.3), 18.0, 0.1)
	ctx.kit.light_pool(Vector3(16.0, 0.0, -18.0), Color(1.0, 0.66, 0.36), 12.0, 0.09)
	ctx.kit.light_pool(Vector3(6.0, 0.0, 44.0), Color(1.0, 0.64, 0.34), 14.0, 0.08)

# ------------------------------------------------------------------ 刷点

static func _spawns(ctx) -> void:
	for p in [
		Vector3(-40.0, 0.2, -42.0), Vector3(34.0, 0.2, -44.0),
		Vector3(-30.0, 0.2, -19.5), Vector3(4.0, 0.2, -19.5),
		Vector3(30.0, 0.2, -8.5), Vector3(-46.0, 0.2, 2.5),
		Vector3(-2.0, 0.2, 2.5), Vector3(-46.0, 0.2, 13.5),
		Vector3(0.0, 0.2, 48.0),
		Vector3(-56.0, 0.2, 44.0), Vector3(-58.0, 0.2, 26.0),
	]:
		ctx.spawn_points.append(p)
	for p in [
		Vector3(-24.0, 0.2, -30.5), Vector3(24.0, 0.2, -30.5),
		Vector3(-24.0, 0.2, -8.5), Vector3(-40.0, 0.2, 13.5),
		Vector3(12.0, 0.2, 25.0), Vector3(-30.0, 0.2, 44.0),
		Vector3(30.0, 0.2, 52.0),
	]:
		ctx.pickups_spots.append(p)
