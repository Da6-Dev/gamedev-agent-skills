@tool
extends EditorScenePostImport
## Standardized Blender -> Godot (.glb) post-importer for characters and weapons.
## - Binds shared external .tres materials by mesh/material name (no duplicate textures).
## - Applies deterministic animation loop modes (LOOP_LINEAR vs LOOP_NONE) automatically.

const EXTERNAL_MATERIALS: Dictionary = {
	"SM_Knight": "res://assets/characters/knight/materials/knight_material.tres",
	"SM_Armor_Head": "res://assets/characters/knight/materials/knight_material.tres",
	"SM_Armor_Chest": "res://assets/characters/knight/materials/knight_material.tres",
	"SM_Armor_Arms": "res://assets/characters/knight/materials/knight_material.tres",
	"SM_Armor_Legs": "res://assets/characters/knight/materials/knight_material.tres",
	"M_Knight_Atlas": "res://assets/characters/knight/materials/knight_material.tres",
	"knight": "res://assets/characters/knight/materials/knight_material.tres",
	"SM_BaseHead": "res://assets/characters/knight/materials/base_cloth_material.tres",
	"SM_BaseTorso": "res://assets/characters/knight/materials/base_cloth_material.tres",
	"SM_BaseArms": "res://assets/characters/knight/materials/base_cloth_material.tres",
	"SM_BaseLegs": "res://assets/characters/knight/materials/base_cloth_material.tres",
	"M_BaseCloth_Atlas": "res://assets/characters/knight/materials/base_cloth_material.tres",
	"SM_Cape": "res://assets/characters/knight/materials/cape_material.tres",
	"M_Cape_Atlas": "res://assets/characters/knight/materials/cape_material.tres",
	"SM_Spider": "res://assets/enemies/spider/materials/spider_material.tres",
	"M_Spider_Atlas": "res://assets/enemies/spider/materials/spider_material.tres",
	"SM_Mace": "res://assets/weapons/mace/materials/mace_material.tres",
	"SM_BeltChain": "res://assets/weapons/mace/materials/mace_material.tres",
	"mace": "res://assets/weapons/mace/materials/mace_material.tres",
}

const ONE_SHOT_KEYWORDS: Array[String] = [
	"Attack",
	"Dodge",
	"Jump",
	"Land",
	"Hit_React",
	"Draw",
	"Sheathe",
	"Heal",
	"Crouch_Down",
	"Crouch_Up",
	"Telegraph",
	"Lunge",
	"Spit",
	"Evade",
	"Death",
]

const LOOP_KEYWORDS: Array[String] = [
	"Idle",
	"Walk",
	"Run",
	"Turn",
	"Fall",
	"Crouch_Idle",
]


func _post_import(scene: Node) -> Object:
	_apply_materials_recursive(scene)
	_configure_animations_recursive(scene)
	return scene


func _apply_materials_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh:
			var mat_path: String = _resolve_material_path(mesh_node)
			if not mat_path.is_empty() and ResourceLoader.exists(mat_path):
				var mat: Material = load(mat_path) as Material
				if mat:
					for surf_idx: int in mesh_node.mesh.get_surface_count():
						mesh_node.mesh.surface_set_material(surf_idx, mat)

	for child: Node in node.get_children():
		_apply_materials_recursive(child)


func _resolve_material_path(mesh_node: MeshInstance3D) -> String:
	if EXTERNAL_MATERIALS.has(mesh_node.name):
		return String(EXTERNAL_MATERIALS[mesh_node.name])
	if mesh_node.mesh and mesh_node.mesh.get_surface_count() > 0:
		var surf_mat: Material = mesh_node.mesh.surface_get_material(0)
		if surf_mat and EXTERNAL_MATERIALS.has(surf_mat.resource_name):
			return String(EXTERNAL_MATERIALS[surf_mat.resource_name])
	return ""


func _configure_animations_recursive(node: Node) -> void:
	if node is AnimationPlayer:
		var anim_player := node as AnimationPlayer
		for anim_name: StringName in anim_player.get_animation_list():
			var anim: Animation = anim_player.get_animation(anim_name)
			if anim:
				anim.loop_mode = _resolve_loop_mode(String(anim_name))

	for child: Node in node.get_children():
		_configure_animations_recursive(child)


func _resolve_loop_mode(anim_name: String) -> Animation.LoopMode:
	for kw: String in ONE_SHOT_KEYWORDS:
		if anim_name.contains(kw):
			return Animation.LOOP_NONE
	for kw: String in LOOP_KEYWORDS:
		if anim_name.contains(kw):
			return Animation.LOOP_LINEAR
	return Animation.LOOP_NONE
