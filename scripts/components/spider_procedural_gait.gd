class_name SpiderProceduralGait
extends Node
## Real-time 8-leg alternating tetrapod stepping + 2-bone analytical IK + ground raycasts for CryptSpider.
## Blends smoothly between procedural locomotion (ik_weight=1.0) and authored Blender combat clips (ik_weight=0.0).

signal step_touchdown(world_pos: Vector3)

const LEG_NAMES: Array[String] = ["L_1", "L_2", "L_3", "L_4", "R_1", "R_2", "R_3", "R_4"]
const GROUP_A_IDS: Array[String] = ["L_1", "R_2", "L_3", "R_4"]

@export var skeleton: Skeleton3D
@export var body_root: Node3D
@export var step_trigger_distance: float = 0.24
@export var step_height: float = 0.15
@export var step_duration: float = 0.13
@export var velocity_lead_factor: float = 0.18
@export var ground_collision_mask: int = 1
@export var ik_blend_speed: float = 12.0

var ik_weight: float = 1.0
var _target_ik_weight: float = 1.0
var _legs: Array[Dictionary] = []
var _thorax_idx: int = -1
var _thorax_rest_rot: Quaternion = Quaternion.IDENTITY
var _lean_pitch: float = 0.0
var _lean_roll: float = 0.0
var _initialized: bool = false


func _ready() -> void:
	if skeleton:
		setup(skeleton, body_root)


func setup(p_skeleton: Skeleton3D, p_body_root: Node3D = null) -> void:
	skeleton = p_skeleton
	body_root = p_body_root
	_legs.clear()
	_initialized = false
	if not skeleton:
		return

	_thorax_idx = skeleton.find_bone("Thorax")
	if _thorax_idx >= 0:
		_thorax_rest_rot = skeleton.get_bone_rest(_thorax_idx).basis.get_rotation_quaternion()

	var thorax_rest_global: Transform3D = skeleton.get_bone_global_rest(_thorax_idx) if _thorax_idx >= 0 else Transform3D.IDENTITY
	var thorax_rest_inv: Transform3D = thorax_rest_global.affine_inverse()

	for leg_id: String in LEG_NAMES:
		var femur_idx: int = skeleton.find_bone("Leg_%s_Femur" % leg_id)
		var tibia_idx: int = skeleton.find_bone("Leg_%s_Tibia" % leg_id)
		var tarsus_idx: int = skeleton.find_bone("Leg_%s_Tarsus" % leg_id)
		if femur_idx < 0 or tibia_idx < 0 or tarsus_idx < 0:
			continue

		var f_global_rest: Transform3D = skeleton.get_bone_global_rest(femur_idx)
		var t_global_rest: Transform3D = skeleton.get_bone_global_rest(tibia_idx)
		var s_global_rest: Transform3D = skeleton.get_bone_global_rest(tarsus_idx)

		var hip_pos: Vector3 = f_global_rest.origin
		var knee_pos: Vector3 = t_global_rest.origin
		var ankle_pos: Vector3 = s_global_rest.origin
		# Extrapolate claw tip along Tibia->Tarsus down to floor Y=0
		var tibia_dir: Vector3 = (ankle_pos - knee_pos)
		var foot_tip_local: Vector3 = ankle_pos + tibia_dir * (0.24 / 0.76)
		foot_tip_local.y = 0.0

		var len_femur: float = hip_pos.distance_to(knee_pos)
		var len_tibia: float = knee_pos.distance_to(foot_tip_local)

		var rest_femur_dir_in_thorax: Vector3 = (thorax_rest_inv.basis * (knee_pos - hip_pos)).normalized()
		var rest_tibia_dir_in_femur: Vector3 = (f_global_rest.basis.inverse() * (foot_tip_local - knee_pos)).normalized()

		var foot_world: Vector3 = skeleton.to_global(foot_tip_local) if skeleton.is_inside_tree() else foot_tip_local

		_legs.append({
			"id": leg_id,
			"group_a": GROUP_A_IDS.has(leg_id),
			"femur_idx": femur_idx,
			"tibia_idx": tibia_idx,
			"tarsus_idx": tarsus_idx,
			"len_femur": len_femur,
			"len_tibia": len_tibia,
			"hip_in_thorax": thorax_rest_inv * hip_pos,
			"knee_in_thorax": thorax_rest_inv * knee_pos,
			"rest_foot_local": foot_tip_local,
			"rest_femur_rot": skeleton.get_bone_rest(femur_idx).basis.get_rotation_quaternion(),
			"rest_tibia_rot": skeleton.get_bone_rest(tibia_idx).basis.get_rotation_quaternion(),
			"rest_femur_dir_in_thorax": rest_femur_dir_in_thorax,
			"rest_tibia_dir_in_femur": rest_tibia_dir_in_femur,
			"thorax_rest_basis": thorax_rest_global.basis,
			"femur_rest_basis": f_global_rest.basis,
			"tibia_rest_basis": t_global_rest.basis,
			"world_foot": foot_world,
			"step_start": foot_world,
			"step_target": foot_world,
			"stepping": false,
			"step_t": 1.0,
		})
	_initialized = _legs.size() == 8


func reset_planted_feet() -> void:
	if not skeleton or not skeleton.is_inside_tree():
		return
	for leg: Dictionary in _legs:
		var rest_local: Vector3 = leg["rest_foot_local"]
		var wf: Vector3 = skeleton.to_global(rest_local)
		leg["world_foot"] = wf
		leg["step_start"] = wf
		leg["step_target"] = wf
		leg["stepping"] = false
		leg["step_t"] = 1.0


func set_ik_enabled(enabled: bool) -> void:
	_target_ik_weight = 1.0 if enabled else 0.0


func get_active_step_count() -> int:
	var count: int = 0
	for leg: Dictionary in _legs:
		if leg["stepping"] == true:
			count += 1
	return count


func get_leg_count() -> int:
	return _legs.size()


func update_gait(delta: float, world_velocity: Vector3, yaw_rate: float) -> void:
	if not _initialized or not skeleton:
		return

	ik_weight = move_toward(ik_weight, _target_ik_weight, ik_blend_speed * delta)
	if not skeleton.is_inside_tree():
		return

	# 1. Subtle thorax lean from acceleration/movement when procedural gait is active
	if _thorax_idx >= 0 and ik_weight > 0.01:
		var horiz_vel := Vector3(world_velocity.x, 0.0, world_velocity.z)
		var forward_spd: float = 0.0
		var strafe_spd: float = 0.0
		if body_root:
			forward_spd = horiz_vel.dot(-body_root.global_transform.basis.z)
			strafe_spd = horiz_vel.dot(body_root.global_transform.basis.x)
		var target_pitch: float = clampf(-forward_spd * 0.025, -0.14, 0.14)
		var target_roll: float = clampf(strafe_spd * 0.03 + yaw_rate * 0.025, -0.16, 0.16)
		_lean_pitch = lerpf(_lean_pitch, target_pitch, minf(1.0, 10.0 * delta))
		_lean_roll = lerpf(_lean_roll, target_roll, minf(1.0, 10.0 * delta))

		var anim_rot: Quaternion = skeleton.get_bone_pose_rotation(_thorax_idx)
		var lean_q := Quaternion.from_euler(Vector3(_lean_pitch, 0.0, _lean_roll))
		var blended_lean: Quaternion = Quaternion.IDENTITY.slerp(lean_q, ik_weight)
		skeleton.set_bone_pose_rotation(_thorax_idx, anim_rot * blended_lean)

	if ik_weight <= 0.01:
		return

	# 2. Update foot stepping state machine (alternating tetrapod groups A and B)
	var group_a_stepping: bool = false
	var group_b_stepping: bool = false
	for leg: Dictionary in _legs:
		if leg["stepping"] == true:
			var prog: float = float(leg["step_t"]) + delta / maxf(step_duration, 0.02)
			if prog >= 1.0:
				leg["stepping"] = false
				leg["step_t"] = 1.0
				leg["world_foot"] = leg["step_target"]
				step_touchdown.emit(leg["world_foot"])
			else:
				leg["step_t"] = prog
				var start_p: Vector3 = leg["step_start"]
				var end_p: Vector3 = leg["step_target"]
				var arch_y: float = sin(prog * PI) * step_height
				var pos: Vector3 = start_p.lerp(end_p, prog)
				pos.y += arch_y
				leg["world_foot"] = pos
				if leg["group_a"] == true:
					group_a_stepping = true
				else:
					group_b_stepping = true

	var space_state: PhysicsDirectSpaceState3D = skeleton.get_world_3d().direct_space_state if skeleton.get_world_3d() else null
	var lead_offset := Vector3(world_velocity.x, 0.0, world_velocity.z) * velocity_lead_factor

	for leg: Dictionary in _legs:
		if leg["stepping"] == true:
			continue
		var is_a: bool = leg["group_a"] == true
		var opposite_busy: bool = group_b_stepping if is_a else group_a_stepping
		var rest_local: Vector3 = leg["rest_foot_local"]
		var ideal_world: Vector3 = skeleton.to_global(rest_local) + lead_offset
		if space_state:
			var ray_from: Vector3 = ideal_world + Vector3.UP * 0.55
			var ray_to: Vector3 = ideal_world + Vector3.DOWN * 0.75
			var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to, ground_collision_mask)
			var hit: Dictionary = space_state.intersect_ray(q)
			if not hit.is_empty():
				var hp_var: Variant = hit.get("position", ideal_world)
				if hp_var is Vector3:
					ideal_world = hp_var
		var cur_foot: Vector3 = leg["world_foot"]
		var flat_dist: float = Vector2(cur_foot.x - ideal_world.x, cur_foot.z - ideal_world.z).length()
		if flat_dist > step_trigger_distance and not opposite_busy:
			leg["step_start"] = cur_foot
			leg["step_target"] = ideal_world
			leg["stepping"] = true
			leg["step_t"] = 0.0
			if is_a:
				group_a_stepping = true
			else:
				group_b_stepping = true

	# 3. Solve 2-bone analytical IK for all 8 legs and slerp-blend onto Skeleton3D
	var thorax_pose: Transform3D = skeleton.get_bone_global_pose(_thorax_idx) if _thorax_idx >= 0 else Transform3D.IDENTITY
	var thorax_pose_inv: Transform3D = thorax_pose.affine_inverse()

	for leg: Dictionary in _legs:
		var femur_idx: int = leg["femur_idx"]
		var tibia_idx: int = leg["tibia_idx"]
		var l1: float = leg["len_femur"]
		var l2: float = leg["len_tibia"]
		var hip_in_thorax: Vector3 = leg["hip_in_thorax"]
		var knee_in_thorax: Vector3 = leg["knee_in_thorax"]

		var hip_skel: Vector3 = thorax_pose * hip_in_thorax
		var foot_skel: Vector3 = skeleton.to_local(leg["world_foot"])
		var to_foot: Vector3 = foot_skel - hip_skel
		var dist: float = clampf(to_foot.length(), 0.08, maxf(0.10, (l1 + l2) * 0.985))

		# Pole target sits directly UP & slightly outward along rest knee so knees always arch upward like an arachnid!
		var rest_knee_skel: Vector3 = thorax_pose * knee_in_thorax
		var pole_dir: Vector3 = (rest_knee_skel - hip_skel) + Vector3.UP * 0.45
		var fwd_dir: Vector3 = to_foot.normalized()
		var side_vec: Vector3 = fwd_dir.cross(pole_dir)
		var bend_normal: Vector3
		if side_vec.length_squared() < 0.0001:
			bend_normal = Vector3.UP
		else:
			bend_normal = side_vec.normalized().cross(fwd_dir).normalized()

		# Law of cosines: distance along fwd_dir and perpendicular height along bend_normal
		var cos_a: float = clampf((l1 * l1 + dist * dist - l2 * l2) / maxf(2.0 * l1 * dist, 0.0001), -1.0, 1.0)
		var sin_a: float = sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
		var knee_skel: Vector3 = hip_skel + fwd_dir * (l1 * cos_a) + bend_normal * (l1 * sin_a)

		# Align Femur rest direction in Thorax space -> solved femur direction in Thorax space
		var femur_dir_thorax: Vector3 = (thorax_pose_inv.basis * (knee_skel - hip_skel)).normalized()
		var femur_rest_dir: Vector3 = leg["rest_femur_dir_in_thorax"]
		var q_thorax_delta := Quaternion(femur_rest_dir, femur_dir_thorax)
		var thorax_rest_b: Basis = leg["thorax_rest_basis"]
		var femur_rest_b: Basis = leg["femur_rest_basis"]
		var femur_rest_q: Quaternion = leg["rest_femur_rot"]
		# Convert delta in thorax_rest basis into femur bone-local rotation delta
		var local_delta_f: Quaternion = (femur_rest_b.inverse() * thorax_rest_b).get_rotation_quaternion() * q_thorax_delta * (thorax_rest_b.inverse() * femur_rest_b).get_rotation_quaternion()
		var solved_femur_rot: Quaternion = (femur_rest_q * local_delta_f).normalized()
		var anim_femur_rot: Quaternion = skeleton.get_bone_pose_rotation(femur_idx)
		skeleton.set_bone_pose_rotation(femur_idx, anim_femur_rot.slerp(solved_femur_rot, ik_weight))

		# Align Tibia after Femur pose update using posed femur global transform
		var femur_global_posed: Transform3D = skeleton.get_bone_global_pose(femur_idx)
		var vec_in_femur_posed: Vector3 = (femur_global_posed.basis.inverse() * (foot_skel - knee_skel)).normalized()
		var rest_tibia_dir: Vector3 = leg["rest_tibia_dir_in_femur"]
		var q_femur_delta := Quaternion(rest_tibia_dir, vec_in_femur_posed)
		var femur_to_world_rest: Basis = femur_rest_b
		var tibia_rest_b: Basis = leg["tibia_rest_basis"]
		var local_delta_t: Quaternion = (tibia_rest_b.inverse() * femur_to_world_rest).get_rotation_quaternion() * q_femur_delta * (femur_to_world_rest.inverse() * tibia_rest_b).get_rotation_quaternion()
		var solved_tibia_rot: Quaternion = (leg["rest_tibia_rot"] * local_delta_t).normalized()
		var anim_tibia_rot: Quaternion = skeleton.get_bone_pose_rotation(tibia_idx)
		skeleton.set_bone_pose_rotation(tibia_idx, anim_tibia_rot.slerp(solved_tibia_rot, ik_weight))
