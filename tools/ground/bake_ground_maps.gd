extends Node
## Bakes the two pictures the ground shaders look things up in:
##   godot --path . --rendering-driver opengl3_angle res://tools/ground/bake_ground_maps.tscn
## - art/textures/cell_noise.png: the random numbers of cell_noise.gdshaderinc. It needs a window, since the graphics
##   card works them out, and never has to run again.
## - levels/arena_blockout/textures/arena_lanes.png: metres to the edge of the nearest lane of the arena, from
##   ground_scatter.gd. Run it again after changing the lanes there.

const NOISE_PATH := "res://art/textures/cell_noise.png"
const LANES_PATH := "res://levels/arena_blockout/textures/arena_lanes.png"
const GroundScatter := preload("res://levels/arena_blockout/ground_scatter.gd")
const NOISE_CELLS := 256
## The numbers the ground had before they were baked, so it looks as it did.
const NOISE_CODE := "shader_type canvas_item;
render_mode unshaded, blend_disabled;
float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}
void fragment() {
	vec2 cell = floor(FRAGCOORD.xy);
	cell -= step(128.0, cell) * 256.0;
	COLOR = vec4(hash_cell(cell), hash_cell(cell + 19.7), 0.0, 1.0);
}"


func _ready() -> void:
	GroundScatter.lane_image().save_png(LANES_PATH)
	print("[bake] %s" % LANES_PATH)
	if DisplayServer.get_name() == "headless":
		print("[bake] no window: %s stays as it is" % NOISE_PATH)
	else:
		(await _noise()).save_png(NOISE_PATH)
		print("[bake] %s" % NOISE_PATH)
	get_tree().quit()


func _noise() -> Image:
	var view := SubViewport.new()
	view.size = Vector2i.ONE * NOISE_CELLS
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var sheet := ColorRect.new()
	sheet.size = view.size
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = NOISE_CODE
	sheet.material = material
	view.add_child(sheet)
	add_child(view)
	for i in 4:
		await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image
