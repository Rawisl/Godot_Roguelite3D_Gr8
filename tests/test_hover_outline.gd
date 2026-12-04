@tool
extends Node3D
## Preview for the hover edge glow. Open this scene, expand the Outline material in the
## Inspector and drag its shader parameters; the towers update in the editor viewport. Run as a
## scene it also checks which camera mode outlines a hovered tower.

const ARROW_TOWER := preload("res://entities/tower/arrow.tscn")
const ENEMY_BARS := preload("res://ui/hud/parts/enemy_bar_layer.tscn")

var _passed := 0
var _failed := 0

@export var outline: ShaderMaterial:
	set(value):
		outline = value
		_apply()

func _ready() -> void:
	_apply()
	if Engine.is_editor_hint():
		return
	_test_outline_follows_mode()
	print("test_hover_outline: %d passed, %d failed" % [_passed, _failed])

func _apply() -> void:
	if not is_inside_tree():
		return
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = outline

func _test_outline_follows_mode() -> void:
	var holder := Node.new()
	var selection := _unique(holder, SelectionController.new(), "SelectionController") as SelectionController
	var ring := _unique(holder, RangeRing.new(), "HoverRing") as RangeRing
	_unique(holder, Control.new(), "EnemyTooltip")
	for label in ["HoverName", "HoverHealth", "TooltipText"]:
		_unique(holder, Label.new(), label)
	_unique(holder, ProgressBar.new(), "HoverHealthBar")
	_unique(holder, ENEMY_BARS.instantiate(), "EnemyBarLayer")
	var highlight := HoverHighlight.new()
	holder.add_child(highlight)
	highlight.owner = holder
	add_child(holder)
	selection.set_process(false)
	var tower := ARROW_TOWER.instantiate() as Tower
	add_child(tower)

	selection.hovered = tower
	selection.hovered_changed.emit(tower)
	_expect(_outlined(tower) == 0, "frontline: a hovered tower has no outline")
	_expect(ring.visible, "frontline: the range ring still shows")
	EventBus.commander_mode_changed.emit(&"COMMANDER")
	_expect(_outlined(tower) > 0, "switching to commander outlines the hovered tower at once")
	_expect(ring.visible, "commander: the range ring shows")
	EventBus.commander_mode_changed.emit(&"FRONTLINE")
	_expect(_outlined(tower) == 0, "switching back removes the outline")
	selection.hovered = null
	selection.hovered_changed.emit(null)
	tower.free()
	holder.free()

func _unique(holder: Node, node: Node, node_name: String) -> Node:
	node.name = node_name
	holder.add_child(node)
	node.owner = holder
	node.unique_name_in_owner = true
	return node

func _outlined(root: Node) -> int:
	var count := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var overlay := mi.material_overlay as ShaderMaterial
		if overlay != null and overlay.shader == HoverHighlight.OUTLINE_SHADER:
			count += 1
	return count

func _expect(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		push_error("test_hover_outline FAILED: " + what)
