class_name StaminaComponent
extends Node
## Tracks entity stamina, spending, sprint drain, and delayed regeneration.

signal stamina_changed(current: float, maximum: float)
signal exhausted()

@export_range(1.0, 1000.0, 1.0) var max_stamina: float = 100.0
@export_range(0.0, 200.0, 0.5) var regen_rate: float = 28.0
@export_range(0.0, 5.0, 0.05) var regen_delay: float = 0.85

var current_stamina: float = 100.0
var _regen_delay_timer: float = 0.0


func _ready() -> void:
	reset()


func setup(p_max_stamina: float, p_regen_rate: float, p_regen_delay: float) -> void:
	max_stamina = maxf(1.0, p_max_stamina)
	regen_rate = maxf(0.0, p_regen_rate)
	regen_delay = maxf(0.0, p_regen_delay)
	reset()


func reset() -> void:
	current_stamina = max_stamina
	_regen_delay_timer = 0.0
	stamina_changed.emit(current_stamina, max_stamina)


func tick(delta: float, can_regen: bool = true) -> void:
	if _regen_delay_timer > 0.0:
		_regen_delay_timer = maxf(0.0, _regen_delay_timer - delta)
		return
	if can_regen and current_stamina < max_stamina:
		current_stamina = minf(max_stamina, current_stamina + regen_rate * delta)
		stamina_changed.emit(current_stamina, max_stamina)


func can_spend() -> bool:
	return current_stamina > 0.0


func try_spend(amount: float) -> bool:
	## Dark Souls rule: allows starting an action whenever stamina > 0, clamping to 0.
	if amount <= 0.0:
		return true
	if current_stamina <= 0.0:
		return false
	current_stamina = maxf(0.0, current_stamina - amount)
	_regen_delay_timer = regen_delay
	stamina_changed.emit(current_stamina, max_stamina)
	if current_stamina <= 0.0:
		exhausted.emit()
	return true


func drain_continuous(rate_per_sec: float, delta: float) -> bool:
	if current_stamina <= 0.0:
		return false
	current_stamina = maxf(0.0, current_stamina - rate_per_sec * delta)
	_regen_delay_timer = regen_delay
	stamina_changed.emit(current_stamina, max_stamina)
	if current_stamina <= 0.0:
		exhausted.emit()
		return false
	return true


func get_ratio() -> float:
	return current_stamina / maxf(max_stamina, 0.001)
