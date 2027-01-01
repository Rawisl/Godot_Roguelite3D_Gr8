extends SceneTree
## Paints the cave skeletons' colours into copies of KayKit's skeleton atlas (CC0):
##   godot --headless --path . -s res://tools/cave/bake_skeleton_variants.gd
## The atlas is a grid of 8 x 4 swatches; each look repaints a few of them, top to bottom.
## One metal, one cloth, one bone and eyes in the cloth's colour, so a unit reads at a glance.

const SOURCE := "res://contents/assets/characters/enemy and boss/textures/skeleton_texture_B.png"
const OUT := "res://levels/cave/enemies/textures/skeleton_%s.png"
const PALETTES := {
	# Miner.
	"tho_mo": {Vector2i(5, 0): ["2f7378", "173a44"], Vector2i(6, 0): ["4d5f86", "262f4a"],
		Vector2i(7, 0): ["6e5a48", "3b2e28"], Vector2i(7, 3): ["ffb52e", "ffb52e"],
		# Its helmet (skeleton_dress.gd, HELMET_CELLS), then the pick's wood and iron, the lamp and its light.
		Vector2i(4, 3): ["ffcb3d", "b9730f"], Vector2i(6, 3): ["ffcb3d", "b9730f"], Vector2i(5, 3): ["8a6630", "3d2a14"],
		Vector2i(0, 3): ["784c2b", "784c2b"], Vector2i(1, 3): ["70777f", "70777f"],
		Vector2i(2, 3): ["36364c", "36364c"], Vector2i(3, 3): ["a6853b", "a6853b"]},
	# Frost archer.
	"cung_bang": {Vector2i(2, 2): ["2b93a6", "0f3048"], Vector2i(2, 0): ["2b93a6", "0f3048"],
		Vector2i(1, 1): ["eefaff", "6ea6c8"], Vector2i(7, 0): ["43557c", "1d2542"],
		Vector2i(3, 0): ["c4e9f7", "3f6f9a"], Vector2i(6, 0): ["4d4566", "262139"],
		Vector2i(7, 1): ["8ff4ff", "1f86a8"], Vector2i(7, 3): ["4ff6ff", "4ff6ff"]},
	# Powder carrier.
	"thuoc_no": {Vector2i(2, 2): ["ee6a2a", "77190c"], Vector2i(2, 0): ["ee6a2a", "77190c"],
		Vector2i(1, 1): ["ecdcc4", "86644c"], Vector2i(7, 0): ["463a3e", "1b1418"],
		Vector2i(3, 0): ["8b817c", "363030"], Vector2i(6, 0): ["5a3a2c", "281a16"],
		Vector2i(7, 3): ["ff7a18", "ff7a18"],
		# The fuse and its spark.
		Vector2i(0, 3): ["362b17", "362b17"], Vector2i(3, 3): ["2a0400", "2a0400"]},
	# Jade guard.
	"ve_ngoc": {Vector2i(3, 0): ["7a859b", "343b50"], Vector2i(3, 1): ["7a859b", "343b50"],
		Vector2i(6, 2): ["7a859b", "343b50"], Vector2i(4, 0): ["474e62", "1d2130"],
		Vector2i(6, 0): ["474e62", "1d2130"], Vector2i(7, 0): ["474e62", "1d2130"],
		Vector2i(3, 2): ["474e62", "1d2130"], Vector2i(2, 2): ["238590", "0d303a"],
		Vector2i(1, 1): ["f1ebdd", "a79a86"], Vector2i(7, 3): ["5ff2ff", "5ff2ff"]},
}


func _init() -> void:
	var source := (load(SOURCE) as Texture2D).get_image()
	if source.is_compressed():
		source.decompress()
	source.convert(Image.FORMAT_RGBA8)
	var w := source.get_width() / 8
	var h := source.get_height() / 4
	for look: String in PALETTES:
		var image := source.duplicate() as Image
		image.clear_mipmaps()
		for cell: Vector2i in PALETTES[look]:
			var top := Color.html(PALETTES[look][cell][0])
			var bottom := Color.html(PALETTES[look][cell][1])
			for y in h:
				image.fill_rect(Rect2i(cell.x * w, cell.y * h + y, w, 1), top.lerp(bottom, float(y) / h))
		var error := image.save_png(OUT % look)
		print(look, " ", error_string(error))
	quit()
