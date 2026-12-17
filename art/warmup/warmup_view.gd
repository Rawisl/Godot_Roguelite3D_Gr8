class_name WarmupView
extends RefCounted
## The hidden SubViewport the warm-ups draw in, and the wait for a frame to have been drawn.
## A view copies the main viewport's shadow atlas, MSAA and 3D scaling, so the shaders it compiles
## are the ones the game then uses; its size only needs to keep the camera's framing.

## Height of a view that must keep the window's framing; its width follows the window's aspect.
const FRAMED_HEIGHT := 128
## Size of a view whose camera only looks at what the warm-up puts in front of it.
const SMALL := Vector2i(64, 64)


## A view not yet in the tree. `framed` keeps the window's aspect (at FRAMED_HEIGHT pixels high), so
## a scene seen through a camera of its own culls as it would in the window.
static func make(view_name: String, main: Viewport, own_world: bool, framed := false) -> SubViewport:
	var view := SubViewport.new()
	view.name = view_name
	view.size = SMALL
	if framed:
		var window := main.get_visible_rect().size
		var aspect := window.x / maxf(window.y, 1.0)
		view.size = Vector2i(maxi(roundi(FRAMED_HEIGHT * aspect), 1), FRAMED_HEIGHT)
	view.own_world_3d = own_world
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.process_mode = Node.PROCESS_MODE_ALWAYS
	view.positional_shadow_atlas_size = main.positional_shadow_atlas_size
	view.positional_shadow_atlas_16_bits = main.positional_shadow_atlas_16_bits
	view.msaa_3d = main.msaa_3d
	view.scaling_3d_mode = main.scaling_3d_mode
	view.scaling_3d_scale = main.scaling_3d_scale
	return view


## Returns once a frame has been drawn (the next process frame when headless, with no drawing).
static func frame_drawn(tree: SceneTree) -> void:
	if DisplayServer.get_name() == "headless":
		await tree.process_frame
	else:
		await RenderingServer.frame_post_draw
