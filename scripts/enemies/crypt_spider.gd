class_name CryptSpider
extends CharacterBody3D
## Basic non-humanoid arachnid enemy with procedural 8-leg IK gait, telegraphing melee lunge bite,
## ranged venom spit projectile, tactical evade backstep, hit-react flinch, and spider-curl death.

signal state_changed(new_state: int)
signal damaged(amount: float, current_hp: float)
signal defeated()

enum State {
	IDLE,
	PATROL,
	APPROACH,
	STRAFE_SKITTER,
	TELEGRAPH_BITE,
	LUNGE_BITE,
	TELEGRAPH_SPIT,
	SPIT_VENOM,
	RECOVER,
	EVADE_HOP,
	HIT_REACT,
	DEATH,
}

const VENOM_SCENE: PackedScene = preload("res://scenes/enemies/venom_projectile.tscn")

@export_group("Vitals & AI")
@export var max_health: float = 70.0
@export var patrol_radius: float = 3.2
@export var aggro_range: float = 11.5
@export var lose_aggro_range: float = 16.5
@export var approach_speed: float = 3.65
@export var strafe_speed: float = 2.65
@export var patrol_speed: float = 1.65
@export var turn_speed: float = 8.5

@export_group("Attacks & Evade")
@export var bite_range: float = 2.55
@export var bite_damage: float = 16.0
@export var bite_knockback: float = 2.8
@export var lunge_speed: float = 6.8
@export var spit_min_range: float = 3.6
@export var spit_max_range: float = 8.8
@export var spit_damage: float = 12.0
@export var spit_speed: float = 11.5
@export var spit_cooldown_duration: float = 3.8
@export var evade_cooldown_duration: float = 2.6
@export var evade_hop_speed: float = 4.8

@export_group("References")
@export var health_comp: HealthComponent
@export var hurtbox: HurtboxComponent
@export var fang_hitbox: HitboxComponent
@export var nav_agent: NavigationAgent3D
@export var gait: SpiderProceduralGait
@export var spider_model: Node3D
@export var anim_player: AnimationPlayer
@export var spider_mesh: MeshInstance3D
@export var hp_bar_pivot: Node3D
@export var hp_fill_bar: MeshInstance3D
@export var lock_on_point: Marker3D
@export var spit_muzzle: Marker3D
@export var body_collider: CollisionShape3D

var _state: State = State.IDLE
var _state_timer: float = 0.0
var _spit_cooldown: float = 0.8
var _evade_cooldown: float = 0.0
var _spit_fired: bool = false
var _evade_queued: bool = false
var _close_hits_taken: int = 0
var _patrol_origin: Vector3 = Vector3.ZERO
var _patrol_target: Vector3 = Vector3.ZERO
var _strafe_sign: float = 1.0
var _move_velocity: Vector3 = Vector3.ZERO
var _knockback_vel: Vector3 = Vector3.ZERO
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _flash_timer: float = 0.0
var _base_mat: StandardMaterial3D
var _hit_flash_mat: StandardMaterial3D
var _telegraph_mat: StandardMaterial3D
var _prev_yaw: float = 0.0
var _target_node: Node3D
var _spawn_transform: Transform3D
var _event_bus: GameEventBus


func _ready() -> void:
	process_physics_priority = 1
	_spawn_transform = global_transform
	_patrol_origin = global_position
	_patrol_target = global_position
	_prev_yaw = rotation.y
	_event_bus = get_node_or_null("/root/EventBus") as GameEventBus

	_resolve_fallback_nodes()
	_setup_materials()
	_setup_components()
	_enter_state(State.IDLE)


func _resolve_fallback_nodes() -> void:
	if not health_comp:
		health_comp = get_node_or_null("HealthComponent") as HealthComponent
	if not hurtbox:
		hurtbox = get_node_or_null("HurtboxComponent") as HurtboxComponent
	if not fang_hitbox:
		fang_hitbox = get_node_or_null("FangHitbox") as HitboxComponent
	if not nav_agent:
		nav_agent = get_node_or_null("NavigationAgent3D") as NavigationAgent3D
	if not gait:
		gait = get_node_or_null("ProceduralGait") as SpiderProceduralGait
	if not spider_model:
		spider_model = get_node_or_null("SpiderModel") as Node3D
	if not anim_player and spider_model:
		anim_player = spider_model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if not spider_mesh and spider_model:
		spider_mesh = spider_model.get_node_or_null("ARM_Spider/Skeleton3D/SM_Spider") as MeshInstance3D
	if not hp_bar_pivot:
		hp_bar_pivot = get_node_or_null("HPBarPivot") as Node3D
	if not hp_fill_bar:
		hp_fill_bar = get_node_or_null("HPBarPivot/HPBarFill") as MeshInstance3D
	if not lock_on_point:
		lock_on_point = get_node_or_null("LockOnPoint") as Marker3D
	if not spit_muzzle:
		spit_muzzle = get_node_or_null("SpitMuzzle") as Marker3D
	if not body_collider:
		body_collider = get_node_or_null("CollisionShape3D") as CollisionShape3D


func _setup_materials() -> void:
	if spider_mesh:
		var mat_var: Material = spider_mesh.get_active_material(0)
		if mat_var is StandardMaterial3D:
			_base_mat = mat_var
	_hit_flash_mat = StandardMaterial3D.new()
	_hit_flash_mat.albedo_color = Color(0.95, 0.28, 0.22, 1.0)
	_hit_flash_mat.emission_enabled = true
	_hit_flash_mat.emission = Color(0.90, 0.16, 0.10, 1.0)
	_hit_flash_mat.emission_energy_multiplier = 1.6

	if _base_mat:
		var dup_res: Resource = _base_mat.duplicate()
		if dup_res is StandardMaterial3D:
			_telegraph_mat = dup_res
			_telegraph_mat.emission_energy_multiplier = 4.2


func _setup_components() -> void:
	if health_comp:
		health_comp.setup(max_health)
		health_comp.health_changed.connect(_on_health_changed)
		health_comp.died.connect(_on_died)
	if hurtbox:
		hurtbox.health_component = health_comp
		hurtbox.hurt.connect(_on_hurt)
	if fang_hitbox:
		fang_hitbox.owner_body = self
		fang_hitbox.end_swing()
	if anim_player:
		anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
		anim_player.process_physics_priority = -1
	if gait and spider_model:
		var skel: Skeleton3D = spider_model.get_node_or_null("ARM_Spider/Skeleton3D") as Skeleton3D
		if skel:
			gait.setup(skel, self)
			gait.reset_planted_feet()
		if not gait.step_touchdown.is_connected(_on_gait_step_touchdown):
			gait.step_touchdown.connect(_on_gait_step_touchdown)
	_update_hp_bar()


func _physics_process(delta: float) -> void:
	if _state == State.DEATH:
		velocity = Vector3.ZERO
		_move_velocity = Vector3.ZERO
		_knockback_vel = Vector3.ZERO
		_update_flash(delta)
		return

	if not is_on_floor():
		velocity.y = maxf(-20.0, velocity.y - _gravity * delta)
	else:
		velocity.y = 0.0

	_spit_cooldown = maxf(0.0, _spit_cooldown - delta)
	_evade_cooldown = maxf(0.0, _evade_cooldown - delta)
	_state_timer += delta

	_update_flash(delta)
	_resolve_player_target()

	match _state:
		State.IDLE:
			_tick_idle()
		State.PATROL:
			_tick_patrol(delta)
		State.APPROACH:
			_tick_approach(delta)
		State.STRAFE_SKITTER:
			_tick_strafe_skitter(delta)
		State.TELEGRAPH_BITE:
			_tick_telegraph_bite(delta)
		State.LUNGE_BITE:
			_tick_lunge_bite(delta)
		State.TELEGRAPH_SPIT:
			_tick_telegraph_spit(delta)
		State.SPIT_VENOM:
			_tick_spit_venom(delta)
		State.RECOVER:
			_tick_recover()
		State.EVADE_HOP:
			_tick_evade_hop()
		State.HIT_REACT:
			_tick_hit_react()
		State.DEATH:
			_move_velocity = Vector3.ZERO

	_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 12.0 * delta)
	var total_horiz: Vector3 = _move_velocity + _knockback_vel
	velocity.x = total_horiz.x
	velocity.z = total_horiz.z
	move_and_slide()

	if _state == State.LUNGE_BITE and fang_hitbox and fang_hitbox.active:
		fang_hitbox.scan_now()

	var yaw_rate: float = wrapf(rotation.y - _prev_yaw, -PI, PI) / maxf(delta, 0.0001)
	_prev_yaw = rotation.y

	if gait and _state != State.DEATH:
		gait.update_gait(delta, Vector3(velocity.x, 0.0, velocity.z), yaw_rate)

	_billboard_hp_bar()


func _enter_state(next_state: State) -> void:
	_state = next_state
	_state_timer = 0.0
	if fang_hitbox and next_state != State.LUNGE_BITE:
		fang_hitbox.end_swing()

	var use_ik: bool = next_state in [State.IDLE, State.PATROL, State.APPROACH, State.STRAFE_SKITTER, State.RECOVER]
	if gait:
		gait.set_ik_enabled(use_ik)

	if spider_mesh and _flash_timer <= 0.0 and _base_mat:
		if next_state in [State.TELEGRAPH_BITE, State.TELEGRAPH_SPIT] and _telegraph_mat:
			spider_mesh.set_surface_override_material(0, _telegraph_mat)
		else:
			spider_mesh.set_surface_override_material(0, _base_mat)

	match next_state:
		State.IDLE:
			_move_velocity = Vector3.ZERO
			_play_anim(&"Idle")
		State.PATROL:
			_strafe_sign = -_strafe_sign
			_play_anim(&"Idle")
		State.APPROACH:
			_play_anim(&"Idle")
		State.STRAFE_SKITTER:
			_strafe_sign = 1.0 if randf() > 0.5 else -1.0
			_play_anim(&"Idle")
		State.TELEGRAPH_BITE:
			_move_velocity = Vector3.ZERO
			_play_anim(&"Telegraph_Bite", 1.0, 0.08)
			if _event_bus:
				_event_bus.sfx_requested.emit(&"spider_bite_telegraph", global_position)
		State.LUNGE_BITE:
			_play_anim(&"Lunge_Bite", 1.0, 0.04)
			if _event_bus:
				_event_bus.sfx_requested.emit(&"spider_bite", global_position)
		State.TELEGRAPH_SPIT:
			_move_velocity = Vector3.ZERO
			_spit_fired = false
			_play_anim(&"Telegraph_Spit", 1.0, 0.08)
		State.SPIT_VENOM:
			_move_velocity = Vector3.ZERO
			_play_anim(&"Spit_Venom", 1.0, 0.04)
			if _event_bus:
				_event_bus.sfx_requested.emit(&"spider_spit", global_position)
		State.RECOVER:
			_move_velocity = Vector3.ZERO
			_play_anim(&"Idle", 1.0, 0.12)
		State.EVADE_HOP:
			_evade_cooldown = evade_cooldown_duration
			_evade_queued = false
			_play_anim(&"Evade_Hop", 1.0, 0.05)
		State.HIT_REACT:
			_move_velocity = Vector3.ZERO
			_play_anim(&"Hit_React", 1.0, 0.04)
		State.DEATH:
			_move_velocity = Vector3.ZERO
			_play_anim(&"Death", 1.0, 0.06)

	state_changed.emit(int(next_state))


func _play_anim(anim_name: StringName, speed_scale: float = 1.0, custom_blend: float = 0.10) -> void:
	if anim_player and anim_player.has_animation(anim_name):
		anim_player.play(anim_name, custom_blend, speed_scale)


func _tick_idle() -> void:
	_move_velocity = Vector3.ZERO
	if _target_in_range(aggro_range):
		_enter_state(State.APPROACH)
		return
	if _state_timer >= 2.2:
		var ang: float = randf_range(0.0, TAU)
		var rad: float = randf_range(1.2, patrol_radius)
		_patrol_target = _patrol_origin + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		_enter_state(State.PATROL)


func _tick_patrol(delta: float) -> void:
	if _target_in_range(aggro_range):
		_enter_state(State.APPROACH)
		return
	var flat: Vector3 = _flat_to(_patrol_target)
	if flat.length() < 0.35 or _state_timer >= 4.0:
		_enter_state(State.IDLE)
		return
	var dir: Vector3 = flat.normalized()
	_face_direction(dir, delta)
	_move_velocity = dir * patrol_speed


func _tick_approach(delta: float) -> void:
	if not _target_in_range(lose_aggro_range):
		_enter_state(State.IDLE)
		return
	var dist: float = _flat_distance_to_target()
	var dir: Vector3 = _steer_toward_target()
	_face_direction(_flat_to_target().normalized(), delta)

	if dist <= bite_range:
		_enter_state(State.TELEGRAPH_BITE)
		return
	if dist >= spit_min_range and dist <= spit_max_range and _spit_cooldown <= 0.0:
		_enter_state(State.TELEGRAPH_SPIT)
		return
	if dist <= 5.2 and _state_timer >= 0.85:
		_enter_state(State.STRAFE_SKITTER)
		return

	var weave: Vector3 = dir.cross(Vector3.UP) * sin(_state_timer * 4.5) * 0.45
	_move_velocity = (dir * approach_speed) + weave


func _tick_strafe_skitter(delta: float) -> void:
	if not _target_in_range(lose_aggro_range):
		_enter_state(State.IDLE)
		return
	var to_target: Vector3 = _flat_to_target()
	var dist: float = to_target.length()
	var fwd: Vector3 = to_target.normalized() if dist > 0.001 else -transform.basis.z
	_face_direction(fwd, delta)

	if dist <= bite_range:
		_enter_state(State.TELEGRAPH_BITE)
		return
	if dist >= spit_min_range and _spit_cooldown <= 0.0 and _state_timer >= 0.55:
		_enter_state(State.TELEGRAPH_SPIT)
		return
	if _state_timer >= 1.15:
		_enter_state(State.APPROACH)
		return

	var lateral: Vector3 = fwd.cross(Vector3.UP) * _strafe_sign
	_move_velocity = (lateral * strafe_speed) + (fwd * 1.35)


func _tick_telegraph_bite(delta: float) -> void:
	_move_velocity = Vector3.ZERO
	if _target_node:
		_face_direction(_flat_to_target().normalized(), delta * 1.4)
	if _state_timer >= 0.42:
		_enter_state(State.LUNGE_BITE)


func _tick_lunge_bite(delta: float) -> void:
	var fwd: Vector3 = -transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.0001:
		fwd = fwd.normalized()
	if _state_timer < 0.22:
		_move_velocity = fwd * lunge_speed
	else:
		_move_velocity = _move_velocity.move_toward(Vector3.ZERO, 24.0 * delta)

	var in_bite_window: bool = _state_timer >= 0.05 and _state_timer <= 0.24
	if fang_hitbox:
		if in_bite_window and not fang_hitbox.active:
			fang_hitbox.begin_swing(bite_damage, bite_knockback)
		elif not in_bite_window and fang_hitbox.active:
			fang_hitbox.end_swing()

	if _state_timer >= 0.55:
		if _evade_cooldown <= 0.0 and _flat_distance_to_target() < 2.8:
			_enter_state(State.EVADE_HOP)
		else:
			_enter_state(State.RECOVER)


func _tick_telegraph_spit(delta: float) -> void:
	_move_velocity = Vector3.ZERO
	if _target_node:
		_face_direction(_flat_to_target().normalized(), delta * 1.6)
	if _state_timer >= 0.46:
		_enter_state(State.SPIT_VENOM)


func _tick_spit_venom(_delta: float) -> void:
	_move_velocity = Vector3.ZERO
	if not _spit_fired and _state_timer >= 0.12:
		_spit_fired = true
		_fire_venom_projectile()
		_spit_cooldown = spit_cooldown_duration
	if _state_timer >= 0.45:
		_enter_state(State.RECOVER)


func _tick_recover() -> void:
	_move_velocity = Vector3.ZERO
	if _state_timer >= 0.36:
		if _evade_queued and _evade_cooldown <= 0.0:
			_enter_state(State.EVADE_HOP)
		elif _target_in_range(aggro_range):
			_enter_state(State.APPROACH)
		else:
			_enter_state(State.IDLE)


func _tick_evade_hop() -> void:
	var back: Vector3 = transform.basis.z
	back.y = 0.0
	if back.length_squared() > 0.0001:
		back = back.normalized()
	var lateral: Vector3 = transform.basis.x * _strafe_sign * 0.45
	_move_velocity = (back + lateral).normalized() * evade_hop_speed if _state_timer < 0.28 else Vector3.ZERO
	if _state_timer >= 0.40:
		_enter_state(State.STRAFE_SKITTER if _target_in_range(aggro_range) else State.IDLE)


func _tick_hit_react() -> void:
	_move_velocity = Vector3.ZERO
	if _state_timer >= 0.42:
		if _evade_queued and _evade_cooldown <= 0.0:
			_enter_state(State.EVADE_HOP)
		elif _target_in_range(lose_aggro_range):
			_enter_state(State.APPROACH)
		else:
			_enter_state(State.IDLE)


func _fire_venom_projectile() -> void:
	var parent_node: Node = get_parent() if get_parent() else get_tree().current_scene
	if not parent_node:
		return
	var proj_inst: Node = VENOM_SCENE.instantiate()
	if not (proj_inst is VenomProjectile):
		proj_inst.free()
		return
	var proj: VenomProjectile = proj_inst
	parent_node.add_child(proj)

	var spawn_pos: Vector3 = spit_muzzle.global_position if spit_muzzle else (global_position + Vector3(0.0, 0.42, 0.0) - transform.basis.z * 0.45)
	var target_pos: Vector3 = spawn_pos - transform.basis.z * 6.0
	if _target_node:
		target_pos = _target_node.global_position + Vector3(0.0, 0.95, 0.0)
	var to_target: Vector3 = target_pos - spawn_pos
	var dist: float = to_target.length()
	var flight_t: float = clampf(dist / maxf(spit_speed, 1.0), 0.08, 1.4)
	var vel: Vector3 = to_target / flight_t
	vel.y += 0.5 * proj.drop_gravity * flight_t
	proj.launch(spawn_pos, vel, self, spit_damage)


func trigger_telegraph_bite() -> void:
	if _state != State.DEATH:
		_enter_state(State.TELEGRAPH_BITE)


func trigger_venom_spit() -> void:
	if _state != State.DEATH:
		_enter_state(State.TELEGRAPH_SPIT)


func trigger_evade_hop() -> void:
	if _state != State.DEATH:
		_enter_state(State.EVADE_HOP)


func reset_enemy() -> void:
	## Respawns CryptSpider at its initial spawn transform with full HP, hurtbox, and lock-on restored.
	global_transform = _spawn_transform
	_patrol_origin = global_position
	_patrol_target = global_position
	_prev_yaw = rotation.y
	velocity = Vector3.ZERO
	_move_velocity = Vector3.ZERO
	_knockback_vel = Vector3.ZERO
	_spit_cooldown = 0.8
	_evade_cooldown = 0.0
	_evade_queued = false
	_close_hits_taken = 0
	_flash_timer = 0.0
	collision_layer = 4
	collision_mask = 7
	if body_collider:
		body_collider.disabled = false
	if hurtbox:
		hurtbox.external_invincible = false
		hurtbox.monitorable = true
	if fang_hitbox:
		fang_hitbox.end_swing()
	if not is_in_group("lock_on_targets"):
		add_to_group("lock_on_targets")
	if health_comp:
		health_comp.reset()
	if spider_mesh and _base_mat:
		spider_mesh.set_surface_override_material(0, _base_mat)
	reset_physics_interpolation()
	_enter_state(State.IDLE)
	if gait:
		gait.reset_planted_feet()
	_update_hp_bar()


func _on_gait_step_touchdown(world_pos: Vector3) -> void:
	if _state in [State.PATROL, State.APPROACH, State.STRAFE_SKITTER] and _event_bus:
		_event_bus.sfx_requested.emit(&"spider_step", world_pos)


func get_state() -> State:
	return _state


func get_health() -> float:
	return health_comp.current_health if health_comp else 0.0


func get_lock_on_position() -> Vector3:
	if lock_on_point:
		return lock_on_point.global_position
	return global_position + Vector3(0.0, 0.45, 0.0)


func is_lock_on_valid() -> bool:
	return _state != State.DEATH


func set_target(node: Node3D) -> void:
	_target_node = node


func _resolve_player_target() -> void:
	if _target_node and is_instance_valid(_target_node):
		return
	if not is_inside_tree():
		return
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node3D:
		_target_node = players[0] as Node3D
		return
	var parent_node: Node = get_parent()
	if parent_node:
		var kp: Node = parent_node.get_node_or_null("KnightPlayer")
		if kp is Node3D:
			_target_node = kp


func _target_in_range(max_dist: float) -> bool:
	return _target_node != null and is_instance_valid(_target_node) and _flat_distance_to_target() <= max_dist


func _flat_distance_to_target() -> float:
	if not _target_node:
		return 9999.0
	return _flat_to_target().length()


func _flat_to_target() -> Vector3:
	if not _target_node:
		return -transform.basis.z
	return _flat_to(_target_node.global_position)


func _flat_to(world_pt: Vector3) -> Vector3:
	var v: Vector3 = world_pt - global_position
	v.y = 0.0
	return v


func _steer_toward_target() -> Vector3:
	if nav_agent and _target_node:
		nav_agent.target_position = _target_node.global_position
		if not nav_agent.is_navigation_finished():
			var next_pt: Vector3 = nav_agent.get_next_path_position()
			var nav_flat: Vector3 = _flat_to(next_pt)
			if nav_flat.length_squared() > 0.0025:
				return nav_flat.normalized()
	var direct: Vector3 = _flat_to_target()
	return direct.normalized() if direct.length_squared() > 0.0001 else -transform.basis.z


func _face_direction(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	var target_yaw: float = atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, turn_speed * delta))


func _update_flash(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer == 0.0 and spider_mesh and _base_mat:
			spider_mesh.set_surface_override_material(0, _base_mat)


func _on_hurt(damage_amount: float, knockback_velocity: Vector3) -> void:
	if _state == State.DEATH:
		return
	_knockback_vel = Vector3(knockback_velocity.x, 0.0, knockback_velocity.z)
	_flash_timer = 0.14
	if spider_mesh and _hit_flash_mat:
		spider_mesh.set_surface_override_material(0, _hit_flash_mat)
	_close_hits_taken += 1
	if _close_hits_taken >= 2 and _evade_cooldown <= 0.0:
		_evade_queued = true
		_close_hits_taken = 0
	damaged.emit(damage_amount, get_health())
	if health_comp and not health_comp.is_dead():
		_enter_state(State.HIT_REACT)


func _on_health_changed(_current: float, _maximum: float) -> void:
	_update_hp_bar()


func _on_died() -> void:
	_enter_state(State.DEATH)
	if fang_hitbox:
		fang_hitbox.end_swing()
	if hurtbox:
		hurtbox.external_invincible = true
		hurtbox.monitorable = false
	if body_collider:
		body_collider.disabled = true
	collision_layer = 0
	collision_mask = 1
	velocity = Vector3.ZERO
	_move_velocity = Vector3.ZERO
	_knockback_vel = Vector3.ZERO
	if is_in_group("lock_on_targets"):
		remove_from_group("lock_on_targets")
	if hp_bar_pivot:
		hp_bar_pivot.visible = false
	defeated.emit()


func _update_hp_bar() -> void:
	if not hp_fill_bar or not health_comp:
		return
	var ratio: float = clampf(health_comp.get_ratio(), 0.0, 1.0)
	hp_fill_bar.scale.x = maxf(0.001, ratio)
	hp_fill_bar.position.x = -0.45 * (1.0 - ratio)
	hp_fill_bar.visible = ratio > 0.001
	if hp_bar_pivot:
		hp_bar_pivot.visible = ratio < 0.999 and ratio > 0.001


func _billboard_hp_bar() -> void:
	if not hp_bar_pivot or not hp_bar_pivot.visible:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam:
		var look_dir: Vector3 = cam.global_position - hp_bar_pivot.global_position
		look_dir.y = 0.0
		if look_dir.length_squared() > 0.001:
			hp_bar_pivot.look_at(hp_bar_pivot.global_position - look_dir, Vector3.UP)
