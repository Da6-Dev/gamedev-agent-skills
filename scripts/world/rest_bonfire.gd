class_name RestBonfire
extends StaticBody3D
## Interactive Soulslike bonfire/altar checkpoint restoring HP, stamina, Estus flasks, and respawning enemies.

@export var prompt_text: String = "[E] Descansar na Fogueira"
@export var flame_light_base_energy: float = 2.4

@onready var interact_area: Area3D = get_node_or_null("InteractArea") as Area3D
@onready var spawn_point: Marker3D = get_node_or_null("SpawnPoint") as Marker3D
@onready var flame_light: OmniLight3D = get_node_or_null("FlameLight") as OmniLight3D
@onready var flame_mesh: MeshInstance3D = get_node_or_null("FlameMesh") as MeshInstance3D

var _event_bus: GameEventBus
var _time: float = 0.0
var _player_inside: Node3D


func _ready() -> void:
	_event_bus = get_node_or_null("/root/EventBus") as GameEventBus
	if interact_area:
		if not interact_area.body_entered.is_connected(_on_body_entered):
			interact_area.body_entered.connect(_on_body_entered)
		if not interact_area.body_exited.is_connected(_on_body_exited):
			interact_area.body_exited.connect(_on_body_exited)


func _exit_tree() -> void:
	if _player_inside and is_instance_valid(_player_inside) and _player_inside.has_method("set_active_bonfire"):
		_player_inside.call("set_active_bonfire", null)


func _process(delta: float) -> void:
	_time += delta
	if flame_light:
		flame_light.light_energy = flame_light_base_energy + sin(_time * 7.4) * 0.28 + cos(_time * 13.1) * 0.14
	if flame_mesh:
		var pulse: float = 1.0 + sin(_time * 6.8) * 0.08
		flame_mesh.scale = Vector3(pulse, 1.0 + cos(_time * 8.2) * 0.12, pulse)


func interact(player: Node3D) -> void:
	if not player or not player.is_inside_tree():
		return
	var respawn_pos: Vector3 = spawn_point.global_position if spawn_point else (global_position + Vector3(0.0, 0.0, 1.6))
	var respawn_yaw: float = rotation.y
	if player.has_method("rest_at_checkpoint"):
		player.call("rest_at_checkpoint", respawn_pos, respawn_yaw)

	if is_inside_tree():
		for proj: Node in get_tree().get_nodes_in_group("venom_projectiles"):
			if is_instance_valid(proj):
				proj.queue_free()
		for enemy: Node in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy.has_method("reset_enemy"):
				enemy.call("reset_enemy")


func is_player_in_range() -> bool:
	return _player_inside != null and is_instance_valid(_player_inside)


func _on_body_entered(body: Node3D) -> void:
	if not (body is KnightPlayer):
		return
	_player_inside = body
	if body.has_method("set_active_bonfire"):
		body.call("set_active_bonfire", self)
	if _event_bus:
		_event_bus.checkpoint_prompt_changed.emit(true, prompt_text)


func _on_body_exited(body: Node3D) -> void:
	if body != _player_inside:
		return
	_player_inside = null
	if is_instance_valid(body) and body.has_method("set_active_bonfire"):
		body.call("set_active_bonfire", null)
	if _event_bus:
		_event_bus.checkpoint_prompt_changed.emit(false, "")
