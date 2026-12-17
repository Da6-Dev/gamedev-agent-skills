class_name TestKnightComponents
extends HeadlessTestSuite
## Unit tests for KnightStatsConfig and isolated Knight Node components.


func run_all() -> void:
	var tests: Array[String] = [
		"test_stats_config_defaults",
		"test_dodge_8_directions_armed_and_unarmed",
		"test_dodge_buffer_and_cooldown",
		"test_combat_combo_heavy_and_roll_attack",
		"test_weapon_draw_sheathe_and_interrupts",
		"test_health_and_stamina_components",
		"test_hurtbox_invincibility",
		"test_equipment_component_slots_stats_and_hiding",
		"test_spider_procedural_gait_and_venom",
		"test_audio_and_vfx_managers_synth_and_pools",
	]
	for t: String in tests:
		if call(t) != true:
			record_error(t)


func test_stats_config_defaults() -> bool:
	var cfg: KnightStatsConfig = load("res://resources/characters/knight_default_stats.tres") as KnightStatsConfig
	assert_not_null(cfg, "knight_default_stats.tres loads")
	assert_eq(cfg.attacks.size(), 6, "config has 6 attack steps")
	assert_approx(cfg.walk_speed, 2.15, 0.001, "walk_speed default")
	assert_approx(cfg.run_speed, 4.65, 0.001, "run_speed default")

	var step1: KnightAttackStepData = cfg.get_attack_step(1)
	var step4: KnightAttackStepData = cfg.get_attack_step(4)
	var step6: KnightAttackStepData = cfg.get_attack_step(6)
	assert_not_null(step1, "attack step 1 exists")
	assert_eq(step1.anim_state, &"Mace_Attack_1", "step 1 anim_state")
	assert_eq(step4.anim_state, &"Mace_Heavy_Attack", "step 4 anim_state")
	assert_eq(step6.anim_state, &"Mace_Roll_Attack", "step 6 anim_state")
	assert_true(step1.is_lunge_active(0.25), "step 1 lunge active mid-swing")
	assert_false(step1.is_lunge_active(0.05), "step 1 lunge inactive at start")
	assert_true(step1.can_dodge_cancel(0.50), "step 1 dodge-cancelable past 0.54u")
	assert_false(step1.is_hitbox_active(0.18), "step 1 hitbox inactive during backswing windup (0.18s)")
	assert_true(step1.is_hitbox_active(0.30), "step 1 hitbox active at visual mace contact peak (0.30s)")
	assert_eq(cfg.get_attack_step(99), null, "unknown attack step returns null")

	# Verify O(1) cache invalidation and in-place replacement handling
	var custom_cfg := KnightStatsConfig.create_default()
	custom_cfg.attacks[0] = KnightAttackStepData.create(77, &"Mace_Attack_1", 0.75, 0.56, 0.78, 0.54, 0.20, 0.46, 3.15)
	assert_eq(custom_cfg.get_attack_step(77).step_id, 77, "in-place attack replacement resolves cleanly")
	custom_cfg.invalidate_attack_cache()
	assert_eq(custom_cfg.get_attack_step(1), null, "replaced step 1 no longer cached after invalidate")
	return true


func test_dodge_8_directions_armed_and_unarmed() -> bool:
	var cfg := KnightStatsConfig.create_default()
	var dodge := KnightDodgeComponent.new()
	dodge.setup(cfg)

	var cases: Array[Array] = [
		[Vector2(0, 1), &"Dodge_Forward", &"Mace_Dodge_Forward"],
		[Vector2(1, 1), &"Dodge_ForwardRight", &"Mace_Dodge_ForwardRight"],
		[Vector2(1, 0), &"Dodge_Right", &"Mace_Dodge_Right"],
		[Vector2(1, -1), &"Dodge_BackwardRight", &"Mace_Dodge_BackwardRight"],
		[Vector2(0, -1), &"Dodge_Backward", &"Mace_Dodge_Backward"],
		[Vector2(-1, -1), &"Dodge_BackwardLeft", &"Mace_Dodge_BackwardLeft"],
		[Vector2(-1, 0), &"Dodge_Left", &"Mace_Dodge_Left"],
		[Vector2(-1, 1), &"Dodge_ForwardLeft", &"Mace_Dodge_ForwardLeft"],
	]
	for entry: Array in cases:
		var d: Vector2 = entry[0]
		assert_eq(KnightDodgeComponent.state_for_dir(d, false), entry[1], "unarmed dir " + str(d))
		assert_eq(KnightDodgeComponent.state_for_dir(d, true), entry[2], "armed dir " + str(d))

	# Zero input alternates Right -> Left -> Right
	dodge.execute_now(Vector2.ZERO, false)
	assert_eq(dodge.get_dodge_state(), &"Dodge_Right", "first zero dodge goes Right")
	dodge.execute_now(Vector2.ZERO, false)
	assert_eq(dodge.get_dodge_state(), &"Dodge_Left", "second zero dodge alternates Left")
	dodge.free()
	return true


func test_dodge_buffer_and_cooldown() -> bool:
	var cfg := KnightStatsConfig.create_default()
	var dodge := KnightDodgeComponent.new()
	dodge.setup(cfg)

	# Request while blocked -> buffered, not dodging
	var started_now: bool = dodge.request_dodge(Vector2(-1, 0), false, true)
	assert_false(started_now, "blocked dodge does not start immediately")
	assert_false(dodge.is_dodging(), "not dodging while buffered")
	assert_true(dodge.has_buffered_dodge(), "dodge is buffered")

	# Consume buffer once unblocked
	var consumed: bool = dodge.try_consume_buffer(true, Vector2.ZERO, true)
	assert_true(consumed, "buffered dodge consumes when unblocked")
	assert_true(dodge.is_dodging(), "now dodging")
	assert_eq(dodge.get_dodge_state(), &"Mace_Dodge_Left", "buffered direction preserved")

	# Tick until dodge finishes -> enters cooldown
	var finished_signal_count: Array[int] = [0]
	dodge.dodge_ended.connect(func() -> void: finished_signal_count[0] += 1)
	var step_dt: float = 0.05
	var finished_frame: bool = false
	for _i: int in 20:
		if dodge.tick(step_dt):
			finished_frame = true
			break
	assert_true(finished_frame, "dodge ticks to completion")
	assert_eq(finished_signal_count[0], 1, "dodge_ended emitted once")
	assert_false(dodge.is_dodging(), "dodge no longer active")
	assert_true(dodge.is_on_cooldown(), "cooldown active immediately after dodge")

	# Tick past cooldown
	for _i: int in 5:
		dodge.tick(0.05)
	assert_false(dodge.is_on_cooldown(), "cooldown expires")
	dodge.free()
	return true


func test_combat_combo_heavy_and_roll_attack() -> bool:
	var cfg := KnightStatsConfig.create_default()
	var combat := KnightCombatComponent.new()
	combat.setup(cfg)

	# Unarmed cannot attack
	assert_false(combat.trigger_light_attack(false, false, false), "cannot attack without mace")
	assert_false(combat.trigger_heavy_attack(false, false), "cannot heavy attack without mace")

	# Light attack combo 1 -> 2 -> 3
	assert_true(combat.trigger_light_attack(false, false, true), "step 1 starts")
	assert_eq(combat.get_attack_step(), 1, "at step 1")
	combat.tick_attack(0.20, Vector2.ZERO, &"Mace_Attack_1")
	combat.trigger_light_attack(false, false, true) # queues step 2 (u = 0.25 >= 0.10)
	combat.tick_attack(0.30, Vector2.ZERO, &"Mace_Attack_1") # elapsed 0.50 -> u=0.625 >= combo_at(0.56)
	assert_eq(combat.get_attack_step(), 2, "combo chained to step 2")

	combat.tick_attack(0.20, Vector2.ZERO, &"Mace_Attack_2")
	combat.trigger_light_attack(false, false, true) # queues step 3
	combat.tick_attack(0.35, Vector2.ZERO, &"Mace_Attack_2") # elapsed 0.55 -> u=0.634 >= combo_at(0.58)
	assert_eq(combat.get_attack_step(), 3, "combo chained to step 3")
	combat.clear_attack()

	# Heavy attack
	assert_true(combat.trigger_heavy_attack(false, true), "heavy attack starts")
	assert_eq(combat.get_attack_step(), 4, "step 4 is heavy attack")
	combat.clear_attack()

	# Run attack
	assert_true(combat.trigger_light_attack(true, false, true), "run attack starts")
	assert_eq(combat.get_attack_step(), 5, "step 5 is run attack")
	combat.clear_attack()

	# Roll attack queued mid-dodge
	assert_false(combat.trigger_light_attack(false, true, true), "attack mid-dodge queues roll attack")
	assert_true(combat.on_dodge_finished(true), "roll attack executes on dodge finish")
	assert_eq(combat.get_attack_step(), 6, "step 6 is roll attack")
	combat.free()
	return true


func test_weapon_draw_sheathe_and_interrupts() -> bool:
	var cfg := KnightStatsConfig.create_default()
	var weapon := WeaponEquipmentComponent.new()
	var belt := Node3D.new()
	var hand := Node3D.new()
	weapon.belt_mesh = belt
	weapon.hand_weapon = hand
	weapon.setup(cfg)

	var eq_events: Array[bool] = []
	weapon.equipped_changed.connect(func(v: bool) -> void: eq_events.append(v))

	assert_false(weapon.is_equipped(), "starts unarmed")
	assert_true(belt.visible, "belt mace initially visible")
	assert_false(hand.visible, "held mace initially hidden")

	# Draw mace and advance past draw_grab_time (0.30s)
	assert_true(weapon.trigger_draw(true), "trigger_draw succeeds")
	assert_true(weapon.is_drawing(), "is_drawing true")
	weapon.tick(0.35)
	assert_true(weapon.is_equipped(), "equipped after draw_grab_time")
	assert_false(belt.visible, "belt mace hidden when equipped")
	assert_true(hand.visible, "held mace visible when equipped")
	assert_eq(eq_events, [true], "equipped_changed emitted true")

	# Complete draw, then start sheathe and interrupt with dodge -> unequips immediately
	weapon.tick(0.60)
	assert_false(weapon.is_drawing(), "draw finished")
	assert_true(weapon.sheathe(true), "sheathe starts")
	assert_true(weapon.is_sheathing(), "is_sheathing true")
	weapon.interrupt_for_dodge()
	assert_false(weapon.is_sheathing(), "sheathe cleared on dodge")
	assert_false(weapon.is_equipped(), "interrupted sheathe finishes unequip")
	assert_true(belt.visible, "belt mace visible again")
	assert_false(hand.visible, "held mace hidden again")

	weapon.free()
	belt.free()
	hand.free()
	return true


func test_health_and_stamina_components() -> bool:
	var health := HealthComponent.new()
	health.setup(100.0)
	var died_count: Array[int] = [0]
	health.died.connect(func() -> void: died_count[0] += 1)

	assert_true(health.take_damage(35.0, Vector3.BACK), "damage applied")
	assert_approx(health.current_health, 65.0, 0.001, "health reduced to 65")
	health.heal(15.0)
	assert_approx(health.current_health, 80.0, 0.001, "heal restored to 80")
	assert_true(health.take_damage(90.0), "lethal damage kills")
	assert_true(health.is_dead(), "health reports dead")
	assert_eq(died_count[0], 1, "died emitted once")
	assert_false(health.take_damage(10.0), "further damage ignored while dead")
	health.reset()
	assert_false(health.is_dead(), "reset revives")
	assert_approx(health.current_health, 100.0, 0.001, "reset restores full HP")

	var stamina := StaminaComponent.new()
	stamina.setup(100.0, 30.0, 0.5)
	assert_true(stamina.try_spend(60.0), "spend 60 succeeds")
	assert_approx(stamina.current_stamina, 40.0, 0.001, "40 stamina left")
	assert_true(stamina.try_spend(60.0), "Souls rule allows last spend clamping to 0")
	assert_approx(stamina.current_stamina, 0.0, 0.001, "clamped at 0")
	assert_false(stamina.try_spend(10.0), "cannot spend when 0")
	stamina.tick(0.3, true) # still inside 0.5s delay
	assert_approx(stamina.current_stamina, 0.0, 0.001, "no regen during delay")
	stamina.tick(0.3, true) # expires delay
	stamina.tick(1.0, true) # regens 30
	assert_approx(stamina.current_stamina, 30.0, 0.001, "regenerates after delay")

	health.free()
	stamina.free()
	return true


func test_hurtbox_invincibility() -> bool:
	var health := HealthComponent.new()
	health.setup(100.0)
	var hurtbox := HurtboxComponent.new()
	hurtbox.health_component = health
	hurtbox._ready()

	hurtbox.external_invincible = true
	assert_false(hurtbox.receive_hit(25.0, Vector3.BACK), "external i-frames block hit")
	assert_approx(health.current_health, 100.0, 0.001, "HP untouched during i-frames")

	hurtbox.external_invincible = false
	assert_true(hurtbox.receive_hit(25.0, Vector3.BACK), "hit lands when vulnerable")
	assert_approx(health.current_health, 75.0, 0.001, "HP reduced when vulnerable")

	for child: Node in hurtbox.get_children():
		child.free()
	hurtbox.free()
	health.free()
	return true


func test_equipment_component_slots_stats_and_hiding() -> bool:
	var skel := Skeleton3D.new()
	var base_head := MeshInstance3D.new()
	base_head.name = "SM_BaseHead"
	var base_torso := MeshInstance3D.new()
	base_torso.name = "SM_BaseTorso"
	var base_arms := MeshInstance3D.new()
	base_arms.name = "SM_BaseArms"
	var base_legs := MeshInstance3D.new()
	base_legs.name = "SM_BaseLegs"
	var armor_head := MeshInstance3D.new()
	armor_head.name = "SM_Armor_Head"
	var armor_chest := MeshInstance3D.new()
	armor_chest.name = "SM_Armor_Chest"
	var cape_mesh := MeshInstance3D.new()
	cape_mesh.name = "SM_Cape"
	var dummy_mesh := BoxMesh.new()
	for m: MeshInstance3D in [base_head, base_torso, base_arms, base_legs, armor_head, armor_chest, cape_mesh]:
		m.mesh = dummy_mesh
		skel.add_child(m)

	var health := HealthComponent.new()
	health.setup(100.0)
	var eq := EquipmentComponent.new()
	eq.setup(skel, null, health)

	# Starts unarmored: base parts visible, armor/cape hidden
	assert_eq(eq.get_equipped_count(), 0, "starts with 0 equipment")
	assert_true(base_head.visible and base_torso.visible and base_arms.visible and base_legs.visible, "base clothes visible by default")
	assert_false(armor_head.visible or armor_chest.visible or cape_mesh.visible, "armor and cape hidden by default")
	assert_eq(eq.get_equipment_summary(), "Roupa Básica (Sem Armadura)", "summary reports basic outfit")

	var helm: EquipmentItemData = load("res://resources/equipment/knight_helmet.tres") as EquipmentItemData
	var dark_chest: EquipmentItemData = load("res://resources/equipment/dark_steel_chest.tres") as EquipmentItemData
	var cape: EquipmentItemData = load("res://resources/equipment/crimson_cape.tres") as EquipmentItemData
	assert_not_null(helm, "knight_helmet.tres loads")
	assert_not_null(dark_chest, "dark_steel_chest.tres loads")
	assert_not_null(cape, "crimson_cape.tres loads")

	# Equip helmet -> hides SM_BaseHead, shows SM_Armor_Head, adds 8% dmg reduction
	eq.equip_item(helm)
	assert_true(armor_head.visible, "helmet mesh visible after equip")
	assert_false(base_head.visible, "base head hidden cleanly under closed helmet")
	assert_true(base_torso.visible, "torso tunic remains visible")
	assert_approx(eq.get_total_damage_reduction(), 0.08, 0.001, "helmet defense applied")

	# Equip dark steel chest + cape -> adds +15 max HP, +24% total reduction, applies Dark Steel material override
	eq.equip_item(dark_chest)
	eq.equip_item(cape)
	assert_true(armor_chest.visible and cape_mesh.visible, "chest and cape visible")
	assert_eq(armor_chest.get_surface_override_material(0), dark_chest.material_override, "dark steel material override applied")
	assert_approx(health.max_health, 115.0, 0.001, "bonus max_health synced to HealthComponent")
	assert_true(health.take_damage(100.0), "takes mitigated hit")
	assert_approx(health.current_health, 115.0 - 68.0, 0.001, "damage mitigated by 32% armor reduction")

	# Unequip helmet -> SM_BaseHead immediately returns while chest+cape remain active
	eq.unequip_slot(EquipmentItemData.Slot.HEAD)
	assert_false(armor_head.visible, "helmet hidden on unequip")
	assert_true(base_head.visible, "base head restored when helmet removed")
	assert_true(armor_chest.visible and cape_mesh.visible, "other slots untouched")

	# Clear all -> back to unarmored basic clothes
	eq.clear_all()
	assert_eq(eq.get_equipped_count(), 0, "clear_all empties all slots")
	assert_true(base_head.visible and base_torso.visible, "base character restored")
	assert_false(armor_chest.visible or cape_mesh.visible, "all armor hidden again")
	assert_approx(health.max_health, 100.0, 0.001, "max_health restored on clear_all")

	eq.free()
	health.free()
	skel.free()
	return true


func test_spider_procedural_gait_and_venom() -> bool:
	var spider_packed: PackedScene = load("res://scenes/enemies/crypt_spider.tscn") as PackedScene
	assert_not_null(spider_packed, "crypt_spider.tscn loads")
	var spider_inst: Node3D = spider_packed.instantiate() as Node3D
	var skel: Skeleton3D = spider_inst.get_node("SpiderModel/ARM_Spider/Skeleton3D") as Skeleton3D
	assert_not_null(skel, "spider skeleton exists")

	var gait := SpiderProceduralGait.new()
	gait.setup(skel, spider_inst)
	assert_eq(gait.get_leg_count(), 8, "SpiderProceduralGait binds all 8 spider legs")
	assert_approx(gait.ik_weight, 1.0, 0.001, "IK starts at weight 1.0")

	gait.set_ik_enabled(false)
	for _i: int in 20:
		gait.update_gait(0.02, Vector3.ZERO, 0.0)
	assert_approx(gait.ik_weight, 0.0, 0.02, "IK blends smoothly to 0.0 for authored combat animations")

	gait.set_ik_enabled(true)
	for _i: int in 20:
		gait.update_gait(0.02, Vector3(0.0, 0.0, 3.0), 0.25)
	assert_approx(gait.ik_weight, 1.0, 0.02, "IK blends back to 1.0 during locomotion")

	# VenomProjectile launch & Hurtbox integration
	var proj := VenomProjectile.new()
	var health := HealthComponent.new()
	health.setup(100.0)
	var hurtbox := HurtboxComponent.new()
	hurtbox.health_component = health
	proj.launch(Vector3.ZERO, Vector3(0.0, 0.0, 10.0), spider_inst, 14.0)
	proj._on_area_entered(hurtbox)
	assert_approx(health.current_health, 86.0, 0.01, "VenomProjectile applies configured damage to HurtboxComponent")

	proj.free()
	hurtbox.free()
	health.free()
	gait.free()
	spider_inst.free()
	return true


func test_audio_and_vfx_managers_synth_and_pools() -> bool:
	var am := GameAudioManager.new()
	am._synthesize_all_streams()
	assert_eq(am.get_stream_count(), 14, "AudioManager synthesizes all 14 procedural SFX WAV streams")
	for sfx_name: StringName in [
		&"mace_swing", &"mace_hit", &"mace_hit_armor", &"knight_step",
		&"knight_dodge", &"knight_hit", &"knight_heal", &"knight_death",
		&"spider_step", &"spider_bite_telegraph", &"spider_bite",
		&"spider_spit", &"venom_impact", &"checkpoint_rest",
	]:
		assert_true(am.has_sound(sfx_name), "SFX stream generated: " + String(sfx_name))

	var vm := GameVFXManager.new()
	vm._build_pools()
	assert_eq(vm.get_effect_count(), 6, "VFXManager builds all 6 pooled GPUParticles3D effects")
	for vfx_name: StringName in [&"foot_dust", &"hit_sparks", &"spider_ichor", &"venom_splash", &"heal_burst", &"bonfire_kindled"]:
		assert_true(vm.has_effect(vfx_name), "VFX pool ready: " + String(vfx_name))

	var trail := WeaponTrail3D.new()
	trail.set_active(true)
	trail.clear_trail()
	assert_false(trail.visible, "WeaponTrail3D hides cleanly on clear_trail()")

	trail.free()
	vm.free()
	am.free()
	return true
