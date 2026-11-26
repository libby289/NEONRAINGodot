def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

patch('scripts/player/weapon_models.gd', [
    ('''	var gun := StandardMaterial3D.new()
	gun.albedo_color = Color(0.028, 0.031, 0.035)
	gun.metallic = 0.45
	gun.roughness = 0.52''',
     '''	var gun := StandardMaterial3D.new()
	gun.albedo_color = Color(0.42, 0.45, 0.5)
	gun.metallic = 0.4
	gun.roughness = 0.56
	var mt := load("res://assets/textures/metal_albedo.png")
	if mt:
		gun.albedo_texture = mt
		gun.uv1_triplanar = true
		gun.uv1_scale = Vector3(2.6, 2.6, 2.6)
		gun.normal_enabled = true
		gun.normal_texture = load("res://assets/textures/metal_normal.png")
		gun.normal_scale = 0.45'''),
    ('''	tan.albedo_color = Color(0.14, 0.12, 0.085)
	tan.roughness = 0.88
	tan.metallic = 0.02''',
     '''	tan.albedo_color = Color(0.28, 0.24, 0.17)
	tan.roughness = 0.82
	tan.metallic = 0.05
	var wt := load("res://assets/textures/wood_albedo.png")
	if wt:
		tan.albedo_texture = wt
		tan.uv1_triplanar = true
		tan.uv1_scale = Vector3(6, 6, 6)'''),
])

patch('scripts/player/weapon_system.gd', [
    ('''		var root: Node3D = m["root"]
		root.visible = false
		view_root.add_child(root)
		m["sight"] = d["sight"]
		models.append(m)''',
     '''		var root: Node3D = m["root"]
		root.visible = false
		view_root.add_child(root)
		_set_layers(root)
		m["sight"] = d["sight"]
		models.append(m)'''),
    ('''func _restore_ammo() -> void:''',
     '''func _set_layers(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).layers = 1 << 19
	for c in n.get_children():
		_set_layers(c)

func _restore_ammo() -> void:'''),
])

patch('scripts/player/player.gd', [
    ('''	fill_light.light_color = Color(1.0, 0.84, 0.68)
	fill_light.light_energy = 0.95
	fill_light.omni_range = 2.2
	fill_light.position = Vector3(0.24, 0.18, 0.35)''',
     '''	fill_light.light_color = Color(1.0, 0.86, 0.72)
	fill_light.light_energy = 0.65
	fill_light.omni_range = 2.2
	fill_light.light_cull_mask = 1 << 19
	fill_light.position = Vector3(0.22, 0.2, 0.32)'''),
])

patch('scripts/core/material_lib.gd', [
    ('m.set_shader_parameter("energy", energy * 0.52)', 'm.set_shader_parameter("energy", energy * 0.32)'),
])

print('ok')
