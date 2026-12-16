class_name HitboxComponent
extends Area3D
## 3D melee hitbox area that delivers one hit per HurtboxComponent per swing window.

signal hit(target_hurtbox: HurtboxComponent, damage_amount: float)

@export var damage: float = 24.0
@export var knockback_speed: float = 2.60
@export var owner_body: Node3D
@export var active: bool = false:
	set(value):
		active = value
		monitoring = value
		if not value:
			_hit_targets.clear()

var _hit_targets: Array[HurtboxComponent] = []


func _ready() -> void:
	monitoring = active
	monitorable = false
	area_entered.connect(_on_area_entered)


func begin_swing(p_damage: float, p_knockback_speed: float) -> void:
	damage = p_damage
	knockback_speed = p_knockback_speed
	_hit_targets.clear()
	active = true
	_scan_initial_overlaps()


func end_swing() -> void:
	active = false


func _physics_process(_delta: float) -> void:
	if active:
		_scan_initial_overlaps()


func _scan_initial_overlaps() -> void:
	if not monitoring:
		return
	for area: Area3D in get_overlapping_areas():
		_try_hit_area(area)


func _on_area_entered(area: Area3D) -> void:
	if not active:
		return
	_try_hit_area(area)


func _try_hit_area(area: Area3D) -> void:
	if area is not HurtboxComponent:
		return
	var hurtbox := area as HurtboxComponent
	if hurtbox in _hit_targets:
		return
	var source_pos: Vector3 = owner_body.global_position if owner_body else global_position
	var kb_dir: Vector3 = hurtbox.global_position - source_pos
	kb_dir.y = 0.0
	if kb_dir.length_squared() < 0.0001:
		kb_dir = -owner_body.global_transform.basis.z if owner_body else Vector3.FORWARD
	var kb_vel: Vector3 = kb_dir.normalized() * knockback_speed
	if hurtbox.receive_hit(damage, kb_vel):
		_hit_targets.append(hurtbox)
		hit.emit(hurtbox, damage)
