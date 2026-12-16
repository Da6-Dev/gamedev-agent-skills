class_name GameEventBus
extends Node
## Global typed signal hub (Autoload: EventBus) for decoupled communication
## between gameplay, HUD, audio, hit-stop/game-feel, and lock-on systems.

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
signal lock_on_target_changed(target: Node3D)
signal hit_stop_requested(duration: float, time_scale: float)
signal sfx_requested(event_name: StringName, world_pos: Vector3)
