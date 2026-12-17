class_name ThirdPersonCamera
extends SpringArm3D
## Soulslike third-person SpringArm3D camera with mouse + gamepad orbit,
## enemy lock-on framing, and unscaled trauma-based camera shake.

signal lock_on_changed(target_node: Node3D)

@export var target: Node3D
@export var follow_offset: Vector3 = Vector3(0.0, 1.48, 0.0)
@export var follow_speed: float = 14.0
@export var mouse_sensitivity: float = 0.0025
@export var gamepad_sensitivity: float = 2.60
@export var min_pitch_deg: float = -55.0
@export var max_pitch_deg: float = 35.0
@export var default_pitch_deg: float = -16.0
@export var capture_mouse_on_ready: bool = true

@export_group("Lock-On")
@export var lock_on_range: float = 18.0
@export var lock_on_yaw_speed: float = 11.0
@export var lock_on_pitch_speed: float = 8.0
@export var lock_on_pitch_bias_deg: float = -10.0

@export_group("Camera Shake")
@export var shake_decay: float = 2.60
@export var shake_max_offset: Vector2 = Vector2(0.11, 0.08)
@export var shake_max_roll_deg: float = 1.80
@export_range(0.0, 1.0) var shake_strength: float = 0.85

var yaw: float = 0.0
var pitch: float = 0.0

var _lock_target: Node3D
var _switch_cooldown: float = 0.0
var _trauma: float = 0.0
var _shake_t: float = 0.0
var _last_shake_usec: int = 0
var _event_bus: GameEventBus

@onready var _camera: Camera3D = get_node_or_null("Camera3D") as Camera3D


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pitch = deg_to_rad(default_pitch_deg)
	if target:
		yaw = target.global_rotation.y
		global_position = target.global_position + follow_offset
	rotation = Vector3(pitch, yaw, 0.0)
	reset_physics_interpolation()

	_event_bus = get_node_or_null("/root/EventBus") as GameEventBus
	if _event_bus and not _event_bus.hit_stop_requested.is_connected(_on_hit_stop_requested):
		_event_bus.hit_stop_requested.connect(_on_hit_stop_requested)

	if capture_mouse_on_ready and not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	if _event_bus and _event_bus.hit_stop_requested.is_connected(_on_hit_stop_requested):
		_event_bus.hit_stop_requested.disconnect(_on_hit_stop_requested)
	_trauma = 0.0
	if _camera:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
		_camera.rotation.z = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("lock_on"):
		toggle_lock_on()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		if is_locked_on():
			if absf(motion.relative.x) >= 38.0 and _switch_cooldown <= 0.0:
				var flick_dir: int = -1 if motion.relative.x < 0.0 else 1
				_switch_lock_on(flick_dir)
		else:
			yaw -= motion.relative.x * mouse_sensitivity
			pitch = clampf(
				pitch - motion.relative.y * mouse_sensitivity,
				deg_to_rad(min_pitch_deg),
				deg_to_rad(max_pitch_deg)
			)
	elif event is InputEventMouseButton:
		var btn := event as InputEventMouseButton
		if btn.pressed and btn.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if _switch_cooldown > 0.0:
		_switch_cooldown = maxf(0.0, _switch_cooldown - delta)

	var look_vec: Vector2 = Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down")
	if is_locked_on():
		if absf(look_vec.x) > 0.72 and _switch_cooldown <= 0.0:
			_switch_lock_on(-1 if look_vec.x < 0.0 else 1)
	elif look_vec.length_squared() > 0.0001:
		yaw -= look_vec.x * gamepad_sensitivity * delta
		pitch = clampf(
			pitch - look_vec.y * gamepad_sensitivity * delta,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)

	if target:
		var target_origin: Vector3 = target.get_global_transform_interpolated().origin
		var desired_pos: Vector3 = target_origin + follow_offset
		global_position = global_position.lerp(desired_pos, minf(1.0, follow_speed * delta))

		if is_locked_on():
			if not _is_valid_lock_target(_lock_target, lock_on_range * 1.25):
				clear_lock_on()
			else:
				_update_lock_on_aim(target_origin, delta)

	rotation = Vector3(pitch, yaw, 0.0)
	_update_camera_shake()


func toggle_lock_on() -> void:
	if is_locked_on():
		clear_lock_on()
		return
	var candidate: Node3D = _find_best_lock_on_target(0)
	if candidate:
		set_lock_on_target(candidate)


func set_lock_on_target(new_target: Node3D) -> void:
	if _lock_target == new_target:
		return
	_lock_target = new_target
	_switch_cooldown = 0.25
	lock_on_changed.emit(_lock_target)
	if _event_bus:
		_event_bus.lock_on_target_changed.emit(_lock_target)


func clear_lock_on() -> void:
	if not _lock_target:
		return
	_lock_target = null
	lock_on_changed.emit(null)
	if _event_bus:
		_event_bus.lock_on_target_changed.emit(null)


func is_locked_on() -> bool:
	return _lock_target != null and is_instance_valid(_lock_target)


func get_lock_on_target() -> Node3D:
	return _lock_target if is_locked_on() else null


func get_lock_on_world_position() -> Vector3:
	if not is_locked_on():
		return Vector3.ZERO
	return _resolve_target_point(_lock_target)


func add_trauma(amount: float) -> void:
	if _trauma <= 0.0:
		_last_shake_usec = Time.get_ticks_usec()
	_trauma = clampf(_trauma + maxf(0.0, amount), 0.0, 1.0)


func _on_hit_stop_requested(duration: float, _time_scale: float) -> void:
	add_trauma(clampf(duration * 7.5, 0.28, 0.72))


func _update_lock_on_aim(target_origin: Vector3, delta: float) -> void:
	var aim_pos: Vector3 = _resolve_target_point(_lock_target)
	var to_enemy: Vector3 = aim_pos - target_origin
	var horiz_dist: float = maxf(0.1, Vector2(to_enemy.x, to_enemy.z).length())
	# Camera forward is -Z when yaw == 0 -> atan2(-dx, -dz)
	var desired_yaw: float = atan2(-to_enemy.x, -to_enemy.z)
	var desired_pitch: float = atan2(to_enemy.y - follow_offset.y, horiz_dist) + deg_to_rad(lock_on_pitch_bias_deg)
	desired_pitch = clampf(desired_pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))

	yaw = lerp_angle(yaw, desired_yaw, minf(1.0, lock_on_yaw_speed * delta))
	pitch = lerpf(pitch, desired_pitch, minf(1.0, lock_on_pitch_speed * delta))


func _switch_lock_on(direction_bias: int) -> void:
	var next_target: Node3D = _find_best_lock_on_target(direction_bias)
	if next_target and next_target != _lock_target:
		set_lock_on_target(next_target)


func _find_best_lock_on_target(direction_bias: int) -> Node3D:
	if not target or not is_inside_tree():
		return null
	var origin: Vector3 = target.global_position
	var cam_fwd: Vector3 = -global_transform.basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized() if cam_fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var cam_right: Vector3 = global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized() if cam_right.length_squared() > 0.0001 else Vector3.RIGHT

	var best: Node3D = null
	var best_score: float = INF

	for candidate: Node in get_tree().get_nodes_in_group("lock_on_targets"):
		if candidate is not Node3D:
			continue
		var node3d := candidate as Node3D
		if node3d == _lock_target and direction_bias != 0:
			continue
		if not _is_valid_lock_target(node3d, lock_on_range):
			continue
		var to_cand: Vector3 = _resolve_target_point(node3d) - origin
		var dist: float = to_cand.length()
		var flat_dir: Vector3 = Vector3(to_cand.x, 0.0, to_cand.z).normalized()
		var fwd_dot: float = cam_fwd.dot(flat_dir)
		if fwd_dot < 0.15:
			continue
		if direction_bias != 0:
			var side_dot: float = cam_right.dot(flat_dir)
			if direction_bias < 0 and side_dot >= -0.05:
				continue
			if direction_bias > 0 and side_dot <= 0.05:
				continue
		var score: float = dist * (1.5 - fwd_dot)
		if score < best_score:
			best_score = score
			best = node3d
	return best


func _is_valid_lock_target(node: Node3D, max_dist: float) -> bool:
	if not is_instance_valid(node) or not node.is_inside_tree() or not node.is_in_group("lock_on_targets"):
		return false
	if node.has_method("is_lock_on_valid") and not bool(node.call("is_lock_on_valid")):
		return false
	if target and target.global_position.distance_to(node.global_position) > max_dist:
		return false
	return true


func _resolve_target_point(node: Node3D) -> Vector3:
	if node.has_method("get_lock_on_position"):
		var pos_val: Variant = node.call("get_lock_on_position")
		if pos_val is Vector3:
			return pos_val
	var marker: Node3D = node.get_node_or_null("LockOnPoint") as Node3D
	if marker:
		return marker.global_position
	return node.global_position + Vector3(0.0, 1.25, 0.0)


func _update_camera_shake() -> void:
	if not _camera:
		return
	if _trauma <= 0.0:
		if _camera.h_offset != 0.0 or _camera.v_offset != 0.0 or _camera.rotation.z != 0.0:
			_camera.h_offset = 0.0
			_camera.v_offset = 0.0
			_camera.rotation.z = 0.0
		return

	var now: int = Time.get_ticks_usec()
	var dt: float = clampf((now - _last_shake_usec) / 1_000_000.0, 0.0, 0.05)
	_last_shake_usec = now
	_trauma = maxf(_trauma - shake_decay * dt, 0.0)
	var shake: float = _trauma * _trauma * shake_strength
	_shake_t += dt * 38.0
	_camera.h_offset = shake_max_offset.x * sin(_shake_t * 1.7) * shake
	_camera.v_offset = shake_max_offset.y * sin(_shake_t * 2.3) * shake
	_camera.rotation.z = deg_to_rad(shake_max_roll_deg) * shake * sin(_shake_t * 1.1)
