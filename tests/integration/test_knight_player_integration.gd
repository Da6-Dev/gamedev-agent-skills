class_name TestKnightPlayerIntegration
extends HeadlessTestSuite
## Integration tests running KnightPlayer inside the real arena scene over physics frames.

const TEST_SCENE_PATH: String = "res://scenes/test/knight_locomotion_test.tscn"
const DT: float = 1.0 / 60.0

var _tree: SceneTree


func _init(p_tree: SceneTree) -> void:
	_tree = p_tree


func run_all() -> void:
	var tests: Array[String] = [
		"test_all_project_scenes_and_resources_load",
		"test_post_import_glb_loops_and_materials",
		"test_event_bus_and_decoupled_hud",
		"test_idle_walk_run_and_directional_speeds",
		"test_crouch_toggle_and_sprint_standup",
		"test_sprint_only_jump_and_landing",
		"test_draw_sheathe_armed_combat_and_combo",
		"test_dodge_buffer_and_roll_attack",
		"test_hit_react_interrupts_actions",
		"test_real_melee_hit_on_training_dummy",
		"test_dummy_counter_swing_and_dodge_iframes",
		"test_soulslike_lock_on_and_hit_stop",
		"test_attack_hitbox_sync_and_combo_hits",
		"test_modular_equipment_and_unarmored_base",
		"test_crypt_spider_gait_attacks_and_death",
		"test_audio_vfx_heal_bonfire_and_death_respawn",
	]
	for t: String in tests:
		if await call(t) != true:
			record_error(t)


func _spawn_arena() -> Dictionary:
	var packed: PackedScene = load(TEST_SCENE_PATH) as PackedScene
	var arena: Node3D = packed.instantiate() as Node3D
	_tree.root.add_child(arena)
	await _step_physics(6)
	var player: KnightPlayer = arena.get_node("KnightPlayer") as KnightPlayer
	return {"arena": arena, "player": player}


func _cleanup_arena(arena: Node) -> void:
	if is_instance_valid(arena):
		arena.queue_free()
	await _tree.process_frame
	await _tree.process_frame


func _step_physics(frames: int) -> void:
	for _i: int in frames:
		await _tree.physics_frame


func _step_seconds(seconds: float) -> void:
	var frames: int = maxi(1, int(ceilf(seconds / DT)))
	await _step_physics(frames)


func test_all_project_scenes_and_resources_load() -> bool:
	var paths: Array[String] = [
		"res://resources/characters/knight_default_stats.tres",
		"res://resources/equipment/knight_helmet.tres",
		"res://resources/equipment/knight_chest.tres",
		"res://resources/equipment/dark_steel_chest.tres",
		"res://resources/equipment/knight_arms.tres",
		"res://resources/equipment/knight_legs.tres",
		"res://resources/equipment/crimson_cape.tres",
		"res://resources/equipment/royal_cape.tres",
		"res://assets/characters/knight/knight_anim_tree.tres",
		"res://scenes/characters/knight.tscn",
		"res://scenes/characters/knight_player.tscn",
		"res://scenes/characters/knight_showcase.tscn",
		"res://scenes/enemies/training_dummy.tscn",
		"res://scenes/enemies/crypt_spider.tscn",
		"res://scenes/enemies/venom_projectile.tscn",
		"res://scenes/world/rest_bonfire.tscn",
		"res://assets/enemies/spider/spider.glb",
		"res://assets/enemies/spider/materials/spider_material.tres",
		"res://scenes/test/knight_locomotion_test.tscn",
	]
	for p: String in paths:
		var res: Resource = load(p)
		assert_not_null(res, "resource loads: " + p)
	return true


func test_post_import_glb_loops_and_materials() -> bool:
	var knight_scene: PackedScene = load("res://assets/characters/knight/knight.glb") as PackedScene
	assert_not_null(knight_scene, "knight.glb loads after post-import")
	var knight_inst: Node = knight_scene.instantiate()
	var anim_player: AnimationPlayer = knight_inst.get_node("AnimationPlayer") as AnimationPlayer
	assert_not_null(anim_player, "knight.glb has AnimationPlayer")
	assert_eq(anim_player.get_animation(&"Idle").loop_mode, Animation.LOOP_LINEAR, "Idle loops linearly")
	assert_eq(anim_player.get_animation(&"Fall").loop_mode, Animation.LOOP_LINEAR, "Fall loops linearly")
	assert_eq(anim_player.get_animation(&"Walk_Forward").loop_mode, Animation.LOOP_LINEAR, "Walk_Forward loops linearly")
	assert_eq(anim_player.get_animation(&"Run_Forward").loop_mode, Animation.LOOP_LINEAR, "Run_Forward loops linearly")
	assert_eq(anim_player.get_animation(&"Mace_Run_Attack").loop_mode, Animation.LOOP_NONE, "Mace_Run_Attack is one-shot")
	assert_eq(anim_player.get_animation(&"Dodge_Right").loop_mode, Animation.LOOP_NONE, "Dodge_Right is one-shot")
	assert_eq(anim_player.get_animation(&"Draw_Mace").loop_mode, Animation.LOOP_NONE, "Draw_Mace is one-shot")
	assert_eq(anim_player.get_animation(&"Heal_Drink").loop_mode, Animation.LOOP_NONE, "Heal_Drink is one-shot")
	assert_eq(anim_player.get_animation(&"Death").loop_mode, Animation.LOOP_NONE, "Death is one-shot")

	var sm_base_torso: MeshInstance3D = knight_inst.get_node("ARM_Knight/Skeleton3D/SM_BaseTorso") as MeshInstance3D
	var sm_armor_head: MeshInstance3D = knight_inst.get_node("ARM_Knight/Skeleton3D/SM_Armor_Head") as MeshInstance3D
	var sm_cape: MeshInstance3D = knight_inst.get_node("ARM_Knight/Skeleton3D/SM_Cape") as MeshInstance3D
	var expected_knight_mat: Material = load("res://assets/characters/knight/materials/knight_material.tres") as Material
	var expected_base_mat: Material = load("res://assets/characters/knight/materials/base_cloth_material.tres") as Material
	var expected_cape_mat: Material = load("res://assets/characters/knight/materials/cape_material.tres") as Material
	assert_eq(sm_armor_head.mesh.surface_get_material(0), expected_knight_mat, "SM_Armor_Head uses external knight_material.tres")
	assert_eq(sm_base_torso.mesh.surface_get_material(0), expected_base_mat, "SM_BaseTorso uses external base_cloth_material.tres")
	assert_eq(sm_cape.mesh.surface_get_material(0), expected_cape_mat, "SM_Cape uses external cape_material.tres")
	knight_inst.free()
	return true


func test_event_bus_and_decoupled_hud() -> bool:
	var bus: GameEventBus = _tree.root.get_node_or_null("EventBus") as GameEventBus
	assert_not_null(bus, "EventBus autoload registered at /root/EventBus")

	var spawned_players: Array[KnightPlayer] = []
	var equip_events: Array[bool] = []
	bus.player_spawned.connect(func(p: KnightPlayer) -> void: spawned_players.append(p))
	bus.player_mace_equipped_changed.connect(func(eq: bool) -> void: equip_events.append(eq))

	var state_events: int = 0
	var state_cb := func(_s: StringName, _b: Vector2, _sp: float, _w: String) -> void: state_events += 1
	bus.player_state_updated.connect(state_cb)

	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]
	var hud: LocomotionHUD = arena.get_node("LocomotionHUD") as LocomotionHUD

	assert_eq(spawned_players.size(), 1, "EventBus emitted player_spawned")
	assert_not_null(hud, "LocomotionHUD present in arena")
	assert_false(hud.debug_visible, "HUD starts clean with debug panel collapsed")
	assert_false(hud.controls_label.visible, "controls debug text hidden by default")
	assert_false(hud.status_label.visible, "status debug text hidden by default")

	# Settled Idle should not spam player_state_updated every frame
	await _step_seconds(0.25)
	var events_after_settle: int = state_events
	await _step_seconds(0.35)
	assert_eq(state_events, events_after_settle, "stationary Knight emits zero redundant player_state_updated signals")

	# Toggle debug HUD ON via F3 key event
	var f3_event := InputEventKey.new()
	f3_event.keycode = KEY_F3
	f3_event.physical_keycode = KEY_F3
	f3_event.pressed = true
	hud._unhandled_input(f3_event)
	assert_true(hud.debug_visible, "F3 toggles debug HUD visible")
	assert_true(hud.controls_label.visible, "controls debug text visible after F3")
	assert_true(hud.status_label.visible, "status debug text visible after F3")

	player.set_simulated_input(Vector2(0.0, 1.0), true)
	await _step_seconds(0.35)
	assert_true(hud.status_label.text.contains("Run"), "HUD updates to Run purely via EventBus")

	player.trigger_draw_mace()
	await _step_seconds(0.45)
	assert_eq(equip_events, [true], "EventBus emitted player_mace_equipped_changed(true)")
	assert_true(hud.status_label.text.contains("Sacando..."), "HUD shows Sacando... mid-draw via EventBus")
	await _step_seconds(0.50)
	assert_true(hud.status_label.text.contains("Na mão"), "HUD reflects Na mão after draw via EventBus")

	# Second F3 toggles debug HUD OFF again cleanly
	hud._unhandled_input(f3_event)
	assert_false(hud.debug_visible, "second F3 hides debug HUD cleanly")

	# Smooth stamina tween: right after heavy stamina spend, stamina bar tweens toward lower value
	player.clear_simulated_input()
	await _step_seconds(0.15)
	var stam_before: float = hud.stamina_bar.value
	player.trigger_heavy_attack()
	await _step_seconds(0.10)
	assert_lt(hud.stamina_bar.value, stam_before, "HUD stamina bar smoothly animates downward via EventBus")

	if bus.player_state_updated.is_connected(state_cb):
		bus.player_state_updated.disconnect(state_cb)
	await _cleanup_arena(arena)
	return true


func test_idle_walk_run_and_directional_speeds() -> bool:
	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]

	assert_not_null(player, "KnightPlayer instantiated")
	assert_not_null(player.config, "KnightPlayer config wired")
	assert_eq(player.get_locomotion_state(), &"Idle", "starts in Idle")

	# Walk forward
	player.set_simulated_input(Vector2(0.0, 1.0), false)
	await _step_seconds(0.45)
	var walk_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	assert_approx(walk_spd, player.config.walk_speed, 0.25, "forward walk speed")
	assert_eq(player.get_locomotion_state(), &"Walk", "anim state is Walk")

	# Sprint forward
	player.set_simulated_input(Vector2(0.0, 1.0), true)
	await _step_seconds(0.50)
	var run_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	assert_approx(run_spd, player.config.run_speed, 0.25, "forward run speed")
	assert_eq(player.get_locomotion_state(), &"Run", "anim state is Run")

	# Backward movement while holding sprint must NOT sprint (Dark Souls rule)
	player.set_simulated_input(Vector2(0.0, -1.0), true)
	await _step_seconds(0.50)
	var back_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	assert_lt(back_spd, player.config.walk_speed, "backward slows below walk_speed")
	assert_eq(player.get_locomotion_state(), &"Walk", "backward uses Walk blend")

	player.clear_simulated_input()
	await _cleanup_arena(arena)
	return true


func test_crouch_toggle_and_sprint_standup() -> bool:
	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]

	var crouch_events: Array[bool] = []
	player.crouch_changed.connect(func(c: bool) -> void: crouch_events.append(c))

	player.set_crouching(true)
	await _step_seconds(0.45)
	assert_true(player.is_crouching(), "crouch enabled")
	assert_true(
		player.get_locomotion_state() in [&"Crouch_Down", &"Crouch_Idle"],
		"anim enters Crouch_Down/Crouch_Idle"
	)

	var capsule: CapsuleShape3D = player.collision_shape.shape as CapsuleShape3D
	assert_lt(capsule.height, player.config.stand_capsule_height - 0.30, "capsule height shrunk for crouch")

	# Crouch walk speed
	player.set_simulated_input(Vector2(0.0, 1.0), false)
	await _step_seconds(0.40)
	var crouch_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	assert_approx(crouch_spd, player.config.crouch_walk_speed, 0.25, "crouch walk speed")
	assert_eq(player.get_locomotion_state(), &"Crouch_Walk", "anim state is Crouch_Walk")

	# Sprinting stands up automatically
	player.set_simulated_input(Vector2(0.0, 1.0), true)
	await _step_seconds(0.30)
	assert_false(player.is_crouching(), "sprint stands up from crouch")
	assert_eq(crouch_events, [true, false], "crouch_changed emitted true then false")

	await _cleanup_arena(arena)
	return true


func test_sprint_only_jump_and_landing() -> bool:
	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]

	# Standing still jump must be rejected
	player.trigger_jump()
	await _step_physics(5)
	assert_false(player.is_airborne(), "standing jump rejected (sprint-only)")

	# Sprinting jump launches airborne and lands cleanly
	var jump_count: Array[int] = [0]
	var land_count: Array[int] = [0]
	player.jumped.connect(func() -> void: jump_count[0] += 1)
	player.landed.connect(func(_heavy: bool) -> void: land_count[0] += 1)

	player.set_simulated_input(Vector2(0.0, 1.0), true)
	await _step_seconds(0.35)
	player.trigger_jump()
	await _step_physics(4)
	assert_true(player.is_airborne(), "sprinting jump launches Knight airborne")
	assert_eq(jump_count[0], 1, "jumped signal emitted")

	# Wait for arc to land
	await _step_seconds(1.10)
	assert_false(player.is_airborne(), "Knight landed back on floor")
	assert_eq(land_count[0], 1, "landed signal emitted")

	await _cleanup_arena(arena)
	return true


func test_draw_sheathe_armed_combat_and_combo() -> bool:
	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]

	# Cannot attack while unarmed
	player.trigger_attack()
	assert_false(player.is_attacking(), "unarmed attack blocked")

	# Draw mace
	player.trigger_draw_mace()
	assert_true(player.is_drawing_mace(), "drawing mace active")
	assert_eq(player.get_current_anim_state(), &"Draw_Mace", "HUD state shows Draw_Mace")
	await _step_seconds(0.40)
	assert_true(player.is_mace_equipped(), "mace equipped past grab time")
	assert_true(player.held_mace.visible, "held mace mesh visible")
	assert_false(player.belt_mace.visible, "belt mace mesh hidden")

	# Finish draw, then run combo 1 -> 2 -> 3
	await _step_seconds(0.55)
	assert_false(player.is_drawing_mace(), "draw finished")
	assert_eq(player.get_locomotion_state(), &"Idle_Mace_Combat", "armed idle state")

	player.trigger_attack()
	assert_eq(player.get_attack_step(), 1, "combo step 1 started")
	await _step_seconds(0.20)
	player.trigger_attack() # queues step 2
	await _step_seconds(0.35)
	assert_eq(player.get_attack_step(), 2, "combo chained to step 2")
	await _step_seconds(0.20)
	player.trigger_attack() # queues step 3
	await _step_seconds(0.40)
	assert_eq(player.get_attack_step(), 3, "combo chained to step 3")

	# Let step 3 finish, test heavy attack
	await _step_seconds(1.10)
	assert_false(player.is_attacking(), "combo ended cleanly")
	player.trigger_heavy_attack()
	assert_eq(player.get_attack_step(), 4, "heavy attack step 4 started")

	# Finish heavy, test sheathe
	await _step_seconds(1.50)
	player.sheathe_mace()
	assert_true(player.is_sheathing_mace(), "sheathing mace active")
	await _step_seconds(0.90)
	assert_false(player.is_mace_equipped(), "mace back on belt")
	assert_true(player.belt_mace.visible, "belt mace visible after sheathe")
	assert_false(player.held_mace.visible, "held mace hidden after sheathe")

	await _cleanup_arena(arena)
	return true


func test_dodge_buffer_and_roll_attack() -> bool:
	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]

	# Equip mace first
	player.trigger_draw_mace()
	await _step_seconds(0.95)
	assert_true(player.is_mace_equipped(), "mace equipped for dodge test")

	# Dodge Right and buffer another Dodge Left near the end (0.05s left + 0.14s cooldown = 0.19s < 0.22s buffer)
	player.trigger_dodge_dir(Vector2(1.0, 0.0))
	assert_true(player.is_dodging(), "first dodge active")
	await _step_seconds(0.73)
	player.trigger_dodge_dir(Vector2(-1.0, 0.0))
	await _step_seconds(0.25) # past remaining 0.05s + 0.14s cooldown -> buffered dodge fires
	assert_true(player.is_dodging(), "buffered dodge fired after cooldown")
	assert_eq(player.get_locomotion_state(), &"Mace_Dodge_Left", "buffered dodge plays Mace_Dodge_Left")

	# Queue roll attack mid-dodge
	player.trigger_attack()
	await _step_seconds(0.85)
	assert_false(player.is_dodging(), "second dodge ended")
	assert_eq(player.get_attack_step(), 6, "queued roll attack (step 6) fired after dodge")

	await _cleanup_arena(arena)
	return true


func test_hit_react_interrupts_actions() -> bool:
	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]

	player.trigger_draw_mace()
	await _step_seconds(0.95)
	player.set_crouching(true)
	await _step_physics(3)
	player.trigger_attack()
	assert_true(player.is_attacking(), "attacking before hit")

	var hit_armed: Array[bool] = []
	player.hit_reacted.connect(func(armed: bool) -> void: hit_armed.append(armed))
	player.trigger_hit_react(Vector3(0.0, 0.0, 1.0))

	assert_true(player.is_hit_reacting(), "hit react active")
	assert_false(player.is_attacking(), "attack cancelled by hit react")
	assert_false(player.is_crouching(), "crouch cancelled by hit react")
	assert_eq(hit_armed, [true], "hit_reacted emitted armed=true")

	await _step_physics(4)
	assert_gt(player.velocity.z, 0.5, "knockback pushes Knight along +Z")

	await _step_seconds(0.75)
	assert_false(player.is_hit_reacting(), "hit react finishes cleanly")

	await _cleanup_arena(arena)
	return true


func test_real_melee_hit_on_training_dummy() -> bool:
	var bus: GameEventBus = _tree.root.get_node_or_null("EventBus") as GameEventBus
	var hit_stops: Array[float] = []
	var hit_cb := func(dur: float, _ts: float) -> void: hit_stops.append(dur)
	if bus:
		bus.hit_stop_requested.connect(hit_cb)

	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]
	var dummy: TrainingDummy = arena.get_node("TrainingDummy") as TrainingDummy
	var hud: LocomotionHUD = arena.get_node("LocomotionHUD") as LocomotionHUD
	assert_not_null(dummy, "TrainingDummy spawned in arena")
	assert_approx(dummy.get_health(), 100.0, 0.001, "dummy starts at 100 HP")

	# Draw mace and walk up to the dummy (at z = -4.5)
	player.trigger_draw_mace()
	await _step_seconds(0.95)
	player.set_simulated_input(Vector2(0.0, 1.0), false)
	for _i: int in 180:
		await _tree.physics_frame
		if player.global_position.distance_to(dummy.global_position) <= 1.35:
			break
	player.clear_simulated_input()
	await _step_physics(4)

	var stamina_before: float = player.get_stamina()
	var dummy_z_before: float = dummy.global_position.z
	player.trigger_attack()
	await _step_seconds(0.50)

	assert_lt(player.get_stamina(), stamina_before, "attack consumes stamina")
	assert_lt(hud.stamina_bar.value, stamina_before, "HUD stamina bar reflects consumption")
	assert_lt(dummy.get_health(), 100.0, "mace hitbox damages TrainingDummy")
	assert_lt(dummy.global_position.z, dummy_z_before, "knockback pushes TrainingDummy away")
	assert_gt(float(hit_stops.size()), 0.0, "hit_stop_requested emitted on mace hit")

	if bus and bus.hit_stop_requested.is_connected(hit_cb):
		bus.hit_stop_requested.disconnect(hit_cb)
	await _cleanup_arena(arena)
	return true


func test_dummy_counter_swing_and_dodge_iframes() -> bool:
	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]
	var dummy: TrainingDummy = arena.get_node("TrainingDummy") as TrainingDummy
	var hud: LocomotionHUD = arena.get_node("LocomotionHUD") as LocomotionHUD

	# Move player directly next to dummy so CounterHitbox (r=1.15) overlaps PlayerHurtbox
	player.global_position = dummy.global_position + Vector3(0.0, 0.0, 0.8)
	player.reset_physics_interpolation()
	await _step_physics(4)

	var hp_start: float = player.get_health()
	dummy.trigger_counter_swing(20.0, 3.0, 0.25)
	await _step_seconds(0.10)
	assert_approx(player.get_health(), hp_start - 20.0, 0.001, "enemy hitbox deals 20 damage to Knight")
	assert_true(player.is_hit_reacting(), "Knight enters hit react on enemy hit")
	await _step_seconds(0.75)
	assert_lt(hud.health_bar.value, hp_start, "HUD health bar updated via EventBus")

	# Reposition and test dodge i-frames block damage completely
	player.global_position = dummy.global_position + Vector3(0.0, 0.0, 0.8)
	player.reset_physics_interpolation()
	await _step_physics(3)

	var hp_before_dodge: float = player.get_health()
	player.trigger_dodge_dir(Vector2(1.0, 0.0))
	assert_true(player.is_dodging(), "Knight dodging")
	dummy.trigger_counter_swing(20.0, 3.0, 0.25)
	await _step_seconds(0.20)
	assert_approx(player.get_health(), hp_before_dodge, 0.001, "dodge i-frames block incoming enemy damage")
	assert_false(player.is_hit_reacting(), "Knight does not flinch during dodge i-frames")

	await _cleanup_arena(arena)
	return true


func test_soulslike_lock_on_and_hit_stop() -> bool:
	var bus: GameEventBus = _tree.root.get_node_or_null("EventBus") as GameEventBus
	var lock_events: Array[Node3D] = []
	var lock_cb := func(t: Node3D) -> void: lock_events.append(t)
	if bus:
		bus.lock_on_target_changed.connect(lock_cb)

	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]
	var dummy: TrainingDummy = arena.get_node("TrainingDummy") as TrainingDummy
	var cam: ThirdPersonCamera = player.camera_pivot
	var hud: LocomotionHUD = arena.get_node("LocomotionHUD") as LocomotionHUD

	# Toggle lock-on while facing dummy
	cam.toggle_lock_on()
	await _tree.process_frame
	assert_true(cam.is_locked_on(), "camera locks onto TrainingDummy")
	assert_eq(cam.get_lock_on_target(), dummy, "locked target is TrainingDummy")
	assert_eq(lock_events.size(), 1, "EventBus emitted lock_on_target_changed")
	assert_true(hud.lock_on_reticle.visible, "HUD lock-on reticle visible")

	# Strafe right while locked on -> yaw turns to keep Knight facing dummy
	var yaw_before: float = cam.yaw
	player.set_simulated_input(Vector2(1.0, 0.0), false)
	await _step_seconds(0.45)
	player.clear_simulated_input()
	assert_gt(absf(cam.yaw - yaw_before), 0.05, "locked camera orbits smoothly while strafing")

	# Test Hit-Stop activates and restores Engine.time_scale cleanly
	assert_approx(Engine.time_scale, 1.0, 0.001, "Engine.time_scale starts at 1.0")
	bus.hit_stop_requested.emit(0.05, 0.10)
	assert_true(bus.is_hit_stop_active(), "hit-stop active immediately after request")
	assert_lt(Engine.time_scale, 0.5, "Engine.time_scale slowed during hit-stop")
	await _step_seconds(0.12)
	assert_approx(Engine.time_scale, 1.0, 0.001, "Engine.time_scale restored to 1.0 after hit-stop")

	# Toggle lock-on off
	cam.toggle_lock_on()
	await _tree.process_frame
	assert_false(cam.is_locked_on(), "toggle_lock_on unlocks")
	assert_false(hud.lock_on_reticle.visible, "HUD lock-on reticle hidden after unlock")

	if bus and bus.lock_on_target_changed.is_connected(lock_cb):
		bus.lock_on_target_changed.disconnect(lock_cb)
	await _cleanup_arena(arena)
	return true


func test_attack_hitbox_sync_and_combo_hits() -> bool:
	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]
	var dummy: TrainingDummy = arena.get_node("TrainingDummy") as TrainingDummy

	player.trigger_draw_mace()
	await _step_seconds(0.95)
	player.global_position = dummy.global_position + Vector3(0.0, 0.0, 1.30)
	player.reset_physics_interpolation()
	await _step_physics(4)

	# 1. Heavy Attack: wind-up (0.40s) must NOT hit yet; strike (0.75s) MUST hit well before 1.40s end
	player.trigger_heavy_attack()
	await _step_seconds(0.40)
	assert_approx(dummy.get_health(), 100.0, 0.001, "heavy attack does not hit prematurely during windup")
	await _step_seconds(0.40) # 0.80s total -> u ~ 0.57 (well before 1.40s end)
	assert_approx(dummy.get_health(), 48.0, 0.001, "heavy attack hits cleanly mid-swing (52 dmg)")

	# Wait for heavy recovery, reset dummy & reposition
	await _step_seconds(0.85)
	dummy.health_comp.reset()
	player.global_position = dummy.global_position + Vector3(0.0, 0.0, 1.30)
	player.reset_physics_interpolation()
	await _step_physics(4)

	# 2. Full 3-hit light combo 1 -> 2 -> 3: verify no premature windup hit, then all 3 hits land cleanly (25 + 26 + 36 = 87 dmg -> 13 HP left)
	player.trigger_attack()
	await _step_seconds(0.24)
	assert_approx(dummy.get_health(), 100.0, 0.001, "combo step 1 does NOT hit prematurely while mace is behind back (0.24s)")
	await _step_seconds(0.16) # ~0.40s elapsed -> inside Mace_Attack_1 front swing arc
	assert_approx(dummy.get_health(), 75.0, 0.001, "combo step 1 hits cleanly when mace reaches front strike arc")
	player.trigger_attack() # queue step 2
	await _step_seconds(0.55)
	assert_approx(dummy.get_health(), 49.0, 0.001, "combo step 2 hits cleanly mid-swing")
	player.global_position = dummy.global_position + Vector3(0.0, 0.0, 1.25)
	player.reset_physics_interpolation()
	player.trigger_attack() # queue step 3
	await _step_seconds(0.75)
	assert_approx(dummy.get_health(), 13.0, 0.001, "combo step 3 hits cleanly mid-swing")

	# 3. Verify phantom air swing out of reach (2.35m initial center-to-center -> beyond lunge+mace reach) does NOT damage dummy
	await _step_seconds(0.70)
	dummy.health_comp.reset()
	player.global_position = dummy.global_position + Vector3(0.0, 0.0, 2.35)
	player.reset_physics_interpolation()
	await _step_physics(4)
	player.trigger_attack()
	await _step_seconds(0.45)
	assert_approx(dummy.get_health(), 100.0, 0.001, "out-of-reach swing does not phantom hit dummy")

	await _cleanup_arena(arena)
	return true


func test_modular_equipment_and_unarmored_base() -> bool:
	var bus: GameEventBus = _tree.root.get_node_or_null("EventBus") as GameEventBus
	var eq_events: Array[String] = []
	var eq_cb := func(summary: String) -> void: eq_events.append(summary)
	if bus:
		bus.player_equipment_changed.connect(eq_cb)

	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]
	var hud: LocomotionHUD = arena.get_node("LocomotionHUD") as LocomotionHUD
	var skel: Skeleton3D = player.get_node("Knight/ARM_Knight/Skeleton3D") as Skeleton3D
	var cape_spring: SpringBoneSimulator3D = skel.get_node("CapeSpring") as SpringBoneSimulator3D
	var sm_base_head: MeshInstance3D = skel.get_node("SM_BaseHead") as MeshInstance3D
	var sm_base_torso: MeshInstance3D = skel.get_node("SM_BaseTorso") as MeshInstance3D
	var sm_base_arms: MeshInstance3D = skel.get_node("SM_BaseArms") as MeshInstance3D
	var sm_base_legs: MeshInstance3D = skel.get_node("SM_BaseLegs") as MeshInstance3D
	var sm_armor_head: MeshInstance3D = skel.get_node("SM_Armor_Head") as MeshInstance3D
	var sm_armor_chest: MeshInstance3D = skel.get_node("SM_Armor_Chest") as MeshInstance3D
	var sm_cape: MeshInstance3D = skel.get_node("SM_Cape") as MeshInstance3D

	# 1. Spawns unarmored in basic clothes cleanly, CapeSpring off
	assert_not_null(player.equipment, "EquipmentComponent wired on KnightPlayer")
	assert_eq(player.equipment.get_equipped_count(), 0, "KnightPlayer spawns unarmored")
	assert_true(sm_base_head.visible and sm_base_torso.visible and sm_base_arms.visible and sm_base_legs.visible, "base clothes visible at spawn")
	assert_false(sm_armor_head.visible or sm_armor_chest.visible or sm_cape.visible, "armor and cape hidden at spawn")
	assert_false(cape_spring.active, "CapeSpring inactive without cape")

	# 2. Hotkey [6] equips Full Knight Set + Crimson Cape; hides covered base parts; enables CapeSpring
	var k6 := InputEventKey.new()
	k6.physical_keycode = KEY_6
	k6.pressed = true
	player._unhandled_input(k6)
	assert_eq(player.equipment.get_equipped_count(), 5, "hotkey 6 equips full 5-slot armor + cape set")
	assert_true(sm_armor_head.visible and sm_armor_chest.visible and sm_cape.visible, "armor + cape meshes shown")
	assert_false(sm_base_head.visible or sm_base_arms.visible or sm_base_legs.visible, "covered base meshes hidden (no clipping)")
	assert_true(sm_base_torso.visible, "base torso stays visible")
	assert_true(cape_spring.active, "CapeSpring active while cape equipped")
	assert_gt(float(eq_events.size()), 0.0, "EventBus emitted player_equipment_changed")

	# 3. F4 toggles customization HUD panel cleanly
	assert_false(hud.equip_label.visible, "HUD equipment bar hidden by default")
	var f4 := InputEventKey.new()
	f4.keycode = KEY_F4
	f4.physical_keycode = KEY_F4
	f4.pressed = true
	hud._unhandled_input(f4)
	assert_true(hud.equip_label.visible, "F4 reveals customization bar")
	assert_true(hud.equip_label.text.contains("Capa Carmesim"), "HUD shows equipped gear via EventBus")

	# 4. Hotkey [5] cycles Crimson Cape -> Royal Cape -> None; [6] again returns to basic clothes
	var k5 := InputEventKey.new()
	k5.physical_keycode = KEY_5
	k5.pressed = true
	player._unhandled_input(k5)
	assert_true(hud.equip_label.text.contains("Capa Azul Real"), "hotkey 5 cycles cape variant")
	player._unhandled_input(k6)
	assert_eq(player.equipment.get_equipped_count(), 0, "second hotkey 6 returns to unarmored basic clothes")
	assert_false(cape_spring.active, "CapeSpring disabled again")
	assert_true(sm_base_head.visible and sm_base_arms.visible and sm_base_legs.visible, "all base clothes restored")

	if bus and bus.player_equipment_changed.is_connected(eq_cb):
		bus.player_equipment_changed.disconnect(eq_cb)
	await _cleanup_arena(arena)
	return true


func test_crypt_spider_gait_attacks_and_death() -> bool:
	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]
	var spider: CryptSpider = arena.get_node_or_null("CryptSpider") as CryptSpider
	assert_not_null(spider, "CryptSpider placed in knight_locomotion_test arena")
	assert_true(spider.is_in_group("lock_on_targets"), "CryptSpider registered in lock_on_targets")
	assert_not_null(spider.gait, "CryptSpider has SpiderProceduralGait")
	assert_eq(spider.gait.get_leg_count(), 8, "CryptSpider has 8 IK legs bound")

	# Spawns outside initial 11.5m aggro radius so spawn-area tests remain undisturbed
	assert_true(
		spider.get_state() == CryptSpider.State.IDLE or spider.get_state() == CryptSpider.State.PATROL,
		"CryptSpider stays idle/patrolling until Knight approaches"
	)

	# Move Knight within aggro range (~5.5m from spider) -> engages & steps with procedural IK
	player.global_position = spider.global_position + Vector3(0.0, 0.0, 5.5)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _step_seconds(0.45)
	assert_true(
		spider.get_state() == CryptSpider.State.APPROACH or spider.get_state() == CryptSpider.State.STRAFE_SKITTER,
		"CryptSpider engages Knight when in range"
	)
	assert_gt(spider.gait.ik_weight, 0.85, "Procedural gait active during approach/strafe")

	# 1. Ranged Venom Spit telegraph -> projectile spawn
	var hp_before_spit: float = player.get_health()
	spider.global_position = player.global_position + Vector3(0.0, 0.0, -5.8)
	spider.reset_physics_interpolation()
	spider.look_at(player.global_position, Vector3.UP)
	spider.trigger_venom_spit()
	assert_eq(spider.get_state(), CryptSpider.State.TELEGRAPH_SPIT, "state enters TELEGRAPH_SPIT")
	await _step_seconds(0.68)
	var found_venom: bool = false
	for child: Node in arena.get_children():
		if child is VenomProjectile:
			found_venom = true
			break
	assert_true(found_venom or player.get_health() < hp_before_spit, "VenomSpit launches projectile toward Knight")

	# 2. Melee Telegraph Bite -> Lunge Bite damages Knight
	for child: Node in arena.get_children():
		if child is VenomProjectile:
			child.queue_free()
	await _step_physics(2)
	var hp_before_bite: float = player.get_health()
	spider.global_position = player.global_position + Vector3(0.0, 0.0, -1.55)
	spider.reset_physics_interpolation()
	spider.look_at(player.global_position, Vector3.UP)
	spider.trigger_telegraph_bite()
	assert_eq(spider.get_state(), CryptSpider.State.TELEGRAPH_BITE, "state enters TELEGRAPH_BITE")
	await _step_seconds(0.45)
	assert_eq(spider.get_state(), CryptSpider.State.LUNGE_BITE, "TELEGRAPH_BITE transitions into LUNGE_BITE")
	await _step_seconds(0.28)
	assert_lt(player.get_health(), hp_before_bite, "Lunge_Bite damages Knight when not dodging")

	# 3. Lock-on + Knight melee strike triggers Hit_React and then fatal Death
	# Move Knight safely out of spider spit/bite follow-ups while recovering + drawing mace
	player.global_position = spider.global_position + Vector3(0.0, 0.0, 14.0)
	player.reset_physics_interpolation()
	await _step_seconds(0.85)
	assert_false(player.is_hit_reacting(), "Knight finished hit_react before counter-attack")
	player.trigger_draw_mace()
	await _step_seconds(0.95)
	assert_true(player.is_mace_equipped(), "Knight drew mace before attacking spider")
	for child: Node in arena.get_children():
		if child is VenomProjectile:
			child.queue_free()
	spider.velocity = Vector3.ZERO
	spider.global_position = Vector3(12.5, 0.0, -14.5)
	spider.reset_physics_interpolation()
	player.global_position = spider.global_position + Vector3(0.0, 0.0, 1.25)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.rotation.y = 0.0
	var cam: ThirdPersonCamera = player.camera_pivot
	cam.yaw = 0.0
	await _step_physics(4)
	cam.toggle_lock_on()
	assert_true(cam.is_locked_on(), "Camera locks onto nearby CryptSpider")
	assert_eq(cam.get_lock_on_target(), spider, "Lock-on chooses closest CryptSpider")

	var spider_hp_before: float = spider.get_health()
	player.trigger_attack()
	await _step_seconds(0.45)
	assert_lt(spider.get_health(), spider_hp_before, "Knight mace swing damages CryptSpider")
	assert_true(
		spider.get_state() == CryptSpider.State.HIT_REACT or spider.get_state() == CryptSpider.State.EVADE_HOP,
		"CryptSpider reacts to hit"
	)

	# Kill CryptSpider cleanly
	var defeated_flag: Array[bool] = [false]
	var defeated_cb := func() -> void: defeated_flag[0] = true
	spider.defeated.connect(defeated_cb)
	spider.hurtbox.receive_hit(999.0, Vector3.ZERO)
	await _step_seconds(0.25)
	assert_eq(spider.get_state(), CryptSpider.State.DEATH, "CryptSpider enters DEATH at 0 HP")
	assert_true(defeated_flag[0], "CryptSpider emits defeated signal")
	assert_false(spider.is_in_group("lock_on_targets"), "Dead CryptSpider leaves lock_on_targets")
	assert_false(spider.hurtbox.monitorable, "Dead CryptSpider disables hurtbox")

	if spider.defeated.is_connected(defeated_cb):
		spider.defeated.disconnect(defeated_cb)
	await _cleanup_arena(arena)
	return true


func test_audio_vfx_heal_bonfire_and_death_respawn() -> bool:
	var bus: GameEventBus = _tree.root.get_node_or_null("EventBus") as GameEventBus
	var audio_mgr: GameAudioManager = _tree.root.get_node_or_null("AudioManager") as GameAudioManager
	var vfx_mgr: GameVFXManager = _tree.root.get_node_or_null("VFXManager") as GameVFXManager
	assert_not_null(audio_mgr, "AudioManager autoload active")
	assert_not_null(vfx_mgr, "VFXManager autoload active")

	var sfx_events: Array[StringName] = []
	var vfx_events: Array[StringName] = []
	var sfx_cb := func(ev: StringName, _pos: Vector3) -> void: sfx_events.append(ev)
	var vfx_cb := func(ev: StringName, _pos: Vector3, _dir: Vector3) -> void: vfx_events.append(ev)
	bus.sfx_requested.connect(sfx_cb)
	bus.vfx_requested.connect(vfx_cb)

	var ctx: Dictionary = await _spawn_arena()
	var arena: Node3D = ctx["arena"]
	var player: KnightPlayer = ctx["player"]
	var hud: LocomotionHUD = arena.get_node("LocomotionHUD") as LocomotionHUD
	var dummy: TrainingDummy = arena.get_node("TrainingDummy") as TrainingDummy
	var spider: CryptSpider = arena.get_node("CryptSpider") as CryptSpider
	var bonfire: RestBonfire = arena.get_node_or_null("RestBonfire") as RestBonfire
	assert_not_null(bonfire, "RestBonfire checkpoint placed in courtyard")

	# 1. Estus Heal Flask (cannot heal at full HP; heals after damage + slows walk + updates HUD & FX)
	assert_false(player.trigger_heal(), "heal rejected when already at full HP")
	player.health_comp.take_damage(60.0, Vector3.ZERO)
	await _step_seconds(0.70) # finish Hit_React
	var hp_before_heal: float = player.get_health()
	assert_true(player.trigger_heal(), "Estus heal starts after damage")
	assert_true(player.is_healing(), "Knight is_healing() true while drinking")
	assert_true(player.healing_flask.visible, "HealingFlask mesh visible in LeftHandSocket")
	assert_eq(player.get_current_anim_state(), &"Heal_Drink", "HUD/anim state reports Heal_Drink")

	# Can walk slowly while drinking (Dark Souls Estus mobility)
	player.set_simulated_input(Vector2(0.0, 1.0), true)
	await _step_seconds(0.48)
	var heal_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	assert_lt(heal_spd, player.config.walk_speed * 0.70, "healing slows walk speed cleanly")
	player.clear_simulated_input()

	assert_approx(player.get_health(), hp_before_heal + player.config.heal_amount, 0.5, "Estus restores 45 HP cleanly")
	assert_eq(player.get_heal_charges(), 2, "Estus charge decremented 3 -> 2")
	assert_eq(hud.estus_label.text, "[X] Frasco: 2/3", "HUD Estus counter updated")
	assert_true(sfx_events.has(&"knight_heal"), "knight_heal SFX emitted")
	assert_true(vfx_events.has(&"heal_burst"), "heal_burst VFX emitted")
	await _step_seconds(0.55)
	assert_false(player.is_healing(), "heal finishes after heal_duration")
	assert_false(player.healing_flask.visible, "HealingFlask hidden after drinking")

	# 2. Combat VFX & Audio (mace swing + trail + hit sparks on Dummy + dodge dust)
	player.trigger_dodge_dir(Vector2(1.0, 0.0))
	await _step_seconds(0.15)
	assert_true(sfx_events.has(&"knight_dodge"), "dodge SFX emitted")
	assert_true(vfx_events.has(&"foot_dust"), "dodge dust VFX emitted")
	await _step_seconds(0.70)

	player.trigger_draw_mace()
	await _step_seconds(0.95)
	player.global_position = dummy.global_position + Vector3(0.0, 0.0, 1.30)
	player.reset_physics_interpolation()
	await _step_physics(4)
	player.trigger_attack()
	await _step_seconds(0.45)
	assert_true(sfx_events.has(&"mace_swing"), "mace_swing SFX emitted")
	assert_true(sfx_events.has(&"mace_hit_armor"), "mace_hit_armor SFX emitted on TrainingDummy")
	assert_true(vfx_events.has(&"hit_sparks"), "hit_sparks VFX emitted on TrainingDummy")

	# 3. RestBonfire Checkpoint: rest restores HP/Estus AND respawns dead enemies
	spider.hurtbox.receive_hit(999.0, Vector3.ZERO)
	await _step_seconds(0.15)
	assert_eq(spider.get_state(), CryptSpider.State.DEATH, "CryptSpider killed before bonfire rest")

	player.global_position = bonfire.global_position + Vector3(1.1, 0.0, 0.6)
	player.reset_physics_interpolation()
	await _step_physics(5)
	assert_true(bonfire.is_player_in_range(), "RestBonfire detects KnightPlayer in interact zone")
	assert_true(hud.interact_prompt.visible, "HUD shows bonfire interact prompt")

	bonfire.interact(player)
	await _step_physics(4)
	assert_approx(player.get_health(), player.get_max_health(), 0.01, "bonfire rest restores Knight HP to max")
	assert_eq(player.get_heal_charges(), 3, "bonfire rest refills Estus charges to 3/3")
	assert_eq(hud.estus_label.text, "[X] Frasco: 3/3", "HUD reflects refilled 3/3 Estus")
	assert_eq(spider.get_state(), CryptSpider.State.IDLE, "bonfire rest revives dead CryptSpider")
	assert_approx(spider.get_health(), 70.0, 0.01, "revived CryptSpider has full 70 HP")
	assert_true(spider.is_in_group("lock_on_targets"), "revived CryptSpider re-enters lock_on_targets")
	assert_true(sfx_events.has(&"checkpoint_rest"), "checkpoint_rest SFX emitted")
	assert_true(vfx_events.has(&"bonfire_kindled"), "bonfire_kindled VFX emitted")

	# 4. Player Death -> Death Overlay -> Respawn via HUD RespawnButton (EventBus decoupled)
	player.health_comp.take_damage(999.0, Vector3.BACK * 2.0)
	await _step_seconds(0.35)
	assert_true(player.is_dead(), "Knight enters dead state at 0 HP")
	assert_eq(player.get_locomotion_state(), &"Death", "AnimationTree transitions to Death state")
	assert_false(player.hurtbox.monitorable, "dead Knight disables hurtbox")
	assert_true(hud.death_overlay.visible, "HUD shows VOCE MORREU death overlay")
	assert_true(sfx_events.has(&"knight_death"), "knight_death SFX emitted")
	assert_false(player.trigger_heal(), "dead Knight cannot drink Estus")

	hud.respawn_button.pressed.emit()
	await _step_physics(4)
	assert_false(player.is_dead(), "Knight revived via HUD RespawnButton -> EventBus.respawn_requested")
	assert_approx(player.get_health(), player.get_max_health(), 0.01, "respawned Knight at full HP")
	assert_eq(player.get_heal_charges(), 3, "respawned Knight has full 3 Estus flasks")
	assert_false(hud.death_overlay.visible, "death overlay hidden after respawn")
	assert_true(player.get_locomotion_state() in [&"Idle", &"Idle_Mace_Combat"], "AnimationTree returns cleanly to Idle/Combat Idle on respawn")
	assert_lt(player.global_position.distance_to(bonfire.spawn_point.global_position), 0.35, "Knight respawns at bonfire SpawnPoint")

	if bus.sfx_requested.is_connected(sfx_cb):
		bus.sfx_requested.disconnect(sfx_cb)
	if bus.vfx_requested.is_connected(vfx_cb):
		bus.vfx_requested.disconnect(vfx_cb)
	await _cleanup_arena(arena)
	return true
