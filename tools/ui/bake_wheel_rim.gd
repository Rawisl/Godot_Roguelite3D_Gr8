extends SceneTree
## Bakes the hammered rim of a card of the boss wheel (the one ChestTile draws) into art/ui/chest/wheel_rim.png, in
## grey, to be tinted with the colour of a tier. As a picture the rims of the whole strip are one draw call.
## Run (needs a window): godot --path . --script res://tools/ui/bake_wheel_rim.gd

const TARGET := "res://art/ui/chest/wheel_rim.png"
const SIZE := Vector2(236, 300)
## Below the card: its shadow.
const SHADOW := 3.0
const CORNER := 7.0
const WIDTH := 5.0
const INK := Color("120a06")
const SHADE := Color(0.0, 0.0, 0.0, 0.4)
## Drawn this many times as large, kept at PICTURE_SCALE of the wood pictures.
const DRAWN := 4.5


func _init() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(((SIZE + Vector2(0.0, SHADOW)) * DRAWN).ceil())
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rim := Control.new()
	rim.scale = Vector2.ONE * DRAWN
	rim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rim.draw.connect(_draw_rim.bind(rim))
	view.add_child(rim)
	root.add_child(view)
	for i in 4:
		await process_frame
	var picture := view.get_texture().get_image()
	var kept := Vector2i(((SIZE + Vector2(0.0, SHADOW)) * ChestPlate.PICTURE_SCALE).ceil())
	picture.resize(kept.x, kept.y, Image.INTERPOLATE_LANCZOS)
	picture.save_png(TARGET)
	print("saved ", TARGET, " ", picture.get_size())
	quit()


func _draw_rim(rim: Control) -> void:
	var mesh := WoodMesh.new(rim.get_canvas_item())
	var card := Rect2(Vector2.ZERO, SIZE)
	var face := ChestPlate.cut(card, CORNER)
	mesh.band(ChestPlate.cut(Rect2(Vector2.ZERO, SIZE + Vector2(0.0, SHADOW)), CORNER), face, SHADE, SHADE)
	var metal := card.grow(-1.5)
	var inside := ChestPlate.cut(metal, CORNER - 0.5)
	mesh.band(face, inside, INK, INK)
	var hole := metal.grow(-WIDTH)
	var turn := maxf(CORNER - WIDTH * 0.6, 1.0)
	var mouth := ChestPlate.cut(hole, turn)
	mesh.band(mouth, ChestPlate.cut(hole.grow(-1.5), turn), INK, INK)
	mesh.band(inside, mouth, Color.WHITE, Color.WHITE, ChestPlate.IRON.get_rid(), metal.position, maxf(metal.size.x, metal.size.y))
	mesh.flush()
