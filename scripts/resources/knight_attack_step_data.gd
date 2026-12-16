class_name KnightAttackStepData
extends Resource
## Configuration data for a single attack step in the Knight combat combo table.

@export var step_id: int = 1
@export var anim_state: StringName = &"Mace_Attack_1"
@export_range(0.05, 5.0, 0.001) var duration: float = 0.800
@export_range(0.0, 1.5, 0.01) var combo_at: float = 0.56
@export_range(0.0, 1.5, 0.01) var move_cancel: float = 0.78
@export_range(0.0, 1.5, 0.01) var dodge_cancel: float = 0.54
@export_range(0.0, 1.0, 0.01) var lunge_start: float = 0.20
@export_range(0.0, 1.0, 0.01) var lunge_end: float = 0.46
@export_range(0.0, 20.0, 0.05) var lunge_speed: float = 2.65
@export_range(0.0, 500.0, 0.5) var damage: float = 24.0
@export_range(0.0, 100.0, 0.5) var stamina_cost: float = 16.0
@export_range(0.0, 1.0, 0.01) var hitbox_start: float = 0.24
@export_range(0.0, 1.0, 0.01) var hitbox_end: float = 0.54
@export_range(0.0, 20.0, 0.05) var knockback_speed: float = 2.60


static func create(
	p_step_id: int,
	p_anim_state: StringName,
	p_duration: float,
	p_combo_at: float,
	p_move_cancel: float,
	p_dodge_cancel: float,
	p_lunge_start: float,
	p_lunge_end: float,
	p_lunge_speed: float,
	p_damage: float = 24.0,
	p_stamina_cost: float = 16.0,
	p_hitbox_start: float = 0.24,
	p_hitbox_end: float = 0.54,
	p_knockback_speed: float = 2.60
) -> KnightAttackStepData:
	var step := KnightAttackStepData.new()
	step.step_id = p_step_id
	step.anim_state = p_anim_state
	step.duration = p_duration
	step.combo_at = p_combo_at
	step.move_cancel = p_move_cancel
	step.dodge_cancel = p_dodge_cancel
	step.lunge_start = p_lunge_start
	step.lunge_end = p_lunge_end
	step.lunge_speed = p_lunge_speed
	step.damage = p_damage
	step.stamina_cost = p_stamina_cost
	step.hitbox_start = p_hitbox_start
	step.hitbox_end = p_hitbox_end
	step.knockback_speed = p_knockback_speed
	return step


func normalized_time(elapsed: float) -> float:
	return elapsed / maxf(duration, 0.001)


func is_lunge_active(elapsed: float) -> bool:
	var u: float = normalized_time(elapsed)
	return u >= lunge_start and u <= lunge_end


func is_hitbox_active(elapsed: float) -> bool:
	var u: float = normalized_time(elapsed)
	return u >= hitbox_start and u <= hitbox_end


func can_dodge_cancel(elapsed: float) -> bool:
	return normalized_time(elapsed) >= dodge_cancel
