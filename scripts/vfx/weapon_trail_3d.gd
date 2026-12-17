class_name WeaponTrail3D
extends MeshInstance3D
## Dynamic world-space ribbon trail sampling mace base & tip during active melee swings.

@export var trail_lifetime: float = 0.16
@export var max_points: int = 16
@export var base_offset: Vector3 = Vector3(0.0, 0.18, 0.0)
@export var tip_offset: Vector3 = Vector3(0.0, 0.64, 0.0)
@export var trail_color: Color = Color(0.86, 0.90, 1.0, 0.52)

var _active: bool = false
var _elapsed: float = 0.0
var _points: Array[Dictionary] = []
var _imm_mesh := ImmediateMesh.new()
var _mat := StandardMaterial3D.new()


func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _imm_mesh

	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mat.albedo_color = Color.WHITE
	material_override = _mat
	visible = false


func set_active(enabled: bool) -> void:
	if _active == enabled:
		return
	_active = enabled
	if _active:
		_points.clear()
		visible = true
		_sample_now()


func clear_trail() -> void:
	_active = false
	_points.clear()
	_imm_mesh.clear_surfaces()
	visible = false


func _process(delta: float) -> void:
	_elapsed += delta
	if _active and is_inside_tree():
		_sample_now()

	while not _points.is_empty() and (_elapsed - float(_points[0]["t"])) > trail_lifetime:
		_points.remove_at(0)

	_rebuild_ribbon()


func _sample_now() -> void:
	var parent_3d: Node3D = get_parent() as Node3D
	if not parent_3d or not parent_3d.is_inside_tree():
		return
	var xf: Transform3D = parent_3d.global_transform
	var p_base: Vector3 = xf * base_offset
	var p_tip: Vector3 = xf * tip_offset
	if not _points.is_empty():
		var last_tip: Vector3 = _points[_points.size() - 1]["tip"]
		if last_tip.distance_squared_to(p_tip) < 0.0004:
			return
	_points.append({
		"base": p_base,
		"tip": p_tip,
		"t": _elapsed,
	})
	if _points.size() > max_points:
		_points.remove_at(0)


func _rebuild_ribbon() -> void:
	_imm_mesh.clear_surfaces()
	if _points.size() < 2:
		if not _active:
			visible = false
		return

	visible = true
	global_transform = Transform3D.IDENTITY
	_imm_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var total: int = _points.size()
	for i: int in total:
		var pt: Dictionary = _points[i]
		var age: float = _elapsed - float(pt["t"])
		var life_alpha: float = clampf(1.0 - (age / maxf(trail_lifetime, 0.01)), 0.0, 1.0)
		var edge_alpha: float = float(i) / float(maxi(total - 1, 1))
		var alpha: float = trail_color.a * life_alpha * edge_alpha
		var tip_col := Color(trail_color.r, trail_color.g, trail_color.b, alpha)
		var base_col := Color(trail_color.r, trail_color.g, trail_color.b, alpha * 0.15)

		_imm_mesh.surface_set_color(tip_col)
		_imm_mesh.surface_add_vertex(pt["tip"])
		_imm_mesh.surface_set_color(base_col)
		_imm_mesh.surface_add_vertex(pt["base"])
	_imm_mesh.surface_end()
