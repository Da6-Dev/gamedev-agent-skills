class_name HealthComponent
extends Node
## Tracks entity health, emits change/death signals, and enforces dead gating.

signal health_changed(current: float, maximum: float)
signal damaged(amount: float, hit_direction: Vector3)
signal healed(amount: float)
signal died()

@export_range(1.0, 10000.0, 1.0) var max_health: float = 100.0
@export_range(0.0, 0.75, 0.01) var damage_reduction: float = 0.0

var current_health: float = 100.0
var _dead: bool = false


func _ready() -> void:
	reset()


func setup(p_max_health: float) -> void:
	max_health = maxf(1.0, p_max_health)
	reset()


func reset() -> void:
	current_health = max_health
	_dead = false
	health_changed.emit(current_health, max_health)


func take_damage(amount: float, hit_direction: Vector3 = Vector3.ZERO) -> bool:
	if _dead or amount <= 0.0:
		return false
	var mitigated: float = amount * (1.0 - clampf(damage_reduction, 0.0, 0.75))
	if mitigated <= 0.0:
		return false
	current_health = maxf(0.0, current_health - mitigated)
	damaged.emit(mitigated, hit_direction)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		_dead = true
		died.emit()
	return true


func heal(amount: float) -> void:
	if _dead or amount <= 0.0:
		return
	var prev: float = current_health
	current_health = minf(max_health, current_health + amount)
	if current_health > prev:
		healed.emit(current_health - prev)
		health_changed.emit(current_health, max_health)


func is_dead() -> bool:
	return _dead


func get_ratio() -> float:
	return current_health / maxf(max_health, 0.001)
