extends Node
## Switch builds only: hides the scenery of the arena that nothing walks into or reads, for the console's small graphics
## chip. The camera there is the locked top-down one, so the far mountains and forest are never in the frame, and the
## houses are the town's backdrop. Hidden, not freed: other scripts still find the nodes they name.

const RUN_SCENE := "main.tscn"
const ARENA := ^"LevelHolder/Level/Arena"
## Parts under Arena without a body of their own. The fortress, its gate, the stalls and their fence stay.
const HIDDEN := {
	"ground bits": [^"Terrain/GroundScatter"],
	"mountains": [^"MountainRanges"],
	"forest and meadows": [^"OldForest", ^"RiverMeadows"],
	"houses": [^"FortressQuarter/NorthWard", ^"FortressQuarter/WestWard", ^"FortressQuarter/SouthWard", ^"FortressQuarter/InfillNearGate"],
}


func _ready() -> void:
	if OS.has_feature("switch"):
		get_tree().scene_changed.connect(_lighten)


func _lighten() -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path.get_file() != RUN_SCENE:
		return
	for part: String in HIDDEN:
		show_part(scene, part, false)


static func show_part(scene: Node, part: String, on: bool) -> void:
	for path: NodePath in HIDDEN[part]:
		var node := scene.get_node_or_null(NodePath(String(ARENA) + "/" + String(path))) as Node3D
		if node == null:
			push_warning("SwitchLightMap: no %s in the arena" % path)
			continue
		node.visible = on
