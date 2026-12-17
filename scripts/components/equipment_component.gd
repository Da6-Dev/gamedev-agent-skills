class_name EquipmentComponent
extends Node
## Manages modular character equipment slots (HEAD, CHEST, ARMS, LEGS, CAPE) on a Skeleton3D,
## supporting built-in modular meshes, external GLB scenes, material overrides, base-part hiding, and SpringBone cape physics.

signal slot_changed(slot: int, item: EquipmentItemData)
signal equipment_changed()

const DEFAULT_BASE_MESH_NAMES: Array[StringName] = [
	&"SM_BaseHead",
	&"SM_BaseTorso",
	&"SM_BaseArms",
	&"SM_BaseLegs",
]

const DEFAULT_ARMOR_MESH_NAMES: Array[StringName] = [
	&"SM_Armor_Head",
	&"SM_Armor_Chest",
	&"SM_Armor_Arms",
	&"SM_Armor_Legs",
	&"SM_Cape",
]

@export var skeleton: Skeleton3D
@export var cape_spring: SpringBoneSimulator3D
@export var health_component: HealthComponent
@export var starting_equipment: Array[EquipmentItemData] = []

var _equipped: Dictionary = {} # EquipmentItemData.Slot -> EquipmentItemData
var _mesh_by_name: Dictionary = {} # StringName -> MeshInstance3D
var _default_materials: Dictionary = {} # StringName -> Material
var _attached_external: Dictionary = {} # EquipmentItemData.Slot -> Array[MeshInstance3D]
var _base_max_health: float = 100.0


func _ready() -> void:
	if health_component:
		_base_max_health = health_component.max_health
	_index_skeleton_meshes()
	for item: EquipmentItemData in starting_equipment:
		if item:
			_equipped[item.slot] = item
	_refresh_visuals_and_stats()


func setup(p_skeleton: Skeleton3D, p_cape_spring: SpringBoneSimulator3D = null, p_health: HealthComponent = null) -> void:
	skeleton = p_skeleton
	cape_spring = p_cape_spring
	health_component = p_health
	if health_component:
		_base_max_health = health_component.max_health
	_index_skeleton_meshes()
	_refresh_visuals_and_stats()


func _index_skeleton_meshes() -> void:
	_mesh_by_name.clear()
	_default_materials.clear()
	if not skeleton:
		return
	for child: Node in skeleton.get_children():
		if child is MeshInstance3D:
			var mi: MeshInstance3D = child
			var key := StringName(mi.name)
			_mesh_by_name[key] = mi
			if mi.mesh and mi.mesh.get_surface_count() > 0:
				_default_materials[key] = mi.get_surface_override_material(0)
			else:
				_default_materials[key] = null


func equip_item(item: EquipmentItemData) -> void:
	if not item:
		return
	var prev: Variant = _equipped.get(item.slot, null)
	if prev == item:
		return
	_clear_external_for_slot(item.slot)
	_equipped[item.slot] = item
	_refresh_visuals_and_stats()
	slot_changed.emit(int(item.slot), item)
	equipment_changed.emit()


func unequip_slot(slot: EquipmentItemData.Slot) -> void:
	if not _equipped.has(slot):
		return
	_clear_external_for_slot(slot)
	_equipped.erase(slot)
	_refresh_visuals_and_stats()
	slot_changed.emit(int(slot), null)
	equipment_changed.emit()


func toggle_item(item: EquipmentItemData) -> bool:
	if not item:
		return false
	var current: EquipmentItemData = get_equipped_item(item.slot)
	if current == item:
		unequip_slot(item.slot)
		return false
	equip_item(item)
	return true


func clear_all() -> void:
	if _equipped.is_empty():
		return
	var cleared_slots: Array[int] = []
	for slot_key: Variant in _equipped.keys():
		if slot_key is int:
			var s_id: int = slot_key
			_clear_external_for_slot(s_id)
			cleared_slots.append(s_id)
	_equipped.clear()
	_refresh_visuals_and_stats()
	for s_id: int in cleared_slots:
		slot_changed.emit(s_id, null)
	equipment_changed.emit()


func equip_loadout(items: Array[EquipmentItemData]) -> void:
	for slot_key: Variant in _equipped.keys():
		if slot_key is int:
			_clear_external_for_slot(slot_key)
	_equipped.clear()
	for item: EquipmentItemData in items:
		if item:
			_equipped[int(item.slot)] = item
	_refresh_visuals_and_stats()
	for slot_val: int in [
		EquipmentItemData.Slot.HEAD,
		EquipmentItemData.Slot.CHEST,
		EquipmentItemData.Slot.ARMS,
		EquipmentItemData.Slot.LEGS,
		EquipmentItemData.Slot.CAPE,
	]:
		var eq_var: Variant = _equipped.get(slot_val, null)
		var eq: EquipmentItemData = eq_var if eq_var is EquipmentItemData else null
		slot_changed.emit(slot_val, eq)
	equipment_changed.emit()


func get_equipped_item(slot: EquipmentItemData.Slot) -> EquipmentItemData:
	var val: Variant = _equipped.get(int(slot), null)
	return val if val is EquipmentItemData else null


func is_slot_equipped(slot: EquipmentItemData.Slot) -> bool:
	var key: int = int(slot)
	return _equipped.has(key) and _equipped[key] != null


func get_equipped_count() -> int:
	return _equipped.size()


func get_total_damage_reduction() -> float:
	var total: float = 0.0
	for item_var: Variant in _equipped.values():
		if item_var is EquipmentItemData:
			var item: EquipmentItemData = item_var
			total += item.damage_reduction
	return clampf(total, 0.0, 0.75)


func get_total_bonus_health() -> float:
	var total: float = 0.0
	for item_var: Variant in _equipped.values():
		if item_var is EquipmentItemData:
			var item: EquipmentItemData = item_var
			total += item.bonus_max_health
	return maxf(0.0, total)


func get_total_weight() -> float:
	var total: float = 0.0
	for item_var: Variant in _equipped.values():
		if item_var is EquipmentItemData:
			var item: EquipmentItemData = item_var
			total += item.weight
	return maxf(0.0, total)


func get_equipment_summary() -> String:
	if _equipped.is_empty():
		return "Roupa Básica (Sem Armadura)"
	var parts: Array[String] = []
	for slot_val: int in [
		EquipmentItemData.Slot.HEAD,
		EquipmentItemData.Slot.CHEST,
		EquipmentItemData.Slot.ARMS,
		EquipmentItemData.Slot.LEGS,
		EquipmentItemData.Slot.CAPE,
	]:
		var eq_var: Variant = _equipped.get(slot_val, null)
		if eq_var is EquipmentItemData:
			var item: EquipmentItemData = eq_var
			parts.append(item.display_name if not item.display_name.is_empty() else String(item.item_id))
	return ", ".join(parts)


func _refresh_visuals_and_stats() -> void:
	# 1. Reset built-in modular armor/cape meshes to hidden and restore default overrides
	for mesh_name: StringName in DEFAULT_ARMOR_MESH_NAMES:
		var mi: MeshInstance3D = _get_mesh(mesh_name)
		if mi:
			mi.visible = false
			if mi.mesh and mi.mesh.get_surface_count() > 0:
				var def_mat: Variant = _default_materials.get(mesh_name, null)
				mi.set_surface_override_material(0, def_mat if def_mat is Material else null)

	# 2. Collect hidden base parts & show/mount equipped visuals
	var hidden_base: Dictionary = {}
	for slot_val: Variant in _equipped.keys():
		var item_var: Variant = _equipped[slot_val]
		if not (item_var is EquipmentItemData):
			continue
		var item: EquipmentItemData = item_var
		for hide_name: StringName in item.hides_base_parts:
			hidden_base[hide_name] = true
		if item.external_scene and skeleton:
			_ensure_external_mounted(item.slot, item)
		for target_name: StringName in item.target_mesh_names:
			var mi: MeshInstance3D = _get_mesh(target_name)
			if mi:
				mi.visible = true
				if item.material_override and mi.mesh and mi.mesh.get_surface_count() > 0:
					mi.set_surface_override_material(0, item.material_override)

	# 3. Show/hide base character meshes so unarmored clothes show cleanly and closed armor never clips
	for base_name: StringName in DEFAULT_BASE_MESH_NAMES:
		var base_mi: MeshInstance3D = _get_mesh(base_name)
		if base_mi:
			base_mi.visible = not hidden_base.has(base_name)

	# 4. Sync SpringBone cape physics active state
	if cape_spring:
		cape_spring.active = is_slot_equipped(EquipmentItemData.Slot.CAPE)

	# 5. Sync HealthComponent bonus HP & armor mitigation
	if health_component:
		var prev_ratio: float = health_component.get_ratio()
		health_component.max_health = _base_max_health + get_total_bonus_health()
		health_component.current_health = clampf(health_component.max_health * prev_ratio, 0.0, health_component.max_health)
		health_component.damage_reduction = get_total_damage_reduction()
		health_component.health_changed.emit(health_component.current_health, health_component.max_health)


func _get_mesh(mesh_name: StringName) -> MeshInstance3D:
	var val: Variant = _mesh_by_name.get(mesh_name, null)
	if val is MeshInstance3D:
		return val
	if skeleton:
		var found: Node = skeleton.get_node_or_null(NodePath(String(mesh_name)))
		if found is MeshInstance3D:
			var mi: MeshInstance3D = found
			_mesh_by_name[mesh_name] = mi
			return mi
	return null


func _clear_external_for_slot(slot_id: int) -> void:
	if not _attached_external.has(slot_id):
		return
	var nodes_var: Variant = _attached_external[slot_id]
	if nodes_var is Array:
		for n_var: Variant in nodes_var:
			if n_var is Node:
				var node_ref: Node = n_var
				if is_instance_valid(node_ref):
					node_ref.queue_free()
	_attached_external.erase(slot_id)


func _ensure_external_mounted(slot_id: int, item: EquipmentItemData) -> void:
	if _attached_external.has(slot_id):
		return
	if not skeleton or not item.external_scene:
		return
	var inst: Node = item.external_scene.instantiate()
	var attached: Array[MeshInstance3D] = []
	_collect_and_attach_meshes(inst, item, attached)
	inst.free()
	_attached_external[slot_id] = attached


func _collect_and_attach_meshes(node: Node, item: EquipmentItemData, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var src_mi: MeshInstance3D = node
		if item.target_mesh_names.is_empty() or item.target_mesh_names.has(StringName(src_mi.name)):
			var clone_mi := MeshInstance3D.new()
			clone_mi.name = "Ext_%s_%s" % [String(item.item_id), src_mi.name]
			clone_mi.mesh = src_mi.mesh
			if item.material_override:
				clone_mi.set_surface_override_material(0, item.material_override)
			elif src_mi.get_surface_override_material(0):
				clone_mi.set_surface_override_material(0, src_mi.get_surface_override_material(0))
			if src_mi.skin:
				clone_mi.skin = _remap_skin_to_skeleton(src_mi.skin)
			skeleton.add_child(clone_mi)
			clone_mi.skeleton = NodePath("..")
			out_list.append(clone_mi)
	for child: Node in node.get_children():
		_collect_and_attach_meshes(child, item, out_list)


func _remap_skin_to_skeleton(src_skin: Skin) -> Skin:
	if not skeleton or not src_skin:
		return src_skin
	var remapped := Skin.new()
	var count: int = src_skin.get_bind_count()
	for i: int in count:
		var bname: StringName = src_skin.get_bind_name(i)
		var pose: Transform3D = src_skin.get_bind_pose(i)
		var bone_idx: int = skeleton.find_bone(String(bname))
		remapped.add_named_bind(bname, pose)
		if bone_idx >= 0:
			remapped.set_bind_bone(i, -1) # Use named bind matching Skeleton3D bone names
	return remapped
