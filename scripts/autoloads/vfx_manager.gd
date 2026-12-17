class_name GameVFXManager
extends Node
## Pooled GPUParticles3D bursts listening to EventBus.vfx_requested for hits, foot dust, ichor, venom, and healing.

const EFFECT_CONFIGS: Dictionary = {
	&"foot_dust": {
		"pool_size": 4,
		"amount": 8,
		"lifetime": 0.34,
		"explosiveness": 0.92,
		"speed_min": 0.8,
		"speed_max": 2.0,
		"spread": 75.0,
		"gravity": Vector3(0.0, 0.35, 0.0),
		"damping": 3.5,
		"scale_min": 0.14,
		"scale_max": 0.28,
		"start_color": Color(0.68, 0.66, 0.62, 0.72),
		"end_color": Color(0.55, 0.54, 0.52, 0.0),
		"emission_color": Color(0.0, 0.0, 0.0, 1.0),
		"emission_energy": 0.0,
	},
	&"hit_sparks": {
		"pool_size": 4,
		"amount": 16,
		"lifetime": 0.28,
		"explosiveness": 0.96,
		"speed_min": 2.8,
		"speed_max": 6.4,
		"spread": 58.0,
		"gravity": Vector3(0.0, -9.8, 0.0),
		"damping": 1.2,
		"scale_min": 0.06,
		"scale_max": 0.13,
		"start_color": Color(1.0, 0.85, 0.38, 1.0),
		"end_color": Color(1.0, 0.32, 0.08, 0.0),
		"emission_color": Color(1.0, 0.78, 0.30, 1.0),
		"emission_energy": 2.8,
	},
	&"spider_ichor": {
		"pool_size": 4,
		"amount": 18,
		"lifetime": 0.42,
		"explosiveness": 0.94,
		"speed_min": 2.0,
		"speed_max": 5.2,
		"spread": 68.0,
		"gravity": Vector3(0.0, -11.0, 0.0),
		"damping": 1.5,
		"scale_min": 0.08,
		"scale_max": 0.17,
		"start_color": Color(0.76, 0.22, 0.88, 1.0),
		"end_color": Color(0.28, 0.05, 0.36, 0.0),
		"emission_color": Color(0.72, 0.24, 0.92, 1.0),
		"emission_energy": 1.6,
	},
	&"venom_splash": {
		"pool_size": 4,
		"amount": 20,
		"lifetime": 0.44,
		"explosiveness": 0.95,
		"speed_min": 1.8,
		"speed_max": 5.0,
		"spread": 82.0,
		"gravity": Vector3(0.0, -9.0, 0.0),
		"damping": 1.8,
		"scale_min": 0.09,
		"scale_max": 0.19,
		"start_color": Color(0.45, 0.98, 0.30, 1.0),
		"end_color": Color(0.14, 0.52, 0.08, 0.0),
		"emission_color": Color(0.42, 1.0, 0.26, 1.0),
		"emission_energy": 2.4,
	},
	&"heal_burst": {
		"pool_size": 2,
		"amount": 22,
		"lifetime": 0.65,
		"explosiveness": 0.45,
		"speed_min": 1.0,
		"speed_max": 2.4,
		"spread": 42.0,
		"gravity": Vector3(0.0, 2.6, 0.0),
		"damping": 1.0,
		"scale_min": 0.07,
		"scale_max": 0.15,
		"start_color": Color(1.0, 0.86, 0.34, 1.0),
		"end_color": Color(1.0, 0.55, 0.12, 0.0),
		"emission_color": Color(1.0, 0.82, 0.28, 1.0),
		"emission_energy": 3.0,
	},
	&"bonfire_kindled": {
		"pool_size": 2,
		"amount": 28,
		"lifetime": 0.78,
		"explosiveness": 0.65,
		"speed_min": 1.6,
		"speed_max": 3.6,
		"spread": 55.0,
		"gravity": Vector3(0.0, 3.2, 0.0),
		"damping": 0.8,
		"scale_min": 0.08,
		"scale_max": 0.18,
		"start_color": Color(1.0, 0.72, 0.22, 1.0),
		"end_color": Color(0.95, 0.24, 0.06, 0.0),
		"emission_color": Color(1.0, 0.58, 0.16, 1.0),
		"emission_energy": 3.4,
	},
}

@export var enabled: bool = true

var _pools: Dictionary[StringName, Array] = {}
var _cursors: Dictionary[StringName, int] = {}
var _event_bus: GameEventBus


func _ready() -> void:
	_build_pools()
	_event_bus = get_node_or_null("/root/EventBus") as GameEventBus
	if _event_bus and not _event_bus.vfx_requested.is_connected(_on_vfx_requested):
		_event_bus.vfx_requested.connect(_on_vfx_requested)


func _exit_tree() -> void:
	if _event_bus and _event_bus.vfx_requested.is_connected(_on_vfx_requested):
		_event_bus.vfx_requested.disconnect(_on_vfx_requested)
	_pools.clear()
	_cursors.clear()


func _on_vfx_requested(effect_name: StringName, world_pos: Vector3, normal_or_dir: Vector3) -> void:
	spawn_vfx(effect_name, world_pos, normal_or_dir)


func spawn_vfx(effect_name: StringName, world_pos: Vector3, normal_or_dir: Vector3 = Vector3.UP) -> void:
	if not enabled or not _pools.has(effect_name):
		return
	var pool: Array = _pools[effect_name]
	if pool.is_empty():
		return
	var idx: int = int(_cursors.get(effect_name, 0))
	_cursors[effect_name] = (idx + 1) % pool.size()
	var emitter_var: Variant = pool[idx]
	if not (emitter_var is GPUParticles3D):
		return
	var emitter: GPUParticles3D = emitter_var
	if not emitter.is_inside_tree():
		return

	emitter.global_position = world_pos
	var dir: Vector3 = normal_or_dir.normalized() if normal_or_dir.length_squared() > 0.0001 else Vector3.UP
	var up_ref: Vector3 = Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.96 else Vector3.UP
	emitter.look_at(world_pos + dir, up_ref)
	emitter.restart()
	emitter.emitting = true


func has_effect(effect_name: StringName) -> bool:
	return _pools.has(effect_name)


func get_effect_count() -> int:
	return _pools.size()


func _build_pools() -> void:
	for key_var: Variant in EFFECT_CONFIGS.keys():
		var effect_name: StringName = key_var
		var cfg: Dictionary = EFFECT_CONFIGS[effect_name]
		var pool_size: int = int(cfg.get("pool_size", 3))
		var list: Array[GPUParticles3D] = []
		for i: int in pool_size:
			var p: GPUParticles3D = _create_emitter(effect_name, cfg, i)
			add_child(p)
			list.append(p)
		_pools[effect_name] = list
		_cursors[effect_name] = 0


func _create_emitter(effect_name: StringName, cfg: Dictionary, index: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "%s_%d" % [String(effect_name), index]
	p.amount = int(cfg["amount"])
	p.lifetime = float(cfg["lifetime"])
	p.one_shot = true
	p.emitting = false
	p.local_coords = false
	p.explosiveness = float(cfg["explosiveness"])

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 0.25, -1.0).normalized()
	pmat.spread = float(cfg["spread"])
	pmat.initial_velocity_min = float(cfg["speed_min"])
	pmat.initial_velocity_max = float(cfg["speed_max"])
	pmat.gravity = cfg["gravity"]
	pmat.damping_min = float(cfg["damping"])
	pmat.damping_max = float(cfg["damping"])
	pmat.scale_min = float(cfg["scale_min"])
	pmat.scale_max = float(cfg["scale_max"])
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pmat.emission_sphere_radius = 0.22 if effect_name == &"heal_burst" or effect_name == &"bonfire_kindled" else 0.12

	var grad := Gradient.new()
	grad.set_color(0, cfg["start_color"])
	grad.set_color(1, cfg["end_color"])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pmat.color_ramp = grad_tex
	p.process_material = pmat

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.55, 0.55, 0.55)
	var mesh_mat := StandardMaterial3D.new()
	mesh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh_mat.vertex_color_use_as_albedo = true
	mesh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var em_col: Color = cfg["emission_color"]
	var em_energy: float = float(cfg["emission_energy"])
	if em_energy > 0.0:
		mesh_mat.emission_enabled = true
		mesh_mat.emission = em_col
		mesh_mat.emission_energy_multiplier = em_energy
	mesh.material = mesh_mat
	p.draw_pass_1 = mesh
	return p
