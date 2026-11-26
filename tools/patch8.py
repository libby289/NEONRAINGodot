def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

patch('scripts/world/prop_kit.gd', [
    ('''func street_lamp(pos: Vector3, rot_y: float = 0.0, color: Color = Color(1.0, 0.62, 0.3), shadows: bool = false) -> void:''',
     '''func text_sign(pos: Vector3, normal: Vector3, text: String, color: Color, font_size: int = 110, pixel: float = 0.011) -> void:
	var n := normal.normalized()
	var right := n.cross(Vector3.UP).normalized()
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
	l.modulate = Color(minf(2.2, color.r * 1.8), minf(2.2, color.g * 1.8), minf(2.2, color.b * 1.8), 1.0)
	l.outline_size = 18
	l.outline_modulate = Color(0.01, 0.015, 0.02, 0.95)
	l.shaded = false
	l.double_sided = true
	l.no_depth_test = false
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = Vector3(0, 0, 0.03)
	holder.add_child(l)
	# 背板
	var w := float(font_size) * pixel * float(text.length()) * 0.55 + 0.8
	var h := float(font_size) * pixel * 1.45
	var back := box(holder, Vector3(w, h, 0.12), Vector3(0, 0, -0.06), mats.metal_dark(), false, 0, false)
	# 霓虹弯管框
	var tube := mats.neon_material(color, 3.0, 0.12)
	box(holder, Vector3(w, 0.05, 0.05), Vector3(0, h * 0.5, 0.0), tube, false, 0, false)
	box(holder, Vector3(w, 0.05, 0.05), Vector3(0, -h * 0.5, 0.0), tube, false, 0, false)
	omni(pos + n * 0.9, color, 1.4, 6.0, false)
	glow(holder, Vector3(0, 0, 0.2), color, h * 1.6, 0.5)

func light_cone(pos: Vector3, color: Color, height: float = 6.0, radius: float = 1.6, alpha: float = 0.055) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 18
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	mi.material_override = m
	mi.position = pos + Vector3(0, -height * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

func barricade(pos: Vector3, rot_y: float = 0.0) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	root.add_child(holder)
	var m := mats.metal_dark()
	for x in [-1.0, 1.0]:
		box(holder, Vector3(0.1, 1.0, 0.7), Vector3(x, 0.5, 0), m, true)
		box(holder, Vector3(0.7, 0.1, 0.6), Vector3(x, 0.05, 0), m, false)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.2, 0.38)
	q.mesh = qm
	q.material_override = mats.sign_material("caution_stripes.png", Color(1.0, 0.9, 0.5), 0.5)
	q.position = Vector3(0, 1.0, 0)
	holder.add_child(q)
	var q2 := q.duplicate() as MeshInstance3D
	q2.position.z = 0.01
	holder.add_child(q2)

func bollard(pos: Vector3, color: Color = Color(0.3, 0.9, 1.0)) -> void:
	cyl(root, 0.13, 0.95, pos + Vector3(0, 0.475, 0), mats.metal_dark(), Vector3.ZERO, false, 10)
	var band := mats.neon_material(color, 2.4, 0.1)
	cyl(root, 0.135, 0.06, pos + Vector3(0, 0.82, 0), band, Vector3.ZERO, false, 10)
	glow(root, pos + Vector3(0, 0.85, 0), color, 0.6, 0.7)

func street_lamp(pos: Vector3, rot_y: float = 0.0, color: Color = Color(1.0, 0.62, 0.3), shadows: bool = false) -> void:'''),
    ('''	spot(arm_end + Vector3(0, -0.1, 0), arm_end + Vector3(0, -9, 0), color, 9.0, 18.0, 52.0, shadows)
	light_pool(pos + arm_dir * 1.7, color, 9.0, 0.13)''',
     '''	spot(arm_end + Vector3(0, -0.1, 0), arm_end + Vector3(0, -9, 0), color, 9.0, 18.0, 52.0, shadows)
	light_pool(pos + arm_dir * 1.7, color, 9.0, 0.13)
	light_cone(arm_end + Vector3(0, -0.1, 0), color, 5.0, 1.7, 0.05)'''),
])

# place signage and props in the world
patch('scripts/world/world_builder.gd', [
    ('''	kit.steam_vent(Vector3(5.0, 0, 10.5), 1.1)
	kit.steam_vent(Vector3(-7.0, 0, -16.0), 0.9)''',
     '''	kit.steam_vent(Vector3(5.0, 0, 10.5), 1.1)
	kit.steam_vent(Vector3(-7.0, 0, -16.0), 0.9)
	# 空间叙事：路口招牌、摊档、路障
	kit.text_sign(Vector3(29.55, 7.2, -12.0), Vector3(-1, 0, 0), "义体诊所", Color(1.0, 0.22, 0.55), 130, 0.012)
	kit.text_sign(Vector3(-29.55, 6.4, 16.0), Vector3(1, 0, 0), "第九街区", Color(0.25, 0.9, 1.0), 120, 0.012)
	kit.text_sign(Vector3(0, 6.0, 29.7), Vector3(0, 0, -1), "N E O N   R A I N", Color(0.85, 0.25, 0.8), 86, 0.012)
	kit.barricade(Vector3(-6.5, 0, 21.0), 0.08)
	kit.barricade(Vector3(6.5, 0, 21.0), -0.08)
	kit.stall(Vector3(-10.5, 0, 16.5), PI * 0.5, Color(0.65, 0.1, 0.2))
	kit.stall(Vector3(11.5, 0, 8.5), -PI * 0.5, Color(0.1, 0.35, 0.45))
	for i in 4:
		kit.bollard(Vector3(-18.0 + float(i) * 12.0, 0, 22.6), Color(0.25, 0.9, 1.0))
		kit.bollard(Vector3(-18.0 + float(i) * 12.0, 0, -22.6), Color(1.0, 0.3, 0.6))
	# 广场人行道边缘
	for side in 4:
		var p := Vector3(0, 0.06, 23.2) if side == 0 else Vector3(0, 0.06, -23.2) if side == 1 else Vector3(23.2, 0.06, 0) if side == 2 else Vector3(-23.2, 0.06, 0)
		var sz := Vector3(48.0, 0.12, 2.2) if side < 2 else Vector3(2.2, 0.12, 48.0)
		kit.box(root, sz, p, mats.concrete(Color(0.42, 0.44, 0.48)), false, 0, false)'''),
    ('''	kit.neon_sign_vertical(Vector3(-22.6, 6.0, 6.0), Vector3(1, 0, 0), "sign_vertical_2.png", Color(1.0, 0.2, 0.55), Vector2(1.3, 5.0), 2.2)''',
     '''	kit.neon_sign_vertical(Vector3(-22.6, 6.0, 6.0), Vector3(1, 0, 0), "sign_vertical_2.png", Color(1.0, 0.2, 0.55), Vector2(1.3, 5.0), 2.2)
	kit.text_sign(Vector3(-22.55, 5.4, -8.0), Vector3(1, 0, 0), "当  铺", Color(1.0, 0.65, 0.2), 140, 0.012)'''),
    # market signs
    ('''	kit.neon_sign_vertical(shop + Vector3(0.6, 4.1, -2.4), Vector3(1, 0, 0), "sign_vertical_1.png", Color(1.0, 0.35, 0.15), Vector2(1.1, 3.6), 2.4)''',
     '''	kit.neon_sign_vertical(shop + Vector3(0.6, 4.1, -2.4), Vector3(1, 0, 0), "sign_vertical_1.png", Color(1.0, 0.35, 0.15), Vector2(1.1, 3.6), 2.4)
	kit.text_sign(Vector3(-14.2, 4.8, -62.0), Vector3(1, 0, 0), "拉  面", Color(1.0, 0.45, 0.18), 150, 0.012)'''),
    # station sign
    ('''	kit.neon_sign_horizontal(Vector3(56, deck_y + 2.6, 13.6), Vector3(0, 0, -1), "sign_horizontal_1.png", Color(0.2, 0.9, 1.0), Vector2(6.0, 1.1), 2.0)''',
     '''	kit.neon_sign_horizontal(Vector3(56, deck_y + 2.6, 13.6), Vector3(0, 0, -1), "sign_horizontal_1.png", Color(0.2, 0.9, 1.0), Vector2(6.0, 1.1), 2.0)
	kit.text_sign(Vector3(65.7, 7.0, 2.0), Vector3(-1, 0, 0), "轻轨  09", Color(0.25, 0.9, 1.0), 120, 0.012)'''),
])

print('ok')
