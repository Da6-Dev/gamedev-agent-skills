extends CanvasLayer
## Minimal test HUD displaying controls and live directional locomotion blend state.

@export var player_path: NodePath

@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel

var _player: KnightPlayer


func _ready() -> void:
	if not player_path.is_empty():
		_player = get_node_or_null(player_path) as KnightPlayer


func _process(_delta: float) -> void:
	if not _player or not status_label:
		return
	var state: StringName = _player.get_current_anim_state()
	var blend: Vector2 = _player.get_blend_position()
	var spd: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var weapon_str: String = "Guardando..." if _player.is_sheathing_mace() else ("Sacando..." if _player.is_drawing_mace() else ("Na mão" if _player.is_mace_equipped() else "No cinto"))
	status_label.text = "Estado: %s  |  Blend: (%.2f, %.2f)  |  Velocidade: %.2f m/s  |  Clava: %s" % [
		String(state), blend.x, blend.y, spd, weapon_str
	]
