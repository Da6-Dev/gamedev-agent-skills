class_name LocomotionHUD
extends CanvasLayer
## Playable HUD with smooth HP/Stamina tweens, lock-on reticle, and F3-toggleable debug telemetry via EventBus.

@export var debug_visible: bool = false
@export var equipment_visible: bool = false
@export_range(0.05, 1.0, 0.01) var hp_tween_duration: float = 0.22
@export_range(0.05, 1.0, 0.01) var stamina_tween_duration: float = 0.16

@onready var panel: PanelContainer = get_node_or_null("Panel") as PanelContainer
@onready var controls_label: Label = get_node_or_null("Panel/Margin/VBox/ControlsLabel") as Label
@onready var status_label: Label = get_node_or_null("Panel/Margin/VBox/StatusLabel") as Label
@onready var equip_label: Label = get_node_or_null("Panel/Margin/VBox/EquipLabel") as Label
@onready var debug_hint_label: Label = get_node_or_null("Panel/Margin/VBox/BarsRow/DebugHintLabel") as Label
@onready var health_bar: ProgressBar = get_node_or_null("Panel/Margin/VBox/BarsRow/HealthBar") as ProgressBar
@onready var stamina_bar: ProgressBar = get_node_or_null("Panel/Margin/VBox/BarsRow/StaminaBar") as ProgressBar
@onready var estus_label: Label = get_node_or_null("Panel/Margin/VBox/BarsRow/EstusLabel") as Label
@onready var interact_prompt: PanelContainer = get_node_or_null("InteractPrompt") as PanelContainer
@onready var interact_label: Label = get_node_or_null("InteractPrompt/Margin/InteractLabel") as Label
@onready var death_overlay: Control = get_node_or_null("DeathOverlay") as Control
@onready var respawn_button: Button = get_node_or_null("DeathOverlay/CenterBox/VBox/RespawnButton") as Button
@onready var lock_on_reticle: Control = get_node_or_null("LockOnReticle") as Control

var _event_bus: GameEventBus
var _hp_tween: Tween
var _stamina_tween: Tween
var _death_tween: Tween
var _hp_target: float = -1.0
var _stamina_target: float = -1.0
var _lock_target: Node3D
var _prompt_base_visible: bool = false
var _prompt_base_text: String = ""
var _toast_timer: float = 0.0
var _cached_state: StringName = &"Idle"
var _cached_blend: Vector2 = Vector2.ZERO
var _cached_speed: float = 0.0
var _cached_weapon_status: String = "No cinto"
var _cached_equipment: String = "Roupa Básica (Sem Armadura)"


func _ready() -> void:
	if health_bar:
		health_bar.step = 0.0
		_hp_target = health_bar.value
	if stamina_bar:
		stamina_bar.step = 0.0
		_stamina_target = stamina_bar.value
	if lock_on_reticle:
		lock_on_reticle.visible = false
	if interact_prompt:
		interact_prompt.visible = false
	if death_overlay:
		death_overlay.visible = false
		death_overlay.modulate.a = 0.0
	if respawn_button and not respawn_button.pressed.is_connected(_on_respawn_button_pressed):
		respawn_button.pressed.connect(_on_respawn_button_pressed)

	_apply_debug_visibility()

	_event_bus = get_node_or_null("/root/EventBus") as GameEventBus
	if _event_bus:
		_event_bus.player_state_updated.connect(_on_player_state_updated)
		_event_bus.player_health_changed.connect(_on_player_health_changed)
		_event_bus.player_stamina_changed.connect(_on_player_stamina_changed)
		_event_bus.player_equipment_changed.connect(_on_player_equipment_changed)
		_event_bus.player_heal_changed.connect(_on_player_heal_changed)
		_event_bus.player_died.connect(_on_player_died)
		_event_bus.player_respawned.connect(_on_player_respawned)
		_event_bus.checkpoint_prompt_changed.connect(_on_checkpoint_prompt_changed)
		_event_bus.checkpoint_rested.connect(_on_checkpoint_rested)
		_event_bus.lock_on_target_changed.connect(_on_lock_on_target_changed)


func _exit_tree() -> void:
	if _hp_tween:
		_hp_tween.kill()
	if _stamina_tween:
		_stamina_tween.kill()
	if _death_tween:
		_death_tween.kill()
	if not _event_bus:
		return
	if _event_bus.player_state_updated.is_connected(_on_player_state_updated):
		_event_bus.player_state_updated.disconnect(_on_player_state_updated)
	if _event_bus.player_health_changed.is_connected(_on_player_health_changed):
		_event_bus.player_health_changed.disconnect(_on_player_health_changed)
	if _event_bus.player_stamina_changed.is_connected(_on_player_stamina_changed):
		_event_bus.player_stamina_changed.disconnect(_on_player_stamina_changed)
	if _event_bus.player_equipment_changed.is_connected(_on_player_equipment_changed):
		_event_bus.player_equipment_changed.disconnect(_on_player_equipment_changed)
	if _event_bus.player_heal_changed.is_connected(_on_player_heal_changed):
		_event_bus.player_heal_changed.disconnect(_on_player_heal_changed)
	if _event_bus.player_died.is_connected(_on_player_died):
		_event_bus.player_died.disconnect(_on_player_died)
	if _event_bus.player_respawned.is_connected(_on_player_respawned):
		_event_bus.player_respawned.disconnect(_on_player_respawned)
	if _event_bus.checkpoint_prompt_changed.is_connected(_on_checkpoint_prompt_changed):
		_event_bus.checkpoint_prompt_changed.disconnect(_on_checkpoint_prompt_changed)
	if _event_bus.checkpoint_rested.is_connected(_on_checkpoint_rested):
		_event_bus.checkpoint_rested.disconnect(_on_checkpoint_rested)
	if _event_bus.lock_on_target_changed.is_connected(_on_lock_on_target_changed):
		_event_bus.lock_on_target_changed.disconnect(_on_lock_on_target_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event
		if key_event.pressed and not key_event.echo:
			if key_event.keycode == KEY_F3 or key_event.physical_keycode == KEY_F3:
				toggle_debug()
				get_viewport().set_input_as_handled()
			elif key_event.keycode == KEY_F4 or key_event.physical_keycode == KEY_F4:
				toggle_equipment_panel()
				get_viewport().set_input_as_handled()


func toggle_debug() -> void:
	set_debug_visible(not debug_visible)


func set_debug_visible(enabled: bool) -> void:
	if debug_visible == enabled:
		return
	debug_visible = enabled
	_apply_debug_visibility()


func toggle_equipment_panel() -> void:
	set_equipment_visible(not equipment_visible)


func set_equipment_visible(enabled: bool) -> void:
	if equipment_visible == enabled:
		return
	equipment_visible = enabled
	_apply_debug_visibility()


func _apply_debug_visibility() -> void:
	if controls_label:
		controls_label.visible = debug_visible
	if status_label:
		status_label.visible = debug_visible
		if debug_visible:
			_refresh_status_label()
	if controls_label:
		controls_label.text = "WASD: Andar  |  Shift+W: Correr  |  C: Agachar  |  Espaço: Desvio  |  R: Clava  |  Esq/J: Leve  |  Dir/K: Pesado  |  X: Curar  |  E: Fogueira  |  Q: Lock-on"
	if equip_label:
		equip_label.visible = equipment_visible
		if equipment_visible:
			_refresh_equip_label()
	if debug_hint_label:
		var f3_txt: String = "[F3] Ocultar" if debug_visible else "[F3] Debug"
		var f4_txt: String = "[F4] Ocultar" if equipment_visible else "[F4] Equipar"
		debug_hint_label.text = "%s  %s" % [f3_txt, f4_txt]
	if panel:
		panel.reset_size()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer == 0.0:
			_refresh_interact_prompt()

	if not lock_on_reticle:
		return
	if not _lock_target or not is_instance_valid(_lock_target):
		lock_on_reticle.visible = false
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not cam:
		lock_on_reticle.visible = false
		return
	var world_pos: Vector3 = _resolve_target_point(_lock_target)
	if cam.is_position_behind(world_pos):
		lock_on_reticle.visible = false
		return
	lock_on_reticle.visible = true
	lock_on_reticle.position = cam.unproject_position(world_pos)


func _resolve_target_point(node: Node3D) -> Vector3:
	if node.has_method("get_lock_on_position"):
		var pos_val: Variant = node.call("get_lock_on_position")
		if pos_val is Vector3:
			return pos_val
	var marker: Node3D = node.get_node_or_null("LockOnPoint") as Node3D
	if marker:
		return marker.global_position
	return node.global_position + Vector3(0.0, 1.25, 0.0)


func _refresh_status_label() -> void:
	if not status_label:
		return
	status_label.text = "Estado: %s  |  Blend: (%.2f, %.2f)  |  Velocidade: %.2f m/s  |  Clava: %s" % [
		String(_cached_state), _cached_blend.x, _cached_blend.y, _cached_speed, _cached_weapon_status
	]


func _refresh_equip_label() -> void:
	if not equip_label:
		return
	equip_label.text = "Equipado: %s\nTeclas: 1 Elmo  |  2 Peitoral (Prata/Escuro)  |  3 Braços  |  4 Pernas  |  5 Capa (Carmesim/Azul)  |  6 Set Completo / Básico" % _cached_equipment


func _animate_bar(
	bar: ProgressBar,
	existing_tween: Tween,
	current: float,
	maximum: float,
	base_duration: float
) -> Tween:
	if not bar:
		return existing_tween
	bar.max_value = maximum
	var delta_val: float = absf(current - bar.value)
	if delta_val < 0.05:
		if existing_tween:
			existing_tween.kill()
		bar.value = current
		return null
	if existing_tween:
		existing_tween.kill()
	# Larger bursts (damage, swings, dodges) ease smoothly; fine per-frame regen/drain tracks crisply.
	var duration: float = base_duration if delta_val >= 2.0 else minf(0.06, base_duration)
	var tw: Tween = create_tween()
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(bar, "value", current, duration)
	return tw


func _on_player_state_updated(
	anim_state: StringName,
	blend_pos: Vector2,
	horizontal_speed: float,
	weapon_status: String
) -> void:
	_cached_state = anim_state
	_cached_blend = blend_pos
	_cached_speed = horizontal_speed
	_cached_weapon_status = weapon_status
	if debug_visible:
		_refresh_status_label()


func _on_player_health_changed(current: float, maximum: float) -> void:
	if is_equal_approx(_hp_target, current) and health_bar and is_equal_approx(health_bar.max_value, maximum):
		return
	_hp_target = current
	_hp_tween = _animate_bar(health_bar, _hp_tween, current, maximum, hp_tween_duration)


func _on_player_stamina_changed(current: float, maximum: float) -> void:
	if is_equal_approx(_stamina_target, current) and stamina_bar and is_equal_approx(stamina_bar.max_value, maximum):
		return
	_stamina_target = current
	_stamina_tween = _animate_bar(stamina_bar, _stamina_tween, current, maximum, stamina_tween_duration)


func _on_player_equipment_changed(equipment_summary: String) -> void:
	_cached_equipment = equipment_summary
	if equipment_visible:
		_refresh_equip_label()
		if panel:
			panel.reset_size()


func _on_lock_on_target_changed(target_node: Node3D) -> void:
	_lock_target = target_node
	if lock_on_reticle:
		lock_on_reticle.visible = _lock_target != null and is_instance_valid(_lock_target)


func _on_player_heal_changed(charges: int, max_charges: int) -> void:
	if not estus_label:
		return
	estus_label.text = "[X] Frasco: %d/%d" % [charges, max_charges]
	estus_label.modulate = Color(1.0, 0.82, 0.32, 1.0) if charges > 0 else Color(0.55, 0.55, 0.60, 0.85)


func _on_checkpoint_prompt_changed(is_visible: bool, label: String) -> void:
	_prompt_base_visible = is_visible
	_prompt_base_text = label
	_refresh_interact_prompt()


func _on_checkpoint_rested() -> void:
	_toast_timer = 2.0
	if interact_prompt and interact_label:
		interact_label.text = "Fogueira Acesa — HP e Frascos Restaurados"
		interact_prompt.visible = true


func _refresh_interact_prompt() -> void:
	if not interact_prompt or not interact_label:
		return
	if _toast_timer > 0.0:
		return
	interact_prompt.visible = _prompt_base_visible
	interact_label.text = _prompt_base_text


func _on_player_died() -> void:
	if not death_overlay:
		return
	if _death_tween:
		_death_tween.kill()
	death_overlay.visible = true
	death_overlay.modulate.a = 0.0
	_death_tween = create_tween()
	_death_tween.set_ease(Tween.EASE_OUT)
	_death_tween.set_trans(Tween.TRANS_SINE)
	_death_tween.tween_property(death_overlay, "modulate:a", 1.0, 0.65)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_player_respawned() -> void:
	if _death_tween:
		_death_tween.kill()
	if death_overlay:
		death_overlay.visible = false
		death_overlay.modulate.a = 0.0


func _on_respawn_button_pressed() -> void:
	if _event_bus:
		_event_bus.respawn_requested.emit()
