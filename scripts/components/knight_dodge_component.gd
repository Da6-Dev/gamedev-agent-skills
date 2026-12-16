class_name KnightDodgeComponent
extends Node
## Manages 8-directional dodge rolls, input buffering, cooldowns, and roll velocity curve.

signal dodge_started(state_name: StringName, direction: Vector2)
signal dodge_ended()

var config: KnightStatsConfig

var _dodge_timer: float = 0.0
var _dodge_cooldown_timer: float = 0.0
var _dodge_buffer_timer: float = 0.0
var _queued_dodge_dir: Vector2 = Vector2.ZERO
var _dodge_dir: Vector2 = Vector2.RIGHT
var _dodge_state: StringName = &"Dodge_Right"
var _last_dodge_side: float = -1.0


func setup(p_config: KnightStatsConfig) -> void:
	config = p_config


func tick(delta: float) -> bool:
	## Advances dodge timers and returns true on the frame an active dodge finishes.
	if _dodge_buffer_timer > 0.0:
		_dodge_buffer_timer = maxf(0.0, _dodge_buffer_timer - delta)
	if _dodge_cooldown_timer > 0.0:
		_dodge_cooldown_timer = maxf(0.0, _dodge_cooldown_timer - delta)

	var finished_now: bool = false
	if _dodge_timer > 0.0:
		_dodge_timer = maxf(0.0, _dodge_timer - delta)
		if _dodge_timer == 0.0:
			_dodge_cooldown_timer = config.dodge_cooldown
			finished_now = true
			dodge_ended.emit()
	return finished_now


func request_dodge(dir: Vector2, can_execute_now: bool, armed: bool) -> bool:
	if not can_execute_now:
		_dodge_buffer_timer = config.dodge_buffer_time
		_queued_dodge_dir = dir
		return false
	execute_now(dir, armed)
	return true


func try_consume_buffer(can_execute_now: bool, fallback_dir: Vector2, armed: bool) -> bool:
	if _dodge_buffer_timer <= 0.0 or not can_execute_now:
		return false
	var dir: Vector2 = _queued_dodge_dir if _queued_dodge_dir.length() > 0.1 else fallback_dir
	execute_now(dir, armed)
	return true


func execute_now(dir: Vector2, armed: bool) -> void:
	_dodge_buffer_timer = 0.0
	if dir.length() > 0.1:
		_dodge_dir = dir.normalized()
		if absf(_dodge_dir.x) > 0.1:
			_last_dodge_side = -1.0 if _dodge_dir.x < 0.0 else 1.0
	else:
		_last_dodge_side = -_last_dodge_side
		_dodge_dir = Vector2(_last_dodge_side, 0.0)
	_dodge_state = state_for_dir(_dodge_dir, armed)
	_dodge_timer = config.dodge_duration
	dodge_started.emit(_dodge_state, _dodge_dir)


func cancel() -> void:
	_dodge_timer = 0.0
	_dodge_buffer_timer = 0.0


func clear_buffer() -> void:
	_dodge_buffer_timer = 0.0


func compute_velocity(right_dir: Vector3, forward_dir: Vector3) -> Vector3:
	var dodge_u: float = 1.0 - (_dodge_timer / maxf(config.dodge_duration, 0.001))
	var accel_in: float = smoothstep(0.0, 0.20, dodge_u)
	var brake_out: float = 1.0 - smoothstep(0.66, 1.0, dodge_u)
	var dodge_mult: float = 0.20 + 0.80 * accel_in * brake_out
	var dodge_vec: Vector3 = (right_dir * _dodge_dir.x) + (forward_dir * _dodge_dir.y)
	return dodge_vec.normalized() * (config.dodge_speed * dodge_mult)


func is_dodging() -> bool:
	return _dodge_timer > 0.0


func is_on_cooldown() -> bool:
	return _dodge_cooldown_timer > 0.0


func has_buffered_dodge() -> bool:
	return _dodge_buffer_timer > 0.0


func get_dodge_state() -> StringName:
	return _dodge_state


static func state_for_dir(dir: Vector2, armed: bool = false) -> StringName:
	var deg: float = rad_to_deg(atan2(dir.x, dir.y))
	var prefix: String = "Mace_" if armed else ""
	if absf(deg) <= 22.5:
		return StringName(prefix + "Dodge_Forward")
	elif deg > 22.5 and deg <= 67.5:
		return StringName(prefix + "Dodge_ForwardRight")
	elif deg > 67.5 and deg <= 112.5:
		return StringName(prefix + "Dodge_Right")
	elif deg > 112.5 and deg <= 157.5:
		return StringName(prefix + "Dodge_BackwardRight")
	elif absf(deg) > 157.5:
		return StringName(prefix + "Dodge_Backward")
	elif deg >= -157.5 and deg < -112.5:
		return StringName(prefix + "Dodge_BackwardLeft")
	elif deg >= -112.5 and deg < -67.5:
		return StringName(prefix + "Dodge_Left")
	else:
		return StringName(prefix + "Dodge_ForwardLeft")
