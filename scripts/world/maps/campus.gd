extends RefCounted
## 地图：雨夜校园 RAIN CAMPUS
## 一座雨夜中被封锁的中学：南门、中央广场、图书馆、东西教学楼、操场、宿舍区、食堂、体育馆。
## 坐标约定：-Z 为北，+Z 为南；所有几何挂在 ctx.root 上，静态网格由 WorldBatcher 自动合批。

static func build(ctx) -> void:
	ctx.player_spawn = Vector3(0, 0.2, 58)
	ctx.player_yaw = 0.0
	ctx.menu_cam_pos = Vector3(38, 13, 84)
	ctx.menu_cam_target = Vector3(-2, 6, -6)

	_build_buildings(ctx)
	_build_ground(ctx)
	_build_gate(ctx)
	_build_plaza(ctx)
	_build_sports(ctx)
	_build_details(ctx)
	_build_boundary(ctx)
	_build_spawns(ctx)

# ================================================================== 建筑

static func _build_buildings(ctx) -> void:
	# 图书馆（北侧，正面朝南）
	ctx.add_building(Rect2(-16, -68, 32, 20), 26.0, "campus", 201.0, true, false, -1)
	# 东西教学楼
	ctx.add_building(Rect2(-72, -64, 28, 30), 22.0, "campus", 202.0, true, false, -1)
	ctx.add_building(Rect2(44, -66, 28, 30), 20.0, "campus", 203.0, true, false, -1)
	# 体育馆（西侧，大跨度仓库感）
	ctx.add_building(Rect2(-76, -16, 28, 36), 15.0, "warehouse", 204.0, true, false, -1)
	# 宿舍群（西南双翼夹一条宿舍巷 + 东南一栋）
	ctx.add_building(Rect2(-74, 34, 12, 22), 22.0, "apartment", 205.0, true, false, -1)
	ctx.add_building(Rect2(-56, 34, 12, 22), 24.0, "apartment", 206.0, true, false, -1)
	ctx.add_building(Rect2(48, 32, 24, 20), 26.0, "apartment", 207.0, true, false, -1)
	# 食堂（东南，低层）
	ctx.add_building(Rect2(14, 42, 22, 16), 9.0, "campus", 208.0, true, false, -1)

	_library_front(ctx)
	_teaching_doors(ctx)
	_gym_doors(ctx)
	_cafeteria_front(ctx)
	_dorm_details(ctx)

static func _library_front(ctx) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	# 台阶 + 柱廊
	kit.box(root, Vector3(24.0, 0.15, 2.4), Vector3(0, 0.075, -44.3), mats.tile(), false, 0.0, false)
	for i in 6:
		var x: float = -12.0 + float(i) * 4.8
		kit.cyl(root, 0.32, 7.0, Vector3(x, 3.5, -45.6), mats.concrete(Color(0.6, 0.58, 0.54)), Vector3.ZERO, true, 12)
	kit.box(root, Vector3(26.4, 0.42, 3.6), Vector3(0, 7.2, -46.6), mats.concrete_dark(), false, 0.0, true)
	kit.box(root, Vector3(26.6, 0.12, 3.8), Vector3(0, 7.45, -46.6), mats.metal_dark(), false, 0.0, false)
	# 玻璃门 + 门内冷光
	kit.box(root, Vector3(7.4, 4.2, 0.12), Vector3(0, 2.1, -47.82), mats.emissive(Color(0.55, 0.72, 0.85), 0.7), false, 0.0, false)
	kit.box(root, Vector3(0.18, 4.2, 0.18), Vector3(0, 2.1, -47.76), mats.metal_dark(), false, 0.0, false)
	# 门廊下射灯与光斑
	kit.omni(Vector3(0, 6.2, -44.6), Color(1.0, 0.72, 0.45), 1.8, 11.0, false)
	kit.light_pool(Vector3(0, 0.06, -43.6), Color(1.0, 0.7, 0.4), 10.0, 0.1)
	# 正面招牌
	kit.text_sign(Vector3(0, 9.4, -47.6), Vector3(0, 0, 1), "图书馆", Color(1.0, 0.78, 0.42), 190, 0.013)

static func _teaching_doors(ctx) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	# 西教学楼东门（面向广场）
	kit.box(root, Vector3(6.0, 0.3, 2.8), Vector3(-41.4, 4.2, -50.0), mats.concrete_dark(), false, 0.0, true)
	for z in [-51.3, -48.7]:
		kit.cyl(root, 0.14, 4.05, Vector3(-42.6, 2.02, z), mats.metal_grey(), Vector3.ZERO, true, 8)
	kit.box(root, Vector3(0.1, 3.2, 3.4), Vector3(-43.85, 1.6, -50.0), mats.emissive(Color(1.0, 0.62, 0.32), 0.8), false, 0.0, false)
	kit.text_sign(Vector3(-43.6, 6.6, -50.0), Vector3(1, 0, 0), "教学楼", Color(0.55, 0.85, 1.0), 150, 0.012)
	# 东教学楼西门
	kit.box(root, Vector3(6.0, 0.3, 2.8), Vector3(42.4, 4.2, -51.0), mats.concrete_dark(), false, 0.0, true)
	for z in [-52.3, -49.7]:
		kit.cyl(root, 0.14, 4.05, Vector3(43.6, 2.02, z), mats.metal_grey(), Vector3.ZERO, true, 8)
	kit.box(root, Vector3(0.1, 3.2, 3.4), Vector3(43.85, 1.6, -51.0), mats.emissive(Color(0.6, 0.78, 1.0), 0.7), false, 0.0, false)
	kit.text_sign(Vector3(43.6, 6.4, -51.0), Vector3(-1, 0, 0), "实验楼", Color(0.55, 0.9, 1.0), 150, 0.012)

static func _gym_doors(ctx) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	var door_mat: Material = mats.metal(Color(0.3, 0.32, 0.34))
	for z in [-10.0, -2.0, 6.0]:
		kit.box(root, Vector3(0.16, 5.0, 4.2), Vector3(-47.86, 2.5, z), door_mat, false, 0.0, false)
		for k in 4:
			kit.box(root, Vector3(0.06, 0.06, 4.0), Vector3(-47.76, 0.8 + float(k) * 1.2, z), mats.metal_dark(), false, 0.0, false)
	kit.box(root, Vector3(1.8, 0.28, 20.0), Vector3(-47.0, 5.6, -2.0), mats.metal_dark(), false, 0.0, true)
	kit.box(root, Vector3(0.12, 1.3, 26.0), Vector3(-47.9, 10.3, -2.0), mats.emissive(Color(0.55, 0.8, 1.0), 0.55), false, 0.0, false)
	kit.text_sign(Vector3(-47.4, 7.6, -2.0), Vector3(1, 0, 0), "体育馆", Color(0.5, 0.9, 1.0), 170, 0.013)

static func _cafeteria_front(ctx) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	# 南北两侧暖光窗口
	for i in 5:
		var x: float = 17.0 + float(i) * 4.0
		kit.box(root, Vector3(2.6, 1.8, 0.08), Vector3(x, 2.7, 41.94), mats.emissive(Color(1.0, 0.62, 0.3), 1.5), false, 0.0, false)
		kit.box(root, Vector3(2.6, 1.8, 0.08), Vector3(x, 2.7, 58.06), mats.emissive(Color(1.0, 0.6, 0.28), 1.3), false, 0.0, false)
	# 北面雨棚
	var aw: MeshInstance3D = kit.box(root, Vector3(19.0, 0.1, 1.8), Vector3(25.0, 4.1, 41.0), mats.plastic(Color(0.28, 0.08, 0.1)), false, 0.0, true)
	aw.rotation.x = 0.1
	kit.omni(Vector3(25.0, 3.8, 39.4), Color(1.0, 0.62, 0.3), 1.5, 7.0, false)
	# 南面招牌（朝大门）
	kit.text_sign(Vector3(25.0, 6.4, 58.1), Vector3(0, 0, 1), "食 堂", Color(1.0, 0.72, 0.36), 170, 0.013)

static func _dorm_details(ctx) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	# 宿舍巷两侧空调外机 + 支架
	for p in [Vector3(-61.8, 4.6, 40.0), Vector3(-61.8, 8.4, 48.0), Vector3(-61.8, 5.6, 52.0)]:
		var v: Vector3 = p
		kit.ac_unit(v, PI * 0.5, false)
		kit.box(root, Vector3(0.5, 0.1, 0.5), v + Vector3(-0.15, 0.0, 0), mats.metal_dark(), false, 0.0, false)
	for p in [Vector3(-56.2, 5.2, 38.0), Vector3(-56.2, 9.2, 46.0), Vector3(-56.2, 7.0, 51.0)]:
		var v2: Vector3 = p
		kit.ac_unit(v2, -PI * 0.5, false)
		kit.box(root, Vector3(0.5, 0.1, 0.5), v2 + Vector3(0.15, 0.0, 0), mats.metal_dark(), false, 0.0, false)
	# 东南宿舍西面空调
	for p in [Vector3(47.55, 5.2, 40.0), Vector3(47.55, 9.2, 47.0)]:
		var v4: Vector3 = p
		kit.ac_unit(v4, -PI * 0.5, false)
		kit.box(root, Vector3(0.5, 0.1, 0.5), v4 + Vector3(0.15, 0.0, 0), mats.metal_dark(), false, 0.0, false)
	# 外墙立管
	kit.pipe_v(Vector3(-61.7, 0, 35.4), 16.0, 0.1)
	kit.pipe_v(Vector3(-56.3, 0, 54.6), 18.0, 0.1)
	kit.pipe_v(Vector3(47.7, 0, 50.6), 16.0, 0.1)
	# 宿舍巷晾衣绳（横跨 6m 巷道）
	kit.cable(Vector3(-62.0, 8.0, 46.0), Vector3(-56.0, 7.7, 46.0), 0.5, 0.02)
	var clothes := [Vector3(-60.6, 7.5, 46.0), Vector3(-59.1, 7.4, 46.0), Vector3(-57.6, 7.5, 46.0)]
	var tints := [Color(0.42, 0.4, 0.36), Color(0.24, 0.3, 0.36), Color(0.4, 0.34, 0.3)]
	for i in clothes.size():
		var v3: Vector3 = clothes[i]
		kit.box(root, Vector3(1.0, 1.1, 0.04), v3, mats.plastic(tints[i]), false, 0.0, false)

# ================================================================== 地面铺装

static func _build_ground(ctx) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	# 中央广场湿滑铺装
	kit.box(root, Vector3(60.0, 0.06, 60.0), Vector3(-2.0, 0.03, -6.0), mats.wet_tile(), false, 0.0, false)
	# 南门主路
	kit.box(root, Vector3(22.0, 0.05, 37.0), Vector3(0.0, 0.03, 41.5), mats.tile(), false, 0.0, false)
	# 图书馆前路
	kit.box(root, Vector3(22.0, 0.05, 12.0), Vector3(0.0, 0.03, -41.0), mats.tile(), false, 0.0, false)
	# 广场 -> 操场
	kit.box(root, Vector3(9.0, 0.05, 66.0), Vector3(30.5, 0.03, -3.0), mats.concrete(Color(0.5, 0.51, 0.53)), false, 0.0, false)
	# 西侧环路
	kit.box(root, Vector3(8.0, 0.05, 48.0), Vector3(-36.0, 0.03, 2.0), mats.concrete(Color(0.48, 0.49, 0.51)), false, 0.0, false)
	# 宿舍区横路
	kit.box(root, Vector3(60.0, 0.05, 8.0), Vector3(-34.0, 0.03, 26.0), mats.concrete(Color(0.48, 0.49, 0.51)), false, 0.0, false)
	# 教学楼门前路
	kit.box(root, Vector3(14.0, 0.05, 6.0), Vector3(-37.0, 0.03, -50.0), mats.concrete(Color(0.46, 0.47, 0.49)), false, 0.0, false)
	# 食堂前路（广场东侧向南）
	kit.box(root, Vector3(8.0, 0.05, 22.0), Vector3(9.0, 0.03, 35.0), mats.concrete(Color(0.46, 0.47, 0.49)), false, 0.0, false)

# ================================================================== 南门

static func _build_gate(ctx) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	# 门柱
	for sx in [-1.0, 1.0]:
		var x: float = sx * 7.5
		kit.box(root, Vector3(1.5, 4.8, 1.5), Vector3(x, 2.4, 61.0), mats.concrete(Color(0.55, 0.54, 0.5)), true)
		kit.box(root, Vector3(1.9, 0.28, 1.9), Vector3(x, 4.94, 61.0), mats.concrete_dark(), false, 0.0, true)
		kit.box(root, Vector3(0.5, 0.5, 0.5), Vector3(x, 5.35, 61.0), mats.emissive(Color(1.0, 0.7, 0.35), 2.2), false, 0.0, false)
		kit.glow(root, Vector3(x, 5.35, 61.0), Color(1.0, 0.68, 0.32), 2.0, 0.8)
	# 门楣
	kit.box(root, Vector3(16.6, 0.6, 1.0), Vector3(0, 4.85, 61.0), mats.metal_dark(), false, 0.0, true)
	kit.box(root, Vector3(16.8, 0.1, 1.2), Vector3(0, 5.12, 61.0), mats.metal_grey(), false, 0.0, false)
	# 校名（门楣上方，双面各一块，避免背面被背板遮挡）
	for sx in [-2.2, 2.2]:
		kit.box(root, Vector3(0.1, 0.6, 0.1), Vector3(sx, 5.45, 61.0), mats.metal_dark(), false, 0.0, false)
	kit.text_sign(Vector3(0, 7.0, 61.15), Vector3(0, 0, 1), "第九中学", Color(1.0, 0.78, 0.42), 170, 0.011)
	kit.text_sign(Vector3(0, 7.0, 60.85), Vector3(0, 0, -1), "第九中学", Color(1.0, 0.78, 0.42), 170, 0.011)
	# 门扇（关闭，两扇对开）
	for sx in [-1.0, 1.0]:
		var h := Node3D.new()
		h.position = Vector3(sx * 3.35, 0.0, 61.0)
		root.add_child(h)
		kit.box(h, Vector3(6.6, 1.95, 0.12), Vector3(0, 1.0, 0), mats.metal(Color(0.26, 0.3, 0.34)), true)
		for k in 4:
			var bx: float = -2.4 + float(k) * 1.6
			kit.box(h, Vector3(0.08, 1.8, 0.02), Vector3(bx, 1.0, 0.071), mats.metal_dark(), false, 0.0, false)
			kit.box(h, Vector3(0.08, 1.8, 0.02), Vector3(bx, 1.0, -0.071), mats.metal_dark(), false, 0.0, false)
		for k in 2:
			kit.box(h, Vector3(6.5, 0.07, 0.02), Vector3(0, 0.58 + float(k) * 0.82, 0.071), mats.metal_dark(), false, 0.0, false)
	# 门卫室
	var gp := Vector3(-12.0, 0, 58.4)
	kit.box(root, Vector3(3.6, 3.2, 3.4), gp + Vector3(0, 1.6, 0), mats.concrete(Color(0.5, 0.48, 0.44)), true)
	kit.box(root, Vector3(4.2, 0.25, 4.0), gp + Vector3(0, 3.32, 0), mats.metal_dark(), false, 0.0, true)
	kit.box(root, Vector3(0.06, 1.3, 2.2), gp + Vector3(1.82, 1.95, 0), mats.emissive(Color(1.0, 0.7, 0.4), 1.4), false, 0.0, false)
	kit.box(root, Vector3(0.8, 2.0, 0.06), gp + Vector3(0, 1.0, 1.72), mats.metal(Color(0.22, 0.24, 0.26)), false, 0.0, false)
	kit.box(root, Vector3(0.3, 0.06, 0.3), gp + Vector3(0, 3.0, 1.25), mats.emissive(Color(1.0, 0.75, 0.4), 3.0), false, 0.0, false)
	kit.ac_unit(gp + Vector3(-2.0, 2.0, 0.4), PI * 0.5, false)
	# 校门围栏（南北向横贯，中心留门）
	_fence_run(ctx, Vector3(-79.0, 0, 61.0), Vector3(-7.5, 0, 61.0))
	_fence_run(ctx, Vector3(7.5, 0, 61.0), Vector3(79.0, 0, 61.0))
	# 门口积水反光
	kit.light_smear(Vector3(0, 0.075, 54.0), Color(1.0, 0.68, 0.34), 5.0, 16.0, 0.0, 0.13)
	# 障碍登记
	ctx.obstacles.append(Rect2(-14.0, 56.6, 4.0, 3.8))
	ctx.obstacles.append(Rect2(-8.4, 60.2, 1.8, 1.8))
	ctx.obstacles.append(Rect2(6.6, 60.2, 1.8, 1.8))

static func _fence_run(ctx, a: Vector3, b: Vector3) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	var d: Vector3 = b - a
	var run: float = d.length()
	if run < 0.5:
		return
	var dir: Vector3 = d / run
	var mid: Vector3 = (a + b) * 0.5
	var rot: float = atan2(dir.x, dir.z)
	# 基座（碰撞收口）
	kit.box(root, Vector3(0.5, 0.45, run), Vector3(mid.x, 0.225, mid.z), mats.concrete_dark(), true, rot, false)
	# 上下横杆
	kit.box(root, Vector3(0.06, 0.06, run), Vector3(mid.x, 1.35, mid.z), mats.metal_dark(), false, rot, false)
	kit.box(root, Vector3(0.06, 0.06, run), Vector3(mid.x, 1.85, mid.z), mats.metal_dark(), false, rot, false)
	kit.box(root, Vector3(0.06, 0.06, run), Vector3(mid.x, 0.62, mid.z), mats.metal_dark(), false, rot, false)
	# 立柱
	var count: int = int(run / 5.5) + 1
	for i in range(0, count + 1):
		var t: float = minf(float(i) * 5.5, run)
		var p: Vector3 = a + dir * t
		kit.box(root, Vector3(0.1, 1.5, 0.1), Vector3(p.x, 1.2, p.z), mats.metal_dark(), false, rot, false)

# ================================================================== 中央广场

static func _build_plaza(ctx) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root

	# 喷泉
	kit.cyl(root, 5.0, 0.7, Vector3(-4, 0.35, -12), mats.concrete_dark(), Vector3.ZERO, true, 24)
	kit.cyl(root, 5.15, 0.12, Vector3(-4, 0.72, -12), mats.tile(), Vector3.ZERO, false, 24)
	kit.cyl(root, 4.6, 0.05, Vector3(-4, 0.62, -12), mats.unshaded(Color(0.05, 0.16, 0.2)), Vector3.ZERO, false, 24)
	kit.cyl(root, 1.1, 1.7, Vector3(-4, 0.85, -12), mats.metal_grey(), Vector3.ZERO, false, 12)
	kit.cyl(root, 2.1, 0.22, Vector3(-4, 1.85, -12), mats.concrete(Color(0.5, 0.52, 0.55)), Vector3.ZERO, false, 20)
	kit.cyl(root, 0.35, 1.5, Vector3(-4, 2.6, -12), mats.metal_grey(), Vector3.ZERO, false, 8)
	kit.sphere(Vector3(-4, 3.4, -12), 0.35, mats.unshaded(Color(0.35, 0.6, 0.65)))
	kit.steam_vent(Vector3(-4, 0.66, -12), 1.3)
	kit.omni(Vector3(-4, 2.3, -12), Color(0.4, 0.75, 0.85), 1.6, 10.0, false)
	kit.glow(root, Vector3(-4, 0.8, -12), Color(0.3, 0.7, 0.85), 4.0, 0.25)
	ctx.obstacles.append(Rect2(-9.3, -17.3, 10.6, 10.6))

	# 旗杆
	kit.box(root, Vector3(2.0, 0.4, 2.0), Vector3(4, 0.2, 8), mats.concrete_dark(), true)
	kit.cyl(root, 0.09, 11.0, Vector3(4, 5.9, 8), mats.metal_grey(), Vector3.ZERO, true, 8)
	kit.sphere(Vector3(4, 11.5, 8), 0.14, mats.emissive(Color(1.0, 0.85, 0.5), 2.0))
	kit.box(root, Vector3(2.4, 1.5, 0.04), Vector3(5.25, 10.2, 8), mats.plastic(Color(0.55, 0.08, 0.1)), false, 0.0, false)
	kit.spot(Vector3(4, 0.5, 13.5), Vector3(4, 10.5, 8), Color(1.0, 0.92, 0.75), 6.0, 20.0, 22.0, false)
	ctx.obstacles.append(Rect2(3.0, 7.0, 2.0, 2.0))

	# 长椅
	_bench(ctx, Vector3(-15, 0, -12), PI * 0.5)
	_bench(ctx, Vector3(7, 0, -12), -PI * 0.5)
	_bench(ctx, Vector3(-4, 0, -2), PI)
	_bench(ctx, Vector3(-4, 0, -22), 0.0)

	# 公告栏（面向广场东）
	var nb := Node3D.new()
	nb.position = Vector3(-29.6, 0, -4.0)
	nb.rotation.y = PI * 0.5
	root.add_child(nb)
	kit.box(nb, Vector3(4.8, 2.0, 0.12), Vector3(0, 1.6, 0), mats.plastic(Color(0.12, 0.1, 0.08)), true)
	for sx in [-2.2, 2.2]:
		kit.box(nb, Vector3(0.1, 2.7, 0.1), Vector3(sx, 1.35, 0), mats.metal_dark(), false, 0.0, false)
	kit.box(nb, Vector3(5.2, 0.12, 0.5), Vector3(0, 2.75, 0.1), mats.metal_dark(), false, 0.0, true)
	kit.box(nb, Vector3(4.8, 0.05, 0.06), Vector3(0, 2.62, 0.14), mats.emissive(Color(0.9, 0.85, 0.7), 0.8), false, 0.0, false)
	_poster(ctx, Vector3(-29.52, 1.65, -5.4), Vector3(1, 0, 0), "poster_1.png", Vector2(1.3, 0.95), 0.9)
	_poster(ctx, Vector3(-29.52, 1.65, -4.0), Vector3(1, 0, 0), "poster_2.png", Vector2(1.3, 0.95), 0.9)
	_poster(ctx, Vector3(-29.52, 1.65, -2.6), Vector3(1, 0, 0), "poster_3.png", Vector2(1.1, 0.85), 0.9)
	ctx.obstacles.append(Rect2(-30.0, -6.6, 0.9, 5.2))

	# 自行车棚
	var shed := Vector3(-21.0, 0, 16.0)
	for sx in [-5.6, 5.6]:
		for sz in [-3.4, 3.4]:
			kit.cyl(root, 0.18, 2.9, shed + Vector3(sx, 1.45, sz), mats.metal_grey(), Vector3.ZERO, true, 8)
	kit.box(root, Vector3(12.4, 0.14, 8.2), shed + Vector3(0, 3.0, 0), mats.metal_dark(), false, 0.0, true)
	kit.box(root, Vector3(12.6, 0.05, 8.4), shed + Vector3(0, 3.09, 0), mats.metal_grey(), false, 0.0, false)
	kit.box(root, Vector3(12.0, 1.6, 0.12), shed + Vector3(0, 1.3, -3.9), mats.plastic(Color(0.16, 0.2, 0.18)), false, 0.0, true)
	kit.box(root, Vector3(0.25, 0.05, 6.0), shed + Vector3(0, 2.85, 0), mats.emissive(Color(0.8, 0.9, 0.95), 1.2), false, 0.0, false)
	kit.glow(root, shed + Vector3(0, 2.55, 0), Color(0.75, 0.85, 0.9), 4.0, 0.22)
	for i in 3:
		_bike(ctx, shed + Vector3(-3.4 + float(i) * 3.4, 0.0, 0.4), PI * 0.5)
	ctx.obstacles.append(Rect2(-27.2, 11.8, 12.4, 8.4))

	# 自动售货机
	kit.vending(Vector3(24.0, 0, 6.0), -PI * 0.5, Color(0.25, 0.85, 0.95))
	kit.vending(Vector3(24.0, 0, 10.0), -PI * 0.5, Color(0.95, 0.45, 0.2))

	# 广场花池与矮桩
	kit.planter(Vector3(-24.0, 0, -28.0), 1.7)
	kit.planter(Vector3(20.0, 0, -30.0), 1.7)
	kit.planter(Vector3(26.0, 0, 2.0), 1.6)
	for i in 7:
		var x: float = -26.0 + float(i) * 8.0
		kit.bollard(Vector3(x, 0, 23.0), Color(0.3, 0.85, 1.0) if i % 2 == 0 else Color(1.0, 0.45, 0.25))

	# 广场路灯（铺装高于默认光斑，额外补可见光晕）
	kit.street_lamp(Vector3(-29.0, 0, -24.0), -PI * 0.5, Color(1.0, 0.72, 0.4), false)
	kit.street_lamp(Vector3(25.0, 0, -24.0), PI * 0.5, Color(1.0, 0.72, 0.4), false)
	kit.street_lamp(Vector3(-29.0, 0, 18.0), -PI * 0.5, Color(1.0, 0.7, 0.38), false)
	kit.street_lamp(Vector3(25.0, 0, 18.0), PI * 0.5, Color(1.0, 0.7, 0.38), false)
	kit.light_pool(Vector3(-27.3, 0.06, -24.0), Color(1.0, 0.7, 0.4), 8.0, 0.1)
	kit.light_pool(Vector3(23.3, 0.06, -24.0), Color(1.0, 0.7, 0.4), 8.0, 0.1)
	kit.light_pool(Vector3(-27.3, 0.06, 18.0), Color(1.0, 0.7, 0.4), 8.0, 0.1)
	kit.light_pool(Vector3(23.3, 0.06, 18.0), Color(1.0, 0.7, 0.4), 8.0, 0.1)

	# 主路横幅（校园广播）
	kit.cyl(root, 0.14, 6.0, Vector3(-9.0, 3.0, 42.0), mats.metal_grey(), Vector3.ZERO, true, 8)
	kit.cyl(root, 0.14, 6.0, Vector3(9.0, 3.0, 42.0), mats.metal_grey(), Vector3.ZERO, true, 8)
	kit.box(root, Vector3(18.4, 0.08, 0.08), Vector3(0, 5.85, 42.0), mats.metal_dark(), false, 0.0, false)
	for sx in [-4.3, 4.3]:
		kit.box(root, Vector3(0.03, 0.35, 0.03), Vector3(sx, 5.98, 42.0), mats.metal_dark(), false, 0.0, false)
	kit.text_sign(Vector3(0, 4.75, 42.0), Vector3(0, 0, 1), "晚自习结束　请勿逗留", Color(1.0, 0.55, 0.25), 88, 0.012)

	# 主路行道树（西侧）与路灯（东侧）
	for p in [Vector3(-11, 0, 24), Vector3(-11, 0, 32), Vector3(-11, 0, 40), Vector3(-11, 0, 48)]:
		var v: Vector3 = p
		_tree(ctx, v, 1.0, true)
	kit.street_lamp(Vector3(12.0, 0, 28.0), PI * 0.5, Color(1.0, 0.7, 0.38), false)
	kit.street_lamp(Vector3(12.0, 0, 42.0), PI * 0.5, Color(1.0, 0.7, 0.38), false)
	kit.street_lamp(Vector3(12.0, 0, 56.0), PI * 0.5, Color(1.0, 0.68, 0.36), false)

	# 图书馆前路灯
	kit.street_lamp(Vector3(-14.0, 0, -43.0), -PI * 0.5, Color(0.95, 0.78, 0.5), false)
	kit.street_lamp(Vector3(14.0, 0, -43.0), PI * 0.5, Color(0.95, 0.78, 0.5), false)

	# 体育馆前路灯
	kit.street_lamp(Vector3(-44.0, 0, -12.0), -PI * 0.5, Color(0.9, 0.78, 0.55), false)
	kit.street_lamp(Vector3(-44.0, 0, 10.0), -PI * 0.5, Color(0.9, 0.78, 0.55), false)

	# 宿舍巷路灯（巷道南北两端，灯臂朝巷内）
	kit.street_lamp(Vector3(-59.0, 0, 32.0), PI, Color(1.0, 0.65, 0.32), false)
	kit.street_lamp(Vector3(-59.0, 0, 58.0), 0.0, Color(1.0, 0.65, 0.32), false)

	# 校外门口路灯
	kit.street_lamp(Vector3(-16.0, 0, 67.0), 0.0, Color(1.0, 0.66, 0.34), false)
	kit.street_lamp(Vector3(16.0, 0, 67.0), 0.0, Color(1.0, 0.66, 0.34), false)

# ================================================================== 操场

static func _build_sports(ctx) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	var cx: float = 53.0
	var cz: float = -3.0
	var s_half: float = 10.0
	var radius: float = 15.0
	var half_band: float = 3.0
	var grass_mat: Material = mats.plastic(Color(0.07, 0.15, 0.085))

	# 草坪（内场矩形 + 两端半圆；矩形略高于圆盘，避免共面闪烁）
	kit.box(root, Vector3(24.0, 0.032, 24.0), Vector3(cx, 0.016, cz), grass_mat, false, 0.0, false)
	kit.cyl(root, 12.0, 0.028, Vector3(cx, 0.014, cz - s_half), grass_mat, Vector3.ZERO, false, 40)
	kit.cyl(root, 12.0, 0.028, Vector3(cx, 0.014, cz + s_half), grass_mat, Vector3.ZERO, false, 40)

	# 跑道面
	_track_band(ctx, cx, cz, s_half, radius, half_band * 2.0, 0.021, 0.036, mats.plastic(Color(0.24, 0.055, 0.06)), 16)
	# 白线（含内外缘共 4 道）
	var line: Material = mats.unshaded(Color(0.62, 0.66, 0.7))
	for lr in [12.0, 14.0, 16.0, 18.0]:
		_track_band(ctx, cx, cz, s_half, float(lr), 0.09, 0.043, 0.012, line, 16)

	# 足球场中线 / 中圈 / 球门线
	kit.box(root, Vector3(24.0, 0.012, 0.12), Vector3(cx, 0.033, cz), line, false, 0.0, false)
	for i in 12:
		var a: float = float(i) * TAU / 12.0
		kit.box(root, Vector3(0.1, 0.012, 1.62), Vector3(cx + cos(a) * 3.0, 0.033, cz + sin(a) * 3.0), line, false, -a, false)
	kit.box(root, Vector3(24.0, 0.012, 0.12), Vector3(cx, 0.033, cz - s_half + 2.0), line, false, 0.0, false)
	kit.box(root, Vector3(24.0, 0.012, 0.12), Vector3(cx, 0.033, cz + s_half - 2.0), line, false, 0.0, false)

	# 球门
	_goal(ctx, cx, cz - s_half + 2.0, -1.0)
	_goal(ctx, cx, cz + s_half - 2.0, 1.0)

	# 东侧看台
	for i in 3:
		var tx: float = 72.7 + float(i) * 1.8
		var th: float = 0.7 * float(i + 1)
		kit.box(root, Vector3(1.8, th, 28.0), Vector3(tx, th * 0.5, -2.0), mats.concrete(Color(0.4, 0.41, 0.45)), true, 0.0, true)
		kit.box(root, Vector3(1.72, 0.08, 27.6), Vector3(tx, th + 0.04, -2.0), mats.plastic(Color(0.1, 0.2, 0.28)), false, 0.0, false)
	kit.box(root, Vector3(0.06, 0.7, 28.0), Vector3(77.4, 2.45, -2.0), mats.metal_dark(), false, 0.0, false)
	for i in range(0, 7):
		kit.box(root, Vector3(0.08, 0.7, 0.08), Vector3(77.4, 2.45, -16.0 + float(i) * 4.6), mats.metal_dark(), false, 0.0, false)
	ctx.obstacles.append(Rect2(71.4, -16.2, 6.6, 28.4))

	# 四角高杆灯
	_mast(ctx, Vector3(32.0, 0, -35.0))
	_mast(ctx, Vector3(75.0, 0, -35.0))
	_mast(ctx, Vector3(32.0, 0, 27.0))
	_mast(ctx, Vector3(75.0, 0, 27.0))

	# 场边长椅
	_bench(ctx, Vector3(31.5, 0, 14.0), PI * 0.5)
	_bench(ctx, Vector3(31.5, 0, -22.0), PI * 0.5)

static func _track_band(ctx, cx: float, cz: float, s_half: float, radius: float, band: float,
		y: float, h: float, mat: Material, segs: int = 10) -> void:
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	# 两条直道
	kit.box(root, Vector3(band, h, s_half * 2.0), Vector3(cx + radius, y, cz), mat, false, 0.0, false)
	kit.box(root, Vector3(band, h, s_half * 2.0), Vector3(cx - radius, y, cz), mat, false, 0.0, false)
	# 两端半圆（分段短盒）
	for side in [-1.0, 1.0]:
		for i in range(0, segs):
			var a: float = (float(i) + 0.5) * PI / float(segs)
			var px: float = cx + cos(a) * radius
			var pz: float = cz + side * (s_half + sin(a) * radius)
			var chord: float = 2.0 * radius * sin(PI / (2.0 * float(segs))) * 1.12
			var rot: float = -a if side > 0.0 else (a + PI)
			# 弯道比直道高 6mm，避免接缝处共面闪烁
			kit.box(root, Vector3(band, h, chord), Vector3(px, y + 0.006, pz), mat, false, rot, false)

static func _goal(ctx, x: float, z: float, facing: float) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	var post: Material = mats.metal(Color(0.72, 0.76, 0.8))
	for sx in [-3.0, 3.0]:
		kit.cyl(root, 0.09, 2.1, Vector3(x + sx, 1.05, z), post, Vector3.ZERO, false, 8)
	kit.box(root, Vector3(6.2, 0.1, 0.1), Vector3(x, 2.1, z), post, false, 0.0, false)
	var bz: float = z + facing * 1.5
	kit.box(root, Vector3(6.2, 0.06, 0.06), Vector3(x, 2.08, bz), post, false, 0.0, false)
	kit.box(root, Vector3(6.2, 0.06, 0.06), Vector3(x, 0.1, bz), post, false, 0.0, false)
	for sx in [-3.0, 3.0]:
		kit.box(root, Vector3(0.06, 0.06, 1.52), Vector3(x + sx, 2.06, z + facing * 0.75), post, false, 0.0, false)

static func _mast(ctx, pos: Vector3) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	kit.cyl(root, 0.24, 13.0, pos + Vector3(0, 6.5, 0), mats.metal_dark(), Vector3.ZERO, true, 10)
	kit.box(root, Vector3(2.9, 0.16, 0.2), pos + Vector3(0, 12.5, 0), mats.metal_dark(), false, 0.0, false)
	for sx in [-1.0, 1.0]:
		kit.box(root, Vector3(0.75, 0.3, 0.55), pos + Vector3(sx * 1.15, 12.3, 0), mats.emissive(Color(0.8, 0.9, 1.0), 4.0), false, 0.0, false)
		kit.glow(root, pos + Vector3(sx * 1.15, 12.1, 0), Color(0.75, 0.88, 1.0), 2.6, 1.0)
	kit.omni(pos + Vector3(0, 12.0, 0), Color(0.8, 0.9, 1.0), 3.6, 34.0, false)
	kit.light_pool(pos, Color(0.7, 0.82, 1.0), 22.0, 0.07)

# ================================================================== 细节道具

static func _build_details(ctx) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root

	# 垃圾桶
	_bin(ctx, Vector3(10, 0, 16))
	_bin(ctx, Vector3(-14, 0, 4))
	_bin(ctx, Vector3(-24, 0, 21))
	_bin(ctx, Vector3(6, 0, -30))

	# 自行车（教学楼 / 食堂 / 宿舍巷）
	for p in [Vector3(-37, 0, -46.0), Vector3(-37, 0, -48.2), Vector3(-37, 0, -50.4)]:
		var v: Vector3 = p
		_bike(ctx, v, 0.0)
	for p in [Vector3(12.0, 0, 45.0), Vector3(12.0, 0, 46.3), Vector3(12.0, 0, 47.6)]:
		var v2: Vector3 = p
		_bike(ctx, v2, 0.0)

	# 广播喇叭
	for p in [Vector3(13.0, 0, 20.0), Vector3(-13.0, 0, 20.0)]:
		var v3: Vector3 = p
		kit.cyl(root, 0.09, 4.6, v3 + Vector3(0, 2.3, 0), mats.metal_grey(), Vector3.ZERO, true, 8)
		kit.cyl(root, 0.3, 0.7, v3 + Vector3(0, 4.6, 0), mats.metal(Color(0.4, 0.4, 0.42)), Vector3(PI * 0.5, 0.0, 0.0), false, 10)
		kit.sphere(v3 + Vector3(0, 4.2, 0), 0.07, mats.emissive(Color(1.0, 0.15, 0.1), 3.0))

	# 井盖冒汽
	kit.steam_vent(Vector3(-8.0, 0, 56.5), 0.9)
	kit.steam_vent(Vector3(-58.5, 0, 44.0), 0.8)

	# 宿舍巷杂物
	kit.dumpster(Vector3(-59.0, 0, 35.6), 0.0)
	kit.crate(Vector3(-59.0, 0, 37.7), Vector3(1.2, 1.0, 1.2), 0.3)
	kit.trash(Vector3(-57.0, 0, 53.0))
	_bike(ctx, Vector3(-60.6, 0, 50.2), PI * 0.5)
	_bike(ctx, Vector3(-60.6, 0, 52.0), PI * 0.5)

	# 地面垃圾
	kit.trash(Vector3(2.0, 0, 50.0))
	kit.trash(Vector3(-20.0, 0, 30.0))
	kit.trash(Vector3(33.0, 0, -14.0))

	# 墙面涂鸦
	_poster(ctx, Vector3(-47.84, 8.4, 9.0), Vector3(1, 0, 0), "graffiti_1.png", Vector2(5.0, 3.0), 0.9)
	_poster(ctx, Vector3(-43.84, 7.4, -40.0), Vector3(1, 0, 0), "graffiti_1.png", Vector2(4.0, 2.4), 0.8)

	# 积水反光
	kit.light_smear(Vector3(0.0, 0.075, 52.0), Color(1.0, 0.66, 0.32), 4.0, 14.0, 0.0, 0.12)
	kit.light_smear(Vector3(25.0, 0.03, 36.0), Color(1.0, 0.6, 0.28), 3.0, 9.0, 0.0, 0.1)
	kit.light_smear(Vector3(30.0, 0.075, 4.0), Color(0.75, 0.85, 1.0), 3.0, 10.0, 0.0, 0.08)

# ================================================================== 外围

static func _build_boundary(ctx) -> void:
	# 外围绿篱
	_hedge_run(ctx, Vector2(-78.0, -79.0), Vector2(78.0, -79.0))
	_hedge_run(ctx, Vector2(-79.0, -78.0), Vector2(-79.0, 62.0))
	_hedge_run(ctx, Vector2(79.0, -78.0), Vector2(79.0, 62.0))
	_hedge_run(ctx, Vector2(-78.0, 79.0), Vector2(-13.0, 79.0))
	_hedge_run(ctx, Vector2(13.0, 79.0), Vector2(78.0, 79.0))
	# 校内绿篱与树
	_hedge_run(ctx, Vector2(-30.0, -43.2), Vector2(-18.0, -43.2), 0.85)
	_hedge_run(ctx, Vector2(18.0, -43.2), Vector2(30.0, -43.2), 0.85)
	_hedge_run(ctx, Vector2(-42.5, -62.0), Vector2(-42.5, -52.0), 0.9)
	_hedge_run(ctx, Vector2(-42.5, -48.0), Vector2(-42.5, -38.0), 0.9)
	_hedge_run(ctx, Vector2(20.0, 22.0), Vector2(27.0, 22.0), 0.8)

	for p in [Vector3(-24, 0, -24), Vector3(20, 0, -26), Vector3(24, 0, -14),
			Vector3(-24, 0, -45), Vector3(24, 0, -45),
			Vector3(-60, 0, -26), Vector3(-70, 0, -26),
			Vector3(28, 0, -38), Vector3(76, 0, -30), Vector3(38, 0, -38)]:
		var v: Vector3 = p
		_tree(ctx, v, 1.05, true)

	# 外围树（无树池，仅作剪影）
	for x in [-70.0, -48.0, -26.0, 26.0, 48.0, 70.0]:
		_tree(ctx, Vector3(x, 0, -84), 1.25, false)
	for z in [-56.0, -24.0, 8.0, 40.0]:
		_tree(ctx, Vector3(-84, 0, z), 1.15, false)
		_tree(ctx, Vector3(84, 0, z), 1.15, false)
	_tree(ctx, Vector3(-60, 0, 84), 1.2, false)
	_tree(ctx, Vector3(60, 0, 84), 1.2, false)
	_tree(ctx, Vector3(-27, 0, 70), 1.05, false)
	_tree(ctx, Vector3(27, 0, 70), 1.05, false)

# ================================================================== 刷点

static func _build_spawns(ctx) -> void:
	var spawns := [Vector3(0, 0.2, 30), Vector3(-18, 0.2, 2), Vector3(12, 0.2, -6),
			Vector3(30, 0.2, -31), Vector3(38, 0.2, 31), Vector3(-38, 0.2, -28),
			Vector3(-52, 0.2, 26), Vector3(-59.5, 0.2, 54), Vector3(10, 0.2, 50),
			Vector3(53, 0.2, -3)]
	for p in spawns:
		var v: Vector3 = p
		ctx.spawn_points.append(v)
	var pickups := [Vector3(0, 0.2, 12), Vector3(-22, 0.2, 6), Vector3(20, 0.2, -14),
			Vector3(58, 0.2, -8), Vector3(-40, 0.2, 44), Vector3(25, 0.2, -40),
			Vector3(69, 0.2, 20), Vector3(-18, 0.2, 57)]
	for p in pickups:
		var v2: Vector3 = p
		ctx.pickups_spots.append(v2)

# ================================================================== 小工具

static func _bench(ctx, pos: Vector3, rot_y: float) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rot_y
	root.add_child(h)
	kit.box(h, Vector3(2.4, 0.12, 0.6), Vector3(0, 0.46, 0), mats.wood(), true)
	kit.box(h, Vector3(2.4, 0.52, 0.1), Vector3(0, 0.76, -0.27), mats.wood(), false)
	for x in [-1.0, 1.0]:
		kit.box(h, Vector3(0.1, 0.45, 0.5), Vector3(x, 0.22, 0), mats.metal_dark(), false)

static func _bike(ctx, pos: Vector3, rot_y: float) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rot_y
	root.add_child(h)
	for x in [-0.62, 0.62]:
		kit.cyl(h, 0.34, 0.06, Vector3(x, 0.34, 0), mats.rubber(), Vector3(PI * 0.5, 0, 0), false, 14)
	var frame: MeshInstance3D = kit.box(h, Vector3(1.1, 0.05, 0.05), Vector3(0, 0.62, 0), mats.metal_dark(), false, 0.0, false)
	frame.rotation.z = 0.22
	kit.box(h, Vector3(0.05, 0.52, 0.05), Vector3(-0.35, 0.62, 0), mats.metal(Color(0.4, 0.42, 0.46)), false, 0.0, false)
	kit.box(h, Vector3(0.5, 0.05, 0.05), Vector3(0.5, 0.95, 0), mats.metal_dark(), false, 0.0, false)
	kit.box(h, Vector3(0.28, 0.06, 0.16), Vector3(-0.35, 0.95, 0), mats.rubber(), false, 0.0, false)

static func _bin(ctx, pos: Vector3) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	kit.cyl(root, 0.32, 0.9, pos + Vector3(0, 0.45, 0), mats.metal(Color(0.18, 0.3, 0.22)), Vector3.ZERO, true, 12)
	kit.cyl(root, 0.34, 0.06, pos + Vector3(0, 0.92, 0), mats.metal_dark(), Vector3.ZERO, false, 12)

static func _poster(ctx, pos: Vector3, normal: Vector3, tex_name: String, size: Vector2, energy: float = 0.7) -> void:
	var mats: MatLib = ctx.mats
	var root: Node3D = ctx.root
	var n: Vector3 = normal.normalized()
	var right: Vector3 = Vector3.UP.cross(n).normalized()
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(right, Vector3.UP, n), pos)
	root.add_child(holder)
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = mats.sign_material(tex_name, Color.WHITE, energy)
	mi.position = Vector3(0, 0, 0.02)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)

static func _hedge_run(ctx, a: Vector2, b: Vector2, height: float = 1.05) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	var rng: RandomNumberGenerator = kit.rng
	var d: Vector2 = b - a
	var total: float = d.length()
	if total < 0.5:
		return
	var dir: Vector2 = d / total
	var seg: float = 12.0
	var count: int = int(ceil(total / seg))
	var step: float = total / float(count)
	var rot: float = atan2(-dir.y, dir.x)
	for i in range(0, count):
		var p: Vector2 = a + dir * (step * (float(i) + 0.5))
		var h: float = height * rng.randf_range(0.9, 1.12)
		var green := Color(0.045, 0.085, 0.05) if i % 2 == 0 else Color(0.06, 0.11, 0.065)
		kit.box(root, Vector3(step + 0.4, h, 1.3), Vector3(p.x, h * 0.5, p.y), mats.plastic(green), true, rot, false)

static func _tree(ctx, pos: Vector3, s: float = 1.0, with_pit: bool = true) -> void:
	var mats: MatLib = ctx.mats
	var kit: PropKit = ctx.kit
	var root: Node3D = ctx.root
	var rng: RandomNumberGenerator = kit.rng
	var base_y: float = (0.52 * s) if with_pit else 0.0
	if with_pit:
		kit.box(root, Vector3(1.6 * s, 0.5, 1.6 * s), pos + Vector3(0, 0.25, 0), mats.concrete_dark(), true, 0.0, false)
		kit.box(root, Vector3(1.34 * s, 0.06, 1.34 * s), pos + Vector3(0, 0.52, 0), mats.plastic(Color(0.045, 0.035, 0.03)), false, 0.0, false)
	var trunk_h: float = 2.6 * s
	kit.cyl(root, 0.17 * s, trunk_h, pos + Vector3(0, base_y + trunk_h * 0.5, 0), mats.wood(), Vector3(0, 0, rng.randf_range(-0.05, 0.05)), false, 7)
	var leaf_a: Material = mats.plastic(Color(0.05, 0.105, 0.065))
	var leaf_b: Material = mats.plastic(Color(0.075, 0.14, 0.085))
	var c1: Vector3 = pos + Vector3(0, base_y + trunk_h + 1.0 * s, 0)
	kit.sphere(c1, 1.55 * s, leaf_a, root)
	kit.sphere(c1 + Vector3(0.5 * s, 0.85 * s, 0.25 * s), 1.05 * s, leaf_b, root)
	kit.sphere(c1 + Vector3(-0.45 * s, 0.7 * s, -0.3 * s), 0.9 * s, leaf_b, root)
