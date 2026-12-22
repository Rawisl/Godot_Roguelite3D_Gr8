extends SceneTree
## Bakes the recoloured pictures of the cave's composite monsters (levels/cave/enemies/
## composite_model.gd): each source atlas mapped by lightness from a dark colour to a light one.
## Run: godot --headless --path . -s res://tools/cave/bake_composite_textures.gd, then --import.

const CHARS := "res://contents/assets/characters/"
const OUT := "res://levels/cave/enemies/textures/%s.png"
## name -> [source picture, dark, light]
const BAKES := {
	"ice_golem": [CHARS + "enemy and boss/characters/gltf/Skeleton_Golem_skeleton_texture_A.png",
			Color(0.03, 0.1, 0.22), Color(0.66, 0.9, 1.0)],
	"ice_bones": [CHARS + "enemy and boss/textures/skeleton_texture_A.png",
			Color(0.07, 0.2, 0.33), Color(0.74, 0.95, 1.0)],
	"armour_steel": [CHARS + "commander/Characters/gltf/knight_texture.png",
			Color(0.03, 0.04, 0.08), Color(0.55, 0.62, 0.76)],
}


func _initialize() -> void:
	for name: String in BAKES:
		var bake: Array = BAKES[name]
		var image := (load(bake[0]) as Texture2D).get_image()
		image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		if image.get_width() > 512:
			image.resize(512, 512)
		for y in image.get_height():
			for x in image.get_width():
				var tone := image.get_pixel(x, y).get_luminance()
				image.set_pixel(x, y, (bake[1] as Color).lerp(bake[2], tone))
		image.save_png(OUT % name)
		print("baked ", name, " ", image.get_size())
	quit()
