extends Node
## Switch builds only: the run's HUD is most of what the console draws in 2D, and little of it moves. It is drawn into a
## picture of its own every other frame, and each frame lays that picture down in one go. Touch still reaches it: only
## where the layer draws changes, not where its nodes are. What hangs over units and places keeps to every frame.

const HUD := ^"Hud"
const EVERY := 2
## Under Hud/Root, drawn straight to the screen: they follow the map.
const FOLLOWING: Array[NodePath] = [^"Root/TowerBarLayer", ^"Root/EnemyBarLayer", ^"Root/OffscreenIndicators"]
## While one of these shows, the HUD is drawn the usual way: it reads the picture of the map behind it.
const READS_SCREEN: Array[NodePath] = [^"Root/WeaponOverlay", ^"Root/RevivePick"]

var on := true
var _hud: CanvasLayer
var _view: SubViewport
var _sheet: CanvasLayer
var _picture: TextureRect
var _under: CanvasLayer
var _count := 0
var _apart := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	# After the HUD has laid itself out.
	process_priority = 1000
	set_process(false)
	if OS.has_feature("switch"):
		get_tree().scene_changed.connect(_on_scene_changed)


func _on_scene_changed() -> void:
	_drop()
	var scene := get_tree().current_scene
	if scene == null or not RunLoader.is_run_scene(scene.scene_file_path):
		return
	while ScreenManager.is_fading():
		await get_tree().process_frame
	if not is_instance_valid(scene) or scene != get_tree().current_scene:
		return
	_hud = scene.get_node_or_null(HUD) as CanvasLayer
	if _hud == null:
		return
	_view = SubViewport.new()
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.size_2d_override_stretch = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_under = CanvasLayer.new()
	_under.layer = _hud.layer
	add_child(_under)
	# After it, so the HUD lies over the bars.
	_sheet = CanvasLayer.new()
	_sheet.layer = _hud.layer
	add_child(_sheet)
	_picture = TextureRect.new()
	_picture.texture = _view.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := CanvasItemMaterial.new()
	paint.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_picture.material = paint
	_sheet.add_child(_picture)
	_hud.tree_exiting.connect(_drop, CONNECT_ONE_SHOT)
	set_process(true)


func _process(_delta: float) -> void:
	var apart := on and _hud.visible and not READS_SCREEN.any(func(path: NodePath) -> bool:
		var node := _hud.get_node_or_null(path) as CanvasItem
		return node != null and node.is_visible_in_tree())
	if apart != _apart:
		_set_apart(apart)
	if not _apart:
		return
	var root := get_tree().root
	if _view.size != root.size:
		_view.size = root.size
	_view.size_2d_override = Vector2i(root.get_visible_rect().size)
	_count += 1
	if _count % EVERY == 0:
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _set_apart(apart: bool) -> void:
	_apart = apart
	_sheet.visible = apart
	_hud.custom_viewport = _view if apart else get_tree().root
	for path in FOLLOWING:
		var item := _hud.get_node_or_null(path) as CanvasItem
		if item != null:
			RenderingServer.canvas_item_set_parent(item.get_canvas_item(),
					_under.get_canvas() if apart else (item.get_parent() as CanvasItem).get_canvas_item())
	_count = EVERY - 1


func _drop() -> void:
	set_process(false)
	if is_instance_valid(_hud) and _apart:
		_hud.custom_viewport = get_tree().root
	_apart = false
	_hud = null
	for node: Node in [_view, _sheet, _under]:
		if is_instance_valid(node):
			node.queue_free()
