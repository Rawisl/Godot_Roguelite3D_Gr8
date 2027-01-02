class_name IceBlocks
extends MultiMeshInstance3D
## Every block of ice there is round a frozen enemy (IceBlock): one draw call for a whole crowd.

const BLOCK := preload("res://art/vfx/frost_sword/ice_block.tscn")
const LOOK := preload("res://art/materials/frost_sword_block.tres")
## Blocks of ice at once; more frozen enemies than that only wear the ice over their body.
const MOST := 24
## Every IceBlocks there is, so that one enemy stands in one block whoever froze it.
const GROUP := &"ice_blocks"

## Who froze them, for the sound of the ice as it breaks; null is this player's commander.
var holder: Node3D

var _blocks: Array[IceBlock] = []
var _clock := 0.0


func _ready() -> void:
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	add_to_group(GROUP)
	# After the blocks have moved with their enemies.
	process_priority = 1
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-200.0, -20.0, -200.0), Vector3(400.0, 60.0, 400.0))
	material_override = LOOK
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = IceBlock.shape()
	multimesh.instance_count = MOST
	hide()


## Closes one round an enemy that was frozen just now, unless it stands in one.
func wrap(enemy: Enemy) -> void:
	if get_tree().get_nodes_in_group(GROUP).any(func(other: IceBlocks) -> bool: return other.holds(enemy)):
		return
	var block: IceBlock = null
	for each in _blocks:
		if each.is_free():
			block = each
			break
	if block == null:
		if _blocks.size() >= MOST:
			return
		block = BLOCK.instantiate() as IceBlock
		add_child(block)
		_blocks.append(block)
	block.holder = holder
	block.wrap(enemy)
	_show_them()


func holds(enemy: Enemy) -> bool:
	return _blocks.any(func(block: IceBlock) -> bool: return block.holds(enemy))


## Enemies that stand in a block of ice now.
func count() -> int:
	return _blocks.filter(func(block: IceBlock) -> bool: return block.is_whole()).size()


func _process(delta: float) -> void:
	if visible:
		_clock += delta
		_show_them()


func _show_them() -> void:
	var shown := 0
	# A block that has broken still throws its splinters, so this stays visible with them.
	var busy := false
	for block in _blocks:
		busy = busy or not block.is_free()
		if block.has_ice():
			multimesh.set_instance_transform(shown, block.ice_place())
			multimesh.set_instance_custom_data(shown, block.ice_state())
			shown += 1
	multimesh.visible_instance_count = shown
	visible = busy
	ShaderParams.set_param(self, &"clock", _clock)
