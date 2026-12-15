class_name KnightPlayer
extends CharacterBody3D
## Dark Souls-style directional locomotion controller for the Knight.
## The character always faces the third-person camera yaw, walks/strafes in all
## directions via BlendSpace2D, and sprints forward (slowing back to strafe
## walk whenever moving sideways or backward).

@export var walk_speed: float = 2.15
@export var run_speed: float = 4.65
@export var backward_speed_scale: float = 0.80
@export var strafe_speed_scale: float = 0.68
@export var ground_acceleration: float = 14.0
@export var ground_deceleration: float = 16.0
@export var camera_turn_speed: float = 12.0
@export var anim_blend_speed: float = 10.0

@onready var anim_tree: AnimationTree = $AnimationTree
@onready var camera_pivot: ThirdPersonCamera = $CameraPivot

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _playback: AnimationNodeStateMachinePlayback
var _anim_blend: Vector2 = Vector2.ZERO
var _simulated_input: Vector2 = Vector2.ZERO
var _simulated_sprint: bool = false
var _use_simulated_input: bool = false


func _ready() -> void:
	anim_tree.active = true
	_playback = anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if _playback:
		_playback.start(&"Idle")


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
	if _playback:
		return _playback.get_current_node()
	return &""


func get_blend_position() -> Vector2:
	return _anim_blend


func _physics_process(delta: float) -> void:
	# 1. Gravity
	if not is_on_floor():
		velocity.y -= _gravity * delta

	# 2. Face only toward the camera horizontal yaw (never toward WASD move dir)
	if camera_pivot:
		rotation.y = lerp_angle(rotation.y, camera_pivot.yaw, minf(1.0, camera_turn_speed * delta))

	# 3. Read 2D strafe input & sprint button
	var input_dir: Vector2 = _simulated_input if _use_simulated_input else Input.get_vector(
		"move_left", "move_right", "move_backward", "move_forward"
	)
	var wants_sprint: bool = _simulated_sprint if _use_simulated_input else Input.is_action_pressed("sprint")

	var is_moving: bool = input_dir.length() > 0.05
	# Strafe-lock rule: going sideways (or backward) while holding sprint drops speed
	# back to strafe/walk speed and plays the side-walk animation!
	var is_strafing: bool = absf(input_dir.x) > 0.25
	var is_moving_forward: bool = input_dir.y > 0.35
	var is_running: bool = is_moving and wants_sprint and is_moving_forward and not is_strafing

	# 4. Compute movement vector relative to Knight's facing direction (-Z forward, +X right)
	var forward_dir: Vector3 = -transform.basis.z
	var right_dir: Vector3 = transform.basis.x
	var move_vec: Vector3 = (right_dir * input_dir.x) + (forward_dir * input_dir.y)

	if is_moving:
		var target_speed: float
		if is_running:
			target_speed = run_speed
		else:
			var y_scale: float = 1.0 if input_dir.y >= 0.0 else backward_speed_scale
			var dir_norm: Vector2 = input_dir.normalized()
			var speed_factor: float = absf(dir_norm.y) * y_scale + absf(dir_norm.x) * strafe_speed_scale
			speed_factor = clampf(speed_factor / maxf(1.0, absf(dir_norm.y) + absf(dir_norm.x)), 0.50, 1.0)
			target_speed = walk_speed * speed_factor * input_dir.length()

		var desired_vel: Vector3 = move_vec.normalized() * target_speed
		velocity.x = move_toward(velocity.x, desired_vel.x, ground_acceleration * delta)
		velocity.z = move_toward(velocity.z, desired_vel.z, ground_acceleration * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, ground_deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, ground_deceleration * delta)

	move_and_slide()

	# 5. Drive AnimationTree StateMachine (Idle / Walk BlendSpace2D / Run)
	_anim_blend = _anim_blend.move_toward(input_dir, anim_blend_speed * delta)
	anim_tree.set("parameters/Walk/blend_position", _anim_blend)
	if _playback:
		if not is_moving:
			_playback.travel(&"Idle")
		elif is_running:
			_playback.travel(&"Run")
		else:
			_playback.travel(&"Walk")
