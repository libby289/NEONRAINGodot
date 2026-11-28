extends RefCounted
## 地图：隔离病院 QUARANTINE WARD
## 北：主住院楼（红十字 + 屋顶直升机坪）｜西：急诊翼（救护车位）
## 东：门诊楼（玻璃幕墙）｜南：停车场｜东南：隔离区（铁丝网 + 军用帐篷）
## 主色：冷白荧光 + 红色应急灯 + 湿沥青，不做全图洋红。

const COOL := Color(0.75, 0.90, 1.00)
const COOL_DIM := Color(0.52, 0.74, 0.88)
const RED := Color(1.00, 0.13, 0.11)
const WARM := Color(1.00, 0.60, 0.28)
const YEL := Color(0.95, 0.78, 0.12)

static func build(ctx) -> void:
	# ---- 玩家与菜单机位 ----
	ctx.player_spawn = Vector3(0, 0.2, 60)
	ctx.player_yaw = 0.0
	ctx.menu_cam_pos = Vector3(36, 15, 62)
	ctx.menu_cam_target = Vector3(0, 13, -6)

	_ground(ctx)
	_buildings(ctx)
	_main_tower(ctx)
	_emergency_wing(ctx)
	_outpatient(ctx)
	_parking(ctx)
	_isolation(ctx)
	_back_of_house(ctx)
	_details(ctx)
	_bounds(ctx)
	_points(ctx)

# ================================================================== 地面

static func _ground(ctx) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats

	var asphalt: Material = mats.asphalt()
	var apron: Material = mats.concrete(Color(0.50, 0.53, 0.57))

	# 停车场沥青
	kit.box(root, Vector3(84, 0.04, 40), Vector3(0, 0.02, 47), asphalt, false, 0, false)
	# 前庭铺装（湿瓷砖）
	kit.box(root, Vector3(76, 0.03, 56), Vector3(0, 0.015, 0), mats.wet_tile(), false, 0, false)
	# 急诊前场 / 后勤院
	kit.box(root, Vector3(36, 0.06, 24), Vector3(-53, 0.03, 13), apron, false, 0, false)
	kit.box(root, Vector3(30, 0.05, 22), Vector3(-56, 0.025, 34), apron, false, 0, false)

	# 黄色导引线：停车场 → 主楼入口（虚线）
	var guide: Material = mats.emissive(YEL, 0.55)
	var i := 0
	while true:
		var z := 56.0 - float(i) * 2.5
		if z < -22.0:
			break
		kit.box(root, Vector3(0.24, 0.012, 1.5), Vector3(0, 0.04, z), guide, false, 0, false)
		i += 1

	# 停车位白线（两排）
	var line: Material = mats.unshaded(Color(0.86, 0.88, 0.90))
	for row in 2:
		var z0: float = 31.0 + float(row) * 10.0
		for k in 24:
			var x := -38.0 + float(k) * 3.0
			kit.box(root, Vector3(0.10, 0.012, 4.6), Vector3(x, 0.045, z0 + 2.3), line, false, 0, false)

	# 斑马线：主楼正门前
	for k in 8:
		kit.box(root, Vector3(0.55, 0.012, 3.2), Vector3(-7.7 + float(k) * 2.2, 0.045, -21.5), line, false, 0, false)

	# 急诊绿色通道地表漆
	var er_lane: Material = mats.unshaded(Color(0.55, 0.10, 0.10))
	kit.box(root, Vector3(1.4, 0.012, 26), Vector3(-63, 0.045, 12), er_lane, false, 0, false)
	kit.box(root, Vector3(1.4, 0.012, 26), Vector3(-43, 0.045, 12), er_lane, false, 0, false)

	# 排水沟格栅
	var grate: Material = mats.metal_dark()
	for p in [Vector3(-20, 0, 24), Vector3(18, 0, 24), Vector3(-25, 0, -14), Vector3(26, 0, -14)]:
		kit.box(root, Vector3(2.4, 0.06, 0.5), p + Vector3(0, 0.05, 0), grate, false, 0, false)
		for k in 6:
			kit.box(root, Vector3(0.08, 0.02, 0.42), p + Vector3(-1.0 + float(k) * 0.4, 0.09, 0), mats.metal_grey(), false, 0, false)

# ================================================================== 建筑体量

static func _buildings(ctx) -> void:
	# 主住院楼（北，正面朝南）
	ctx.add_building(Rect2(-34, -72, 68, 38), 36.0, "hospital", 201.0, false, false, -1)
	# 急诊翼（西）
	ctx.add_building(Rect2(-70, -36, 34, 38), 16.0, "hospital", 202.0, true, false, -1)
	# 门诊楼（东）
	ctx.add_building(Rect2(38, -34, 32, 38), 19.0, "hospital", 203.0, true, false, -1)
	# 放射科 / 影像中心（东北，围合后巷）
	ctx.add_building(Rect2(40, -72, 30, 22), 14.0, "hospital", 204.0, true, false, -1)
	# 锅炉 / 洗衣房（西北）
	ctx.add_building(Rect2(-70, -72, 34, 20), 12.0, "industrial", 205.0, true, false, -1)
	# 后勤楼（西南角）
	ctx.add_building(Rect2(-70, 52, 28, 20), 11.0, "industrial", 206.0, true, false, -1)
	# 太平间 / 污物处理（东南，隔离区隔壁）
	ctx.add_building(Rect2(44, 54, 26, 18), 13.0, "hospital", 207.0, true, false, -1)

# ================================================================== 主住院楼

static func _main_tower(ctx) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats

	# ---- 入口玻璃幕墙 + 自动门 ----
	var glass: Material = mats.emissive(COOL, 1.55)
	kit.box(root, Vector3(26, 8.8, 0.16), Vector3(0, 4.4, -33.88), glass, false, 0, false)
	# 竖向窗棂
	for k in 7:
		var x := -13.0 + float(k) * 4.33
		kit.box(root, Vector3(0.16, 8.8, 0.30), Vector3(x, 4.4, -33.78), mats.metal_dark(), false, 0, false)
	# 上下框
	kit.box(root, Vector3(26.4, 0.35, 0.34), Vector3(0, 8.9, -33.8), mats.metal_dark(), false, 0, false)
	kit.box(root, Vector3(26.4, 0.6, 0.34), Vector3(0, 0.3, -33.8), mats.metal_dark(), false, 0, false)
	# 自动门（两扇，中间留缝）
	var door: Material = mats.emissive(Color(0.72, 0.92, 1.0), 2.1)
	kit.box(root, Vector3(2.3, 3.1, 0.12), Vector3(-2.5, 1.55, -33.72), door, false, 0, false)
	kit.box(root, Vector3(2.3, 3.1, 0.12), Vector3(2.5, 1.55, -33.72), door, false, 0, false)
	kit.box(root, Vector3(1.9, 3.1, 0.20), Vector3(0, 1.55, -33.80), mats.emissive(Color(0.82, 0.95, 1.0), 2.6), false, 0, false)
	for x in [-3.7, 3.7]:
		kit.box(root, Vector3(0.12, 3.2, 0.26), Vector3(x, 1.6, -33.70), mats.metal_grey(), false, 0, false)

	# ---- 入口雨棚 ----
	kit.box(root, Vector3(32, 0.42, 8.4), Vector3(0, 6.9, -29.4), mats.metal_grey(), false, 0, true)
	kit.box(root, Vector3(31.0, 0.1, 0.34), Vector3(0, 6.62, -25.4), mats.emissive(COOL, 2.0), false, 0, false)
	# 故障闪烁的荧光灯管
	var flick: Material = mats.neon_material(Color(0.75, 0.92, 1.0), 2.6, 1.0)
	kit.box(root, Vector3(9.0, 0.12, 0.18), Vector3(7.0, 6.6, -28.0), flick, false, 0, false)
	kit.box(root, Vector3(7.0, 0.12, 0.18), Vector3(-9.0, 6.6, -27.0), mats.emissive(Color(0.8, 0.94, 1.0), 2.2), false, 0, false)
	for x in [-14.0, -5.0, 5.0, 14.0]:
		kit.cyl(root, 0.30, 6.9, Vector3(x, 3.45, -25.9), mats.metal_dark(), Vector3.ZERO, true, 12)
	# 雨棚滴水（细柱 + 湿雾）
	for x in [-12.0, -4.0, 4.0, 12.0]:
		kit.cyl(root, 0.04, 0.55, Vector3(x, 6.3, -25.35), mats.metal_grey(), Vector3.ZERO, false, 6)
	kit.steam_vent(Vector3(-11.0, 0, -24.2), 0.8)

	# ---- 巨大红色发光十字（正立面）----
	var cross: Material = mats.emissive(RED, 3.8)
	kit.box(root, Vector3(9.6, 2.9, 0.6), Vector3(0, 22.0, -33.62), cross, false, 0, false)
	kit.box(root, Vector3(2.9, 9.6, 0.42), Vector3(0, 22.0, -33.70), cross, false, 0, false)
	kit.glow(root, Vector3(0, 22.0, -32.9), RED, 16.0, 0.7)
	# 十字背板
	kit.box(root, Vector3(11.0, 11.0, 0.25), Vector3(0, 22.0, -33.95), mats.plastic(Color(0.05, 0.06, 0.07)), false, 0, true)

	# ---- 「第九医院」霓虹招牌 ----
	kit.text_sign(Vector3(0, 30.6, -33.9), Vector3(0, 0, 1), "第九医院", RED, 150, 0.015)

	# ---- 屋顶直升机坪 ----
	var hp := Vector3(0, 36.42, -53.0)
	kit.cyl(root, 10.0, 0.16, hp, mats.metal_dark(), Vector3.ZERO, false, 40)
	var deck: Material = mats.metal(Color(0.20, 0.21, 0.22))
	kit.cyl(root, 9.4, 0.05, hp + Vector3(0, 0.1, 0), deck, Vector3.ZERO, false, 40)
	var white_em: Material = mats.emissive(Color(0.92, 0.96, 1.0), 1.9)
	# 内圈
	for k in 16:
		var a := float(k) * TAU / 16.0
		kit.box(root, Vector3(0.24, 0.05, 2.4), hp + Vector3(cos(a) * 7.0, 0.14, sin(a) * 7.0), white_em, false, -a, false)
	# H
	kit.box(root, Vector3(1.2, 6.2, 0.06), hp + Vector3(-2.1, 0.15, 0), white_em, false, 0, false)
	kit.box(root, Vector3(1.2, 6.2, 0.06), hp + Vector3(2.1, 0.15, 0), white_em, false, 0, false)
	kit.box(root, Vector3(4.8, 1.2, 0.06), hp + Vector3(0, 0.15, 0), white_em, false, 0, false)
	# 周边红色边界灯
	var beacon: Material = mats.emissive(RED, 4.2)
	for k in 12:
		var a2 := float(k) * TAU / 12.0
		kit.box(root, Vector3(0.55, 0.14, 0.55), hp + Vector3(cos(a2) * 9.5, 0.14, sin(a2) * 9.5), beacon, false, 0, false)
	# 立面 H 标识（仰视可见）
	var hwall: Material = mats.emissive(Color(0.92, 0.96, 1.0), 2.2)
	kit.box(root, Vector3(1.0, 4.6, 0.3), Vector3(22.4, 33.2, -33.62), hwall, false, 0, false)
	kit.box(root, Vector3(1.0, 4.6, 0.3), Vector3(25.6, 33.2, -33.62), hwall, false, 0, false)
	kit.box(root, Vector3(4.2, 1.0, 0.3), Vector3(24.0, 33.2, -33.62), hwall, false, 0, false)
	# 屋顶设备间 + 天线
	kit.box(root, Vector3(5.0, 3.0, 4.0), Vector3(-22, 37.5, -64), mats.concrete_dark(), false, 0, true)
	kit.box(root, Vector3(1.2, 2.2, 0.12), Vector3(-22, 36.9, -61.98), mats.metal_grey(), false, 0, false)
	for x in [26.0, -28.0]:
		kit.cyl(root, 0.09, 7.0, Vector3(x, 39.5, -68), mats.metal_dark(), Vector3.ZERO, false, 6)
		kit.sphere(Vector3(x, 43.2, -68), 0.18, mats.emissive(RED, 5.0))

	# ---- 灯光：入口 ----
	kit.spot(Vector3(0, 6.5, -27.0), Vector3(0, 0, -31.0), COOL, 10.0, 22.0, 58.0, true)
	kit.omni(Vector3(-9.0, 5.6, -30.5), COOL, 2.6, 13.0, false)
	kit.omni(Vector3(9.0, 5.6, -30.5), COOL, 2.6, 13.0, false)
	kit.omni(Vector3(0, 22.6, -31.8), RED, 3.0, 18.0, false)
	kit.omni(Vector3(0, 37.6, -53.0), RED, 2.4, 16.0, false)
	kit.light_pool(Vector3(0, 0.02, -29.0), COOL, 22.0, 0.13)
	kit.light_smear(Vector3(0, 0.02, -24.0), COOL, 4.0, 14.0, 0.0, 0.10)

	# ---- 导视 ----
	_wall_text(ctx, Vector3(-21.0, 4.6, -33.86), Vector3(0, 0, 1), "住院部  INPATIENT", Color(0.85, 0.95, 1.0), 66, 0.010)
	_sign_post(ctx, Vector3(-16.0, 0, -20.0), Vector3(0, 0, 1), "住院  →", COOL)
	_sign_post(ctx, Vector3(16.0, 0, -20.0), Vector3(0, 0, 1), "←  急诊", RED)

# ================================================================== 急诊翼

static func _emergency_wing(ctx) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var cx := -53.0

	# 入口玻璃
	kit.box(root, Vector3(9.0, 3.8, 0.16), Vector3(cx, 1.9, 2.08), mats.emissive(Color(0.86, 0.95, 1.0), 1.9), false, 0, false)
	kit.box(root, Vector3(9.4, 0.35, 0.3), Vector3(cx, 3.85, 2.02), mats.metal_dark(), false, 0, false)
	for x in [-4.6, 4.6, -1.4, 1.4]:
		kit.box(root, Vector3(0.14, 3.8, 0.28), Vector3(cx + x, 1.9, 2.02), mats.metal_grey(), false, 0, false)

	# 救护车雨棚
	kit.box(root, Vector3(27, 0.42, 10.0), Vector3(cx, 5.8, 7.2), mats.metal_grey(), false, 0, true)
	kit.box(root, Vector3(26, 0.1, 0.4), Vector3(cx, 5.52, 11.9), mats.emissive(COOL, 1.8), false, 0, false)
	kit.box(root, Vector3(9.0, 0.12, 0.18), Vector3(cx - 3.0, 5.52, 8.4), mats.neon_material(Color(0.8, 0.94, 1.0), 2.4, 1.0), false, 0, false)
	for x in [-12.0, -6.0, 6.0, 12.0]:
		kit.cyl(root, 0.26, 5.8, Vector3(cx + x, 2.9, 11.6), mats.metal_dark(), Vector3.ZERO, true, 12)

	# 「急诊 EMERGENCY」红色灯箱
	kit.text_sign(Vector3(cx, 8.5, 2.30), Vector3(0, 0, 1), "急诊 EMERGENCY", RED, 115, 0.012)
	# 灯箱侧翼红条
	var red_mat: Material = mats.emissive(RED, 3.2)
	kit.box(root, Vector3(19.0, 0.35, 0.3), Vector3(cx, 6.3, 2.15), red_mat, false, 0, false)
	kit.box(root, Vector3(0.35, 2.2, 0.3), Vector3(cx - 9.4, 5.3, 2.15), red_mat, false, 0, false)
	kit.box(root, Vector3(0.35, 2.2, 0.3), Vector3(cx + 9.4, 5.3, 2.15), red_mat, false, 0, false)

	# 雨棚上的红蓝旋转警示灯（静态 emssive）
	var blue_mat: Material = mats.emissive(Color(0.12, 0.35, 1.0), 4.0)
	kit.box(root, Vector3(0.42, 0.24, 0.42), Vector3(cx - 8.0, 5.72, 12.1), red_mat, false, 0, false)
	kit.box(root, Vector3(0.42, 0.24, 0.42), Vector3(cx + 8.0, 5.72, 12.1), blue_mat, false, 0, false)
	kit.glow(root, Vector3(cx - 8.0, 5.85, 12.1), RED, 3.2, 1.2)
	kit.glow(root, Vector3(cx + 8.0, 5.85, 12.1), Color(0.2, 0.45, 1.0), 3.2, 1.0)
	kit.omni(Vector3(cx, 5.2, 10.0), Color(1.0, 0.55, 0.55), 2.2, 12.0, false)

	# 救护车 ×3（车头朝向建筑）
	_ambulance(ctx, Vector3(cx - 9.6, 0, 15.4), PI * 0.5)
	_ambulance(ctx, Vector3(cx, 0, 16.2), PI * 0.5)
	_ambulance(ctx, Vector3(cx + 9.6, 0, 15.2), PI * 0.5)

	# 分诊台 / 担架 / 输液架
	kit.box(root, Vector3(4.0, 1.05, 1.1), Vector3(cx - 6.0, 0.53, 4.0), mats.metal(Color(0.55, 0.58, 0.6)), true)
	kit.box(root, Vector3(0.4, 0.9, 0.06), Vector3(cx - 6.0, 1.5, 4.0), mats.emissive(COOL, 1.6), false, 0, false)
	_gurney(ctx, Vector3(cx + 6.6, 0, 5.4), 0.35)
	_gurney(ctx, Vector3(cx + 3.4, 0, 8.6), -0.8)
	_iv_stand(ctx, Vector3(cx + 8.2, 0, 6.6))

	# 灯光
	kit.omni(Vector3(cx, 5.0, 4.0), COOL, 3.2, 14.0, false)
	kit.light_pool(Vector3(cx, 0.02, 10.0), COOL, 18.0, 0.12)
	kit.light_smear(Vector3(cx, 0.02, 16.5), RED, 2.6, 10.0, 0.0, 0.12)

	# 侧墙标识
	_wall_text(ctx, Vector3(-64.0, 3.0, 2.06), Vector3(0, 0, 1), "救护车通道", RED, 58, 0.010)

# ================================================================== 门诊楼

static func _outpatient(ctx) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var cx := 54.0

	# 玻璃幕墙（南面）
	kit.box(root, Vector3(24, 13, 0.16), Vector3(cx, 8.2, 4.08), mats.emissive(COOL_DIM, 1.15), false, 0, false)
	for k in 7:
		kit.box(root, Vector3(0.18, 13, 0.32), Vector3(cx - 12.0 + float(k) * 4.0, 8.2, 4.18), mats.metal_dark(), false, 0, false)
	for k in 4:
		kit.box(root, Vector3(24.2, 0.22, 0.32), Vector3(cx, 2.4 + float(k) * 3.6, 4.18), mats.metal_dark(), false, 0, false)
	# 西立面幕墙（面向前庭）
	kit.box(root, Vector3(0.16, 11, 24), Vector3(37.92, 7.2, -14.0), mats.emissive(COOL_DIM, 1.0), false, 0, false)
	for k in 6:
		kit.box(root, Vector3(0.32, 11, 0.2), Vector3(37.85, 7.2, -26.0 + float(k) * 4.8), mats.metal_dark(), false, 0, false)

	# 入口
	kit.box(root, Vector3(8.0, 3.4, 0.16), Vector3(cx, 1.7, 4.12), mats.emissive(Color(0.9, 0.97, 1.0), 2.0), false, 0, false)
	kit.box(root, Vector3(18, 0.36, 5.6), Vector3(cx, 5.4, 7.0), mats.metal_grey(), false, 0, true)
	kit.box(root, Vector3(16, 0.1, 0.35), Vector3(cx, 5.16, 9.6), mats.emissive(COOL, 1.8), false, 0, false)
	kit.box(root, Vector3(6.0, 0.12, 0.18), Vector3(cx + 4.0, 5.16, 7.4), mats.neon_material(Color(0.78, 0.92, 1.0), 2.4, 1.0), false, 0, false)
	for x in [-8.0, 8.0]:
		kit.cyl(root, 0.24, 5.4, Vector3(cx + x, 2.7, 9.4), mats.metal_dark(), Vector3.ZERO, true, 12)

	kit.text_sign(Vector3(cx, 9.6, 4.35), Vector3(0, 0, 1), "门 诊 OUTPATIENT", COOL, 110, 0.012)
	kit.omni(Vector3(cx, 5.0, 7.5), COOL, 2.6, 13.0, false)
	kit.light_pool(Vector3(cx, 0.02, 8.5), COOL, 16.0, 0.11)

	# 轮椅坡道（门诊西侧，贴幕墙）
	var ramp: MeshInstance3D = kit.box(root, Vector3(2.6, 0.2, 6.6), Vector3(36.4, 0.2, 11.0), mats.concrete(Color(0.56, 0.58, 0.6)), false, 0, false)
	ramp.rotation.x = -0.06
	for x in [35.3, 37.5]:
		var rail: MeshInstance3D = kit.box(root, Vector3(0.06, 0.06, 6.8), Vector3(x, 1.1, 11.0), mats.metal_dark(), false, 0, false)
		rail.rotation.x = -0.06
		for z in [8.2, 11.0, 13.8]:
			kit.cyl(root, 0.05, 0.95, Vector3(x, 0.48, z), mats.metal_dark(), Vector3.ZERO, false, 6)

	# 轮椅 + 候诊椅
	_wheelchair(ctx, Vector3(46.5, 0, 6.6), 0.4)
	for k in 3:
		kit.chair(Vector3(60.0 + float(k) * 1.1, 0, 6.4), PI)

	# 导视
	_wall_text(ctx, Vector3(37.88, 3.2, 2.0), Vector3(-1, 0, 0), "门诊大厅  OPD", Color(0.85, 0.95, 1.0), 62, 0.010)
	_sign_post(ctx, Vector3(30.0, 0, 12.0), Vector3(-1, 0, 0), "门诊  ↗", COOL)

	# 自动贩卖机
	kit.vending(Vector3(39.2, 0, 6.0), -PI * 0.5, Color(0.15, 0.8, 0.9))

# ================================================================== 停车场

static func _parking(ctx) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats

	# 车辆（车头朝内停放，留出中间通行车道）
	_car(ctx, Vector3(-34.0, 0, 33.2), PI * 0.5, Color(0.14, 0.16, 0.2))
	_car(ctx, Vector3(-19.0, 0, 33.2), PI * 0.5, Color(0.42, 0.44, 0.47))
	_car(ctx, Vector3(-4.0, 0, 33.2), PI * 0.5, Color(0.30, 0.10, 0.12))
	_car(ctx, Vector3(17.5, 0, 43.2), -PI * 0.5, Color(0.10, 0.24, 0.30))
	_car(ctx, Vector3(26.5, 0, 43.2), -PI * 0.5, Color(0.36, 0.37, 0.40))

	# 路灯（暖钠灯）
	kit.street_lamp(Vector3(-40, 0, 30), -PI * 0.5, WARM, false)
	kit.street_lamp(Vector3(32, 0, 30), PI * 0.5, WARM, false)
	kit.street_lamp(Vector3(-40, 0, 58), -PI * 0.5, WARM, false)
	kit.street_lamp(Vector3(32, 0, 58), PI * 0.5, WARM, false)

	# 停车场入口道闸
	var gate := Vector3(-6.0, 0, 64.0)
	kit.cyl(root, 0.14, 1.1, gate + Vector3(0, 0.55, 0), mats.metal_dark(), Vector3.ZERO, true, 10)
	kit.box(root, Vector3(0.12, 0.12, 6.0), gate + Vector3(0, 1.1, 3.0), mats.plastic(Color(0.85, 0.2, 0.15)), false, 0, false)
	kit.box(root, Vector3(0.9, 0.6, 0.4), gate + Vector3(0.8, 0.5, 0), mats.metal_grey(), true)
	kit.box(root, Vector3(0.3, 0.14, 0.06), gate + Vector3(0.8, 0.7, 0.21), mats.emissive(WARM, 1.6), false, 0, false)

	# 停车标识
	_sign_post(ctx, Vector3(-44.0, 0, 28.0), Vector3(0, 0, 1), "P 停车场", Color(0.3, 0.95, 1.0))
	for x in [-5.0, 1.0]:
		kit.cyl(root, 0.12, 4.2, Vector3(x, 2.1, 72.6), mats.metal_dark(), Vector3.ZERO, false, 8)
	kit.text_sign(Vector3(-2.0, 4.6, 72.6), Vector3(0, 0, -1), "停 车 场  PARKING", Color(0.35, 0.9, 1.0), 96, 0.011)

	# 地面灯具 / 水洼反光
	kit.light_smear(Vector3(-40, 0.02, 31.0), WARM, 2.6, 12.0, PI * 0.5, 0.10)
	kit.light_smear(Vector3(32, 0.02, 31.0), WARM, 2.6, 12.0, PI * 0.5, 0.10)
	kit.light_pool(Vector3(-40, 0.02, 33.0), WARM, 14.0, 0.10)
	kit.light_pool(Vector3(32, 0.02, 33.0), WARM, 14.0, 0.10)

	# 零星杂物
	kit.trash(Vector3(-30.0, 0, 56.0))
	kit.barrel(Vector3(36.0, 0, 24.0), Color(0.25, 0.28, 0.3))
	kit.barricade(Vector3(-38.0, 0, 62.0), 0.0)

# ================================================================== 隔离区

static func _isolation(ctx) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats

	# 铁丝网围栏：西侧留 8m 大门，北 / 南侧收口
	_fence_run(ctx, Vector3(42, 0, 20), Vector3(42, 0, 34))
	_fence_run(ctx, Vector3(42, 0, 42), Vector3(42, 0, 54))
	_fence_run(ctx, Vector3(42, 0, 20), Vector3(75, 0, 20))
	_fence_run(ctx, Vector3(42, 0, 54), Vector3(44, 0, 54))
	_fence_run(ctx, Vector3(70, 0, 54), Vector3(75, 0, 54))

	# 军用帐篷 ×3
	_tent(ctx, Vector3(52, 0, 30), 0.0, Color(0.33, 0.35, 0.25))
	_tent(ctx, Vector3(64, 0, 36), 0.28, Color(0.30, 0.33, 0.24))
	_tent(ctx, Vector3(55, 0, 45), -0.18, Color(0.36, 0.37, 0.27))

	# 洗消通道（帐篷框架 + 喷头）
	var decon := Vector3(47.0, 0, 40.0)
	for x in [-1.6, 1.6]:
		for z in [-1.6, 1.6]:
			kit.cyl(root, 0.06, 2.6, decon + Vector3(x, 1.3, z), mats.metal_grey(), Vector3.ZERO, false, 8)
	kit.box(root, Vector3(3.8, 0.08, 3.8), decon + Vector3(0, 2.6, 0), mats.plastic(Color(0.15, 0.28, 0.32)), false, 0, false)
	kit.box(root, Vector3(3.8, 0.05, 0.05), decon + Vector3(0, 0.1, -1.9), mats.metal_grey(), false, 0, false)
	for k in 2:
		kit.cyl(root, 0.05, 0.9, decon + Vector3(-0.8 + float(k) * 1.6, 2.1, 0), mats.metal_grey(), Vector3.ZERO, false, 6)

	# 红色应急灯柱
	for p in [Vector3(43.0, 0, 24.0), Vector3(43.0, 0, 46.0), Vector3(60.0, 0, 21.5), Vector3(70.0, 0, 52.0)]:
		kit.cyl(root, 0.08, 3.2, p + Vector3(0, 1.6, 0), mats.metal_dark(), Vector3.ZERO, false, 8)
		kit.box(root, Vector3(0.35, 0.35, 0.35), p + Vector3(0, 3.3, 0), mats.emissive(RED, 4.5), false, 0, false)
		kit.glow(root, p + Vector3(0, 3.3, 0), RED, 2.6, 1.1)
		kit.omni(p + Vector3(0, 3.0, 0), RED, 2.4, 9.0, false)

	# 警告牌（大门口）
	kit.text_sign(Vector3(42.45, 2.2, 31.0), Vector3(1, 0, 0), "隔离区 QUARANTINE", RED, 60, 0.010)
	for x in [52.9, 59.1]:
		kit.cyl(root, 0.09, 3.3, Vector3(x, 1.65, 20.4), mats.metal_dark(), Vector3.ZERO, false, 8)
	kit.text_sign(Vector3(56.0, 2.0, 20.4), Vector3(0, 0, 1), "KEEP OUT", RED, 130, 0.013)
	# 大门口路障
	kit.barricade(Vector3(42.6, 0, 34.6), PI * 0.5)
	kit.barricade(Vector3(42.6, 0, 41.4), PI * 0.5)
	# 铁丝网上的黄黑警示带
	var stripe: Material = mats.sign_material("caution_stripes.png", Color(1.0, 0.9, 0.5), 0.4)
	for z0 in [22.4, 27.6, 32.2, 44.2, 48.6, 52.4]:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(3.4, 0.42)
		mi.mesh = q
		mi.material_override = stripe
		mi.position = Vector3(42.12, 1.1, z0)
		mi.rotation.y = -PI * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

	# 隔离区杂物：物资箱、油桶、病床
	kit.crate(Vector3(46.0, 0, 24.5), Vector3(1.3, 1.1, 1.3), 0.2)
	kit.crate(Vector3(47.3, 0, 25.4), Vector3(1.0, 0.9, 1.0), -0.3)
	kit.barrel(Vector3(58.0, 0, 24.0), Color(0.4, 0.32, 0.1))
	kit.barrel(Vector3(59.0, 0, 24.8), Color(0.4, 0.32, 0.1))
	_gurney(ctx, Vector3(60.0, 0, 28.0), 1.2)
	kit.barricade(Vector3(47.0, 0, 44.0), PI * 0.5)
	kit.barricade(Vector3(47.0, 0, 45.6), PI * 0.5)

	kit.light_smear(Vector3(43.0, 0.02, 30.0), RED, 2.0, 10.0, 0.0, 0.14)

# ================================================================== 后勤区

static func _back_of_house(ctx) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats

	# 柴油发电机
	_genset(ctx, Vector3(-52.0, 0, 28.5), 0.0)
	# 氧气瓶堆
	_o2_rack(ctx, Vector3(-44.0, 0, 30.0), 0.0)
	_o2_rack(ctx, Vector3(-44.0, 0, 33.0), 0.0)
	# 医疗废物桶
	_bio_bins(ctx, Vector3(-48.5, 0, 42.0))
	# 担架 / 输液架
	_gurney(ctx, Vector3(-56.0, 0, 42.5), PI * 0.5)
	_iv_stand(ctx, Vector3(-54.0, 0, 40.0))
	# 货箱、托盘、垃圾
	kit.crate(Vector3(-68.0, 0, 43.0), Vector3(1.5, 1.2, 1.4), 0.3)
	kit.crate(Vector3(-66.6, 0, 44.2), Vector3(1.1, 1.0, 1.1), -0.5)
	kit.dumpster(Vector3(-38.5, 0, 44.0), PI * 0.5)
	kit.trash(Vector3(-60.0, 0, 44.0))
	kit.barrel(Vector3(-41.0, 0, 26.5), Color(0.2, 0.26, 0.32))

	# 后勤院照明
	kit.omni(Vector3(-52.0, 4.2, 36.0), Color(1.0, 0.85, 0.6), 2.0, 11.0, false)
	kit.light_pool(Vector3(-52.0, 0.02, 36.0), Color(1.0, 0.85, 0.6), 12.0, 0.09)
	_wall_text(ctx, Vector3(-56.0, 4.0, 51.94), Vector3(0, 0, -1), "后勤  LOGISTICS", Color(0.9, 0.9, 0.8), 62, 0.010)

	# 放射科（东北楼）标识 + 防辐射地面标记
	_wall_text(ctx, Vector3(55.0, 8.4, -49.95), Vector3(0, 0, 1), "放射科  RADIOLOGY", Color(0.75, 1.0, 0.75), 72, 0.010)
	var rad := Vector3(46.0, 0, -46.0)
	kit.cyl(root, 0.9, 0.06, rad + Vector3(0, 0.05, 0), mats.plastic(Color(0.9, 0.75, 0.1)), Vector3.ZERO, false, 24)
	for k in 3:
		var a := float(k) * TAU / 3.0
		kit.box(root, Vector3(0.22, 0.02, 0.7), rad + Vector3(cos(a) * 0.35, 0.09, sin(a) * 0.35), mats.plastic(Color(0.05, 0.05, 0.05)), false, -a, false)

# ================================================================== 细节

static func _details(ctx) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats

	# 涂鸦「NO PATIENTS」（主楼西墙）
	var graffiti: MeshInstance3D = MeshInstance3D.new()
	var gq := QuadMesh.new()
	gq.size = Vector2(7.0, 3.4)
	graffiti.mesh = gq
	graffiti.material_override = mats.sign_material("graffiti_1.png", Color(0.9, 0.25, 0.2), 0.55)
	graffiti.position = Vector3(-34.06, 3.8, -44.0)
	graffiti.rotation.y = -PI * 0.5
	graffiti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(graffiti)
	_wall_text(ctx, Vector3(-34.10, 6.6, -42.0), Vector3(-1, 0, 0), "NO PATIENTS", Color(1.0, 0.2, 0.18), 120, 0.012)

	# 地面隔离桩（入口轴线两侧）
	for k in 5:
		var z := -18.0 + float(k) * 8.0
		kit.bollard(Vector3(-3.6, 0, z), Color(0.25, 0.85, 1.0))
		kit.bollard(Vector3(3.6, 0, z), Color(0.25, 0.85, 1.0))

	# 隔离带 + 路障（正门西侧封闭通道）
	kit.barricade(Vector3(-10.0, 0, -22.0), 0.15)
	kit.barricade(Vector3(-12.4, 0, -22.2), -0.1)

	# 电缆（主楼 → 急诊翼）
	kit.cable(Vector3(-34.0, 9.0, -30.0), Vector3(-36.0, 8.2, -12.0), 1.4, 0.03)
	kit.cable(Vector3(34.0, 10.0, -30.0), Vector3(38.0, 9.0, -14.0), 1.6, 0.03)

	# 湿地面反光
	kit.light_smear(Vector3(-20.0, 0.02, 10.0), COOL, 1.8, 9.0, 0.6, 0.10)
	kit.light_smear(Vector3(18.0, 0.02, -6.0), COOL, 1.6, 8.0, -0.4, 0.09)
	kit.light_pool(Vector3(-53.0, 0.02, 4.0), RED, 8.0, 0.10)

	# 门口垃圾桶 / 轮椅
	kit.trash(Vector3(6.0, 0, -24.0))
	kit.trash(Vector3(-21.0, 0, -24.5))

	# 医院旗帜（主楼两侧）
	for x in [-30.0, 30.0]:
		kit.cyl(root, 0.06, 10.0, Vector3(x, 5.0, -25.0), mats.metal_grey(), Vector3.ZERO, false, 8)
		kit.box(root, Vector3(0.06, 1.4, 2.6), Vector3(x, 8.6, -23.6), mats.plastic(Color(0.72, 0.1, 0.1)), false, 0, false)

# ================================================================== 边界

static func _bounds(ctx) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var wall: Material = mats.concrete(Color(0.30, 0.32, 0.35))
	var total := 150.0

	for s in 4:
		var pos: Vector3
		var sz: Vector3
		if s == 0:
			pos = Vector3(0, 1.6, -75.0)
			sz = Vector3(total, 3.2, 1.2)
		elif s == 1:
			pos = Vector3(0, 1.6, 75.0)
			sz = Vector3(total, 3.2, 1.2)
		elif s == 2:
			pos = Vector3(-75.0, 1.6, 0)
			sz = Vector3(1.2, 3.2, total)
		else:
			pos = Vector3(75.0, 1.6, 0)
			sz = Vector3(1.2, 3.2, total)
		kit.box(root, sz, pos, wall, true, 0, true)

	# 围墙立柱 + 顶部警示灯（简洁收口）
	for k in 11:
		var t := -70.0 + float(k) * 14.0
		kit.box(root, Vector3(0.55, 3.8, 0.55), Vector3(t, 1.9, 75.0), mats.metal_dark(), false, 0, false)
		kit.box(root, Vector3(0.55, 3.8, 0.55), Vector3(t, 1.9, -75.0), mats.metal_dark(), false, 0, false)
		kit.box(root, Vector3(0.55, 3.8, 0.55), Vector3(75.0, 1.9, t), mats.metal_dark(), false, 0, false)
		kit.box(root, Vector3(0.55, 3.8, 0.55), Vector3(-75.0, 1.9, t), mats.metal_dark(), false, 0, false)
	for p in [Vector3(-40, 0, 75.0), Vector3(30, 0, 75.0), Vector3(75.0, 0, 30.0)]:
		kit.box(root, Vector3(0.3, 0.3, 0.3), p + Vector3(0, 3.5, 0), mats.emissive(RED, 3.0), false, 0, false)
		kit.omni(p + Vector3(0, 3.2, 0), RED, 1.6, 7.0, false)

# ================================================================== 刷点

static func _points(ctx) -> void:
	var spawns := [
		Vector3(0.0, 0.2, 60.0),     # 玩家出生（停车场南口）
		Vector3(-28.0, 0.2, 40.0),   # 停车场西
		Vector3(22.0, 0.2, 40.0),    # 停车场东
		Vector3(-53.0, 0.2, 9.5),    # 急诊雨棚下
		Vector3(-30.0, 0.2, -18.0),  # 主楼西前庭
		Vector3(30.0, 0.2, -18.0),   # 主楼东前庭
		Vector3(0.0, 0.2, -20.0),    # 主楼正门
		Vector3(52.0, 0.2, 24.0),    # 隔离区
		Vector3(60.0, 0.2, 12.0),    # 门诊东南
		Vector3(52.0, 0.2, -44.0),   # 门诊后巷
	]
	for p in spawns:
		ctx.spawn_points.append(p)

	var pickups := [
		Vector3(-20.0, 0.2, 45.0),
		Vector3(12.0, 0.2, 48.0),
		Vector3(-53.0, 0.2, 6.0),
		Vector3(30.0, 0.2, -22.0),
		Vector3(58.0, 0.2, 26.0),
		Vector3(-30.0, 0.2, 6.0),
		Vector3(-38.0, 0.2, 34.0),
		Vector3(-8.0, 0.2, -19.0),
	]
	for p in pickups:
		ctx.pickups_spots.append(p)

# ================================================================== 道具

static func _ambulance(ctx, pos: Vector3, rot: float) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rot
	root.add_child(h)

	var white: Material = mats.plastic(Color(0.86, 0.88, 0.90))
	# 车厢 + 驾驶舱
	kit.box(h, Vector3(3.6, 1.95, 2.2), Vector3(-0.8, 1.48, 0), white, true)
	kit.box(h, Vector3(1.9, 1.35, 2.05), Vector3(1.95, 1.15, 0), white, true)
	# 前挡风
	kit.box(h, Vector3(0.08, 0.6, 1.7), Vector3(2.90, 1.58, 0), mats.glass(Color(0.10, 0.20, 0.24)), false, 0, false)
	# 红色腰线
	kit.box(h, Vector3(3.64, 0.30, 2.26), Vector3(-0.8, 1.86, 0), mats.emissive(Color(0.85, 0.10, 0.10), 1.1), false, 0, false)
	# 车顶灯条
	kit.box(h, Vector3(0.62, 0.16, 1.55), Vector3(1.42, 2.09, 0), mats.metal_dark(), false, 0, false)
	kit.box(h, Vector3(0.34, 0.22, 0.55), Vector3(1.42, 2.22, -0.44), mats.emissive(RED, 4.0), false, 0, false)
	kit.box(h, Vector3(0.34, 0.22, 0.55), Vector3(1.42, 2.22, 0.44), mats.emissive(Color(0.12, 0.35, 1.0), 4.0), false, 0, false)
	# 车轮
	for sx in [-1.55, 1.6]:
		for sz in [-1.08, 1.08]:
			kit.cyl(h, 0.42, 0.30, Vector3(sx, 0.44, sz), mats.rubber(), Vector3(PI * 0.5, 0, 0), false, 12)
	# 侧面红十字
	var cross: Material = mats.emissive(Color(0.9, 0.12, 0.10), 1.4)
	kit.box(h, Vector3(0.62, 0.22, 0.04), Vector3(-1.3, 1.42, 1.12), cross, false, 0, false)
	kit.box(h, Vector3(0.22, 0.62, 0.04), Vector3(-1.3, 1.42, 1.12), cross, false, 0, false)
	# 前灯条
	kit.box(h, Vector3(0.06, 0.24, 1.5), Vector3(2.92, 0.85, 0), mats.emissive(Color(1.0, 0.95, 0.8), 3.0), false, 0, false)
	# 溢光
	kit.glow(h, Vector3(1.42, 2.35, 0), Color(1.0, 0.35, 0.35), 1.8, 0.7)

	var sx2 := absf(cos(rot)) * 2.9 + absf(sin(rot)) * 1.25
	var sz2 := absf(sin(rot)) * 2.9 + absf(cos(rot)) * 1.25
	_reg(ctx, pos, sx2, sz2)

static func _car(ctx, pos: Vector3, rot: float, tint: Color) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rot
	root.add_child(h)

	kit.box(h, Vector3(4.2, 0.85, 1.85), Vector3(0, 0.75, 0), mats.metal(tint), true)
	kit.box(h, Vector3(2.1, 0.72, 1.65), Vector3(-0.15, 1.45, 0), mats.metal(tint.darkened(0.12)), true)
	kit.box(h, Vector3(1.9, 0.52, 1.7), Vector3(-0.15, 1.5, 0), mats.glass(Color(0.08, 0.12, 0.16)), false, 0, false)
	for sx in [-1.35, 1.35]:
		for sz in [-0.85, 0.85]:
			kit.cyl(h, 0.34, 0.24, Vector3(sx, 0.34, sz), mats.rubber(), Vector3(PI * 0.5, 0, 0), false, 10)
	kit.box(h, Vector3(0.05, 0.2, 1.4), Vector3(2.12, 0.85, 0), mats.emissive(Color(1.0, 0.92, 0.75), 2.2), false, 0, false)
	kit.box(h, Vector3(0.05, 0.18, 1.4), Vector3(-2.12, 0.9, 0), mats.emissive(Color(1.0, 0.15, 0.12), 2.4), false, 0, false)

	var sx2 := absf(cos(rot)) * 2.3 + absf(sin(rot)) * 1.05
	var sz2 := absf(sin(rot)) * 2.3 + absf(cos(rot)) * 1.05
	_reg(ctx, pos, sx2, sz2)

static func _tent(ctx, pos: Vector3, rot: float, tint: Color) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rot
	root.add_child(h)

	var fabric: Material = mats.plastic(tint)
	var dark: Material = mats.plastic(tint.darkened(0.3))
	kit.box(h, Vector3(5.2, 1.55, 4.0), Vector3(0, 0.78, 0), fabric, true)
	# 双坡顶
	var r1: MeshInstance3D = kit.box(h, Vector3(5.4, 0.10, 2.45), Vector3(0, 2.06, -1.05), fabric, false, 0, true)
	r1.rotation.x = -0.5
	var r2: MeshInstance3D = kit.box(h, Vector3(5.4, 0.10, 2.45), Vector3(0, 2.06, 1.05), fabric, false, 0, true)
	r2.rotation.x = 0.5
	kit.box(h, Vector3(5.4, 0.14, 0.34), Vector3(0, 2.56, 0), dark, false, 0, true)
	# 门帘
	kit.box(h, Vector3(1.4, 1.9, 0.06), Vector3(0, 0.95, 2.04), dark, false, 0, false)
	# 红十字布章
	var cross: Material = mats.emissive(Color(0.9, 0.12, 0.10), 0.9)
	kit.box(h, Vector3(0.9, 0.26, 0.04), Vector3(0, 1.42, -2.04), cross, false, 0, false)
	kit.box(h, Vector3(0.26, 0.9, 0.04), Vector3(0, 1.42, -2.04), cross, false, 0, false)

	_reg(ctx, pos, 3.0, 2.4)

static func _fence_run(ctx, a: Vector3, b: Vector3) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var post: Material = mats.metal(Color(0.34, 0.36, 0.34))
	var wire: Material = mats.metal(Color(0.30, 0.33, 0.31))

	var d := b - a
	var length := d.length()
	if length < 0.5:
		return
	var dir := d.normalized()
	var rot := atan2(dir.x, dir.z)
	var count := int(ceil(length / 4.0))
	var seg := length / float(count)

	for k in range(count + 1):
		var p := a + dir * (seg * float(k))
		kit.cyl(root, 0.06, 2.4, p + Vector3(0, 1.2, 0), post, Vector3.ZERO, false, 8)

	for k in count:
		var mid := a + dir * (seg * (float(k) + 0.5))
		var holder := Node3D.new()
		holder.position = mid
		holder.rotation.y = rot
		root.add_child(holder)
		kit.box(holder, Vector3(0.05, 0.05, seg), Vector3(0, 2.32, 0), post, false, 0, false)
		kit.box(holder, Vector3(0.05, 0.05, seg), Vector3(0, 0.18, 0), post, false, 0, false)
		for j in 3:
			var y := 0.62 + float(j) * 0.6
			kit.box(holder, Vector3(0.02, 0.02, seg), Vector3(0, y, 0), wire, false, 0, false)
		var dl := sqrt(seg * seg + 2.2 * 2.2)
		var ang := atan2(seg, 2.15)
		var d1: MeshInstance3D = kit.box(holder, Vector3(0.02, dl, 0.02), Vector3(0, 1.25, 0), wire, false, 0, false)
		d1.rotation.x = ang
		var d2: MeshInstance3D = kit.box(holder, Vector3(0.02, dl, 0.02), Vector3(0, 1.25, 0), wire, false, 0, false)
		d2.rotation.x = -ang

	# 碰撞体（整段）
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = a + d * 0.5 + Vector3(0, 1.2, 0)
	body.rotation.y = rot
	root.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.14, 2.4, length)
	cs.shape = bs
	body.add_child(cs)

static func _gurney(ctx, pos: Vector3, rot: float) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rot
	root.add_child(h)

	kit.box(h, Vector3(1.95, 0.10, 0.70), Vector3(0, 0.74, 0), mats.plastic(Color(0.66, 0.70, 0.72)), false, 0, false)
	kit.box(h, Vector3(2.0, 0.06, 0.10), Vector3(0, 0.55, 0.30), mats.metal_grey(), false, 0, false)
	kit.box(h, Vector3(2.0, 0.06, 0.10), Vector3(0, 0.55, -0.30), mats.metal_grey(), false, 0, false)
	for sx in [-0.82, 0.82]:
		kit.box(h, Vector3(0.06, 0.52, 0.06), Vector3(sx, 0.28, 0.28), mats.metal_grey(), false, 0, false)
		kit.box(h, Vector3(0.06, 0.52, 0.06), Vector3(sx, 0.28, -0.28), mats.metal_grey(), false, 0, false)
		kit.cyl(h, 0.09, 0.06, Vector3(sx, 0.08, 0.28), mats.rubber(), Vector3(PI * 0.5, 0, 0), false, 8)
		kit.cyl(h, 0.09, 0.06, Vector3(sx, 0.08, -0.28), mats.rubber(), Vector3(PI * 0.5, 0, 0), false, 8)
	kit.box(h, Vector3(1.8, 0.30, 0.05), Vector3(0, 0.92, -0.30), mats.metal_grey(), false, 0, false)

static func _iv_stand(ctx, pos: Vector3) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	kit.cyl(root, 0.035, 1.9, pos + Vector3(0, 0.95, 0), mats.metal_grey(), Vector3.ZERO, false, 6)
	for k in 3:
		var a := float(k) * TAU / 3.0
		kit.box(root, Vector3(0.05, 0.04, 0.55), pos + Vector3(cos(a) * 0.25, 0.04, sin(a) * 0.25), mats.metal_grey(), false, -a, false)
	kit.box(root, Vector3(0.22, 0.3, 0.08), pos + Vector3(0.12, 1.72, 0), mats.plastic(Color(0.85, 0.9, 0.92)), false, 0, false)

static func _o2_rack(ctx, pos: Vector3, rot: float) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rot
	root.add_child(h)
	kit.box(h, Vector3(1.5, 0.12, 0.7), Vector3(0, 0.06, 0), mats.metal_dark(), false, 0, false)
	kit.box(h, Vector3(1.5, 0.1, 0.08), Vector3(0, 1.0, -0.3), mats.metal_dark(), false, 0, false)
	var tank: Material = mats.metal(Color(0.30, 0.52, 0.42))
	for k in 4:
		var x := -0.55 + float(k) * 0.36
		kit.cyl(h, 0.14, 1.0, Vector3(x, 0.56, 0), tank, Vector3.ZERO, false, 10)
		kit.cyl(h, 0.05, 0.16, Vector3(x, 1.12, 0), mats.metal_grey(), Vector3.ZERO, false, 6)

static func _bio_bins(ctx, pos: Vector3) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var bin: Material = mats.plastic(Color(0.82, 0.68, 0.10))
	for k in 3:
		var p := pos + Vector3(float(k) * 0.75, 0, float(k % 2) * 0.3)
		kit.box(root, Vector3(0.58, 0.9, 0.55), p + Vector3(0, 0.45, 0), bin, true)
		kit.box(root, Vector3(0.62, 0.10, 0.6), p + Vector3(0, 0.95, 0), mats.metal_dark(), false, 0, false)
		kit.box(root, Vector3(0.2, 0.2, 0.02), p + Vector3(0, 0.5, 0.28), mats.plastic(Color(0.08, 0.08, 0.08)), false, 0, false)

static func _genset(ctx, pos: Vector3, rot: float) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rot
	root.add_child(h)
	var body: Material = mats.metal(Color(0.26, 0.30, 0.28))
	kit.box(h, Vector3(3.2, 1.5, 1.7), Vector3(0, 0.8, 0), body, true)
	kit.box(h, Vector3(3.3, 0.12, 1.8), Vector3(0, 1.6, 0), mats.metal_dark(), false, 0, false)
	kit.box(h, Vector3(0.9, 0.5, 0.04), Vector3(-0.8, 1.0, 0.86), mats.emissive(Color(1.0, 0.6, 0.2), 1.2), false, 0, false)
	for k in 5:
		kit.box(h, Vector3(0.7, 0.04, 0.04), Vector3(-0.8, 0.55 + float(k) * 0.10, 0.87), mats.metal_dark(), false, 0, false)
	kit.cyl(h, 0.14, 1.3, Vector3(1.2, 1.9, -0.5), mats.metal_dark(), Vector3.ZERO, false, 8)
	kit.box(h, Vector3(0.4, 0.3, 0.4), Vector3(1.2, 2.6, -0.5), mats.metal_dark(), false, 0, false)
	# 排烟口炽热
	kit.sphere(Vector3(1.2, 2.78, -0.5), 0.16, mats.emissive(Color(1.0, 0.35, 0.1), 2.4), h)

static func _wheelchair(ctx, pos: Vector3, rot: float) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rot
	root.add_child(h)
	var frame: Material = mats.metal(Color(0.42, 0.46, 0.5))
	kit.box(h, Vector3(0.5, 0.08, 0.5), Vector3(0, 0.5, 0), mats.plastic(Color(0.14, 0.16, 0.2)), false, 0, false)
	kit.box(h, Vector3(0.5, 0.5, 0.08), Vector3(0, 0.78, -0.24), mats.plastic(Color(0.14, 0.16, 0.2)), false, 0, false)
	for sx in [-0.30, 0.30]:
		kit.cyl(h, 0.30, 0.05, Vector3(sx, 0.32, 0), mats.rubber(), Vector3(0, 0, PI * 0.5), false, 14)
		kit.cyl(h, 0.10, 0.04, Vector3(sx, 0.10, 0.30), mats.rubber(), Vector3(0, 0, PI * 0.5), false, 8)
	kit.box(h, Vector3(0.06, 0.5, 0.06), Vector3(0.28, 0.72, 0.22), frame, false, 0, false)
	kit.box(h, Vector3(0.06, 0.5, 0.06), Vector3(-0.28, 0.72, 0.22), frame, false, 0, false)

# ================================================================== 小工具

static func _reg(ctx, pos: Vector3, hw: float, hd: float) -> void:
	ctx.obstacles.append(Rect2(pos.x - hw, pos.z - hd, hw * 2.0, hd * 2.0))

## 墙面文字：不发光、不带框，用于涂鸦 / 区域标识
static func _wall_text(ctx, pos: Vector3, normal: Vector3, text: String, color: Color,
		font_size: int = 90, pixel: float = 0.010) -> void:
	var root: Node3D = ctx.root
	var n := normal.normalized()
	var right := Vector3.UP.cross(n).normalized()
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(right, Vector3.UP, n), pos)
	root.add_child(holder)
	var l := Label3D.new()
	l.text = text
	l.font = SystemFont.new()
	(l.font as SystemFont).font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "sans-serif"])
	(l.font as SystemFont).font_weight = 700
	l.font_size = font_size
	l.pixel_size = pixel
	l.modulate = Color(minf(2.0, color.r * 1.6), minf(2.0, color.g * 1.6), minf(2.0, color.b * 1.6), 1.0)
	l.outline_size = 10
	l.outline_modulate = Color(0.02, 0.02, 0.03, 0.9)
	l.shaded = false
	l.double_sided = false
	l.no_depth_test = false
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	holder.add_child(l)

## 独立导视牌：立柱 + 双面发光牌
static func _sign_post(ctx, pos: Vector3, normal: Vector3, text: String, color: Color) -> void:
	var root: Node3D = ctx.root
	var kit = ctx.kit
	var mats = ctx.mats
	var n := normal.normalized()
	var right := Vector3.UP.cross(n).normalized()

	kit.cyl(root, 0.07, 3.0, pos + Vector3(0, 1.5, 0), mats.metal_dark(), Vector3.ZERO, false, 8)
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(right, Vector3.UP, n), pos + Vector3(0, 2.5, 0))
	root.add_child(holder)
	kit.box(holder, Vector3(2.6, 0.85, 0.14), Vector3(0, 0, -0.02), mats.metal_dark(), false, 0, true)
	kit.box(holder, Vector3(2.4, 0.68, 0.03), Vector3(0, 0, 0.07), mats.emissive(color, 1.2), false, 0, false)
	kit.box(holder, Vector3(2.4, 0.68, 0.03), Vector3(0, 0, -0.10), mats.emissive(color, 1.0), false, 0, false)
	_wall_text(ctx, pos + n * 0.10 + Vector3(0, 2.5, 0), n, text, color, 54, 0.011)
