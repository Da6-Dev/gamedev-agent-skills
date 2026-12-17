class_name KnightAnimationController
extends Node
## Drives AnimationTree blend spaces and Locomotion StateMachine transitions cleanly.

signal anim_state_changed(previous: StringName, current: StringName)

const BLEND_2D_PATHS: Array[String] = [
	"parameters/Locomotion/Walk/blend_position",
	"parameters/Locomotion/Mace_Walk/blend_position",
	"parameters/Locomotion/Crouch_Walk/blend_position",
	"parameters/Locomotion/Mace_Crouch_Walk/blend_position",
]

const BLEND_1D_RUN_PATHS: Array[String] = [
	"parameters/Locomotion/Run/blend_position",
	"parameters/Locomotion/Mace_Run/blend_position",
]

const BLEND_1D_TURN_PATHS: Array[String] = [
	"parameters/Locomotion/Turn/blend_position",
	"parameters/Locomotion/Crouch_Turn/blend_position",
	"parameters/Locomotion/Mace_Crouch_Turn/blend_position",
	"parameters/Locomotion/Mace_Turn/blend_position",
]

const CROUCH_DOWN_STATES: Array[StringName] = [&"Crouch_Down", &"Mace_Crouch_Down"]
const CROUCH_ACTIVE_STATES: Array[StringName] = [
	&"Crouch_Idle", &"Crouch_Turn", &"Crouch_Walk",
	&"Mace_Crouch_Idle", &"Mace_Crouch_Turn", &"Mace_Crouch_Walk",
]
const CROUCH_ANY_STATES: Array[StringName] = [
	&"Crouch_Down", &"Crouch_Idle", &"Crouch_Walk", &"Crouch_Turn",
	&"Mace_Crouch_Down", &"Mace_Crouch_Idle", &"Mace_Crouch_Walk", &"Mace_Crouch_Turn",
]
const AUTO_RETURN_STATES: Array[StringName] = [
	&"Crouch_Up", &"Mace_Crouch_Up", &"Hit_React", &"Mace_Hit_React",
	&"Land_Light", &"Land_Heavy", &"Mace_Land_Light", &"Mace_Land_Heavy",
	&"Dodge_Forward", &"Dodge_Backward", &"Dodge_Left", &"Dodge_Right",
	&"Dodge_ForwardLeft", &"Dodge_ForwardRight", &"Dodge_BackwardLeft", &"Dodge_BackwardRight",
	&"Mace_Dodge_Forward", &"Mace_Dodge_Backward", &"Mace_Dodge_Left", &"Mace_Dodge_Right",
	&"Mace_Dodge_ForwardLeft", &"Mace_Dodge_ForwardRight", &"Mace_Dodge_BackwardLeft", &"Mace_Dodge_BackwardRight",
]

@export var anim_tree: AnimationTree

var _playback: AnimationNodeStateMachinePlayback
var _anim_blend: Vector2 = Vector2.ZERO
var _turn_blend: float = 0.0
var _last_anim_target: StringName = &"Idle"


func initialize() -> void:
	if not anim_tree:
		return
	anim_tree.active = true
	var pb_val: Variant = anim_tree.get("parameters/Locomotion/playback")
	if pb_val is AnimationNodeStateMachinePlayback:
		_playback = pb_val
		_playback.start(&"Idle")


func reset_to_idle() -> void:
	_anim_blend = Vector2.ZERO
	_turn_blend = 0.0
	_last_anim_target = &"Idle"
	if anim_tree:
		anim_tree.set("parameters/UpperDraw/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		anim_tree.set("parameters/UpperSheathe/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		anim_tree.set("parameters/UpperHeal/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	if _playback:
		_playback.start(&"Idle")


func update_blend_parameters(input_dir: Vector2, turn_target: float, blend_speed: float, delta: float) -> void:
	_anim_blend = _anim_blend.move_toward(input_dir, blend_speed * delta)
	_turn_blend = move_toward(_turn_blend, turn_target, blend_speed * delta)
	if not anim_tree:
		return
	var run_blend: float = clampf(_anim_blend.x / 0.707, -1.0, 1.0)
	for path: String in BLEND_2D_PATHS:
		anim_tree.set(path, _anim_blend)
	for path: String in BLEND_1D_RUN_PATHS:
		anim_tree.set(path, run_blend)
	for path: String in BLEND_1D_TURN_PATHS:
		anim_tree.set(path, _turn_blend)


func sync_state_machine(
	armed: bool,
	hitting: bool,
	dodging: bool,
	dodge_state: StringName,
	on_floor: bool,
	jump_starting: bool,
	landing_active: bool,
	land_heavy: bool,
	attacking: bool,
	attack_state: StringName,
	is_running: bool,
	is_moving: bool,
	is_crouching: bool,
	is_turning: bool,
	hit_restart_requested: bool,
	dead: bool = false
) -> bool:
	## Travels to the desired AnimationNodeStateMachine state; returns true if a hit restart was consumed.
	if not _playback:
		return false

	var current_node: StringName = _playback.get_current_node()
	var target_state: StringName = _resolve_target_state(
		current_node, armed, hitting, dodging, dodge_state, on_floor,
		jump_starting, landing_active, land_heavy, attacking, attack_state,
		is_running, is_moving, is_crouching, is_turning, dead
	)

	var consumed_hit_restart: bool = false
	if hit_restart_requested and hitting and target_state == _last_anim_target:
		_playback.start(target_state)
		consumed_hit_restart = true
	elif target_state != _last_anim_target:
		var prev: StringName = _last_anim_target
		_playback.travel(target_state)
		_last_anim_target = target_state
		anim_state_changed.emit(prev, target_state)
		if hitting:
			consumed_hit_restart = true
	return consumed_hit_restart


func _resolve_target_state(
	current_node: StringName,
	armed: bool,
	hitting: bool,
	dodging: bool,
	dodge_state: StringName,
	on_floor: bool,
	jump_starting: bool,
	landing_active: bool,
	land_heavy: bool,
	attacking: bool,
	attack_state: StringName,
	is_running: bool,
	is_moving: bool,
	is_crouching: bool,
	is_turning: bool,
	dead: bool = false
) -> StringName:
	if dead:
		return &"Death"
	if hitting:
		return &"Mace_Hit_React" if armed else &"Hit_React"
	if dodging:
		return dodge_state
	if not on_floor:
		if jump_starting:
			return &"Mace_Jump_Start" if armed else &"Jump_Start"
		return &"Mace_Fall" if armed else &"Fall"
	if landing_active:
		if land_heavy:
			return &"Mace_Land_Heavy" if armed else &"Land_Heavy"
		return &"Mace_Land_Light" if armed else &"Land_Light"
	if attacking:
		return attack_state
	if is_running:
		return &"Mace_Run" if armed else &"Run"
	if is_moving and is_crouching:
		return &"Mace_Crouch_Walk" if armed else &"Crouch_Walk"
	if is_moving:
		return &"Mace_Walk" if armed else &"Walk"
	if is_crouching:
		if current_node in CROUCH_DOWN_STATES:
			return _last_anim_target
		if current_node in CROUCH_ACTIVE_STATES:
			if armed:
				return &"Mace_Crouch_Turn" if is_turning else &"Mace_Crouch_Idle"
			return &"Crouch_Turn" if is_turning else &"Crouch_Idle"
		return &"Mace_Crouch_Down" if armed else &"Crouch_Down"
	if current_node in CROUCH_ANY_STATES:
		return &"Mace_Crouch_Up" if armed else &"Crouch_Up"
	if current_node in AUTO_RETURN_STATES:
		return _last_anim_target
	if is_turning:
		return &"Mace_Turn" if armed else &"Turn"
	return &"Idle_Mace_Combat" if armed else &"Idle"


func get_current_anim_state(is_drawing: bool, is_sheathing: bool, is_healing: bool = false) -> StringName:
	if is_healing:
		return &"Heal_Drink"
	var base_state: StringName = _playback.get_current_node() if _playback else &""
	if (is_drawing or is_sheathing) and base_state in [&"Idle", &"Idle_Mace_Combat"]:
		return &"Draw_Mace" if is_drawing else &"Sheathe_Mace"
	return base_state


func get_locomotion_state() -> StringName:
	return _playback.get_current_node() if _playback else &""


func get_current_play_position() -> float:
	if not _playback:
		return -1.0
	return _playback.get_current_play_position()


func get_blend_position() -> Vector2:
	return _anim_blend
