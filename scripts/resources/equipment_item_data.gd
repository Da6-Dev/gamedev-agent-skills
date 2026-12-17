class_name EquipmentItemData
extends Resource
## Data container defining a customizable equipment piece (armor slot, cape, material variant, or external GLB mesh).

enum Slot { HEAD, CHEST, ARMS, LEGS, CAPE }

@export var item_id: StringName = &""
@export var display_name: String = ""
@export var slot: Slot = Slot.CHEST
@export var target_mesh_names: Array[StringName] = []
@export var hides_base_parts: Array[StringName] = []
@export var material_override: Material
@export var external_scene: PackedScene
@export_range(0.0, 200.0, 0.5) var bonus_max_health: float = 0.0
@export_range(0.0, 0.75, 0.01) var damage_reduction: float = 0.0
@export_range(0.0, 30.0, 0.5) var weight: float = 0.0


static func create(
	p_id: StringName,
	p_name: String,
	p_slot: Slot,
	p_targets: Array[StringName],
	p_hides_base: Array[StringName] = [],
	p_mat: Material = null,
	p_dmg_reduction: float = 0.0,
	p_weight: float = 0.0,
	p_bonus_hp: float = 0.0,
	p_external_scene: PackedScene = null
) -> EquipmentItemData:
	var item := EquipmentItemData.new()
	item.item_id = p_id
	item.display_name = p_name
	item.slot = p_slot
	item.target_mesh_names = p_targets.duplicate()
	item.hides_base_parts = p_hides_base.duplicate()
	item.material_override = p_mat
	item.damage_reduction = p_dmg_reduction
	item.weight = p_weight
	item.bonus_max_health = p_bonus_hp
	item.external_scene = p_external_scene
	return item


static func slot_label(p_slot: Slot) -> String:
	match p_slot:
		Slot.HEAD:
			return "Elmo"
		Slot.CHEST:
			return "Peitoral"
		Slot.ARMS:
			return "Braços"
		Slot.LEGS:
			return "Pernas"
		Slot.CAPE:
			return "Capa"
	return "Slot"
