extends Node
## Playtest of the chest screen and the skill collection. Press F6: the account holds 150 chests of
## each type and some shards, and the chest screen opens over a dark backdrop. Nothing is written to
## the real save: the save works on a copy in memory while this scene is open.


class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}
	func has_data() -> bool: return not stored.is_empty()
	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)
	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		last_error = OK
		return OK


var _real_repo: SaveRepository
var _real_data: Dictionary
var _real_can_write: bool
var _real_loaded_from: StringName
var _real_load_failure: StringName


func _ready() -> void:
	_real_repo = SaveManager.repository
	_real_data = SaveManager.data.duplicate(true)
	_real_can_write = SaveManager.can_write
	_real_loaded_from = SaveManager.loaded_from
	_real_load_failure = SaveManager.load_failure
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	SaveManager.can_write = true
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_chests(meta, &"ash", 150)
	SkillCollection.add_chests(meta, &"dusk", 150)
	for card_id: StringName in [&"whirlwind:C", &"sword_wave:C", &"firebomb:B", &"blade_rain:S"]:
		SkillCollection.add_shards(meta, card_id, 6)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.05, 0.05, 0.07)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var screen := (load("res://ui/screens/chest_screen.tscn") as PackedScene).instantiate()
	add_child(screen)


func _exit_tree() -> void:
	SaveManager.can_write = true
	SaveManager.set_repository(_real_repo)
	SaveManager.load_save()
	SaveManager.data = _real_data
	SaveManager.can_write = _real_can_write
	SaveManager.loaded_from = _real_loaded_from
	SaveManager.load_failure = _real_load_failure
