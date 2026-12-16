class_name KnightPlayer
extends CharacterBody3D
## Dark Souls-style directional locomotion controller for the Knight.
## - Character always faces the third-person camera yaw.
## - Standing still while rotating the camera plays Turn_Left / Turn_Right steps.
## - Pressing C / Ctrl toggles crouch (Crouch_Idle / 8-way Crouch_Walk / Crouch_Turn; Shift+W stands to sprint).
## - Pressing Space / Alt (+ A/D) triggers a lateral aerial cambalhota/roll dodge (Dodge_Left / Dodge_Right).
## - 6-point Walk BlendSpace2D (4 cardinals + 2 forward diagonals).
## - 8-point Crouch_Walk BlendSpace2D (4 cardinals + 4 diagonals).
## - 3-point Run BlendSpace1D (Forward, ForwardLeft, ForwardRight) ONLY when moving forward;
##   pure lateral strafe (A/D) or backward (S) always slows down to walk/strafe speed.

@export var walk_speed: float = 2.15
@export var crouch_walk_speed: float = 1.25
@export var run_speed: float = 4.65
@export var dodge_speed: float = 5.60
@export var dodge_duration: float = 0.78
@export var dodge_cooldown: float = 0.14
@export var draw_duration: float = 0.867
@export var draw_grab_time: float = 0.30
@export var sheathe_duration: float = 0.800
@export var sheathe_release_time: float = 0.48
@export var hit_react_duration: float = 0.600
@export var mace_hit_react_duration: float = 0.667
@export var hit_knockback_speed: float = 2.85
@export var hit_knockback_duration: float = 0.24
@export var diagonal_run_speed_scale: float = 0.92
@export var backward_speed_scale: float = 0.80
@export var strafe_speed_scale: float = 0.68
@export var ground_acceleration: float = 14.0
@export var ground_deceleration: float = 16.0
@export var camera_turn_speed: float = 12.0
@export var anim_blend_speed: float = 10.0
@export var turn_threshold_deg: float = 3.5
@export var turn_rate_threshold: float = 0.35
@export var turn_hold_duration: float = 0.14
@export var jump_velocity: float = 5.65
@export var jump_gravity_scale: float = 1.45
@export var fall_gravity_scale: float = 1.80
@export var max_fall_speed: float = 24.0
@export var coyote_time: float = 0.13
@export var jump_buffer_time: float = 0.14
@export var dodge_buffer_time: float = 0.22
@export var air_acceleration: float = 6.0
@export var air_speed_factor: float = 0.90
@export var jump_forward_boost_scale: float = 1.32
@export var heavy_land_speed: float = 7.20
@export var jump_start_duration: float = 0.35
@export var land_light_duration: float = 0.42
@export var land_heavy_duration: float = 0.72

const STAND_CAMERA_HEIGHT: float = 1.48
const CROUCH_CAMERA_HEIGHT: float = 1.08
const STAND_CAPSULE_HEIGHT: float = 1.84
const CROUCH_CAPSULE_HEIGHT: float = 1.30

const ATTACK_DATA: Dictionary = {
	1: {
		"state": &"Mace_Attack_1",
		"duration": 0.800,
		"combo_at": 0.56,
		"move_cancel": 0.78,
		"dodge_cancel": 0.54,
		"lunge_start": 0.20,
		"lunge_end": 0.46,
		"lunge_speed": 2.65,
	},
	2: {
		"state": &"Mace_Attack_2",
		"duration": 0.867,
		"combo_at": 0.58,
		"move_cancel": 0.78,
		"dodge_cancel": 0.54,
		"lunge_start": 0.22,
		"lunge_end": 0.48,
		"lunge_speed": 2.95,
	},
	3: {
		"state": &"Mace_Attack_3",
		"duration": 1.133,
		"combo_at": 1.01,
		"move_cancel": 0.82,
		"dodge_cancel": 0.70,
		"lunge_start": 0.28,
		"lunge_end": 0.60,
		"lunge_speed": 3.55,
	},
	4: {
		"state": &"Mace_Heavy_Attack",
		"duration": 1.400,
		"combo_at": 1.01,
		"move_cancel": 0.84,
		"dodge_cancel": 0.72,
		"lunge_start": 0.36,
		"lunge_end": 0.58,
		"lunge_speed": 4.25,
	},
	5: {
		"state": &"Mace_Run_Attack",
		"duration": 0.867,
		"combo_at": 0.60,
		"move_cancel": 0.80,
		"dodge_cancel": 0.58,
		"lunge_start": 0.00,
		"lunge_end": 0.52,
		"lunge_speed": 4.65,
	},
	6: {
		"state": &"Mace_Roll_Attack",
		"duration": 0.800,
		"combo_at": 0.58,
		"move_cancel": 0.78,
		"dodge_cancel": 0.56,
		"lunge_start": 0.14,
		"lunge_end": 0.46,
		"lunge_speed": 3.85,
	},
}

@onready var anim_tree: AnimationTree = $AnimationTree
@onready var camera_pivot: ThirdPersonCamera = $CameraPivot
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var belt_mace: MeshInstance3D = get_node_or_null("Knight/ARM_Knight/Skeleton3D/SM_Mace")
@onready var held_mace: Node3D = get_node_or_null("Knight/ARM_Knight/Skeleton3D/RightHandSocket/HeldMace")

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _playback: AnimationNodeStateMachinePlayback
var _anim_blend: Vector2 = Vector2.ZERO
var _turn_blend: float = 0.0
var _turn_target: float = 0.0
var _turn_hold_timer: float = 0.0
var _prev_cam_yaw: float = 0.0
var _is_crouching: bool = false
var _mace_equipped: bool = false
var _draw_timer: float = 0.0
var _sheathe_timer: float = 0.0
var _attack_step: int = 0
var _attack_elapsed: float = 0.0
var _queued_attack_step: int = 0
var _is_running_now: bool = false
var _post_dodge_window: float = 0.0
var _queued_roll_attack: bool = false
var _last_anim_target: StringName = &"Idle"
var _dodge_timer: float = 0.0
var _dodge_cooldown_timer: float = 0.0
var _dodge_buffer_timer: float = 0.0
var _queued_dodge_dir: Vector2 = Vector2.ZERO
var _dodge_dir: Vector2 = Vector2.RIGHT
var _dodge_state: StringName = &"Dodge_Right"
var _last_dodge_side: float = -1.0
var _hit_timer: float = 0.0
var _hit_duration: float = 0.600
var _hit_knockback_vel: Vector3 = Vector3.ZERO
var _hit_restart_requested: bool = false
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
var _simulated_input: Vector2 = Vector2.ZERO
var _simulated_sprint: bool = false
var _use_simulated_input: bool = false


func _ready() -> void:
	anim_tree.active = true
	_playback = anim_tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback
	if _playback:
		_playback.start(&"Idle")
	if camera_pivot:
		_prev_cam_yaw = camera_pivot.yaw
	_sync_mace_visibility(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("take_damage"):
		trigger_hit_react()
		get_viewport().set_input_as_handled()
	elif _hit_timer > 0.0:
		return
	elif event.is_action_pressed("jump"):
		trigger_jump()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("dodge"):
		var dodge_axis: Vector2 = _simulated_input if _use_simulated_input else Input.get_vector(
			"move_left", "move_right", "move_backward", "move_forward"
		)
		trigger_dodge_dir(dodge_axis)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("attack"):
		trigger_attack()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("heavy_attack"):
		trigger_heavy_attack()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_weapon") and _dodge_timer <= 0.0 and _attack_step == 0 and _sheathe_timer <= 0.0:
		toggle_mace()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("crouch") and is_on_floor() and _dodge_timer <= 0.0 and _attack_step == 0:
		if _is_crouching and not _can_stand_up():
			get_viewport().set_input_as_handled()
			return
		_is_crouching = not _is_crouching
		get_viewport().set_input_as_handled()


func trigger_dodge(side_dir: float = 0.0) -> void:
	## Convenience wrapper for lateral-only dodges (-1 Left, +1 Right; 0 alternates).
	trigger_dodge_dir(Vector2(side_dir, 0.0))


func _can_execute_dodge_now() -> bool:
	var land_blocks_dodge: bool = _land_move_lock_timer > 0.0 and _land_heavy
	return is_on_floor() and _hit_timer <= 0.0 and not land_blocks_dodge and _dodge_timer <= 0.0 and _dodge_cooldown_timer <= 0.0 and _can_dodge_during_attack()


func trigger_dodge_dir(dir: Vector2) -> void:
	## Triggers an 8-directional Dark Souls ground-roll dodge immediately, or buffers it up to dodge_buffer_time.
	if not _can_execute_dodge_now():
		_dodge_buffer_timer = dodge_buffer_time
		_queued_dodge_dir = dir
		return
	_execute_dodge(dir)


func _execute_dodge(dir: Vector2) -> void:
	_dodge_buffer_timer = 0.0
	_jump_buffer_timer = 0.0
	_land_timer = 0.0
	_land_move_lock_timer = 0.0
	_land_heavy = false
	_clear_attack_state()
	if _draw_timer > 0.0:
		_draw_timer = 0.0
		_sync_mace_visibility(_mace_equipped)
	if _sheathe_timer > 0.0:
		_sheathe_timer = 0.0
		_mace_equipped = false
		_sync_mace_visibility(false)
	_abort_upper_body_actions()
	if dir.length() > 0.1:
		_dodge_dir = dir.normalized()
		if absf(_dodge_dir.x) > 0.1:
			_last_dodge_side = -1.0 if _dodge_dir.x < 0.0 else 1.0
	else:
		_last_dodge_side = -_last_dodge_side
		_dodge_dir = Vector2(_last_dodge_side, 0.0)
	_dodge_state = _dodge_state_for_dir(_dodge_dir, _mace_equipped)
	_is_crouching = false
	_dodge_timer = dodge_duration


func _abort_upper_body_actions() -> void:
	if anim_tree:
		anim_tree.set("parameters/UpperDraw/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		anim_tree.set("parameters/UpperSheathe/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


func _dodge_state_for_dir(dir: Vector2, armed: bool = false) -> StringName:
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


func is_dodging() -> bool:
	return _dodge_timer > 0.0


func trigger_draw_mace() -> void:
	## Plays upper-body Draw_Mace (even while moving/crouching), swaps mace from belt to right hand.
	if _mace_equipped or _draw_timer > 0.0 or _sheathe_timer > 0.0 or _dodge_timer > 0.0 or _hit_timer > 0.0 or _attack_step > 0:
		return
	_draw_timer = draw_duration
	if anim_tree:
		anim_tree.set("parameters/UpperSheathe/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		anim_tree.set("parameters/UpperDraw/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func sheathe_mace() -> void:
	## Plays upper-body Sheathe_Mace (even while moving/crouching), returns mace to belt chain at sheathe_release_time.
	if _sheathe_timer > 0.0 or _dodge_timer > 0.0 or _hit_timer > 0.0:
		return
	_clear_attack_state()
	if _draw_timer > 0.0 and not _mace_equipped:
		_draw_timer = 0.0
		_abort_upper_body_actions()
		_sync_mace_visibility(false)
		return
	if not _mace_equipped:
		return
	_draw_timer = 0.0
	_sheathe_timer = sheathe_duration
	if anim_tree:
		anim_tree.set("parameters/UpperDraw/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		anim_tree.set("parameters/UpperSheathe/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func toggle_mace() -> void:
	if _sheathe_timer > 0.0:
		return
	if _mace_equipped or _draw_timer > 0.0:
		sheathe_mace()
	else:
		trigger_draw_mace()


func is_mace_equipped() -> bool:
	return _mace_equipped


func is_drawing_mace() -> bool:
	return _draw_timer > 0.0


func is_sheathing_mace() -> bool:
	return _sheathe_timer > 0.0


func trigger_hit_react(knockback_dir: Vector3 = Vector3.ZERO) -> void:
	## Plays Hit_React (unarmed) or Mace_Hit_React (holding mace), interrupting active actions cleanly.
	_clear_attack_state()
	_dodge_timer = 0.0
	_dodge_buffer_timer = 0.0
	_post_dodge_window = 0.0
	_draw_timer = 0.0
	_sheathe_timer = 0.0
	_abort_upper_body_actions()
	_is_crouching = false
	_turn_hold_timer = 0.0
	_sync_mace_visibility(_mace_equipped)
	_hit_duration = mace_hit_react_duration if _mace_equipped else hit_react_duration
	_hit_timer = _hit_duration
	var push_dir: Vector3 = knockback_dir
	push_dir.y = 0.0
	if push_dir.length_squared() < 0.001:
		push_dir = transform.basis.z
	_hit_knockback_vel = push_dir.normalized() * hit_knockback_speed
	_hit_restart_requested = true


func is_hit_reacting() -> bool:
	return _hit_timer > 0.0


func trigger_jump() -> void:
	## Dark Souls jump: fixed-height running leap while sprinting forward (or within brief run coyote window).
	if _is_running_now or _coyote_run_timer > 0.0:
		_jump_buffer_timer = jump_buffer_time


func is_airborne() -> bool:
	return not is_on_floor()


func is_heavy_landing() -> bool:
	return _land_timer > 0.0 and _land_heavy


func _can_stand_up() -> bool:
	var space_state := get_world_3d().direct_space_state
	if not space_state:
		return true
	var query := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.31
	cap.height = STAND_CAPSULE_HEIGHT - 0.16
	query.shape = cap
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0.0, (STAND_CAPSULE_HEIGHT + 0.16) * 0.5, 0.0))
	query.exclude = [get_rid()]
	query.collision_mask = collision_mask
	return space_state.intersect_shape(query, 1).is_empty()


func trigger_attack() -> void:
	## Triggers Mace_Run_Attack (while sprinting), Mace_Roll_Attack (during/right after roll), or 3-hit light combo when mace is held.
	if _draw_timer > 0.0 or _sheathe_timer > 0.0 or not _mace_equipped:
		return
	if _dodge_timer > 0.0:
		_queued_roll_attack = true
		return
	_is_crouching = false
	if _attack_step == 0:
		if _post_dodge_window > 0.0:
			_post_dodge_window = 0.0
			_start_attack_step(6)
		elif _is_running_now:
			_start_attack_step(5)
		else:
			_start_attack_step(1)
	else:
		var atk: Dictionary = ATTACK_DATA[_attack_step]
		var u: float = _attack_elapsed / maxf(float(atk["duration"]), 0.001)
		if (_attack_step == 1 or _attack_step == 5 or _attack_step == 6) and u >= 0.10:
			_queued_attack_step = 2
		elif _attack_step == 2 and u >= 0.10:
			_queued_attack_step = 3
		elif (_attack_step == 3 or _attack_step == 4) and u >= 0.68:
			_queued_attack_step = 1


func trigger_heavy_attack() -> void:
	## Triggers or queues the long-windup Heavy Mace Attack while the mace is held in hand.
	if _dodge_timer > 0.0 or _draw_timer > 0.0 or _sheathe_timer > 0.0 or not _mace_equipped:
		return
	_is_crouching = false
	if _attack_step == 0:
		_start_attack_step(4)
	else:
		var atk: Dictionary = ATTACK_DATA[_attack_step]
		var u: float = _attack_elapsed / maxf(float(atk["duration"]), 0.001)
		if (_attack_step < 3 and u >= 0.10) or (_attack_step >= 3 and u >= 0.68):
			_queued_attack_step = 4


func is_attacking() -> bool:
	return _attack_step > 0


func get_attack_step() -> int:
	return _attack_step


func _start_attack_step(step_num: int) -> void:
	_attack_step = clampi(step_num, 1, 6)
	_attack_elapsed = 0.0
	_queued_attack_step = 0
	_queued_roll_attack = false
	_post_dodge_window = 0.0
	_is_crouching = false


func _clear_attack_state() -> void:
	_attack_step = 0
	_attack_elapsed = 0.0
	_queued_attack_step = 0
	_queued_roll_attack = false


func _can_dodge_during_attack() -> bool:
	if _attack_step == 0:
		return true
	var atk: Dictionary = ATTACK_DATA[_attack_step]
	var u: float = _attack_elapsed / maxf(float(atk["duration"]), 0.001)
	return u >= float(atk["dodge_cancel"])


func _sync_mace_visibility(in_hand: bool) -> void:
	if belt_mace:
		belt_mace.visible = not in_hand
	if held_mace:
		held_mace.visible = in_hand


func set_crouching(enabled: bool) -> void:
	_is_crouching = enabled


func is_crouching() -> bool:
	return _is_crouching


func set_simulated_input(dir: Vector2, sprint: bool = false) -> void:
	## Optional deterministic input hook for automated verification tests.
	_use_simulated_input = true
	_simulated_input = dir.limit_length(1.0)
	_simulated_sprint = sprint


func clear_simulated_input() -> void:
	_use_simulated_input = false
	_simulated_input = Vector2.ZERO
	_simulated_sprint = false


func get_current_anim_state() -> StringName:
	var base_state: StringName = _playback.get_current_node() if _playback else &""
	if (_draw_timer > 0.0 or _sheathe_timer > 0.0) and base_state in [&"Idle", &"Idle_Mace_Combat"]:
		return &"Draw_Mace" if _draw_timer > 0.0 else &"Sheathe_Mace"
	return base_state


func get_locomotion_state() -> StringName:
	if _playback:
		return _playback.get_current_node()
	return &""


func get_blend_position() -> Vector2:
	return _anim_blend


func _physics_process(delta: float) -> void:
	# 1. Vertical timers, coyote time, jump execution, and asymmetric gravity
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		_coyote_run_timer = maxf(0.0, _coyote_run_timer - delta)
		_air_time += delta
		if velocity.y < 0.0:
			_max_fall_speed = maxf(_max_fall_speed, -velocity.y)
	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
	if _dodge_buffer_timer > 0.0:
		_dodge_buffer_timer = maxf(0.0, _dodge_buffer_timer - delta)
	if _jump_start_timer > 0.0:
		_jump_start_timer = maxf(0.0, _jump_start_timer - delta)
	if _land_move_lock_timer > 0.0:
		_land_move_lock_timer = maxf(0.0, _land_move_lock_timer - delta)
	if _land_timer > 0.0:
		_land_timer = maxf(0.0, _land_timer - delta)
		if _land_timer == 0.0:
			_land_heavy = false

	# 2. Track camera yaw & smoothly rotate body to face the camera
	var yaw_diff: float = 0.0
	var cam_yaw_rate: float = 0.0
	if camera_pivot:
		yaw_diff = wrapf(camera_pivot.yaw - rotation.y, -PI, PI)
		cam_yaw_rate = wrapf(camera_pivot.yaw - _prev_cam_yaw, -PI, PI) / maxf(delta, 0.0001)
		_prev_cam_yaw = camera_pivot.yaw
		rotation.y = lerp_angle(rotation.y, camera_pivot.yaw, minf(1.0, camera_turn_speed * delta))

	# 3. Handle dodge timers & read 2D strafe input / sprint button
	if _dodge_cooldown_timer > 0.0:
		_dodge_cooldown_timer = maxf(0.0, _dodge_cooldown_timer - delta)
	if _hit_timer > 0.0:
		_hit_timer = maxf(0.0, _hit_timer - delta)
		if _hit_timer == 0.0:
			_hit_knockback_vel = Vector3.ZERO
	var hitting: bool = _hit_timer > 0.0
	if _post_dodge_window > 0.0:
		_post_dodge_window = maxf(0.0, _post_dodge_window - delta)
	if _dodge_timer > 0.0:
		_dodge_timer = maxf(0.0, _dodge_timer - delta)
		if _dodge_timer == 0.0:
			_dodge_cooldown_timer = dodge_cooldown
			if _queued_roll_attack and _mace_equipped and _draw_timer <= 0.0 and _sheathe_timer <= 0.0:
				_queued_roll_attack = false
				_start_attack_step(6)
			else:
				_post_dodge_window = 0.28
	var dodging: bool = _dodge_timer > 0.0

	if _draw_timer > 0.0:
		_draw_timer = maxf(0.0, _draw_timer - delta)
		if (draw_duration - _draw_timer) >= draw_grab_time and not _mace_equipped:
			_mace_equipped = true
			_sync_mace_visibility(true)
	if _sheathe_timer > 0.0:
		_sheathe_timer = maxf(0.0, _sheathe_timer - delta)
		if (sheathe_duration - _sheathe_timer) >= sheathe_release_time and _mace_equipped:
			_mace_equipped = false
			_sync_mace_visibility(false)

	var input_dir: Vector2 = _simulated_input if _use_simulated_input else Input.get_vector(
		"move_left", "move_right", "move_backward", "move_forward"
	)
	var wants_sprint: bool = _simulated_sprint if _use_simulated_input else Input.is_action_pressed("sprint")

	if _attack_step > 0:
		_attack_elapsed += delta
		var cur_atk: Dictionary = ATTACK_DATA[_attack_step]
		var atk_dur: float = float(cur_atk["duration"])
		var atk_u: float = _attack_elapsed / maxf(atk_dur, 0.001)
		if _queued_attack_step > 0 and (_attack_step < 3 or _attack_step >= 5) and atk_u >= float(cur_atk["combo_at"]):
			_start_attack_step(_queued_attack_step)
		elif atk_u >= float(cur_atk["move_cancel"]) and input_dir.length() > 0.15:
			_clear_attack_state()
		elif _attack_elapsed >= atk_dur or (atk_u >= 0.85 and _playback and _playback.get_current_node() == &"Idle_Mace_Combat"):
			var replay_step: int = _queued_attack_step
			_clear_attack_state()
			if replay_step > 0:
				_start_attack_step(replay_step)
	var attacking: bool = _attack_step > 0

	if _dodge_buffer_timer > 0.0 and _can_execute_dodge_now():
		var buffered_dir: Vector2 = _queued_dodge_dir if _queued_dodge_dir.length() > 0.1 else input_dir
		_execute_dodge(buffered_dir)
		dodging = true
		attacking = false

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and (_is_running_now or _coyote_run_timer > 0.0) and not hitting and not dodging and (not attacking or _can_dodge_during_attack()) and (not _is_crouching or _can_stand_up()):
		_coyote_timer = 0.0
		_coyote_run_timer = 0.0
		_jump_buffer_timer = 0.0
		_is_crouching = false
		_clear_attack_state()
		_land_timer = 0.0
		_land_move_lock_timer = 0.0
		_land_heavy = false
		floor_snap_length = 0.0
		velocity.y = jump_velocity
		var jump_fwd: Vector3 = -transform.basis.z
		var cur_horiz: float = Vector2(velocity.x, velocity.z).length()
		var leap_speed: float = maxf(cur_horiz, run_speed * jump_forward_boost_scale)
		velocity.x = jump_fwd.x * leap_speed
		velocity.z = jump_fwd.z * leap_speed
		_jump_start_timer = jump_start_duration
		_was_on_floor = false
		_air_time = 0.001

	if not is_on_floor():
		var grav_scale: float = jump_gravity_scale if velocity.y > 0.0 else fall_gravity_scale
		velocity.y = maxf(-max_fall_speed, velocity.y - _gravity * grav_scale * delta)
	floor_snap_length = 0.0 if velocity.y > 0.0 else 0.25

	var on_ground: bool = is_on_floor() and velocity.y <= 0.1
	var land_locked: bool = _land_timer > 0.0 and _land_move_lock_timer > 0.0
	if _land_timer > 0.0 and not land_locked and (input_dir.length() > 0.10 or attacking or dodging):
		_land_timer = 0.0
		_land_heavy = false

	var is_moving: bool = on_ground and (not hitting) and (not dodging) and (not attacking) and (not land_locked) and input_dir.length() > 0.05
	var is_running: bool = is_moving and wants_sprint and input_dir.y > 0.35
	_is_running_now = is_running
	if on_ground:
		_coyote_run_timer = coyote_time if is_running else 0.0
	if is_running and _can_stand_up():
		_is_crouching = false

	# Detect turn-in-place when standing still (both upright and crouched) and rotating camera left/right
	var is_turning: bool = false
	if on_ground and not hitting and not dodging and not attacking and not land_locked and not is_moving and camera_pivot:
		var active_turn: float = yaw_diff + cam_yaw_rate * 0.08
		if absf(yaw_diff) > deg_to_rad(turn_threshold_deg) or absf(cam_yaw_rate) > turn_rate_threshold:
			_turn_hold_timer = turn_hold_duration
			_turn_target = -1.0 if active_turn > 0.0 else 1.0
		else:
			_turn_hold_timer = maxf(0.0, _turn_hold_timer - delta)
		is_turning = _turn_hold_timer > 0.0
	else:
		_turn_hold_timer = 0.0

	# 4. Compute movement vector relative to Knight's facing direction (-Z forward, +X right)
	var forward_dir: Vector3 = -transform.basis.z
	var right_dir: Vector3 = transform.basis.x
	var move_vec: Vector3 = (right_dir * input_dir.x) + (forward_dir * input_dir.y)

	if hitting:
		var hit_elapsed: float = _hit_duration - _hit_timer
		if hit_elapsed <= hit_knockback_duration:
			var kb_mult: float = 1.0 - smoothstep(0.0, hit_knockback_duration, hit_elapsed)
			var kb_vel: Vector3 = _hit_knockback_vel * kb_mult
			velocity.x = kb_vel.x
			velocity.z = kb_vel.z
		else:
			velocity.x = move_toward(velocity.x, 0.0, ground_deceleration * 1.3 * delta)
			velocity.z = move_toward(velocity.z, 0.0, ground_deceleration * 1.3 * delta)
	elif dodging:
		var dodge_u: float = 1.0 - (_dodge_timer / maxf(dodge_duration, 0.001))
		var accel_in: float = smoothstep(0.0, 0.20, dodge_u)
		var brake_out: float = 1.0 - smoothstep(0.66, 1.0, dodge_u)
		var dodge_mult: float = 0.20 + 0.80 * accel_in * brake_out
		var dodge_vec: Vector3 = (right_dir * _dodge_dir.x) + (forward_dir * _dodge_dir.y)
		var dodge_vel: Vector3 = dodge_vec.normalized() * (dodge_speed * dodge_mult)
		velocity.x = dodge_vel.x
		velocity.z = dodge_vel.z
	elif attacking:
		var lunge_atk: Dictionary = ATTACK_DATA[_attack_step]
		var lunge_u: float = _attack_elapsed / maxf(float(lunge_atk["duration"]), 0.001)
		if lunge_u >= float(lunge_atk["lunge_start"]) and lunge_u <= float(lunge_atk["lunge_end"]):
			var lunge_vel: Vector3 = forward_dir * float(lunge_atk["lunge_speed"])
			velocity.x = move_toward(velocity.x, lunge_vel.x, 22.0 * delta)
			velocity.z = move_toward(velocity.z, lunge_vel.z, 22.0 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, ground_deceleration * 1.25 * delta)
			velocity.z = move_toward(velocity.z, 0.0, ground_deceleration * 1.25 * delta)
	elif not on_ground:
		if input_dir.length() > 0.05:
			var air_base_spd: float = (run_speed if (wants_sprint and input_dir.y > 0.35) else walk_speed) * air_speed_factor
			var cur_horiz: float = Vector2(velocity.x, velocity.z).length()
			var max_air_spd: float = run_speed * jump_forward_boost_scale
			var target_air_spd: float = maxf(air_base_spd, minf(max_air_spd, cur_horiz))
			var desired_air_vel: Vector3 = move_vec.normalized() * target_air_spd
			velocity.x = move_toward(velocity.x, desired_air_vel.x, air_acceleration * delta)
			velocity.z = move_toward(velocity.z, desired_air_vel.z, air_acceleration * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 0.45 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 0.45 * delta)
	elif land_locked:
		var land_brake: float = ground_deceleration * (1.4 if _land_heavy else 0.55)
		velocity.x = move_toward(velocity.x, 0.0, land_brake * delta)
		velocity.z = move_toward(velocity.z, 0.0, land_brake * delta)
	elif is_moving:
		var target_speed: float
		if is_running:
			var diag_t: float = clampf(absf(input_dir.x) / 0.707, 0.0, 1.0)
			target_speed = run_speed * lerpf(1.0, diagonal_run_speed_scale, diag_t)
		else:
			var y_scale: float = 1.0 if input_dir.y >= 0.0 else backward_speed_scale
			var dir_norm: Vector2 = input_dir.normalized()
			var speed_factor: float = absf(dir_norm.y) * y_scale + absf(dir_norm.x) * strafe_speed_scale
			speed_factor = clampf(speed_factor / maxf(1.0, absf(dir_norm.y) + absf(dir_norm.x)), 0.50, 1.0)
			var base_walk_speed: float = crouch_walk_speed if _is_crouching else walk_speed
			target_speed = base_walk_speed * speed_factor * input_dir.length()

		var desired_vel: Vector3 = move_vec.normalized() * target_speed
		velocity.x = move_toward(velocity.x, desired_vel.x, ground_acceleration * delta)
		velocity.z = move_toward(velocity.z, desired_vel.z, ground_acceleration * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, ground_deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, ground_deceleration * delta)

	move_and_slide()

	if not _was_on_floor and is_on_floor():
		floor_snap_length = 0.25
		if _air_time >= 0.14 and not hitting and not dodging:
			_land_heavy = _max_fall_speed >= heavy_land_speed
			if _dodge_buffer_timer > 0.0 and not _land_heavy:
				var buffered_land_dir: Vector2 = _queued_dodge_dir if _queued_dodge_dir.length() > 0.1 else input_dir
				_execute_dodge(buffered_land_dir)
				dodging = true
			else:
				_land_timer = land_heavy_duration if _land_heavy else land_light_duration
				_land_move_lock_timer = 0.36 if _land_heavy else 0.22
		_air_time = 0.0
		_max_fall_speed = 0.0
		_jump_start_timer = 0.0
	elif is_on_floor():
		_air_time = 0.0
		_max_fall_speed = 0.0
	_was_on_floor = is_on_floor()

	# 5. Smoothly adjust camera follow height & capsule collider height for crouch
	var height_lerp: float = minf(1.0, anim_blend_speed * delta)
	if camera_pivot:
		var target_cam_y: float = CROUCH_CAMERA_HEIGHT if _is_crouching else STAND_CAMERA_HEIGHT
		camera_pivot.follow_offset.y = lerpf(camera_pivot.follow_offset.y, target_cam_y, height_lerp)
	if collision_shape and collision_shape.shape is CapsuleShape3D:
		var capsule := collision_shape.shape as CapsuleShape3D
		var target_cap_h: float = CROUCH_CAPSULE_HEIGHT if _is_crouching else STAND_CAPSULE_HEIGHT
		capsule.height = lerpf(capsule.height, target_cap_h, height_lerp)
		collision_shape.position.y = capsule.height * 0.5

	# 6. Drive AnimationTree StateMachine (Idle / Crouch_* / Turn / Walk / Run)
	_anim_blend = _anim_blend.move_toward(input_dir, anim_blend_speed * delta)
	_turn_blend = move_toward(_turn_blend, _turn_target, anim_blend_speed * delta)
	var run_blend: float = clampf(_anim_blend.x / 0.707, -1.0, 1.0)
	anim_tree.set("parameters/Locomotion/Walk/blend_position", _anim_blend)
	anim_tree.set("parameters/Locomotion/Mace_Walk/blend_position", _anim_blend)
	anim_tree.set("parameters/Locomotion/Mace_Run/blend_position", run_blend)
	anim_tree.set("parameters/Locomotion/Crouch_Walk/blend_position", _anim_blend)
	anim_tree.set("parameters/Locomotion/Mace_Crouch_Walk/blend_position", _anim_blend)
	anim_tree.set("parameters/Locomotion/Run/blend_position", run_blend)
	anim_tree.set("parameters/Locomotion/Turn/blend_position", _turn_blend)
	anim_tree.set("parameters/Locomotion/Crouch_Turn/blend_position", _turn_blend)
	anim_tree.set("parameters/Locomotion/Mace_Crouch_Turn/blend_position", _turn_blend)
	anim_tree.set("parameters/Locomotion/Mace_Turn/blend_position", _turn_blend)

	if _playback:
		var current_node: StringName = _playback.get_current_node()
		var target_state: StringName
		if hitting:
			target_state = &"Mace_Hit_React" if _mace_equipped else &"Hit_React"
		elif dodging:
			target_state = _dodge_state
		elif not is_on_floor():
			if _jump_start_timer > 0.0 or velocity.y > 1.2:
				target_state = &"Mace_Jump_Start" if _mace_equipped else &"Jump_Start"
			else:
				target_state = &"Mace_Fall" if _mace_equipped else &"Fall"
		elif _land_timer > 0.0 and (_land_move_lock_timer > 0.0 or (not is_moving and not attacking)):
			if _land_heavy:
				target_state = &"Mace_Land_Heavy" if _mace_equipped else &"Land_Heavy"
			else:
				target_state = &"Mace_Land_Light" if _mace_equipped else &"Land_Light"
		elif attacking:
			target_state = ATTACK_DATA[_attack_step]["state"] as StringName
		elif is_running:
			target_state = &"Mace_Run" if _mace_equipped else &"Run"
		elif is_moving and _is_crouching:
			target_state = &"Mace_Crouch_Walk" if _mace_equipped else &"Crouch_Walk"
		elif is_moving:
			target_state = &"Mace_Walk" if _mace_equipped else &"Walk"
		elif _is_crouching:
			if current_node in [&"Crouch_Down", &"Mace_Crouch_Down"]:
				target_state = _last_anim_target  # Wait for Crouch_Down AtEnd -> Crouch_Idle / Mace_Crouch_Idle
			elif current_node in [&"Crouch_Idle", &"Crouch_Turn", &"Crouch_Walk", &"Mace_Crouch_Idle", &"Mace_Crouch_Turn", &"Mace_Crouch_Walk"]:
				if _mace_equipped:
					target_state = &"Mace_Crouch_Turn" if is_turning else &"Mace_Crouch_Idle"
				else:
					target_state = &"Crouch_Turn" if is_turning else &"Crouch_Idle"
			else:
				target_state = &"Mace_Crouch_Down" if _mace_equipped else &"Crouch_Down"
		elif current_node in [&"Crouch_Down", &"Crouch_Idle", &"Crouch_Walk", &"Crouch_Turn", &"Mace_Crouch_Down", &"Mace_Crouch_Idle", &"Mace_Crouch_Walk", &"Mace_Crouch_Turn"]:
			target_state = &"Mace_Crouch_Up" if _mace_equipped else &"Crouch_Up"
		elif current_node in [
			&"Crouch_Up", &"Mace_Crouch_Up", &"Hit_React", &"Mace_Hit_React",
			&"Land_Light", &"Land_Heavy", &"Mace_Land_Light", &"Mace_Land_Heavy",
			&"Dodge_Forward", &"Dodge_Backward", &"Dodge_Left", &"Dodge_Right",
			&"Dodge_ForwardLeft", &"Dodge_ForwardRight", &"Dodge_BackwardLeft", &"Dodge_BackwardRight",
			&"Mace_Dodge_Forward", &"Mace_Dodge_Backward", &"Mace_Dodge_Left", &"Mace_Dodge_Right",
			&"Mace_Dodge_ForwardLeft", &"Mace_Dodge_ForwardRight", &"Mace_Dodge_BackwardLeft", &"Mace_Dodge_BackwardRight",
		]:
			target_state = _last_anim_target  # Wait for AtEnd -> Idle / Idle_Mace_Combat auto-advance
		elif is_turning:
			target_state = &"Mace_Turn" if _mace_equipped else &"Turn"
		else:
			target_state = &"Idle_Mace_Combat" if _mace_equipped else &"Idle"
		if _hit_restart_requested and hitting and target_state == _last_anim_target:
			_playback.start(target_state)
			_hit_restart_requested = false
		elif target_state != _last_anim_target:
			_playback.travel(target_state)
			_last_anim_target = target_state
			if hitting:
				_hit_restart_requested = false
