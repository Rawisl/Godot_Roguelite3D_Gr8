class_name WarmupView
extends RefCounted
## The hidden SubViewport the warm-ups draw in, and the wait for a frame to have been drawn.
## A view copies the main viewport's shadow atlas, MSAA and 3D scaling, so the shaders it compiles
## are the ones the game then uses; its size only needs to keep the camera's framing.

## Height of a view that must keep the window's framing; its width follows the window's aspect.
const FRAMED_HEIGHT := 128
## Size of a view whose camera only looks at what the warm-up puts in front of it.
const SMALL := Vector2i(64, 64)
## A view of this size is one the patched Web template may compile for while the game is in use; the
## engine knows it by the size (ShaderGLES3::HIDDEN_VIEW_*).
const HIDDEN_SIZE := Vector2i(61, 59)
## Real seconds with no program finishing after which a wait on background compiles is given up.
static var stall_seconds := 20.0

## Answers shaders_pending() in place of the browser; for tests.
static var pending_source := Callable()
## Nodes now asking for background compiles; see allow_background.
static var _asking := 0
## Nodes now asking for them in hidden views only; see allow_background_hidden.
static var _asking_hidden := 0
## Runs in the tree that let effects come in late; see allow_background_effects.
static var _asking_effects := 0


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


## Lets the patched Web template compile in the background for as long as owner is in the tree.
## Only for work a loading screen covers: a mesh whose program is not ready is not drawn. At any
## other time the engine compiles as the stock one does.
static func allow_background(owner: Node) -> void:
	# The count drops on tree_exiting, which a node that never entered the tree does not send.
	assert(owner.is_inside_tree())
	_set_asking(1)
	owner.tree_exiting.connect(_set_asking.bind(-1), CONNECT_ONE_SHOT)


static func background_allowed() -> bool:
	return _asking > 0


## True on a Web template that can compile in the background for hidden views alone.
static func compiles_hidden_views() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("window.godotShadersHiddenViews === true", true))


## True where shaders can be drawn behind a screen the player is using without stopping it. On the stock
## Web template each new shader freezes the page until it is compiled, so there they wait for a loading
## screen.
static func can_warm_in_use() -> bool:
	return not OS.has_feature("web") or compiles_hidden_views()


## Lets that template compile in the background, for views of HIDDEN_SIZE only, for as long as owner
## is in the tree. The player may be using the game meanwhile: what they see compiles as usual and
## is never left out.
static func allow_background_hidden(owner: Node) -> void:
	assert(owner.is_inside_tree())
	_set_asking(0, 1)
	owner.tree_exiting.connect(_set_asking.bind(0, -1), CONNECT_ONE_SHOT)


## Lets an effect or a shadow that no warm-up drew compile while the game goes on, for as long as owner (the run) is in
## the tree: it shows a few frames late instead of holding the page until its shader is ready. Solid things still wait.
## On other builds it changes nothing.
static func allow_background_effects(owner: Node) -> void:
	assert(owner.is_inside_tree())
	_set_asking(0, 0, 1)
	owner.tree_exiting.connect(_set_asking.bind(0, 0, -1), CONNECT_ONE_SHOT)


static func _set_asking(step: int, hidden_step := 0, effects_step := 0) -> void:
	_asking += step
	_asking_hidden += hidden_step
	_asking_effects += effects_step
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.godotShadersBackground = %s" % _asked(), true)


## What the page is told: true for everything, 3 for effects, shadows and hidden views, 2 for hidden views alone.
static func _asked() -> String:
	if _asking > 0:
		return "true"
	# Only the project's own shader layer knows effects.
	if _asking_effects > 0:
		return "window.godotShadersEffects === true ? 3 : %s" % ("2" if _asking_hidden > 0 else "false")
	return "2" if _asking_hidden > 0 else "false"


## Shader programs the browser is still compiling in the background. Only the project's patched Web
## template does that (kept outside this repository): a mesh whose program is not ready is left out of the frame
## instead of freezing it, and the engine counts them in window.godotShadersPending. -1 on any other
## build, where a shader compiles inside the frame that first draws it.
static func shaders_pending() -> int:
	if pending_source.is_valid():
		return pending_source.call()
	if not OS.has_feature("web"):
		return -1
	return int(JavaScriptBridge.eval(
			"typeof window.godotShadersPending === 'number' ? window.godotShadersPending : -1", true))


## Returns once no program is compiling in the background and what was waiting for one has been
## drawn; at once on other builds. What must stay drawn for that has to be left in the tree.
## report, when set, gets 0 to 1 as the programs finish.
static func shaders_compiled(tree: SceneTree, report := Callable()) -> void:
	var left := shaders_pending()
	var most := left
	var best := 0.0
	while left > 0:
		var stalled := tree.create_timer(stall_seconds, true, false, true)
		var last := left
		while left > 0 and stalled.time_left > 0.0:
			await frame_drawn(tree)
			left = shaders_pending()
			most = maxi(most, left)
			last = maxi(last, left)
			if report.is_valid():
				best = maxf(best, 1.0 - float(left) / most)
				report.call(best)
			if left < last:
				break
		if left >= last and left > 0:
			push_warning("WarmupView: gave up on %d shader programs still compiling" % left)
			return
		# Once ready they are drawn, which can ask for the next pass's program.
		if left == 0:
			await frame_drawn(tree)
			await frame_drawn(tree)
			left = shaders_pending()

