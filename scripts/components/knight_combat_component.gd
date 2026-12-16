class_name KnightCombatComponent
extends Node
## Manages melee attack combos, heavy/run/roll attacks, lunge movement, and hit-react knockback.

signal attack_started(step_id: int)
signal attack_ended()
signal hit_react_started(armed: bool)
signal hit_react_ended()

var config: KnightStatsConfig

var _attack_step: int = 0
var _attack_elapsed: float = 0.0
var _queued_attack_step: int = 0
var _queued_roll_attack: bool = false
var _post_dodge_window: float = 0.0

var _hit_timer: float = 0.0
var _hit_duration: float = 0.600
var _hit_knockback_vel: Vector3 = Vector3.ZERO
var _hit_restart_requested: bool = false


func setup(p_config: KnightStatsConfig) -> void:
	config = p_config


func tick_timers(delta: float) -> void:
	if _hit_timer > 0.0:
		_hit_timer = maxf(0.0, _hit_timer - delta)
		if _hit_timer == 0.0:
			_hit_knockback_vel = Vector3.ZERO
			hit_react_ended.emit()
	if _post_dodge_window > 0.0:
		_post_dodge_window = maxf(0.0, _post_dodge_window - delta)


func tick_attack(delta: float, input_dir: Vector2, current_anim_node: StringName, can_chain: bool = true) -> void:
	if _attack_step <= 0:
		return
	_attack_elapsed += delta
	var cur_atk: KnightAttackStepData = config.get_attack_step(_attack_step)
	if not cur_atk:
		clear_attack()
		return
	var atk_u: float = cur_atk.normalized_time(_attack_elapsed)
	if can_chain and _queued_attack_step > 0 and (_attack_step < 3 or _attack_step >= 5) and atk_u >= cur_atk.combo_at:
		_start_attack_step(_queued_attack_step)
	elif atk_u >= cur_atk.move_cancel and input_dir.length() > 0.15:
		clear_attack()
	elif _attack_elapsed >= cur_atk.duration or (atk_u >= 0.85 and current_anim_node == &"Idle_Mace_Combat"):
		var replay_step: int = _queued_attack_step
		clear_attack()
		if can_chain and replay_step > 0:
			_start_attack_step(replay_step)


func on_dodge_finished(weapon_ready: bool, can_attack: bool = true) -> bool:
	if _queued_roll_attack and weapon_ready and can_attack:
		_queued_roll_attack = false
		_start_attack_step(6)
		return true
	_queued_roll_attack = false
	_post_dodge_window = config.post_dodge_window
	return false


func trigger_light_attack(is_running: bool, is_dodging: bool, weapon_ready: bool, has_stamina: bool = true) -> bool:
	if not weapon_ready or not has_stamina:
		return false
	if is_dodging:
		_queued_roll_attack = true
		return false
	if _attack_step == 0:
		if _post_dodge_window > 0.0:
			_post_dodge_window = 0.0
			_start_attack_step(6)
		elif is_running:
			_start_attack_step(5)
		else:
			_start_attack_step(1)
		return true
	var atk: KnightAttackStepData = config.get_attack_step(_attack_step)
	if not atk:
		return false
	var u: float = atk.normalized_time(_attack_elapsed)
	if (_attack_step == 1 or _attack_step == 5 or _attack_step == 6) and u >= 0.10:
		_queued_attack_step = 2
	elif _attack_step == 2 and u >= 0.10:
		_queued_attack_step = 3
	elif (_attack_step == 3 or _attack_step == 4) and u >= 0.68:
		_queued_attack_step = 1
	return true


func trigger_heavy_attack(is_dodging: bool, weapon_ready: bool, has_stamina: bool = true) -> bool:
	if is_dodging or not weapon_ready or not has_stamina:
		return false
	if _attack_step == 0:
		_start_attack_step(4)
		return true
	var atk: KnightAttackStepData = config.get_attack_step(_attack_step)
	if not atk:
		return false
	var u: float = atk.normalized_time(_attack_elapsed)
	if (_attack_step < 3 and u >= 0.10) or (_attack_step >= 3 and u >= 0.68):
		_queued_attack_step = 4
	return true


func trigger_hit_react(armed: bool, knockback_dir: Vector3, fallback_back_dir: Vector3) -> void:
	clear_attack()
	_post_dodge_window = 0.0
	_hit_duration = config.mace_hit_react_duration if armed else config.hit_react_duration
	_hit_timer = _hit_duration
	var push_dir: Vector3 = knockback_dir
	push_dir.y = 0.0
	if push_dir.length_squared() < 0.001:
		push_dir = fallback_back_dir
	_hit_knockback_vel = push_dir.normalized() * config.hit_knockback_speed
	_hit_restart_requested = true
	hit_react_started.emit(armed)


func clear_attack() -> void:
	var was_attacking: bool = _attack_step > 0
	_attack_step = 0
	_attack_elapsed = 0.0
	_queued_attack_step = 0
	_queued_roll_attack = false
	if was_attacking:
		attack_ended.emit()


func can_dodge_during_attack() -> bool:
	if _attack_step == 0:
		return true
	var atk: KnightAttackStepData = config.get_attack_step(_attack_step)
	if not atk:
		return true
	return atk.can_dodge_cancel(_attack_elapsed)


func compute_attack_velocity(current_velocity: Vector3, forward_dir: Vector3, delta: float) -> Vector2:
	var lunge_atk: KnightAttackStepData = config.get_attack_step(_attack_step)
	if lunge_atk and lunge_atk.is_lunge_active(_attack_elapsed):
		var lunge_vel: Vector3 = forward_dir * lunge_atk.lunge_speed
		return Vector2(
			move_toward(current_velocity.x, lunge_vel.x, 22.0 * delta),
			move_toward(current_velocity.z, lunge_vel.z, 22.0 * delta)
		)
	return Vector2(
		move_toward(current_velocity.x, 0.0, config.ground_deceleration * 1.25 * delta),
		move_toward(current_velocity.z, 0.0, config.ground_deceleration * 1.25 * delta)
	)


func compute_hit_velocity(current_velocity: Vector3, delta: float) -> Vector2:
	var hit_elapsed: float = _hit_duration - _hit_timer
	if hit_elapsed <= config.hit_knockback_duration:
		var kb_mult: float = 1.0 - smoothstep(0.0, config.hit_knockback_duration, hit_elapsed)
		var kb_vel: Vector3 = _hit_knockback_vel * kb_mult
		return Vector2(kb_vel.x, kb_vel.z)
	return Vector2(
		move_toward(current_velocity.x, 0.0, config.ground_deceleration * 1.3 * delta),
		move_toward(current_velocity.z, 0.0, config.ground_deceleration * 1.3 * delta)
	)


func is_attacking() -> bool:
	return _attack_step > 0


func get_attack_step() -> int:
	return _attack_step


func get_active_attack_step_data() -> KnightAttackStepData:
	if _attack_step <= 0:
		return null
	return config.get_attack_step(_attack_step)


func is_hitbox_active(anim_node: StringName = &"", anim_play_pos: float = -1.0) -> bool:
	var atk: KnightAttackStepData = get_active_attack_step_data()
	if not atk:
		return false
	if anim_node != &"":
		if anim_node != atk.anim_state or anim_play_pos < 0.0:
			return false
		return atk.is_hitbox_active(anim_play_pos)
	return atk.is_hitbox_active(_attack_elapsed)


func get_attack_state_name() -> StringName:
	var atk: KnightAttackStepData = config.get_attack_step(_attack_step)
	return atk.anim_state if atk else &"Idle_Mace_Combat"


func is_hit_reacting() -> bool:
	return _hit_timer > 0.0


func has_hit_restart_request() -> bool:
	return _hit_restart_requested


func clear_hit_restart_request() -> void:
	_hit_restart_requested = false


func _start_attack_step(step_num: int) -> void:
	_attack_step = clampi(step_num, 1, 6)
	_attack_elapsed = 0.0
	_queued_attack_step = 0
	_queued_roll_attack = false
	_post_dodge_window = 0.0
	attack_started.emit(_attack_step)
