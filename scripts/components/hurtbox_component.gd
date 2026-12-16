class_name HurtboxComponent
extends Area3D
## 3D damage receiver area with timed i-frames and external invincibility (e.g. dodge rolls).

signal hurt(damage_amount: float, knockback_velocity: Vector3)

@export var health_component: HealthComponent
@export_range(0.0, 5.0, 0.05) var invincibility_duration: float = 0.0

var external_invincible: bool = false
var _timed_invincible: bool = false
var _iframes_timer: Timer


func _ready() -> void:
	monitoring = false
	monitorable = true
	_iframes_timer = Timer.new()
	_iframes_timer.one_shot = true
	_iframes_timer.timeout.connect(_on_iframes_timeout)
	add_child(_iframes_timer)


func is_invincible() -> bool:
	return external_invincible or _timed_invincible


func receive_hit(damage: float, knockback_velocity: Vector3 = Vector3.ZERO) -> bool:
	if is_invincible():
		return false
	if health_component and health_component.is_dead():
		return false
	if health_component:
		health_component.take_damage(damage, knockback_velocity)
	hurt.emit(damage, knockback_velocity)
	if invincibility_duration > 0.0 and _iframes_timer:
		_timed_invincible = true
		_iframes_timer.start(invincibility_duration)
	return true


func _on_iframes_timeout() -> void:
	_timed_invincible = false
