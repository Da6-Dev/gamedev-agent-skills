class_name KnightStatsConfig
extends Resource
## Data-driven tuning configuration for KnightPlayer locomotion, dodge, vitals, weapon, and combat.

@export_group("Vitals & Stamina")
@export var max_health: float = 100.0
@export var max_stamina: float = 100.0
@export var stamina_regen_rate: float = 28.0
@export var stamina_regen_delay: float = 0.85
@export var dodge_stamina_cost: float = 18.0
@export var sprint_stamina_drain: float = 12.0
@export var jump_stamina_cost: float = 12.0

@export_group("Survival & Healing")
@export_range(1, 10, 1) var max_heal_charges: int = 3
@export var heal_amount: float = 45.0
@export var heal_duration: float = 0.933
@export var heal_apply_time: float = 0.42
@export_range(0.1, 1.0, 0.05) var heal_move_speed_scale: float = 0.45
@export var death_duration: float = 1.133

@export_group("Locomotion")
@export var walk_speed: float = 2.15
@export var crouch_walk_speed: float = 1.25
@export var run_speed: float = 4.65
@export var diagonal_run_speed_scale: float = 0.92
@export var backward_speed_scale: float = 0.80
@export var strafe_speed_scale: float = 0.68
@export var ground_acceleration: float = 14.0
@export var ground_deceleration: float = 16.0
@export var camera_turn_speed: float = 12.0
@export var anim_blend_speed: float = 10.0

@export_group("Turn In Place")
@export var turn_threshold_deg: float = 3.5
@export var turn_rate_threshold: float = 0.35
@export var turn_hold_duration: float = 0.14

@export_group("Crouch Dimensions")
@export var stand_camera_height: float = 1.48
@export var crouch_camera_height: float = 1.08
@export var stand_capsule_height: float = 1.84
@export var crouch_capsule_height: float = 1.30

@export_group("Jump & Air")
@export var jump_velocity: float = 5.65
@export var jump_gravity_scale: float = 1.45
@export var fall_gravity_scale: float = 1.80
@export var max_fall_speed: float = 24.0
@export var coyote_time: float = 0.13
@export var jump_buffer_time: float = 0.14
@export var air_acceleration: float = 6.0
@export var air_speed_factor: float = 0.90
@export var jump_forward_boost_scale: float = 1.32
@export var heavy_land_speed: float = 7.20
@export var jump_start_duration: float = 0.35
@export var land_light_duration: float = 0.42
@export var land_heavy_duration: float = 0.72

@export_group("Dodge")
@export var dodge_speed: float = 5.60
@export var dodge_duration: float = 0.78
@export var dodge_cooldown: float = 0.14
@export var dodge_buffer_time: float = 0.22
@export var post_dodge_window: float = 0.28

@export_group("Weapon")
@export var draw_duration: float = 0.867
@export var draw_grab_time: float = 0.30
@export var sheathe_duration: float = 0.800
@export var sheathe_release_time: float = 0.48

@export_group("Hit React")
@export var hit_react_duration: float = 0.600
@export var mace_hit_react_duration: float = 0.667
@export var hit_knockback_speed: float = 2.85
@export var hit_knockback_duration: float = 0.24

@export_group("Combat")
@export var attacks: Array[KnightAttackStepData] = []

var _attack_cache: Dictionary[int, KnightAttackStepData] = {}
var _cached_count: int = -1


func invalidate_attack_cache() -> void:
	_cached_count = -1
	_attack_cache.clear()


func _rebuild_attack_cache() -> void:
	_attack_cache.clear()
	for step: KnightAttackStepData in attacks:
		if step:
			_attack_cache[step.step_id] = step
	_cached_count = attacks.size()


func get_attack_step(step_id: int) -> KnightAttackStepData:
	if _cached_count != attacks.size():
		_rebuild_attack_cache()
	var cached: KnightAttackStepData = _attack_cache.get(step_id, null)
	if cached and cached.step_id == step_id:
		return cached
	# In case an attack entry was swapped in-place without changing attacks.size()
	if attacks.size() > 0 and not _attack_cache.is_empty():
		for step: KnightAttackStepData in attacks:
			if step and step.step_id == step_id:
				_rebuild_attack_cache()
				return step
	return null


static func create_default() -> KnightStatsConfig:
	var cfg := KnightStatsConfig.new()
	cfg.attacks = [
		KnightAttackStepData.create(1, &"Mace_Attack_1", 0.800, 0.56, 0.78, 0.54, 0.20, 0.46, 3.15, 25.0, 16.0, 0.34, 0.46, 2.80),
		KnightAttackStepData.create(2, &"Mace_Attack_2", 0.867, 0.58, 0.78, 0.54, 0.22, 0.48, 2.95, 26.0, 16.0, 0.33, 0.45, 2.80),
		KnightAttackStepData.create(3, &"Mace_Attack_3", 1.133, 1.01, 0.82, 0.70, 0.28, 0.60, 3.55, 36.0, 22.0, 0.25, 0.68, 3.80),
		KnightAttackStepData.create(4, &"Mace_Heavy_Attack", 1.400, 1.01, 0.84, 0.72, 0.36, 0.58, 4.25, 52.0, 32.0, 0.49, 0.60, 4.80),
		KnightAttackStepData.create(5, &"Mace_Run_Attack", 0.867, 0.60, 0.80, 0.58, 0.00, 0.52, 4.65, 30.0, 20.0, 0.34, 0.44, 3.40),
		KnightAttackStepData.create(6, &"Mace_Roll_Attack", 0.800, 0.58, 0.78, 0.56, 0.14, 0.46, 3.85, 28.0, 18.0, 0.33, 0.45, 3.00),
	]
	return cfg
