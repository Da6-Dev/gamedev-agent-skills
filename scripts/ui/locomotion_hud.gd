class_name LocomotionHUD
extends CanvasLayer
## Playable HUD with smooth HP/Stamina tweens, lock-on reticle, and F3-toggleable debug telemetry via EventBus.

@export var debug_visible: bool = false
@export_range(0.05, 1.0, 0.01) var hp_tween_duration: float = 0.22
@export_range(0.05, 1.0, 0.01) var stamina_tween_duration: float = 0.16

@onready var panel: PanelContainer = get_node_or_null("Panel") as PanelContainer
@onready var controls_label: Label = get_node_or_null("Panel/Margin/VBox/ControlsLabel") as Label
@onready var status_label: Label = get_node_or_null("Panel/Margin/VBox/StatusLabel") as Label
@onready var debug_hint_label: Label = get_node_or_null("Panel/Margin/VBox/BarsRow/DebugHintLabel") as Label
@onready var health_bar: ProgressBar = get_node_or_null("Panel/Margin/VBox/BarsRow/HealthBar") as ProgressBar
@onready var stamina_bar: ProgressBar = get_node_or_null("Panel/Margin/VBox/BarsRow/StaminaBar") as ProgressBar
@onready var lock_on_reticle: Control = get_node_or_null("LockOnReticle") as Control

var _event_bus: GameEventBus
var _hp_tween: Tween
var _stamina_tween: Tween
var _hp_target: float = -1.0
var _stamina_target: float = -1.0
var _lock_target: Node3D
var _cached_state: StringName = &"Idle"
var _cached_blend: Vector2 = Vector2.ZERO
var _cached_speed: float = 0.0
var _cached_weapon_status: String = "No cinto"


func _ready() -> void:
	if health_bar:
		health_bar.step = 0.0
		_hp_target = health_bar.value
	if stamina_bar:
		stamina_bar.step = 0.0
		_stamina_target = stamina_bar.value
	if lock_on_reticle:
		lock_on_reticle.visible = false

	_apply_debug_visibility()

	_event_bus = get_node_or_null("/root/EventBus") as GameEventBus
	if _event_bus:
		_event_bus.player_state_updated.connect(_on_player_state_updated)
		_event_bus.player_health_changed.connect(_on_player_health_changed)
		_event_bus.player_stamina_changed.connect(_on_player_stamina_changed)
		_event_bus.lock_on_target_changed.connect(_on_lock_on_target_changed)


func _exit_tree() -> void:
	if _hp_tween:
		_hp_tween.kill()
	if _stamina_tween:
		_stamina_tween.kill()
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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event
		if key_event.pressed and not key_event.echo and (key_event.keycode == KEY_F3 or key_event.physical_keycode == KEY_F3):
			toggle_debug()
			get_viewport().set_input_as_handled()


func toggle_debug() -> void:
	set_debug_visible(not debug_visible)


func set_debug_visible(enabled: bool) -> void:
	if debug_visible == enabled:
		return
	debug_visible = enabled
	_apply_debug_visibility()


func _apply_debug_visibility() -> void:
	if controls_label:
		controls_label.visible = debug_visible
	if status_label:
		status_label.visible = debug_visible
		if debug_visible:
			_refresh_status_label()
	if debug_hint_label:
		debug_hint_label.text = "[F3] Ocultar" if debug_visible else "[F3] Debug"
	if panel:
		panel.reset_size()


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


func _refresh_status_label() -> void:
	if not status_label:
		return
	status_label.text = "Estado: %s  |  Blend: (%.2f, %.2f)  |  Velocidade: %.2f m/s  |  Clava: %s" % [
		String(_cached_state), _cached_blend.x, _cached_blend.y, _cached_speed, _cached_weapon_status
	]


func _animate_bar(
	bar: ProgressBar,
	existing_tween: Tween,
	current: float,
	maximum: float,
	base_duration: float
) -> Tween:
	if not bar:
		return existing_tween
	bar.max_value = maximum
	var delta_val: float = absf(current - bar.value)
	if delta_val < 0.05:
		if existing_tween:
			existing_tween.kill()
		bar.value = current
		return null
	if existing_tween:
		existing_tween.kill()
	# Larger bursts (damage, swings, dodges) ease smoothly; fine per-frame regen/drain tracks crisply.
	var duration: float = base_duration if delta_val >= 2.0 else minf(0.06, base_duration)
	var tw: Tween = create_tween()
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(bar, "value", current, duration)
	return tw


func _on_player_state_updated(
	anim_state: StringName,
	blend_pos: Vector2,
	horizontal_speed: float,
	weapon_status: String
) -> void:
	_cached_state = anim_state
	_cached_blend = blend_pos
	_cached_speed = horizontal_speed
	_cached_weapon_status = weapon_status
	if debug_visible:
		_refresh_status_label()


func _on_player_health_changed(current: float, maximum: float) -> void:
	if is_equal_approx(_hp_target, current) and health_bar and is_equal_approx(health_bar.max_value, maximum):
		return
	_hp_target = current
	_hp_tween = _animate_bar(health_bar, _hp_tween, current, maximum, hp_tween_duration)


func _on_player_stamina_changed(current: float, maximum: float) -> void:
	if is_equal_approx(_stamina_target, current) and stamina_bar and is_equal_approx(stamina_bar.max_value, maximum):
		return
	_stamina_target = current
	_stamina_tween = _animate_bar(stamina_bar, _stamina_tween, current, maximum, stamina_tween_duration)


func _on_lock_on_target_changed(target_node: Node3D) -> void:
	_lock_target = target_node
	if lock_on_reticle:
		lock_on_reticle.visible = _lock_target != null and is_instance_valid(_lock_target)
