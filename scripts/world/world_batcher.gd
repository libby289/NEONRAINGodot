class_name WorldBatcher
extends RefCounted
## 将静态道具按材质合并为单个 Mesh，降低 draw call。

static func bake(root: Node3D, skip_roots: Array) -> int:
	var groups: Dictionary = {}
	_collect(root, root, groups, skip_roots)
	var saved := 0
	var idx := 0
	for mat in groups.keys():
		var list: Array = groups[mat]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cast := false
		var ok := true
		for item in list:
			var mi: MeshInstance3D = item["mi"]
			if not is_instance_valid(mi) or mi.mesh == null:
				continue
			var mesh: Mesh = mi.mesh
			for s in range(mesh.get_surface_count()):
				st.append_from(mesh, s, mi.global_transform)
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				cast = true
		var am: ArrayMesh = st.commit()
		if am == null or am.get_surface_count() == 0:
			continue
		var out := MeshInstance3D.new()
		out.name = "Batch_%d" % idx
		idx += 1
		out.mesh = am
		out.material_override = mat
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.layers = 1
		root.add_child(out)
		for item in list:
			var mi: MeshInstance3D = item["mi"]
			if is_instance_valid(mi):
				mi.visible = false
		saved += list.size() - 1
	return saved

static func _collect(n: Node, root: Node3D, groups: Dictionary, skip_roots: Array) -> void:
	for s in skip_roots:
		if s == n:
			return
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.layers != 1 or mi.mesh == null or not mi.visible:
			return
		var mat: Material = mi.material_override
		if mat == null and mi.mesh.get_surface_count() > 0:
			mat = mi.mesh.surface_get_material(0)
		if mat == null:
			return
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				return
			if sm.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
				return
			if sm.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
				return
			if sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and sm.albedo_texture != null:
				return
		elif mat is ShaderMaterial:
			var sh := mat as ShaderMaterial
			var path := ""
			if sh.shader != null:
				path = sh.shader.resource_path
			if path.contains("hologram") or path.contains("neon"):
				return
		else:
			return
		if not groups.has(mat):
			groups[mat] = []
		groups[mat].append({"mi": mi})
	for c in n.get_children():
		_collect(c, root, groups, skip_roots)
