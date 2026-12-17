class_name TrainingDummy
extends CharacterBody3D
## Combat training dummy using HealthComponent, HurtboxComponent, and HitboxComponent.
## Reacts to Knight mace hits with knockback, hit flash, 3D HP bar, and timed respawn.

signal dummy_damaged(amount: float, current_hp: float)
signal dummy_defeated()

@export var max_health: float = 100.0
@export var respawn_delay: float = 2.5
@export var knockback_friction: float = 12.0

@export_group("References")
@export var health_comp: HealthComponent
@export var hurtbox: HurtboxComponent
@export var counter_hitbox: HitboxComponent
@export var visual_pivot: Node3D
@export var hp_fill_bar: MeshInstance3D
@export var torso_mesh: MeshInstance3D
@export var lock_on_point: Marker3D

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _knockback_vel: Vector3 = Vector3.ZERO
var _flash_timer: float = 0.0
var _recoil_angle: float = 0.0
var _respawn_timer: float = 0.0
var _counter_swing_timer: float = 0.0
var _base_torso_mat: StandardMaterial3D
var _hit_flash_mat: StandardMaterial3D
var _spawn_transform: Transform3D


func _ready() -> void:
	_spawn_transform = global_transform
	if not health_comp:
		health_comp = get_node_or_null("HealthComponent") as HealthComponent
	if not hurtbox:
		hurtbox = get_node_or_null("HurtboxComponent") as HurtboxComponent
	if not counter_hitbox:
		counter_hitbox = get_node_or_null("CounterHitbox") as HitboxComponent
	if not visual_pivot:
		visual_pivot = get_node_or_null("VisualPivot") as Node3D
	if not hp_fill_bar:
		hp_fill_bar = get_node_or_null("HPBarPivot/HPBarFill") as MeshInstance3D
	if not torso_mesh:
		torso_mesh = get_node_or_null("VisualPivot/Torso") as MeshInstance3D
	if not lock_on_point:
		lock_on_point = get_node_or_null("LockOnPoint") as Marker3D

	if torso_mesh and torso_mesh.get_surface_override_material(0) is StandardMaterial3D:
		_base_torso_mat = torso_mesh.get_surface_override_material(0) as StandardMaterial3D
	_hit_flash_mat = StandardMaterial3D.new()
	_hit_flash_mat.albedo_color = Color(0.95, 0.25, 0.20, 1.0)
	_hit_flash_mat.emission_enabled = true
	_hit_flash_mat.emission = Color(0.85, 0.15, 0.10, 1.0)
	_hit_flash_mat.emission_energy_multiplier = 1.4

	if health_comp:
		health_comp.setup(max_health)
		health_comp.health_changed.connect(_on_health_changed)
		health_comp.died.connect(_on_died)
	if hurtbox:
		hurtbox.health_component = health_comp
		hurtbox.hurt.connect(_on_hurt)
	if counter_hitbox:
		counter_hitbox.owner_body = self
		counter_hitbox.end_swing()
	_update_hp_bar()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y = maxf(-20.0, velocity.y - _gravity * delta)
	else:
		velocity.y = 0.0

	_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, knockback_friction * delta)
	velocity.x = _knockback_vel.x
	velocity.z = _knockback_vel.z
	move_and_slide()

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer == 0.0 and torso_mesh and _base_torso_mat:
			torso_mesh.set_surface_override_material(0, _base_torso_mat)

	if _counter_swing_timer > 0.0:
		_counter_swing_timer = maxf(0.0, _counter_swing_timer - delta)
		if _counter_swing_timer == 0.0 and counter_hitbox:
			counter_hitbox.end_swing()

	if _respawn_timer > 0.0:
		_respawn_timer = maxf(0.0, _respawn_timer - delta)
		if _respawn_timer == 0.0:
			_respawn()

	if visual_pivot:
		var target_tilt: float = deg_to_rad(72.0) if (health_comp and health_comp.is_dead()) else 0.0
		_recoil_angle = lerpf(_recoil_angle, target_tilt, minf(1.0, 12.0 * delta))
		visual_pivot.rotation.x = _recoil_angle


func trigger_counter_swing(p_damage: float = 20.0, p_knockback: float = 3.2, p_duration: float = 0.25) -> void:
	## Activates the dummy's EnemyHitbox briefly for combat & dodge i-frame testing.
	if not counter_hitbox or (health_comp and health_comp.is_dead()):
		return
	_counter_swing_timer = p_duration
	counter_hitbox.begin_swing(p_damage, p_knockback)


func get_health() -> float:
	return health_comp.current_health if health_comp else 0.0


func is_defeated() -> bool:
	return health_comp.is_dead() if health_comp else false


func is_lock_on_valid() -> bool:
	return not is_defeated()


func get_lock_on_position() -> Vector3:
	return lock_on_point.global_position if lock_on_point else global_position + Vector3(0.0, 1.25, 0.0)


func _on_hurt(damage_amount: float, knockback_velocity: Vector3) -> void:
	_knockback_vel = Vector3(knockback_velocity.x, 0.0, knockback_velocity.z)
	_recoil_angle = deg_to_rad(22.0)
	_flash_timer = 0.14
	if torso_mesh and _hit_flash_mat:
		torso_mesh.set_surface_override_material(0, _hit_flash_mat)
	dummy_damaged.emit(damage_amount, get_health())


func _on_health_changed(_current: float, _maximum: float) -> void:
	_update_hp_bar()


func _on_died() -> void:
	_respawn_timer = respawn_delay
	dummy_defeated.emit()


func reset_enemy() -> void:
	_respawn_timer = 0.0
	_counter_swing_timer = 0.0
	if counter_hitbox:
		counter_hitbox.end_swing()
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_respawn()


func _respawn() -> void:
	if health_comp:
		health_comp.reset()
	_recoil_angle = 0.0
	_knockback_vel = Vector3.ZERO
	_update_hp_bar()


func _update_hp_bar() -> void:
	if not hp_fill_bar or not health_comp:
		return
	var ratio: float = clampf(health_comp.get_ratio(), 0.0, 1.0)
	hp_fill_bar.scale.x = maxf(0.001, ratio)
	hp_fill_bar.visible = ratio > 0.0
	hp_fill_bar.position.x = -0.55 * (1.0 - ratio)
