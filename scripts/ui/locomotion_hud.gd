class_name LocomotionHUD
extends CanvasLayer
## Decoupled test HUD displaying controls, live locomotion state, and HP/Stamina bars via EventBus.

@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel
@onready var health_bar: ProgressBar = get_node_or_null("Panel/Margin/VBox/BarsRow/HealthBar") as ProgressBar
@onready var stamina_bar: ProgressBar = get_node_or_null("Panel/Margin/VBox/BarsRow/StaminaBar") as ProgressBar

var _event_bus: GameEventBus
var _hp_tween: Tween


func _ready() -> void:
	if health_bar:
		health_bar.step = 0.0
	if stamina_bar:
		stamina_bar.step = 0.0

	_event_bus = get_node_or_null("/root/EventBus") as GameEventBus
	if _event_bus:
		_event_bus.player_state_updated.connect(_on_player_state_updated)
		_event_bus.player_health_changed.connect(_on_player_health_changed)
		_event_bus.player_stamina_changed.connect(_on_player_stamina_changed)


func _exit_tree() -> void:
	if not _event_bus:
		return
	if _event_bus.player_state_updated.is_connected(_on_player_state_updated):
		_event_bus.player_state_updated.disconnect(_on_player_state_updated)
	if _event_bus.player_health_changed.is_connected(_on_player_health_changed):
		_event_bus.player_health_changed.disconnect(_on_player_health_changed)
	if _event_bus.player_stamina_changed.is_connected(_on_player_stamina_changed):
		_event_bus.player_stamina_changed.disconnect(_on_player_stamina_changed)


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


func _on_player_health_changed(current: float, maximum: float) -> void:
	if not health_bar:
		return
	health_bar.max_value = maximum
	if _hp_tween:
		_hp_tween.kill()
	_hp_tween = create_tween()
	_hp_tween.set_ease(Tween.EASE_OUT)
	_hp_tween.set_trans(Tween.TRANS_QUAD)
	_hp_tween.tween_property(health_bar, "value", current, 0.2)


func _on_player_stamina_changed(current: float, maximum: float) -> void:
	if not stamina_bar:
		return
	stamina_bar.max_value = maximum
	stamina_bar.value = current
