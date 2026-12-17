class_name KnightPlayer
extends CharacterBody3D
## Modular Dark Souls-style directional locomotion and combat coordinator for the Knight.
## Composes KnightStatsConfig + focused Node components via signals, @export wiring, and EventBus.

signal mace_equipped_changed(equipped: bool)
signal attack_started(step_id: int)
signal dodge_started(state_name: StringName, direction: Vector2)
signal hit_reacted(armed: bool)
signal jumped()
signal landed(heavy: bool)
signal crouch_changed(crouching: bool)

@export var config: KnightStatsConfig

@export_group("Scene & Component References")
@export var anim_tree: AnimationTree
@export var camera_pivot: ThirdPersonCamera
@export var collision_shape: CollisionShape3D
@export var belt_mace: Node3D
@export var held_mace: Node3D
@export var mace_hitbox: HitboxComponent
@export var locomotion: KnightLocomotionComponent
@export var dodge_comp: KnightDodgeComponent
@export var combat: KnightCombatComponent
@export var weapon: WeaponEquipmentComponent
@export var anim_controller: KnightAnimationController
@export var health_comp: HealthComponent
@export var stamina_comp: StaminaComponent
@export var hurtbox: HurtboxComponent
@export var equipment: EquipmentComponent

const WEAPON_STATUS_TEXTS: Array[String] = ["No cinto", "Na mão", "Sacando...", "Guardando..."]
const PRESET_PATHS: Dictionary = {
	&"knight_helmet": "res://resources/equipment/knight_helmet.tres",
	&"knight_chest": "res://resources/equipment/knight_chest.tres",
	&"dark_steel_chest": "res://resources/equipment/dark_steel_chest.tres",
	&"knight_arms": "res://resources/equipment/knight_arms.tres",
	&"knight_legs": "res://resources/equipment/knight_legs.tres",
	&"crimson_cape": "res://resources/equipment/crimson_cape.tres",
	&"royal_cape": "res://resources/equipment/royal_cape.tres",
}

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _prev_cam_yaw: float = 0.0
var _simulated_input: Vector2 = Vector2.ZERO
var _simulated_sprint: bool = false
var _use_simulated_input: bool = false
var _event_bus: GameEventBus
var _active_hitbox_step: int = 0
var _last_bus_state: StringName = &""
var _last_bus_weapon_code: int = -1
var _last_bus_speed: float = -1.0
var _last_bus_blend: Vector2 = Vector2(99.0, 99.0)
var _preset_cache: Dictionary = {}


func _ready() -> void:
	if not config:
		config = KnightStatsConfig.create_default()

	_event_bus = get_node_or_null("/root/EventBus") as GameEventBus
	_resolve_fallback_nodes()
	_setup_components()
	_connect_component_signals()

	if camera_pivot:
		_prev_cam_yaw = camera_pivot.yaw
	if _event_bus:
		_event_bus.player_spawned.emit(self)
		if health_comp:
			_event_bus.player_health_changed.emit(health_comp.current_health, health_comp.max_health)
		if stamina_comp:
			_event_bus.player_stamina_changed.emit(stamina_comp.current_stamina, stamina_comp.max_stamina)
		if equipment:
			_event_bus.player_equipment_changed.emit(equipment.get_equipment_summary())
		_emit_bus_state(true)


func _resolve_fallback_nodes() -> void:
	if not anim_tree:
		anim_tree = get_node_or_null("AnimationTree") as AnimationTree
	if not camera_pivot:
		camera_pivot = get_node_or_null("CameraPivot") as ThirdPersonCamera
	if not collision_shape:
		collision_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if not belt_mace:
		belt_mace = get_node_or_null("Knight/ARM_Knight/Skeleton3D/SM_Mace") as Node3D
	if not held_mace:
		held_mace = get_node_or_null("Knight/ARM_Knight/Skeleton3D/RightHandSocket/HeldMace") as Node3D
	if not mace_hitbox:
		mace_hitbox = get_node_or_null("MeleeHitbox") as HitboxComponent
	if not locomotion:
		locomotion = get_node_or_null("Components/LocomotionComponent") as KnightLocomotionComponent
	if not dodge_comp:
		dodge_comp = get_node_or_null("Components/DodgeComponent") as KnightDodgeComponent
	if not combat:
		combat = get_node_or_null("Components/CombatComponent") as KnightCombatComponent
	if not weapon:
		weapon = get_node_or_null("Components/WeaponComponent") as WeaponEquipmentComponent
	if not anim_controller:
		anim_controller = get_node_or_null("Components/AnimationController") as KnightAnimationController
	if not health_comp:
		health_comp = get_node_or_null("Components/HealthComponent") as HealthComponent
	if not stamina_comp:
		stamina_comp = get_node_or_null("Components/StaminaComponent") as StaminaComponent
	if not hurtbox:
		hurtbox = get_node_or_null("HurtboxComponent") as HurtboxComponent
	if not equipment:
		equipment = get_node_or_null("Components/EquipmentComponent") as EquipmentComponent


func _setup_components() -> void:
	if weapon:
		if not weapon.belt_mesh:
			weapon.belt_mesh = belt_mace
		if not weapon.hand_weapon:
			weapon.hand_weapon = held_mace
		if not weapon.anim_tree:
			weapon.anim_tree = anim_tree
		weapon.setup(config)
	if locomotion:
		locomotion.setup(config)
	if dodge_comp:
		dodge_comp.setup(config)
	if combat:
		combat.setup(config)
	if anim_controller:
		if not anim_controller.anim_tree:
			anim_controller.anim_tree = anim_tree
		anim_controller.initialize()
	if health_comp:
		health_comp.setup(config.max_health)
	if stamina_comp:
		stamina_comp.setup(config.max_stamina, config.stamina_regen_rate, config.stamina_regen_delay)
	if mace_hitbox:
		mace_hitbox.owner_body = self
		mace_hitbox.end_swing()
	if hurtbox and health_comp:
		hurtbox.health_component = health_comp
	if equipment:
		if not equipment.skeleton:
			equipment.skeleton = get_node_or_null("Knight/ARM_Knight/Skeleton3D") as Skeleton3D
		if not equipment.cape_spring:
			equipment.cape_spring = get_node_or_null("Knight/ARM_Knight/Skeleton3D/CapeSpring") as SpringBoneSimulator3D
		if not equipment.health_component:
			equipment.health_component = health_comp
		equipment.setup(equipment.skeleton, equipment.cape_spring, health_comp)


func _connect_component_signals() -> void:
	if weapon and not weapon.equipped_changed.is_connected(_on_weapon_equipped_changed):
		weapon.equipped_changed.connect(_on_weapon_equipped_changed)
	if combat:
		if not combat.attack_started.is_connected(_on_combat_attack_started):
			combat.attack_started.connect(_on_combat_attack_started)
		if not combat.attack_ended.is_connected(_on_combat_attack_ended):
			combat.attack_ended.connect(_on_combat_attack_ended)
		if not combat.hit_react_started.is_connected(_on_combat_hit_react_started):
			combat.hit_react_started.connect(_on_combat_hit_react_started)
	if dodge_comp:
		if not dodge_comp.dodge_started.is_connected(_on_dodge_started):
			dodge_comp.dodge_started.connect(_on_dodge_started)
		if not dodge_comp.dodge_ended.is_connected(_on_dodge_ended):
			dodge_comp.dodge_ended.connect(_on_dodge_ended)
	if locomotion:
		if not locomotion.jumped.is_connected(_on_locomotion_jumped):
			locomotion.jumped.connect(_on_locomotion_jumped)
		if not locomotion.landed.is_connected(_on_locomotion_landed):
			locomotion.landed.connect(_on_locomotion_landed)
		if not locomotion.crouch_changed.is_connected(_on_locomotion_crouch_changed):
			locomotion.crouch_changed.connect(_on_locomotion_crouch_changed)
	if health_comp and not health_comp.health_changed.is_connected(_on_health_changed):
		health_comp.health_changed.connect(_on_health_changed)
	if stamina_comp and not stamina_comp.stamina_changed.is_connected(_on_stamina_changed):
		stamina_comp.stamina_changed.connect(_on_stamina_changed)
	if hurtbox and not hurtbox.hurt.is_connected(_on_hurtbox_hurt):
		hurtbox.hurt.connect(_on_hurtbox_hurt)
	if mace_hitbox and not mace_hitbox.hit.is_connected(_on_mace_hitbox_hit):
		mace_hitbox.hit.connect(_on_mace_hitbox_hit)
	if equipment and not equipment.equipment_changed.is_connected(_on_equipment_changed):
		equipment.equipment_changed.connect(_on_equipment_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("take_damage"):
		trigger_hit_react()
		get_viewport().set_input_as_handled()
	elif combat.is_hit_reacting():
		return
	elif event.is_action_pressed("jump"):
		trigger_jump()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("dodge"):
		trigger_dodge_dir(_read_move_input())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("attack"):
		trigger_attack()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("heavy_attack"):
		trigger_heavy_attack()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_weapon") and not dodge_comp.is_dodging() and not combat.is_attacking() and not weapon.is_sheathing():
		toggle_mace()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("crouch") and is_on_floor() and not dodge_comp.is_dodging() and not combat.is_attacking():
		locomotion.toggle_crouch(self)
		get_viewport().set_input_as_handled()
	elif _handle_equipment_hotkey(event):
		get_viewport().set_input_as_handled()


func trigger_dodge(side_dir: float = 0.0) -> void:
	## Convenience wrapper for lateral-only dodges (-1 Left, +1 Right; 0 alternates).
	trigger_dodge_dir(Vector2(side_dir, 0.0))


func trigger_dodge_dir(dir: Vector2) -> void:
	## Triggers an 8-directional Dark Souls ground-roll dodge immediately, or buffers it up to dodge_buffer_time.
	var can_dodge: bool = _can_execute_dodge_now()
	dodge_comp.request_dodge(dir, can_dodge, _armed_for_dodge())


func is_dodging() -> bool:
	return dodge_comp.is_dodging()


func trigger_draw_mace() -> void:
	## Plays upper-body Draw_Mace (even while moving/crouching), swaps mace from belt to right hand.
	var can_draw: bool = not dodge_comp.is_dodging() and not combat.is_hit_reacting() and not combat.is_attacking()
	weapon.trigger_draw(can_draw)


func sheathe_mace() -> void:
	## Plays upper-body Sheathe_Mace (even while moving/crouching), returns mace to belt chain at sheathe_release_time.
	if weapon.is_sheathing() or dodge_comp.is_dodging() or combat.is_hit_reacting():
		return
	combat.clear_attack()
	weapon.sheathe(true)


func toggle_mace() -> void:
	if weapon.is_sheathing():
		return
	if weapon.is_equipped() or weapon.is_drawing():
		sheathe_mace()
	else:
		trigger_draw_mace()


func is_mace_equipped() -> bool:
	return weapon.is_equipped()


func is_drawing_mace() -> bool:
	return weapon.is_drawing()


func is_sheathing_mace() -> bool:
	return weapon.is_sheathing()


func trigger_hit_react(knockback_dir: Vector3 = Vector3.ZERO) -> void:
	## Plays Hit_React (unarmed) or Mace_Hit_React (holding mace), interrupting active actions cleanly.
	dodge_comp.cancel()
	if hurtbox:
		hurtbox.external_invincible = false
	_end_mace_swing()
	weapon.interrupt_for_hit()
	locomotion.set_crouching(false)
	locomotion.interrupt_turn()
	combat.trigger_hit_react(weapon.is_equipped(), knockback_dir, transform.basis.z)


func is_hit_reacting() -> bool:
	return combat.is_hit_reacting()


func trigger_jump() -> void:
	## Dark Souls jump: fixed-height running leap while sprinting forward (or within brief run coyote window).
	if stamina_comp and not stamina_comp.can_spend():
		return
	locomotion.request_jump()


func is_airborne() -> bool:
	return not is_on_floor()


func is_heavy_landing() -> bool:
	return locomotion.is_heavy_landing()


func trigger_attack() -> void:
	## Triggers Mace_Run_Attack (while sprinting), Mace_Roll_Attack (during/right after roll), or 3-hit light combo.
	var has_stamina: bool = not stamina_comp or stamina_comp.can_spend()
	if combat.trigger_light_attack(locomotion.is_running(), dodge_comp.is_dodging(), weapon.is_ready_for_attack(), has_stamina):
		locomotion.set_crouching(false)


func trigger_heavy_attack() -> void:
	## Triggers or queues the long-windup Heavy Mace Attack while the mace is held in hand.
	var has_stamina: bool = not stamina_comp or stamina_comp.can_spend()
	if combat.trigger_heavy_attack(dodge_comp.is_dodging(), weapon.is_ready_for_attack(), has_stamina):
		locomotion.set_crouching(false)


func is_attacking() -> bool:
	return combat.is_attacking()


func get_attack_step() -> int:
	return combat.get_attack_step()


func set_crouching(enabled: bool) -> void:
	locomotion.set_crouching(enabled)


func is_crouching() -> bool:
	return locomotion.is_crouching()


func set_simulated_input(dir: Vector2, sprint: bool = false) -> void:
	## Deterministic input hook for automated verification tests.
	_use_simulated_input = true
	_simulated_input = dir.limit_length(1.0)
	_simulated_sprint = sprint


func clear_simulated_input() -> void:
	_use_simulated_input = false
	_simulated_input = Vector2.ZERO
	_simulated_sprint = false


func get_current_anim_state() -> StringName:
	return anim_controller.get_current_anim_state(weapon.is_drawing(), weapon.is_sheathing())


func get_locomotion_state() -> StringName:
	return anim_controller.get_locomotion_state()


func get_blend_position() -> Vector2:
	return anim_controller.get_blend_position()


func get_health() -> float:
	return health_comp.current_health if health_comp else 0.0


func get_max_health() -> float:
	return health_comp.max_health if health_comp else 0.0


func get_stamina() -> float:
	return stamina_comp.current_stamina if stamina_comp else 0.0


func get_max_stamina() -> float:
	return stamina_comp.max_stamina if stamina_comp else 0.0


func _physics_process(delta: float) -> void:
	# 1. Tick vertical, combat, dodge, and weapon timers
	locomotion.tick_timers(delta, is_on_floor(), velocity.y)
	combat.tick_timers(delta)

	var yaw_diff: float = 0.0
	var cam_yaw_rate: float = 0.0
	if camera_pivot:
		yaw_diff = wrapf(camera_pivot.yaw - rotation.y, -PI, PI)
		cam_yaw_rate = wrapf(camera_pivot.yaw - _prev_cam_yaw, -PI, PI) / maxf(delta, 0.0001)
		_prev_cam_yaw = camera_pivot.yaw
		rotation.y = lerp_angle(rotation.y, camera_pivot.yaw, minf(1.0, config.camera_turn_speed * delta))

	var can_spend_stamina: bool = not stamina_comp or stamina_comp.can_spend()
	var dodge_finished: bool = dodge_comp.tick(delta)
	if dodge_finished:
		combat.on_dodge_finished(weapon.is_ready_for_attack(), can_spend_stamina)

	weapon.tick(delta)

	var input_dir: Vector2 = _read_move_input()
	var raw_sprint: bool = _simulated_sprint if _use_simulated_input else Input.is_action_pressed("sprint")
	var wants_sprint: bool = raw_sprint and can_spend_stamina

	combat.tick_attack(delta, input_dir, anim_controller.get_locomotion_state(), can_spend_stamina)

	if dodge_comp.has_buffered_dodge() and _can_execute_dodge_now():
		dodge_comp.try_consume_buffer(true, input_dir, _armed_for_dodge())

	var hitting: bool = combat.is_hit_reacting()
	var dodging: bool = dodge_comp.is_dodging()
	var attacking: bool = combat.is_attacking()
	var can_jump_now: bool = can_spend_stamina and not hitting and not dodging and (not attacking or combat.can_dodge_during_attack())
	if locomotion.try_execute_jump(self, can_jump_now, locomotion.can_stand_up(self)):
		combat.clear_attack()
		attacking = false

	locomotion.apply_gravity(self, _gravity, delta)

	var on_ground: bool = is_on_floor() and velocity.y <= 0.1
	var blocked: bool = hitting or dodging or attacking
	var is_moving: bool = locomotion.update_ground_motion_flags(self, on_ground, blocked, input_dir, wants_sprint)
	var is_running: bool = locomotion.is_running()
	var land_locked: bool = locomotion.is_land_locked()
	var can_turn: bool = on_ground and not blocked and not land_locked and not is_moving and camera_pivot != null
	var is_turning: bool = locomotion.update_turn_in_place(can_turn, yaw_diff, cam_yaw_rate, delta)

	# 2. Stamina drain/regen + dodge i-frames
	if is_running and stamina_comp:
		stamina_comp.drain_continuous(config.sprint_stamina_drain, delta)
	elif stamina_comp:
		stamina_comp.tick(delta, not dodging and not attacking)

	if hurtbox:
		hurtbox.external_invincible = dodging

	# 3. Compute horizontal velocity from active state priority
	var forward_dir: Vector3 = -transform.basis.z
	var right_dir: Vector3 = transform.basis.x
	var move_vec: Vector3 = (right_dir * input_dir.x) + (forward_dir * input_dir.y)

	var horiz: Vector2
	if hitting:
		horiz = combat.compute_hit_velocity(velocity, delta)
	elif dodging:
		var dodge_vel: Vector3 = dodge_comp.compute_velocity(right_dir, forward_dir)
		horiz = Vector2(dodge_vel.x, dodge_vel.z)
	elif attacking:
		horiz = combat.compute_attack_velocity(velocity, forward_dir, delta)
	else:
		horiz = locomotion.compute_locomotion_velocity(velocity, move_vec, input_dir, wants_sprint, on_ground, is_moving, delta)
	velocity.x = horiz.x
	velocity.z = horiz.y

	move_and_slide()

	# 4. Sync active melee hitbox AFTER move_and_slide() so lunge movement is immediately included
	_sync_mace_hitbox()

	# 5. Landing detection + buffered dodge on landing
	if dodge_comp.has_buffered_dodge() and not is_hit_reacting() and not dodging and can_spend_stamina:
		if locomotion.process_floor_landing(self, hitting, dodging, dodge_comp, input_dir, _armed_for_dodge()):
			dodging = true
	else:
		locomotion.process_floor_landing(self, hitting, dodging, null, input_dir, _armed_for_dodge())

	# 5. Smoothly adjust crouch camera offset and collision capsule
	locomotion.update_crouch_dimensions(camera_pivot, collision_shape, delta)

	# 6. Drive AnimationTree blend spaces & StateMachine
	anim_controller.update_blend_parameters(input_dir, locomotion.get_turn_target(), config.anim_blend_speed, delta)
	var consumed_restart: bool = anim_controller.sync_state_machine(
		weapon.is_equipped(),
		hitting,
		dodging,
		dodge_comp.get_dodge_state(),
		is_on_floor(),
		locomotion.is_jump_starting(velocity.y),
		locomotion.is_landing_active(is_moving, attacking),
		locomotion.is_heavy_landing(),
		attacking,
		combat.get_attack_state_name(),
		is_running,
		is_moving,
		locomotion.is_crouching(),
		is_turning,
		combat.has_hit_restart_request()
	)
	if consumed_restart:
		combat.clear_hit_restart_request()
	_emit_bus_state()


func _sync_mace_hitbox() -> void:
	if not mace_hitbox:
		return
	var anim_node: StringName = anim_controller.get_locomotion_state() if anim_controller else &""
	var anim_pos: float = anim_controller.get_current_play_position() if anim_controller else -1.0
	if combat.is_hitbox_active(anim_node, anim_pos):
		var cur_step: int = combat.get_attack_step()
		if not mace_hitbox.active or _active_hitbox_step != cur_step:
			var atk: KnightAttackStepData = combat.get_active_attack_step_data()
			if atk:
				_active_hitbox_step = cur_step
				mace_hitbox.begin_swing(atk.damage, atk.knockback_speed)
		else:
			mace_hitbox.scan_now()
	elif mace_hitbox.active:
		_end_mace_swing()


func _end_mace_swing() -> void:
	_active_hitbox_step = 0
	if mace_hitbox and mace_hitbox.active:
		mace_hitbox.end_swing()


func _read_move_input() -> Vector2:
	if _use_simulated_input:
		return _simulated_input
	return Input.get_vector("move_left", "move_right", "move_backward", "move_forward")


func _armed_for_dodge() -> bool:
	return weapon.is_equipped() and not weapon.is_sheathing()


func _can_execute_dodge_now() -> bool:
	var has_stamina: bool = not stamina_comp or stamina_comp.can_spend()
	return (
		has_stamina
		and is_on_floor()
		and not combat.is_hit_reacting()
		and not locomotion.is_landing_dodge_blocked()
		and not dodge_comp.is_dodging()
		and not dodge_comp.is_on_cooldown()
		and combat.can_dodge_during_attack()
	)


func _weapon_state_code() -> int:
	if is_sheathing_mace():
		return 3
	if is_drawing_mace():
		return 2
	return 1 if is_mace_equipped() else 0


func _emit_bus_state(force: bool = false) -> void:
	if not _event_bus:
		return
	var cur_state: StringName = get_current_anim_state()
	var cur_blend: Vector2 = get_blend_position()
	var weapon_code: int = _weapon_state_code()
	var cur_speed: float = sqrt(velocity.x * velocity.x + velocity.z * velocity.z)
	if (
		not force
		and cur_state == _last_bus_state
		and weapon_code == _last_bus_weapon_code
		and absf(cur_speed - _last_bus_speed) < 0.01
		and cur_blend.distance_squared_to(_last_bus_blend) < 0.000025
	):
		return
	_last_bus_state = cur_state
	_last_bus_weapon_code = weapon_code
	_last_bus_speed = cur_speed
	_last_bus_blend = cur_blend
	_event_bus.player_state_updated.emit(cur_state, cur_blend, cur_speed, WEAPON_STATUS_TEXTS[weapon_code])


func _on_dodge_started(state_name: StringName, direction: Vector2) -> void:
	locomotion.clear_jump_buffer()
	locomotion.clear_landing()
	combat.clear_attack()
	_end_mace_swing()
	weapon.interrupt_for_dodge()
	locomotion.set_crouching(false)
	if hurtbox:
		hurtbox.external_invincible = true
	if stamina_comp:
		stamina_comp.try_spend(config.dodge_stamina_cost)
	dodge_started.emit(state_name, direction)
	if _event_bus:
		_event_bus.player_dodge_started.emit(state_name, direction)


func _on_dodge_ended() -> void:
	if hurtbox:
		hurtbox.external_invincible = false


func _on_weapon_equipped_changed(equipped: bool) -> void:
	mace_equipped_changed.emit(equipped)
	if _event_bus:
		_event_bus.player_mace_equipped_changed.emit(equipped)


func _on_combat_attack_started(step_id: int) -> void:
	locomotion.set_crouching(false)
	if stamina_comp:
		var atk: KnightAttackStepData = config.get_attack_step(step_id)
		if atk:
			stamina_comp.try_spend(atk.stamina_cost)
	attack_started.emit(step_id)
	if _event_bus:
		_event_bus.player_attack_started.emit(step_id)


func _on_combat_attack_ended() -> void:
	_end_mace_swing()


func _on_combat_hit_react_started(armed: bool) -> void:
	hit_reacted.emit(armed)
	if _event_bus:
		_event_bus.player_hit_reacted.emit(armed)


func _on_locomotion_jumped() -> void:
	if stamina_comp:
		stamina_comp.try_spend(config.jump_stamina_cost)
	jumped.emit()
	if _event_bus:
		_event_bus.player_jumped.emit()


func _on_locomotion_landed(heavy: bool) -> void:
	landed.emit(heavy)
	if _event_bus:
		_event_bus.player_landed.emit(heavy)


func _on_locomotion_crouch_changed(crouching: bool) -> void:
	crouch_changed.emit(crouching)
	if _event_bus:
		_event_bus.player_crouch_changed.emit(crouching)


func _on_health_changed(current: float, maximum: float) -> void:
	if _event_bus:
		_event_bus.player_health_changed.emit(current, maximum)


func _on_stamina_changed(current: float, maximum: float) -> void:
	if _event_bus:
		_event_bus.player_stamina_changed.emit(current, maximum)


func _on_hurtbox_hurt(_damage: float, knockback_velocity: Vector3) -> void:
	trigger_hit_react(knockback_velocity)
	if _event_bus:
		_event_bus.hit_stop_requested.emit(0.055, 0.10)


func _on_mace_hitbox_hit(target_hurtbox: HurtboxComponent, _damage: float) -> void:
	if _event_bus:
		_event_bus.hit_stop_requested.emit(0.045, 0.08)
		_event_bus.sfx_requested.emit(&"mace_hit", target_hurtbox.global_position)


func _on_equipment_changed() -> void:
	if _event_bus and equipment:
		_event_bus.player_equipment_changed.emit(equipment.get_equipment_summary())


func _get_preset(preset_id: StringName) -> EquipmentItemData:
	var cached: Variant = _preset_cache.get(preset_id, null)
	if cached is EquipmentItemData:
		return cached
	var path: String = String(PRESET_PATHS.get(preset_id, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if res is EquipmentItemData:
		_preset_cache[preset_id] = res
		return res
	return null


func equip_item(item: EquipmentItemData) -> void:
	if equipment:
		equipment.equip_item(item)


func unequip_slot(slot: EquipmentItemData.Slot) -> void:
	if equipment:
		equipment.unequip_slot(slot)


func clear_equipment() -> void:
	if equipment:
		equipment.clear_all()


func toggle_full_armor_set() -> void:
	if not equipment:
		return
	if equipment.get_equipped_count() >= 4:
		equipment.clear_all()
		return
	var loadout: Array[EquipmentItemData] = []
	for preset_id: StringName in [&"knight_helmet", &"knight_chest", &"knight_arms", &"knight_legs", &"crimson_cape"]:
		var item: EquipmentItemData = _get_preset(preset_id)
		if item:
			loadout.append(item)
	equipment.equip_loadout(loadout)


func _cycle_slot_presets(slot: EquipmentItemData.Slot, preset_ids: Array[StringName]) -> void:
	if not equipment:
		return
	var cur: EquipmentItemData = equipment.get_equipped_item(slot)
	if not cur:
		var first_item: EquipmentItemData = _get_preset(preset_ids[0])
		if first_item:
			equipment.equip_item(first_item)
		return
	for i: int in preset_ids.size():
		var item_i: EquipmentItemData = _get_preset(preset_ids[i])
		if item_i == cur:
			if i + 1 < preset_ids.size():
				var nxt: EquipmentItemData = _get_preset(preset_ids[i + 1])
				if nxt:
					equipment.equip_item(nxt)
			else:
				equipment.unequip_slot(slot)
			return
	equipment.unequip_slot(slot)


func _handle_equipment_hotkey(event: InputEvent) -> bool:
	if not equipment or not (event is InputEventKey):
		return false
	var key_ev: InputEventKey = event
	if not key_ev.pressed or key_ev.echo:
		return false
	match key_ev.physical_keycode:
		KEY_1:
			var helm: EquipmentItemData = _get_preset(&"knight_helmet")
			if helm:
				equipment.toggle_item(helm)
			return true
		KEY_2:
			_cycle_slot_presets(EquipmentItemData.Slot.CHEST, [&"knight_chest", &"dark_steel_chest"])
			return true
		KEY_3:
			var arms: EquipmentItemData = _get_preset(&"knight_arms")
			if arms:
				equipment.toggle_item(arms)
			return true
		KEY_4:
			var legs: EquipmentItemData = _get_preset(&"knight_legs")
			if legs:
				equipment.toggle_item(legs)
			return true
		KEY_5:
			_cycle_slot_presets(EquipmentItemData.Slot.CAPE, [&"crimson_cape", &"royal_cape"])
			return true
		KEY_6:
			toggle_full_armor_set()
			return true
	return false
