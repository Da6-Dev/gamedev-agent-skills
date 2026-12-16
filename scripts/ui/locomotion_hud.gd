class_name LocomotionHUD
extends CanvasLayer
## Decoupled test HUD displaying controls, live locomotion state, HP/Stamina bars, and Lock-On reticle via EventBus.

@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel
@onready var health_bar: ProgressBar = get_node_or_null("Panel/Margin/VBox/BarsRow/HealthBar") as ProgressBar
@onready var stamina_bar: ProgressBar = get_node_or_null("Panel/Margin/VBox/BarsRow/StaminaBar") as ProgressBar
@onready var lock_on_reticle: Control = get_node_or_null("LockOnReticle") as Control

var _event_bus: GameEventBus
var _hp_tween: Tween
var _lock_target: Node3D


func _ready() -> void:
	if health_bar:
		health_bar.step = 0.0
	if stamina_bar:
		stamina_bar.step = 0.0
	if lock_on_reticle:
		lock_on_reticle.visible = false

	_event_bus = get_node_or_null("/root/EventBus") as GameEventBus
	if _event_bus:
		_event_bus.player_state_updated.connect(_on_player_state_updated)
		_event_bus.player_health_changed.connect(_on_player_health_changed)
		_event_bus.player_stamina_changed.connect(_on_player_stamina_changed)
		_event_bus.lock_on_target_changed.connect(_on_lock_on_target_changed)


func _exit_tree() -> void:
	if not _event_bus:
		return
	if _event_bus.player_state_updated.is_connected(_on_player_state_updated):
		_event_bus.player_state_updated.disconnect(_on_player_state_updated)
	if _event_bus.player_health_changed.is_connected(_on_player_health_changed):
		_event_bus.player_health_changed.disconnect(_on_player_health_changed)
	if _event_bus.player_stamina_changed.is_connected(_on_player_stamina_changed):
		_event_bus.player_stamina_changed.disconnect(_on_player_stamina_changed)
	if _event_bus.lock_on_target_changed.is_connected(_on_lock_on_target_changed):
		_event_bus.lock_on_target_changed.disconnect(_on_lock_on_target_changed)


func _process(_delta: float) -> void:
	if not lock_on_reticle:
		return
	if not _lock_target or not is_instance_valid(_lock_target):
		lock_on_reticle.visible = false
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not cam:
		lock_on_reticle.visible = false
		return
	var world_pos: Vector3 = _resolve_target_point(_lock_target)
	if cam.is_position_behind(world_pos):
		lock_on_reticle.visible = false
		return
	lock_on_reticle.visible = true
	lock_on_reticle.position = cam.unproject_position(world_pos)


func _resolve_target_point(node: Node3D) -> Vector3:
	if node.has_method("get_lock_on_position"):
		var pos_val: Variant = node.call("get_lock_on_position")
		if pos_val is Vector3:
			return pos_val
	var marker: Node3D = node.get_node_or_null("LockOnPoint") as Node3D
	if marker:
		return marker.global_position
	return node.global_position + Vector3(0.0, 1.25, 0.0)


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


func _on_lock_on_target_changed(target_node: Node3D) -> void:
	_lock_target = target_node
	if lock_on_reticle:
		lock_on_reticle.visible = _lock_target != null and is_instance_valid(_lock_target)
