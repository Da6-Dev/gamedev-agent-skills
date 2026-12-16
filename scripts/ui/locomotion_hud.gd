class_name LocomotionHUD
extends CanvasLayer
## Decoupled test HUD displaying controls and live directional locomotion state via EventBus.

@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel

var _event_bus: GameEventBus


func _ready() -> void:
	_event_bus = get_node_or_null("/root/EventBus") as GameEventBus
	if _event_bus:
		_event_bus.player_state_updated.connect(_on_player_state_updated)


func _exit_tree() -> void:
	if _event_bus and _event_bus.player_state_updated.is_connected(_on_player_state_updated):
		_event_bus.player_state_updated.disconnect(_on_player_state_updated)


func _on_player_state_updated(
	anim_state: StringName,
	blend_pos: Vector2,
	horizontal_speed: float,
	weapon_status: String
) -> void:
	if not status_label:
		return
	status_label.text = "Estado: %s  |  Blend: (%.2f, %.2f)  |  Velocidade: %.2f m/s  |  Clava: %s" % [
		String(anim_state), blend_pos.x, blend_pos.y, horizontal_speed, weapon_status
	]
