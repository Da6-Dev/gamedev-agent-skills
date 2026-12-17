class_name VenomProjectile
extends Area3D
## Toxic venom glob launched by CryptSpider; applies damage + knockback on PlayerHurtbox overlap.

@export var speed: float = 11.0
@export var damage: float = 12.0
@export var knockback_speed: float = 2.0
@export var drop_gravity: float = 3.2
@export var max_lifetime: float = 2.4

var _velocity: Vector3 = Vector3.ZERO
var _age: float = 0.0
var _owner_body: Node3D
var _impacted: bool = false


func _ready() -> void:
	add_to_group("venom_projectiles")
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func launch(start_pos: Vector3, initial_velocity: Vector3, p_owner: Node3D, p_damage: float = 12.0) -> void:
	if is_inside_tree():
		global_position = start_pos
	else:
		position = start_pos
	_velocity = initial_velocity
	_owner_body = p_owner
	damage = p_damage
	_age = 0.0
	_impacted = false


func _physics_process(delta: float) -> void:
	if _impacted:
		return
	_age += delta
	if _age >= max_lifetime:
		queue_free()
		return
	_velocity.y -= drop_gravity * delta
	global_position += _velocity * delta
	if _velocity.length_squared() > 0.01:
		look_at(global_position + _velocity.normalized(), Vector3.UP)


func _on_area_entered(area: Area3D) -> void:
	if _impacted or not area:
		return
	if _owner_body and (area == _owner_body or area.get_parent() == _owner_body):
		return
	if area.has_method("receive_hit"):
		var horiz_dir := Vector3(_velocity.x, 0.0, _velocity.z)
		if horiz_dir.length_squared() > 0.0001:
			horiz_dir = horiz_dir.normalized()
		var kb: Vector3 = horiz_dir * knockback_speed
		var hit_applied: Variant = area.call("receive_hit", damage, kb)
		if hit_applied is bool and hit_applied == true:
			_emit_impact_fx(Vector3.UP)
			_impacted = true
			queue_free()


func _on_body_entered(body: Node) -> void:
	if _impacted or not body:
		return
	if body == _owner_body:
		return
	_emit_impact_fx(Vector3.UP)
	_impacted = true
	queue_free()


func _emit_impact_fx(normal_dir: Vector3) -> void:
	if not is_inside_tree():
		return
	var bus: GameEventBus = get_node_or_null("/root/EventBus") as GameEventBus
	if bus:
		bus.vfx_requested.emit(&"venom_splash", global_position, normal_dir)
		bus.sfx_requested.emit(&"venom_impact", global_position)
