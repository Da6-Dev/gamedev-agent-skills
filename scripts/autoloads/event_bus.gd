class_name GameEventBus
extends Node
## Global typed signal hub (Autoload: EventBus) and single-owner Hit-Stop manager
## for decoupled communication between gameplay, HUD, camera shake, audio, and lock-on.

signal player_spawned(player: KnightPlayer)
signal player_state_updated(anim_state: StringName, blend_pos: Vector2, horizontal_speed: float, weapon_status: String)
signal player_mace_equipped_changed(equipped: bool)
signal player_attack_started(step_id: int)
signal player_dodge_started(state_name: StringName, direction: Vector2)
signal player_hit_reacted(armed: bool)
signal player_jumped()
signal player_landed(heavy: bool)
signal player_crouch_changed(crouching: bool)

signal player_health_changed(current: float, maximum: float)
signal player_stamina_changed(current: float, maximum: float)
signal player_equipment_changed(equipment_summary: String)
signal player_heal_changed(charges: int, max_charges: int)
signal player_died()
signal player_respawned()
signal respawn_requested()
signal checkpoint_prompt_changed(visible: bool, label: String)
signal checkpoint_rested()
signal lock_on_target_changed(target: Node3D)
signal hit_stop_requested(duration: float, time_scale: float)
signal sfx_requested(event_name: StringName, world_pos: Vector3)
signal vfx_requested(effect_name: StringName, world_pos: Vector3, normal_or_dir: Vector3)

var hit_stop_enabled: bool = true

var _hit_stop_until_usec: int = 0
var _previous_time_scale: float = 1.0


func _ready() -> void:
	hit_stop_requested.connect(_on_hit_stop_requested)


func _process(_delta: float) -> void:
	if _hit_stop_until_usec > 0 and Time.get_ticks_usec() >= _hit_stop_until_usec:
		_restore_time_scale()


func _exit_tree() -> void:
	_restore_time_scale()


func _on_hit_stop_requested(duration: float, time_scale: float) -> void:
	if not hit_stop_enabled or duration <= 0.0 or not is_inside_tree():
		return
	if _hit_stop_until_usec == 0:
		_previous_time_scale = Engine.time_scale
	_hit_stop_until_usec = maxi(_hit_stop_until_usec, Time.get_ticks_usec() + ceili(duration * 1_000_000.0))
	Engine.time_scale = minf(Engine.time_scale, maxf(time_scale, 0.01))


func is_hit_stop_active() -> bool:
	return _hit_stop_until_usec > 0


func _restore_time_scale() -> void:
	if _hit_stop_until_usec > 0:
		Engine.time_scale = _previous_time_scale
		_hit_stop_until_usec = 0
