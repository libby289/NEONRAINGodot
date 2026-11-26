def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:70].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

patch('scripts/ui/hud.gd', [
    ('''func _draw() -> void:
	if player == null or director == null:
		return
	var w := size.x
	var h := size.y''',
     '''func _draw() -> void:
	if player == null or director == null:
		return
	var vp := get_viewport_rect().size
	var w := vp.x
	var h := vp.y'''),
])

patch('scripts/player/weapon_system.gd', [
    ('''	view_root = Node3D.new()
	view_root.name = "ViewModel"
	add_child(view_root)''',
     '''	view_root = Node3D.new()
	view_root.name = "ViewModel"
	view_root.scale = Vector3.ONE * 0.78
	add_child(view_root)'''),
    ('''	var hip := Vector3(0.17, -0.17, -0.42)
	var sight_y: float = float(models[current]["sight"])
	var ads_pos := Vector3(0.0, -sight_y - 0.005, -0.30)''',
     '''	var hip := Vector3(0.205, -0.205, -0.55)
	var sight_y: float = float(models[current]["sight"]) * 0.78
	var ads_pos := Vector3(0.0, -sight_y - 0.004, -0.40)'''),
])

patch('scripts/shaders/wet_ground.gdshader', [
    ('''	pud *= wetness;

	alb *= mix(1.0, 0.32, pud);
	ALBEDO = alb * tint;
	ROUGHNESS = mix(orm.g * 0.82, 0.025, pud);
	METALLIC = mix(orm.b * 0.55, 0.42, pud);
	AO = mix(orm.r, 1.0, pud * 0.5);

	vec3 n = texture(normal_tex, uv).rgb * 2.0 - 1.0;
	n.xy *= mix(1.0, 0.22, pud);''',
     '''	pud *= wetness;

	alb *= mix(0.85, 0.28, pud);
	ALBEDO = alb * tint * 0.78;
	ROUGHNESS = mix(0.17, 0.012, pud);
	METALLIC = mix(0.38, 0.62, pud);
	AO = mix(orm.r, 1.0, pud * 0.5);

	vec3 n = texture(normal_tex, uv).rgb * 2.0 - 1.0;
	n.xy *= mix(0.38, 0.12, pud);'''),
])

print('ok')
