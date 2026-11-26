class_name Projectile
extends Node3D
## 敌方能量弹 / 导弹。

var dir := Vector3.FORWARD
var speed := 26.0
var damage := 10.0
var life := 6.0
var homing := 0.0
var target: Player
var color := Color(1.0, 0.4, 0.15)
var radius := 0.1
var _mesh: MeshInstance3D
var _glow: MeshInstance3D
var _trail: MeshInstance3D
var _spawned := false

func setup(from: Vector3, p_dir: Vector3, p_speed: float, p_damage: float, p_color: Color,
		p_homing: float = 0.0, p_target: Player = null) -> void:
	position = from
	dir = p_dir.normalized()
	speed = p_speed
	damage = p_damage
	color = p_color
	homing = p_homing
	target = p_target
	life = 7.0
	_build()

func _ready() -> void:
	add_to_group("projectiles")

func _build() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r * 3.0, color.g * 3.0, color.b * 3.0, 1.0)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 4.0
	_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	_mesh.mesh = sm
	_mesh.material_override = mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_glow = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(radius * 3.4, radius * 3.4)
	_glow.mesh = qm
	_glow.material_override = _additive_material(Color(color.r * 2.0, color.g * 2.0, color.b * 2.0, 0.8))
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)
	# 尾迹
	_trail = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(radius * 1.2, radius * 1.2, 0.75)
	_trail.mesh = bm
	_trail.material_override = _additive_material(Color(color.r, color.g, color.b, 0.35))
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	_trail.position = Vector3(0, 0, 0.45)
	_spawned = true

func _additive_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if c.a < 0.9 else BaseMaterial3D.BILLBOARD_DISABLED
	m.no_depth_test = false
	return m

func _physics_process(delta: float) -> void:
	if not _spawned:
		return
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if homing > 0.0 and target != null and not target.dead:
		var want := (target.global_position + Vector3(0, 1.1, 0) - global_position).normalized()
		dir = dir.slerp(want, clampf(homing * delta, 0.0, 0.6)).normalized()
	var prev := global_position
	var next := prev + dir * speed * delta
	global_position = next
	look_at(next + dir, Vector3.UP)
	if _trail:
		_trail.position = Vector3(0, 0, 0.55)
	# 世界碰撞
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(prev, next, 1)
	var r := space.intersect_ray(q)
	if not r.is_empty():
		_impact(r["position"], r["normal"])
		return
	# 玩家碰撞
	if target != null and not target.dead:
		var pc := target.global_position + Vector3(0, 1.05, 0)
		if pc.distance_to(global_position) < 0.72:
			target.take_damage(damage, global_position)
			_impact(global_position, -dir)
			return
	if global_position.y < -1.0 or absf(global_position.x) > 120.0 or absf(global_position.z) > 120.0:
		queue_free()

func _impact(pos: Vector3, normal: Vector3) -> void:
	var fx := get_tree().get_first_node_in_group("fx")
	if fx and fx.has_method("projectile_impact"):
		fx.projectile_impact(pos, color)
	queue_free()
