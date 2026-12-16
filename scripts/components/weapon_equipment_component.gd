class_name WeaponEquipmentComponent
extends Node
## Manages weapon draw/sheathe timers, upper-body one-shot requests, and mesh visibility.

signal equipped_changed(equipped: bool)
signal draw_started()
signal sheathe_started()

@export var belt_mesh: Node3D
@export var hand_weapon: Node3D
@export var anim_tree: AnimationTree

var config: KnightStatsConfig

var _equipped: bool = false
var _draw_timer: float = 0.0
var _sheathe_timer: float = 0.0


func setup(p_config: KnightStatsConfig) -> void:
	config = p_config
	sync_visibility(_equipped)


func tick(delta: float) -> void:
	if _draw_timer > 0.0:
		_draw_timer = maxf(0.0, _draw_timer - delta)
		if (config.draw_duration - _draw_timer) >= config.draw_grab_time and not _equipped:
			_set_equipped(true)
	if _sheathe_timer > 0.0:
		_sheathe_timer = maxf(0.0, _sheathe_timer - delta)
		if (config.sheathe_duration - _sheathe_timer) >= config.sheathe_release_time and _equipped:
			_set_equipped(false)


func trigger_draw(can_act: bool) -> bool:
	if not can_act or _equipped or _draw_timer > 0.0 or _sheathe_timer > 0.0:
		return false
	_draw_timer = config.draw_duration
	if anim_tree:
		anim_tree.set("parameters/UpperSheathe/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		anim_tree.set("parameters/UpperDraw/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	draw_started.emit()
	return true


func sheathe(can_act: bool) -> bool:
	if not can_act or _sheathe_timer > 0.0:
		return false
	if _draw_timer > 0.0 and not _equipped:
		_draw_timer = 0.0
		abort_upper_body_actions()
		sync_visibility(false)
		return true
	if not _equipped:
		return false
	_draw_timer = 0.0
	_sheathe_timer = config.sheathe_duration
	if anim_tree:
		anim_tree.set("parameters/UpperDraw/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		anim_tree.set("parameters/UpperSheathe/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	sheathe_started.emit()
	return true


func interrupt_for_dodge() -> void:
	if _draw_timer > 0.0:
		_draw_timer = 0.0
		sync_visibility(_equipped)
	if _sheathe_timer > 0.0:
		_sheathe_timer = 0.0
		_set_equipped(false)
	abort_upper_body_actions()


func interrupt_for_hit() -> void:
	_draw_timer = 0.0
	_sheathe_timer = 0.0
	abort_upper_body_actions()
	sync_visibility(_equipped)


func abort_upper_body_actions() -> void:
	if anim_tree:
		anim_tree.set("parameters/UpperDraw/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		anim_tree.set("parameters/UpperSheathe/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


func sync_visibility(in_hand: bool) -> void:
	if belt_mesh:
		belt_mesh.visible = not in_hand
	if hand_weapon:
		hand_weapon.visible = in_hand


func is_equipped() -> bool:
	return _equipped


func is_drawing() -> bool:
	return _draw_timer > 0.0


func is_sheathing() -> bool:
	return _sheathe_timer > 0.0


func is_busy() -> bool:
	return _draw_timer > 0.0 or _sheathe_timer > 0.0


func is_ready_for_attack() -> bool:
	return _equipped and not is_busy()


func _set_equipped(value: bool) -> void:
	var changed: bool = _equipped != value
	_equipped = value
	sync_visibility(value)
	if changed:
		equipped_changed.emit(value)
