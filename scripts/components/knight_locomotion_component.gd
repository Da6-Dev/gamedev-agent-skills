class_name KnightLocomotionComponent
extends Node
## Handles ground/air locomotion physics, jumping, landing recovery, crouch dimensions, and turn-in-place.

signal jumped()
signal landed(heavy: bool)
signal crouch_changed(crouching: bool)

var config: KnightStatsConfig

var _is_crouching: bool = false
var _is_running_now: bool = false
var _turn_hold_timer: float = 0.0
var _turn_target: float = 0.0

var _coyote_timer: float = 0.0
var _coyote_run_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _was_on_floor: bool = true
var _air_time: float = 0.0
var _max_fall_speed: float = 0.0
var _jump_start_timer: float = 0.0
var _land_timer: float = 0.0
var _land_move_lock_timer: float = 0.0
var _land_heavy: bool = false


func setup(p_config: KnightStatsConfig) -> void:
	config = p_config


func tick_timers(delta: float, on_floor: bool, vertical_vel: float) -> void:
	if on_floor:
		_coyote_timer = config.coyote_time
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		_coyote_run_timer = maxf(0.0, _coyote_run_timer - delta)
		_air_time += delta
		if vertical_vel < 0.0:
			_max_fall_speed = maxf(_max_fall_speed, -vertical_vel)

	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
	if _jump_start_timer > 0.0:
		_jump_start_timer = maxf(0.0, _jump_start_timer - delta)
	if _land_move_lock_timer > 0.0:
		_land_move_lock_timer = maxf(0.0, _land_move_lock_timer - delta)
	if _land_timer > 0.0:
		_land_timer = maxf(0.0, _land_timer - delta)
		if _land_timer == 0.0:
			_land_heavy = false


func request_jump() -> void:
	if _is_running_now or _coyote_run_timer > 0.0:
		_jump_buffer_timer = config.jump_buffer_time


func try_execute_jump(body: CharacterBody3D, can_jump: bool, stand_clear: bool) -> bool:
	if _jump_buffer_timer <= 0.0 or _coyote_timer <= 0.0:
		return false
	if not (_is_running_now or _coyote_run_timer > 0.0):
		return false
	if not can_jump or (_is_crouching and not stand_clear):
		return false

	_coyote_timer = 0.0
	_coyote_run_timer = 0.0
	_jump_buffer_timer = 0.0
	set_crouching(false)
	clear_landing()
	body.floor_snap_length = 0.0
	body.velocity.y = config.jump_velocity

	var jump_fwd: Vector3 = -body.transform.basis.z
	var cur_horiz: float = Vector2(body.velocity.x, body.velocity.z).length()
	var leap_speed: float = maxf(cur_horiz, config.run_speed * config.jump_forward_boost_scale)
	body.velocity.x = jump_fwd.x * leap_speed
	body.velocity.z = jump_fwd.z * leap_speed

	_jump_start_timer = config.jump_start_duration
	_was_on_floor = false
	_air_time = 0.001
	jumped.emit()
	return true


func apply_gravity(body: CharacterBody3D, gravity: float, delta: float) -> void:
	if not body.is_on_floor():
		var grav_scale: float = config.jump_gravity_scale if body.velocity.y > 0.0 else config.fall_gravity_scale
		body.velocity.y = maxf(-config.max_fall_speed, body.velocity.y - gravity * grav_scale * delta)
	body.floor_snap_length = 0.0 if body.velocity.y > 0.0 else 0.25


func clear_landing() -> void:
	_land_timer = 0.0
	_land_move_lock_timer = 0.0
	_land_heavy = false


func clear_jump_buffer() -> void:
	_jump_buffer_timer = 0.0


func interrupt_turn() -> void:
	_turn_hold_timer = 0.0


func set_crouching(enabled: bool) -> void:
	if _is_crouching != enabled:
		_is_crouching = enabled
		crouch_changed.emit(_is_crouching)


func is_crouching() -> bool:
	return _is_crouching


func toggle_crouch(body: CharacterBody3D) -> void:
	if _is_crouching and not can_stand_up(body):
		return
	set_crouching(not _is_crouching)


func is_running() -> bool:
	return _is_running_now


func is_heavy_landing() -> bool:
	return _land_timer > 0.0 and _land_heavy


func is_land_locked() -> bool:
	return _land_timer > 0.0 and _land_move_lock_timer > 0.0


func is_landing_dodge_blocked() -> bool:
	return _land_move_lock_timer > 0.0 and _land_heavy


func is_jump_starting(vel_y: float) -> bool:
	return _jump_start_timer > 0.0 or vel_y > 1.2


func is_landing_active(is_moving: bool, attacking: bool) -> bool:
	return _land_timer > 0.0 and (_land_move_lock_timer > 0.0 or (not is_moving and not attacking))


func get_turn_target() -> float:
	return _turn_target


func update_ground_motion_flags(
	body: CharacterBody3D,
	on_ground: bool,
	blocked: bool,
	input_dir: Vector2,
	wants_sprint: bool
) -> bool:
	var land_locked: bool = is_land_locked()
	if _land_timer > 0.0 and not land_locked and (input_dir.length() > 0.10 or blocked):
		_land_timer = 0.0
		_land_heavy = false

	var is_moving: bool = on_ground and not blocked and not land_locked and input_dir.length() > 0.05
	var running: bool = is_moving and wants_sprint and input_dir.y > 0.35
	_is_running_now = running
	if on_ground:
		_coyote_run_timer = config.coyote_time if running else 0.0
	if running and can_stand_up(body):
		set_crouching(false)
	return is_moving


func update_turn_in_place(can_turn: bool, yaw_diff: float, cam_yaw_rate: float, delta: float) -> bool:
	if not can_turn:
		_turn_hold_timer = 0.0
		return false
	var active_turn: float = yaw_diff + cam_yaw_rate * 0.08
	if absf(yaw_diff) > deg_to_rad(config.turn_threshold_deg) or absf(cam_yaw_rate) > config.turn_rate_threshold:
		_turn_hold_timer = config.turn_hold_duration
		_turn_target = -1.0 if active_turn > 0.0 else 1.0
	else:
		_turn_hold_timer = maxf(0.0, _turn_hold_timer - delta)
	return _turn_hold_timer > 0.0


func compute_locomotion_velocity(
	current_velocity: Vector3,
	move_vec: Vector3,
	input_dir: Vector2,
	wants_sprint: bool,
	on_ground: bool,
	is_moving: bool,
	delta: float
) -> Vector2:
	if not on_ground:
		if input_dir.length() > 0.05:
			var air_base_spd: float = (config.run_speed if (wants_sprint and input_dir.y > 0.35) else config.walk_speed) * config.air_speed_factor
			var cur_horiz: float = Vector2(current_velocity.x, current_velocity.z).length()
			var max_air_spd: float = config.run_speed * config.jump_forward_boost_scale
			var target_air_spd: float = maxf(air_base_spd, minf(max_air_spd, cur_horiz))
			var desired_air_vel: Vector3 = move_vec.normalized() * target_air_spd
			return Vector2(
				move_toward(current_velocity.x, desired_air_vel.x, config.air_acceleration * delta),
				move_toward(current_velocity.z, desired_air_vel.z, config.air_acceleration * delta)
			)
		return Vector2(
			move_toward(current_velocity.x, 0.0, 0.45 * delta),
			move_toward(current_velocity.z, 0.0, 0.45 * delta)
		)

	if is_land_locked():
		var land_brake: float = config.ground_deceleration * (1.4 if _land_heavy else 0.55)
		return Vector2(
			move_toward(current_velocity.x, 0.0, land_brake * delta),
			move_toward(current_velocity.z, 0.0, land_brake * delta)
		)

	if is_moving:
		var target_speed: float
		if _is_running_now:
			var diag_t: float = clampf(absf(input_dir.x) / 0.707, 0.0, 1.0)
			target_speed = config.run_speed * lerpf(1.0, config.diagonal_run_speed_scale, diag_t)
		else:
			var y_scale: float = 1.0 if input_dir.y >= 0.0 else config.backward_speed_scale
			var dir_norm: Vector2 = input_dir.normalized()
			var speed_factor: float = absf(dir_norm.y) * y_scale + absf(dir_norm.x) * config.strafe_speed_scale
			speed_factor = clampf(speed_factor / maxf(1.0, absf(dir_norm.y) + absf(dir_norm.x)), 0.50, 1.0)
			var base_walk_speed: float = config.crouch_walk_speed if _is_crouching else config.walk_speed
			target_speed = base_walk_speed * speed_factor * input_dir.length()
		var desired_vel: Vector3 = move_vec.normalized() * target_speed
		return Vector2(
			move_toward(current_velocity.x, desired_vel.x, config.ground_acceleration * delta),
			move_toward(current_velocity.z, desired_vel.z, config.ground_acceleration * delta)
		)

	return Vector2(
		move_toward(current_velocity.x, 0.0, config.ground_deceleration * delta),
		move_toward(current_velocity.z, 0.0, config.ground_deceleration * delta)
	)


func process_floor_landing(
	body: CharacterBody3D,
	hitting: bool,
	dodging: bool,
	dodge_comp: KnightDodgeComponent,
	input_dir: Vector2,
	armed: bool
) -> bool:
	## Updates grounded tracking and returns true if a buffered dodge executed on landing.
	var dodged_on_land: bool = false
	if not _was_on_floor and body.is_on_floor():
		body.floor_snap_length = 0.25
		if _air_time >= 0.14 and not hitting and not dodging:
			_land_heavy = _max_fall_speed >= config.heavy_land_speed
			if not _land_heavy and dodge_comp and dodge_comp.try_consume_buffer(true, input_dir, armed):
				set_crouching(false)
				dodged_on_land = true
			else:
				_land_timer = config.land_heavy_duration if _land_heavy else config.land_light_duration
				_land_move_lock_timer = 0.36 if _land_heavy else 0.22
				landed.emit(_land_heavy)
		_air_time = 0.0
		_max_fall_speed = 0.0
		_jump_start_timer = 0.0
	elif body.is_on_floor():
		_air_time = 0.0
		_max_fall_speed = 0.0
	_was_on_floor = body.is_on_floor()
	return dodged_on_land


func update_crouch_dimensions(camera_pivot: ThirdPersonCamera, collision_shape: CollisionShape3D, delta: float) -> void:
	var height_lerp: float = minf(1.0, config.anim_blend_speed * delta)
	if camera_pivot:
		var target_cam_y: float = config.crouch_camera_height if _is_crouching else config.stand_camera_height
		camera_pivot.follow_offset.y = lerpf(camera_pivot.follow_offset.y, target_cam_y, height_lerp)
	if collision_shape and collision_shape.shape is CapsuleShape3D:
		var capsule := collision_shape.shape as CapsuleShape3D
		var target_cap_h: float = config.crouch_capsule_height if _is_crouching else config.stand_capsule_height
		capsule.height = lerpf(capsule.height, target_cap_h, height_lerp)
		collision_shape.position.y = capsule.height * 0.5


func can_stand_up(body: CharacterBody3D) -> bool:
	var world: World3D = body.get_world_3d()
	if not world:
		return true
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
	if not space_state:
		return true
	var query := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.31
	cap.height = config.stand_capsule_height - 0.16
	query.shape = cap
	query.transform = Transform3D(
		Basis.IDENTITY,
		body.global_position + Vector3(0.0, (config.stand_capsule_height + 0.16) * 0.5, 0.0)
	)
	query.exclude = [body.get_rid()]
	query.collision_mask = body.collision_mask
	return space_state.intersect_shape(query, 1).is_empty()
