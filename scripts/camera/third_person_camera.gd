class_name ThirdPersonCamera
extends SpringArm3D
## Third-person SpringArm3D camera that orbits the target without clipping walls.
## The player character turns only with this camera's horizontal yaw.

@export var target: Node3D
@export var follow_offset: Vector3 = Vector3(0.0, 1.48, 0.0)
@export var follow_speed: float = 14.0
@export var mouse_sensitivity: float = 0.0025
@export var min_pitch_deg: float = -55.0
@export var max_pitch_deg: float = 35.0
@export var default_pitch_deg: float = -16.0
@export var capture_mouse_on_ready: bool = true

var yaw: float = 0.0
var pitch: float = 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pitch = deg_to_rad(default_pitch_deg)
	if target:
		yaw = target.global_rotation.y
		global_position = target.global_position + follow_offset
	rotation = Vector3(pitch, yaw, 0.0)
	reset_physics_interpolation()

	if capture_mouse_on_ready and not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		yaw -= motion.relative.x * mouse_sensitivity
		pitch = clampf(
			pitch - motion.relative.y * mouse_sensitivity,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)
	elif event is InputEventMouseButton:
		var btn := event as InputEventMouseButton
		if btn.pressed and btn.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if not target:
		return
	var target_origin: Vector3 = target.get_global_transform_interpolated().origin
	var desired_pos: Vector3 = target_origin + follow_offset
	global_position = global_position.lerp(desired_pos, minf(1.0, follow_speed * delta))
	rotation = Vector3(pitch, yaw, 0.0)
