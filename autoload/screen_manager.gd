extends CanvasLayer
## Switches screens with a fade and owns the system dialog layer.
## Screens that support Back implement go_back(); Esc calls the same function. A go_back that returns
## false had nothing of its own to close, and Esc goes on to the page open over the screen.
## Dialogs that support Esc implement cancel(); otherwise they are freed.
## A save problem found while loading at start, before this node listens, is shown once after the first screen change.
## Where a finger is the pointer, focus that code puts on a button is not drawn: see _hide_focus_from_finger.

signal screen_changed(scene_path: String)
## A screen change is over: the new screen is in full view and takes input.
signal screen_opened
signal dialog_context_changed
## The boot warm-up drew a batch: the share of it done, 0 to 1. Boot moves its bar with it on the Web.
signal boot_warm_progress(ratio: float)
## The menu drew all of the boot's held-back list; for tests.
signal menu_warm_finished

const DIALOG_SCENE := preload("res://ui/screens/confirm_dialog.tscn")
const NOTICE_SCENE := preload("res://ui/screens/notice_dialog.tscn")
const ARENA_LOADING_MINIMUM_SECONDS := 5.0
## Items the boot warm-up draws in each batch, so no single frame compiles for long. On desktop the batches grow from
## there (ShaderWarmup.grows).
const BOOT_ITEMS_PER_FRAME := 4
## The main menu's room, warmed at the end of the Web boot (_warm_menu_room).
const MENU_ROOM_SCENE := "res://levels/menu_room/menu_room.tscn"
## Share of the Web boot bar the room's warm-up takes, from how long each took on WebGL.
const MENU_ROOM_SHARE := 0.28
## Share of that the chest screen's things take.
const CHESTS_SHARE := 0.25
## Files of a split web build's lists (_held_parts) built at once.
const CARD_PART := 60
## Share of the shading line of a split web build's boot that the menu's room takes; the rest is what every run draws.
const SPLIT_ROOM_SHARE := 0.4
## Items the menu draws of its list in each batch: one, so the menu only ever waits for a quick one.
const MENU_ITEMS_PER_FRAME := 1
const HAZARD_SHADERS := [
	"res://art/shaders/hazard_realm_transition.gdshader",
	"res://art/shaders/hazard_realm_rim.gdshader",
	"res://art/shaders/hazard_sky.gdshader",
	"res://art/shaders/hazard_mountains.gdshader",
	"res://art/shaders/hazard_cloud_ring.gdshader",
]

## Fade duration of each half (out, then in), in real time
@export var fade_duration: float = 0.25
## Each half of the way from the loading screen to a story, and from the story to the run, through black, in real time.
@export var story_fade_duration: float = 0.5

var _is_fading: bool = false
## The story now shown by change_scene, null for none.
var _opening: Control
## On while a run that has just opened is to wait behind the loading screen (_hold_run).
var _holding := false
## The next change_scene swaps straight to the new screen, without the fade. See cut_next_change().
var _cut_next_change := false
## The spinner is the page's HTML copy (Web build) instead of the LoadingSpinner node.
var use_html_spinner: bool = OS.has_feature("web")
var _loading_shown := false
## On wherever something is drawn: the Compatibility renderer, on the Web and on desktop, compiles
## each shader the first time it draws, so the first run draws every effect, enemy, tower, weapon,
## card and the weather once behind the covered screen, and those shaders compile there instead of
## mid-wave. See ShaderWarmup.
var warm_shaders_on_first_run: bool = DisplayServer.get_name() != "headless"
var shader_warmup_list: ShaderWarmupList = preload("res://art/warmup/web_shader_warmup.tres")
var _shaders_warmed := false
## Shadow row the boot warm-up drew with, or -1 when it did not run. See warm_at_boot().
var _boot_warmed_shadow := -1
## Whether the 3D was drawn below the window's size then: that draws with other shader versions than full size.
var _boot_warmed_scaled := false
## On while the boot warm-up loads and draws; the preload's thread leaves the scenes alone then (RunPreload).
var _is_warming_boot := false
## Loads every resource of the warm-up list's folders from boot on, so the run reads nothing
## from disk the first time it shows it. See RunPreload.
var preload_on_boot: bool = DisplayServer.get_name() != "headless"
var run_preload: RunPreload
## On from launch until Boot is done.
var booting := true
## Reads the files of the next run's scene ahead of the thread that loads it (RunPreload.add_scene).
var _run_files := RunPreload.new()
## Decodes the run's sounds ahead of their first play, on the Web only. See SoundWarmup.
var sound_warmup: SoundWarmup
var _hazard_shaders_warmed := false
## Draws the list's deferred files (what only shows from wave 6 on) as a run opens. See LateWarmup.
var late_warmup: LateWarmup
## On while the Web boot's menu list (ShaderWarmupList.menu_paths) is still to be drawn.
var _menu_warm_left := false
## On while the Web boot's card list (ShaderWarmupList.card_paths) waits for the first run's fade.
var _card_warm_left := false
var _menu_view: SubViewport
## The packs a web build fetches when a run needs them; a build with everything in it asks for none.
var level_packs := LevelPacks.new()
## Files of the held-back lists a split build has drawn: path -> true. Its boot draws none of them.
var _drawn_files := {}
## A pack came in since they were last looked through.
var _packs_to_warm := false
## Whether the menu may draw its list while the player uses it; a Callable for tests.
var menu_can_warm := WarmupView.can_warm_in_use
## Skills whose own shaders were drawn this launch (ShaderWarmupList.skill_files): id -> true.
var _warmed_skills := {}
## What each map leaves to the fight (_without_late), and under an empty name what all maps do.
var _later: Dictionary[StringName, ShaderWarmupList] = {}
## Maps whose own shaders were drawn this launch (ShaderWarmupList.map_files): map -> true.
var _warmed_maps := {}
## System notices waiting for the current dialog or fade to finish.
var _pending_notices: Array[Control] = []
## On from the start of the intro film until the player has woken up: no dialog opens, and notices
## wait for the end of it.
var dialogs_held := false:
	set(value):
		dialogs_held = value
		if not value:
			_open_next_notice.call_deferred()

## A tablet in a browser: a finger, though not a phone (PhoneInput).
var _touch_page := false

@onready var _fade: ColorRect = %Fade
@onready var _dialog_holder: Control = %DialogHolder
@onready var _loading: LoadingSpinner = %LoadingSpinner
@onready var _arena_loading_card: ArenaLoadingCard = %ArenaLoadingCard
@onready var _load_progress: LoadProgress = _arena_loading_card.progress

func _ready() -> void:
	level_packs.arrived.connect(_on_pack_arrived)
	level_packs.may_open = _may_work
	add_child(level_packs)
	_run_files.may_read = is_covered
	add_child(_run_files)
	# The defaults of this machine; a value from settings.cfg applies itself as it is read.
	QualitySettings.apply_render_scale()
	# A field log for testers on a phone, whose browser has no inspector at hand (WebDiagnostics).
	if WebDiagnostics.wanted():
		add_child(WebDiagnostics.new())
	_dialog_holder.child_entered_tree.connect(func(_node: Node) -> void:
		dialog_context_changed.emit())
	# Deferred: the closing dialog is still a child while it exits the tree.
	_dialog_holder.child_exiting_tree.connect(func(_node: Node) -> void:
		dialog_context_changed.emit()
		_open_next_notice.call_deferred())
	if warm_shaders_on_first_run:
		late_warmup = LateWarmup.new()
		late_warmup.list = shader_warmup_list
		add_child(late_warmup)
	EventBus.save_failed.connect(_on_save_failed)
	GameState.app_state_changed.connect(_on_app_state_changed)
	EventBus.run_recovered.connect(_on_run_recovered)
	_watch_startup_load_failure()
	_touch_page = WebTextFields.wanted()
	get_viewport().gui_focus_changed.connect(_hide_focus_from_finger)

## A finger has no keys to move the focus with, so a button that code focused would stay lit like a
## choice the player never made, however often they touch elsewhere. Typing fields keep their lit look.
func _hide_focus_from_finger(control: Control) -> void:
	if (PhoneInput.enabled or _touch_page) and not control is LineEdit and control.has_focus(true):
		control.grab_focus(true)

func _exit_tree() -> void:
	for notice in _pending_notices:
		notice.free()
	_pending_notices.clear()

func _input(event: InputEvent) -> void:
	# The story reads its own, but not while it comes or goes.
	if _opening != null and _opening.can_process():
		return
	# Lock all input while fading
	if _is_fading:
		get_viewport().set_input_as_handled()
		return

	if not event.is_action_pressed(&"ui_cancel"):
		return

	# Esc closes the top dialog first, one step per press.
	if has_dialog():
		close_top_dialog()
		get_viewport().set_input_as_handled()
		return

	# Outside Run, Esc does the same as the screen's Back button
	# The Run scene has no go_back(), so Esc falls through to handling.
	var screen := get_tree().current_scene
	if screen != null and screen.has_method(&"go_back"):
		var taken: Variant = screen.call(&"go_back")
		if typeof(taken) != TYPE_BOOL or taken:
			get_viewport().set_input_as_handled()

## Makes the next screen change a plain cut. Boot asks for it so the white fade does not flash
## between its loading bar and the main menu, and GameState for the pages of the menu. Input stays
## locked until the new screen is in, and notices still wait for it like after a fade.
func cut_next_change() -> void:
	_cut_next_change = true

## opening is a story shown once the new scene is ready behind the loading screen, before it is seen: a
## Control that sends `finished`. The run waits, paused, until then.
func change_scene(scene_path: String, prepared_scene: PackedScene = null, already_black: bool = false,
		opening: PackedScene = null) -> void:
	if _is_fading:
		return
	_is_fading = true
	var cut := _cut_next_change
	_cut_next_change = false
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	# Carry the final frame of a cinematic across the deferred scene swap.
	if already_black:
		_fade.color = Color.BLACK
	else:
		_fade.color = Color.WHITE if prepared_scene else Color.TRANSPARENT
	_fade.visible = not cut

	var still := _hold_last_frame() if cut else null
	if prepared_scene == null and not already_black and not cut:
		await _tween_fade(1.0)
	if prepared_scene != null and RunLoader.is_run_scene(scene_path):
		show_loading(true)
		# Paint the spinner before instantiating the arena can block the next frame.
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
	# Read now: the run takes its config as it opens.
	var skills: Array[StringName] = []
	if RunLoader.is_run_scene(scene_path):
		skills = RunLoader.next_run_skills()
		if level_packs.is_split() and run_preload != null:
			await run_preload.finish_in_steps()
		else:
			finish_preload()
	close_all_dialogs()
	var err := get_tree().change_scene_to_packed(prepared_scene) if prepared_scene else get_tree().change_scene_to_file(scene_path)
	if err == OK:
		# The swap is deferred; wait until current_scene is the new screen.
		await get_tree().scene_changed
		# The old screen is gone and the fade still covers the new one: let the fonts drop the
		# glyph sizes the old screen drew, so the next screen reuses that memory.
		FontCaches.clear()
		screen_changed.emit(scene_path)
		var opens_run := RunLoader.is_run_scene(scene_path) and not RunLoader.opens_run_later(scene_path)
		if opens_run:
			# After the run has started itself, which it does deferred as it enters the tree. Its opening
			# countdown would otherwise run out behind the loading screen.
			_holding = true
			_hold_run.call_deferred()
		if opens_run:
			await _warm_run(scene_path, skills)
	else:
		push_error("ScreenManager: cannot load %s (error %d)" % [scene_path, err])
	if (prepared_scene != null or already_black or still != null) and err == OK and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	# The new screen has drawn (or failed to load): the wait the spinner stood for is over.
	hide_loading()
	AudioManager.unhush_music()
	if still != null:
		still.queue_free()
	var told := opening != null and err == OK
	if told:
		await _show_opening(opening)
	_holding = false
	TimeManager.release_pause(TimeManager.REASON_OPENING)
	if not cut:
		await _tween_fade(0.0, story_fade_duration if told else fade_duration)

	_fade.visible = false
	_arena_loading_card.hide()
	_load_progress.hide_all()
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_fading = false
	_open_next_notice()
	screen_opened.emit()

## From here to its end the loading screen covers all that a run draws. Not for the menu, whose lamps draw their shadows
## once.
func _warm_run(scene_path: String, skills: Array[StringName]) -> void:
	var cover := Node.new()
	add_child(cover)
	WarmupView.allow_background(cover)
	if sound_warmup != null:
		sound_warmup.covered = true
		sound_warmup.open_map(RunLoader.map_of(scene_path))
	GameState.hold_defeat_films()
	if OS.has_feature("web") and warm_shaders_on_first_run and not _warmed_maps.has(RunLoader.map_of(scene_path)):
		await _reveal_in_steps(get_tree().current_scene, BOOT_ITEMS_PER_FRAME)
	var walked := not _shaders_warmed
	await _warm_shaders(scene_path)
	await _warm_new_packs(scene_path)
	await _warm_map(scene_path, walked)
	await _warm_skills(scene_path, skills)
	await _warm_hazard(scene_path)
	if late_warmup != null:
		await late_warmup.on_map_opened(_later_of(scene_path, skills) if WarmupView.compiles_hidden_views() else null)
	await WarmupView.shaders_compiled(get_tree())
	WarmupView.allow_background_effects(get_tree().current_scene)
	if sound_warmup != null:
		sound_warmup.finish()
	if RunPreload.is_phone_web():
		level_packs.rest_but(RunLoader.map_of(scene_path))
	cover.free()


## The loading card over a run that is about to be built inside the open scene (a co-op room). uncover_run() takes it off.
func cover_run() -> void:
	_is_fading = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade.color = Color.TRANSPARENT
	_fade.visible = true
	close_all_dialogs()
	_arena_loading_card.show_random_entry()
	_arena_loading_card.modulate.a = 1.0
	show_loading(true)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw


## scene_path: the run scene of its map, "" when nothing was built.
func uncover_run(scene_path: String) -> void:
	if scene_path != "":
		# Every skill: each player may draw any, and sees those of the others.
		await _warm_run(scene_path, [])
	hide_loading()
	await _tween_fade(0.0)
	_fade.visible = false
	_arena_loading_card.hide()
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_fading = false
	_open_next_notice()
	screen_opened.emit()


func _hold_run() -> void:
	if _holding:
		TimeManager.request_pause(TimeManager.REASON_OPENING)


## The story over the scene that is ready behind it. The loading screen goes to black and the story comes out of it;
## it goes back to black, and the fade goes on from there. The story stands still and takes no input on the way.
func _show_opening(opening: PackedScene) -> void:
	_opening = opening.instantiate() as Control
	_opening.process_mode = Node.PROCESS_MODE_DISABLED
	_opening.modulate.a = 0.0
	add_child(_opening)
	# Building it may take a long frame, whose time the next one hands to every tween: the fade starts after both.
	for i in 2:
		await get_tree().process_frame
	var coming := create_tween().set_ignore_time_scale(true)
	if _arena_loading_card.visible:
		_fade.color = Color.BLACK
		coming.tween_property(_arena_loading_card, "modulate:a", 0.0, story_fade_duration)
		coming.tween_callback(_arena_loading_card.hide)
	else:
		coming.tween_property(_fade, "color", Color.BLACK, story_fade_duration)
	coming.tween_property(_opening, "modulate:a", 1.0, story_fade_duration)
	await coming.finished
	_opening.process_mode = Node.PROCESS_MODE_ALWAYS
	await _opening.finished
	_opening.process_mode = Node.PROCESS_MODE_DISABLED
	# A comic hides itself as it ends.
	_opening.show()
	_opening.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	var going := create_tween().set_ignore_time_scale(true)
	going.tween_property(_opening, "modulate:a", 0.0, story_fade_duration)
	await going.finished
	_opening.queue_free()
	_opening = null


## RunRehearsal with the run let go for as long as it takes: what it shows has to play.
func _rehearse() -> void:
	TimeManager.release_pause(TimeManager.REASON_OPENING)
	await RunRehearsal.play(get_tree().current_scene)
	_hold_run()


## A picture of the screen as it is, over everything: a cut has a frame with no screen at all between
## the old and the new one, which would show as a grey blink. Null when nothing is drawn.
func _hold_last_frame() -> TextureRect:
	if DisplayServer.get_name() == "headless":
		return null
	var picture := get_viewport().get_texture().get_image()
	if picture == null or picture.is_empty():
		return null
	var still := TextureRect.new()
	still.texture = ImageTexture.create_from_image(picture)
	still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	still.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(still)
	return still


## Draws shader_warmup_list once per launch, the first time the run scene opens, while the fade
## still covers the screen.
func _warm_shaders(scene_path: String) -> void:
	if not warm_shaders_on_first_run or _shaders_warmed:
		return
	if not RunLoader.is_run_scene(scene_path):
		return
	_shaders_warmed = true
	var warmup := ShaderWarmup.new()
	# Boot drew the list already in the run's light; the run only adds what lives in its own tree.
	# A shadow row changed since boot asks for other shader versions, and so does a 3D resolution that went below
	# 100% or back, so the list is drawn again.
	var boot_matches := _boot_warmed_shadow == int(QualitySettings.current(&"shadow_quality")) \
			and _boot_warmed_scaled == _is_scaled()
	warmup.list = ShaderWarmupList.new() if boot_matches else shader_warmup_list.shared_list()
	warmup.live_root = get_tree().current_scene
	warmup.items_per_frame = _covered_batch()
	get_tree().current_scene.add_child(warmup)
	await warmup.finished
	if not boot_matches:
		# The whole list was drawn again, the held-back parts with it.
		_stop_menu_warm()
		_menu_warm_left = false
		_card_warm_left = false
		# The shadow row asks for other versions of the skills' and maps' shaders too.
		_warmed_skills.clear()
		_warmed_maps.clear()
	if _card_warm_left or _menu_warm_left:
		# The slow files the boot left to this fade, and what the menu did not get to. What the
		# menu drew already costs only the draw.
		_stop_menu_warm()
		var rest := ShaderWarmupList.new()
		for part: ShaderWarmupList in ([shader_warmup_list.card_list()] if _card_warm_left else []) \
				+ ([shader_warmup_list.menu_list()] if _menu_warm_left else []):
			rest.add(part)
		var held := ShaderWarmup.new()
		held.list = rest
		held.items_per_frame = _covered_batch()
		get_tree().current_scene.add_child(held)
		await held.finished
		_card_warm_left = false
		_menu_warm_left = false
	# What the first fight shows the first time, played for real under the fade (RunRehearsal).
	await _rehearse()


## Draws, in a split web build, what the packs that came in since the last run brought to the lists every run draws from:
## the boot could not, as they were not there. A few files at a time, with the bar on the card telling how far it is.
func _warm_new_packs(scene_path: String) -> void:
	if not _packs_to_warm or not warm_shaders_on_first_run or not RunLoader.is_run_scene(scene_path):
		return
	_packs_to_warm = false
	_stop_menu_warm()
	var parts := _held_parts(CARD_PART)
	for i in parts.size():
		_load_progress.show_share(float(i) / parts.size(), &"loading.effects")
		var warmup := ShaderWarmup.new()
		warmup.list = parts[i]
		warmup.items_per_frame = _covered_batch()
		warmup.progress.connect(func(done: int, total: int) -> void:
			_load_progress.show_share((i + float(done) / maxi(total, 1)) / parts.size(), &"loading.effects"))
		get_tree().current_scene.add_child(warmup)
		await warmup.finished
		_note_drawn(parts[i])
	_load_progress.hide_all()


## The lists the boot of a one-pack build draws, and those it leaves to the menu and to the first run, but for what was
## drawn already.
func _held_parts(per_part: int) -> Array[ShaderWarmupList]:
	var held := shader_warmup_list.boot_files()
	held.add(shader_warmup_list.menu_list())
	held.add(shader_warmup_list.card_list())
	held = _without_late(held, &"")
	return WarmupOrder.sorted(held, shader_warmup_list, LateWarmup.wave_script(get_tree())).parts_without(_drawn_files, per_part)


## Leaves what a run shows late to the fight, where shaders can compile meanwhile (LateWarmup). map: the only map that shows
## these files, empty for all of them.
func _without_late(part: ShaderWarmupList, map: StringName) -> ShaderWarmupList:
	if late_warmup == null or not WarmupView.compiles_hidden_views():
		return part
	_later[map] = WarmupOrder.take_late(part, shader_warmup_list, LateWarmup.wave_script(get_tree()))
	return part


## What this run leaves to the fight: the files of _later that it shows and the skills of the higher tiers in its pool.
func _later_of(scene_path: String, skills: Array[StringName]) -> ShaderWarmupList:
	var later := ShaderWarmupList.new()
	for map: StringName in [&"", RunLoader.map_of(scene_path)]:
		if _later.has(map):
			later.add(_later[map])
	later.add(shader_warmup_list.skill_list(_skills_to_warm(skills)))
	return later


func _is_early_skill(id: StringName) -> bool:
	return not WarmupOrder.is_late(WarmupOrder.card_wave(id))


func _soonest_first(skills: Array[StringName]) -> Array[StringName]:
	var ordered: Array[StringName] = []
	for wave in WarmupOrder.TIER_WAVES:
		for id in skills:
			if WarmupOrder.card_wave(id) == wave:
				ordered.append(id)
	return ordered


func _note_drawn(part: ShaderWarmupList) -> void:
	for path in part.scenes + part.shader_files + part.code_built_scripts:
		_drawn_files[path] = true


## Lets a scene that has just opened behind the loading screen be drawn a little at a time: what brings a
## material not drawn yet waits its turn, `batch` of them a frame. Drawn whole, the first frame of a map
## compiled everything in view at once and held the Web page for forty seconds, long enough for the browser
## to offer to close it. Works on layers, not visible, which the scene's own scripts may be changing.
func _reveal_in_steps(root: Node, batch: int) -> void:
	var waiting: Array[Array] = []
	var seen := {}
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		var item := node as GeometryInstance3D
		if not item.is_visible_in_tree() or item.layers == 0:
			continue
		var mesh: Mesh = null
		if item is MeshInstance3D:
			mesh = (item as MeshInstance3D).mesh
		elif item is MultiMeshInstance3D and (item as MultiMeshInstance3D).multimesh != null:
			mesh = (item as MultiMeshInstance3D).multimesh.mesh
		var fresh := mesh == null
		if mesh != null:
			for material: Material in ShaderWarmup._materials_of(item, mesh):
				var key := [material, item.get_class(), item is MeshInstance3D and (item as MeshInstance3D).skin != null]
				if not seen.has(key):
					seen[key] = true
					fresh = true
		waiting.append([item, item.layers, fresh])
		item.layers = 0
	var shown := 0
	for entry in waiting:
		if entry[2]:
			shown += 1
			if shown > batch:
				shown = 1
				await WarmupView.frame_drawn(get_tree())
		if is_instance_valid(entry[0]) and entry[0].layers == 0:
			entry[0].layers = entry[1]
	await WarmupView.frame_drawn(get_tree())


## Draws the shaders of the run's map the first time it opens in a launch, while the fade still covers
## the screen: in the map's own light, which picks the shader versions. walked is true when _warm_shaders
## has just gone through this run's tree; a second map has a tree of its own still to go through.
func _warm_map(scene_path: String, walked: bool) -> void:
	if not warm_shaders_on_first_run or not RunLoader.is_run_scene(scene_path):
		return
	var map := RunLoader.map_of(scene_path)
	if _warmed_maps.has(map):
		return
	var warmup := ShaderWarmup.new()
	warmup.list = WarmupOrder.sorted(_without_late(shader_warmup_list.map_list(map), map), shader_warmup_list,
			LateWarmup.wave_script(get_tree()))
	warmup.items_per_frame = _covered_batch()
	if not walked:
		warmup.live_root = get_tree().current_scene
	get_tree().current_scene.add_child(warmup)
	await warmup.finished
	if not walked:
		await _rehearse()
	_warmed_maps[map] = true


## The skills of the list still to be drawn among these; no skills means every one.
func _skills_to_warm(skills: Array[StringName]) -> Array[StringName]:
	var left: Array[StringName] = []
	if shader_warmup_list == null:
		return left
	for id: StringName in shader_warmup_list.skill_files:
		if not _warmed_skills.has(id) and (skills.is_empty() or skills.has(id)):
			left.append(id)
	return left


func is_skill_warmed(id: StringName) -> bool:
	return _warmed_skills.has(id)


## Draws the shaders of the skills this run can offer (every skill when none is named), while the fade still covers the screen. Every
## run asks, since the player can change the pool between two; a skill drawn once is done.
func _warm_skills(scene_path: String, skills: Array[StringName]) -> void:
	if not warm_shaders_on_first_run or not RunLoader.is_run_scene(scene_path):
		return
	var left := _soonest_first(_skills_to_warm(skills))
	if late_warmup != null and WarmupView.compiles_hidden_views():
		left = left.filter(_is_early_skill)
	if left.is_empty():
		return
	var warmup := ShaderWarmup.new()
	warmup.list = shader_warmup_list.skill_list(left)
	warmup.items_per_frame = _covered_batch()
	get_tree().current_scene.add_child(warmup)
	await warmup.finished
	for id in left:
		_warmed_skills[id] = true


## Items a warm-up under a loading screen draws in each batch. A few on the Web: all in one would hold the
## page for a minute in a single frame, and the browser would offer to close it.
func _covered_batch() -> int:
	return BOOT_ITEMS_PER_FRAME if OS.has_feature("web") else 0


func _warm_hazard(scene_path: String) -> void:
	if not RunLoader.is_run_scene(scene_path) or DisplayServer.get_name() == "headless":
		return
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig == null:
		return
	rig.warm_hazard_capture()
	if _shaders_warmed or _hazard_shaders_warmed:
		await RenderingServer.frame_post_draw
		return
	_hazard_shaders_warmed = true
	var list := ShaderWarmupList.new()
	list.shader_files = PackedStringArray(HAZARD_SHADERS)
	var warmup := ShaderWarmup.new()
	warmup.list = list
	get_tree().current_scene.add_child(warmup)
	await warmup.finished

## Draws shader_warmup_list under the boot screen, in the run's environment and sun (WarmupStage),
## so the first run only has its own tree left to warm. Boot waits for it.
func warm_at_boot() -> void:
	if not warm_shaders_on_first_run or _shaders_warmed or _boot_warmed_shadow >= 0:
		return
	if level_packs.is_split():
		# The menu's room, then what the first pack holds of the lists every run draws: the fox and its effects. The rest
		# comes with the packs, behind the card of the run (_warm_new_packs). They start to come now.
		level_packs.want([LevelPacks.SHARED])
		# The run's light and sky compile on the spot: first of all, while the logo stands still and the fox is not out yet.
		await _draw_at_boot(ShaderWarmupList.new(), func(_ratio: float) -> void: pass)
		await _warm_menu_room(func(ratio: float) -> void: boot_warm_progress.emit(ratio * SPLIT_ROOM_SHARE))
		await ShaderWarmup.read_folders(get_tree(), Array(shader_warmup_list.scene_folders + shader_warmup_list.shader_folders))
		var parts := _held_parts(CARD_PART)
		for i in parts.size():
			await _draw_at_boot(parts[i], func(ratio: float) -> void:
				boot_warm_progress.emit(lerpf(SPLIT_ROOM_SHARE, 1.0, (i + ratio) / parts.size())))
			_note_drawn(parts[i])
		_boot_warmed_shadow = int(QualitySettings.current(&"shadow_quality"))
		_boot_warmed_scaled = _is_scaled()
		return
	var stage := WarmupStage.new()
	stage.list = shader_warmup_list.shared_list()
	stage.items_per_frame = BOOT_ITEMS_PER_FRAME
	stage.grows = true
	stage.slice_boot_work = not OS.has_feature("web")
	_is_warming_boot = true
	while run_preload != null and not run_preload.has_read_main_scenes():
		await get_tree().process_frame
	if OS.has_feature("web"):
		# Quick files wait for the menu (_warm_in_menu), slow ones the run needs later for the first
		# run's loading card (_warm_shaders).
		stage.list = shader_warmup_list.boot_list()
		stage.grows = false
		_menu_warm_left = true
		_card_warm_left = true
	var room_share := MENU_ROOM_SHARE if OS.has_feature("web") else 0.0
	stage.progress.connect(func(done: int, total: int) -> void:
		boot_warm_progress.emit((1.0 - room_share) * done / maxf(total, 1.0)))
	var boot := get_tree().current_scene
	var view: SubViewport
	if stage.slice_boot_work:
		# Keep the run's framing and render settings without shading a full window of samples.
		view = WarmupView.make("BootWarmupView", get_viewport(), true, true)
		boot.add_child(view)
		view.add_child(stage)
	else:
		boot.add_child(stage)
	await stage.finished
	_is_warming_boot = false
	if view != null:
		view.queue_free()
	if OS.has_feature("web"):
		await _warm_menu_room(func(ratio: float) -> void:
			boot_warm_progress.emit(1.0 - room_share + room_share * ratio))
	_boot_warmed_shadow = int(QualitySettings.current(&"shadow_quality"))
	_boot_warmed_scaled = _is_scaled()


## The skills the next run can offer, on the last line of a split web build's boot: their files are in the first pack.
func warm_skills_at_boot() -> void:
	if not level_packs.is_split() or not warm_shaders_on_first_run or _shaders_warmed:
		return
	var skills := _soonest_first(_skills_to_warm(RunLoader.next_run_skills()))
	if WarmupView.compiles_hidden_views():
		skills = skills.filter(_is_early_skill)
	if skills.is_empty():
		return
	await _draw_at_boot(shader_warmup_list.skill_list(skills), boot_warm_progress.emit)
	for id in skills:
		_warmed_skills[id] = true


## Draws a list under the boot screen in the run's light. progress gets 0 to 1.
func _draw_at_boot(list: ShaderWarmupList, progress: Callable) -> void:
	var stage := WarmupStage.new()
	stage.list = list
	stage.items_per_frame = BOOT_ITEMS_PER_FRAME
	stage.gentle = true
	stage.progress.connect(func(done: int, total: int) -> void: progress.call(done / maxf(total, 1.0)))
	get_tree().current_scene.add_child(stage)
	await stage.finished


func _is_scaled() -> bool:
	return not is_equal_approx(get_tree().root.scaling_3d_scale, 1.0)


## Builds the main menu's room in a hidden view with a world of its own and shows its meshes a few
## a frame, so the room's shaders compile under the boot screen in the room's own lights. Its many
## lamps and its environment ask for shader versions no warm-up list gives, and the menu's first
## frame froze the page for fifteen seconds and more compiling them. The chest screen's own things follow
## in the same room (ChestWarmup). progress gets 0 to 1.
func _warm_menu_room(progress: Callable) -> void:
	var packed := load(MENU_ROOM_SCENE) as PackedScene
	if packed == null:
		return
	var view := WarmupView.make("MenuRoomWarmupView", get_viewport(), true, true)
	add_child(view)
	WarmupView.allow_background(view)
	var room := packed.instantiate()
	room.set_process_unhandled_input(false)
	view.add_child(room)
	var in_room := _hidden_meshes(room)
	var share := 1.0 - CHESTS_SHARE if room is MenuRoom else 1.0
	await _show_in_steps(in_room, func(ratio: float) -> void: progress.call(ratio * share))
	if room is MenuRoom:
		# The chest screen stands in the same room.
		ChestWarmup.set_up(room)
		var chests := _hidden_meshes(room, in_room)
		ChestWarmup.keep(chests)
		await _show_in_steps(chests, func(ratio: float) -> void: progress.call(lerpf(share, 1.0, ratio)))
	await WarmupView.frame_drawn(get_tree())
	await WarmupView.shaders_compiled(get_tree())
	view.queue_free()


## Hides what is drawn under root, but for the ones in keep, and returns it, for _show_in_steps.
func _hidden_meshes(root: Node, keep: Array[GeometryInstance3D] = []) -> Array[GeometryInstance3D]:
	var hidden: Array[GeometryInstance3D] = []
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		var mesh := node as GeometryInstance3D
		if mesh.visible and not mesh in keep:
			mesh.visible = false
			hidden.append(mesh)
	return hidden


## Shows them again a few a frame. progress gets 0 to 1.
func _show_in_steps(meshes: Array[GeometryInstance3D], progress: Callable) -> void:
	var done := 0
	while done < meshes.size():
		await ShaderWarmup.rested(get_tree())
		for i in range(done, mini(done + BOOT_ITEMS_PER_FRAME, meshes.size())):
			if is_instance_valid(meshes[i]):
				meshes[i].visible = true
		done = mini(done + BOOT_ITEMS_PER_FRAME, meshes.size())
		await WarmupView.frame_drawn(get_tree())
		progress.call(float(done) / meshes.size())


## Draws the Web boot's held-back menu list (ShaderWarmupList.menu_paths) an item a frame while
## the main menu is up, in a hidden view with a world of its own lit like the run (WarmupStage), so
## the menu keeps its own 3D. A run started before it is done draws the rest under its fade.
func _warm_in_menu() -> void:
	if not _menu_warm_left or _menu_view != null or _shaders_warmed:
		return
	if not menu_can_warm.call():
		# The first run draws them under its loading card (_warm_shaders, _warm_skills).
		return
	if _is_fading:
		# The menu's own shaders come first: what it shows must not wait behind the hidden view's.
		await screen_opened
		if _menu_view != null or _shaders_warmed or GameState.current != GameState.AppState.MAIN_MENU:
			return
	var view := WarmupView.make("MenuWarmupView", get_viewport(), true)
	add_child(view)
	_menu_view = view
	var stage := WarmupStage.new()
	# With the skills the next run can offer, so its loading card has less left to do.
	var skills := RunLoader.next_run_skills()
	if not skills.is_empty():
		skills = _skills_to_warm(skills)
	stage.list = shader_warmup_list.menu_list()
	stage.list.add(shader_warmup_list.skill_list(skills))
	# The slow ones too, where they compile without stopping the menu.
	var with_card := _card_warm_left and WarmupView.compiles_hidden_views()
	if with_card:
		stage.list.add(shader_warmup_list.card_list())
	stage.items_per_frame = MENU_ITEMS_PER_FRAME
	# The menu is on screen and in use while this draws. A view of this size lets the patched Web
	# template compile these in the background rather than stop the menu at each.
	stage.covered = false
	stage.hidden_view = true
	view.size = WarmupView.HIDDEN_SIZE
	var done := [false]
	stage.finished.connect(func() -> void: done[0] = true)
	view.add_child(stage)
	while not done[0] and is_instance_valid(view):
		await get_tree().process_frame
	if done[0]:
		_menu_warm_left = false
		_card_warm_left = _card_warm_left and not with_card
		for id in skills:
			_warmed_skills[id] = true
		menu_warm_finished.emit()
	_stop_menu_warm()


func _stop_menu_warm() -> void:
	if is_instance_valid(_menu_view):
		_menu_view.queue_free()
	_menu_view = null


func _on_app_state_changed(new_state: int, _old_state: int) -> void:
	if new_state != GameState.AppState.MAIN_MENU:
		return
	if level_packs.is_split():
		# On its way since the boot, unless the network failed.
		level_packs.want([LevelPacks.SHARED])
	else:
		_warm_in_menu()


func _on_pack_arrived(pack: StringName) -> void:
	if pack == LevelPacks.CLIPS:
		return
	_packs_to_warm = true
	if late_warmup != null:
		late_warmup.add_new_files()
	if run_preload != null:
		run_preload.add_new_files()
	if sound_warmup != null:
		sound_warmup.add_new_files()


## Whether a loading screen hides the game, so nobody sees a long frame: only then are packs opened, files read and
## shaders built. The menu and the fox's way to the door stay smooth, and so does their music.
func is_covered() -> bool:
	return booting or _arena_loading_card.visible and _arena_loading_card.modulate.a >= 1.0


## is_covered(), but for the moments nothing may stutter in (ShaderWarmup.resting).
func _may_work() -> bool:
	return is_covered() and not ShaderWarmup.resting


## Whether the run scene may be loaded now: its packs are here and its files were read (RunPreload.add_scene). With no
## loading thread, on the web, it is built on the spot, so that takes a loading screen too.
func is_run_ready(scene_path: String) -> bool:
	return level_packs.holds(scene_path) and _run_files.has_read(scene_path) and (OS.has_feature("threads") or is_covered())


## Gets the packs a run scene needs and reads its files, telling how far they are. When the network fails the player is asked, and may try
## again or go back; false for going back.
func bring_run_packs(scene_path: String) -> bool:
	while true:
		var packs := level_packs.missing(scene_path)
		if not packs.is_empty():
			_load_progress.follow_download(level_packs.progress.bind(packs))
		if await level_packs.bring(packs):
			# With its files in memory the scene of the map is built at once; read by the scene itself, all of them held the
			# page for seconds in one frame.
			while not is_covered():
				await get_tree().process_frame
			if run_preload != null:
				await run_preload.finish_in_steps(_load_progress.show_share.bind(&"loading.reading"))
				if not level_packs.is_split():
					# Every map lies at hand and most of it was just read: none is left to read once its run is asked for.
					for run_scene in RunLoader.RUN_SCENES:
						_run_files.add_scene(run_scene)
			_run_files.add_scene(scene_path)
			await _run_files.finish_in_steps(_load_progress.show_share.bind(&"loading.reading"))
			_load_progress.hide_all()
			return true
		_load_progress.hide_all()
		if not await _ask_to_retry():
			return false
	return false


func _ask_to_retry() -> bool:
	while _is_fading or has_dialog():
		await get_tree().process_frame
	var was_loading := _loading_shown
	hide_loading()
	var dialog := NOTICE_SCENE.instantiate() as NoticeDialog
	dialog.setup(NoticeDialog.WARNING, &"loading.offline.title", [tr(&"loading.offline.line1"), tr(&"loading.offline.line2")],
			[], tr(&"loading.offline.note"))
	dialog.set_buttons(&"loading.offline.retry", &"loading.offline.back")
	var answer: Array[bool] = []
	dialog.confirmed.connect(answer.append.bind(true))
	dialog.tree_exiting.connect(answer.append.bind(false))
	# Over the loading card, which stands above the dialogs.
	_dialog_holder.z_index = 1
	_dialog_holder.add_child(dialog)
	while answer.is_empty():
		await get_tree().process_frame
	_dialog_holder.z_index = 0
	if was_loading and answer[0]:
		show_loading(true)
	return answer[0]


## Starts RunPreload once per launch; boot calls it.
func start_preload() -> void:
	if not preload_on_boot or run_preload != null:
		return
	run_preload = RunPreload.new()
	run_preload.threaded = not OS.has_feature("web")
	run_preload.list = shader_warmup_list
	run_preload.may_read = _may_work
	if run_preload.threaded:
		run_preload.main_scenes = RunLoader.RUN_SCENES + RunLoader.COOP_SCENES
	run_preload.may_read_scenes = func() -> bool: return not _is_warming_boot
	add_child(run_preload)
	if OS.has_feature("web"):
		sound_warmup = SoundWarmup.new()
		sound_warmup.library = AudioManager.library
		if level_packs.is_split():
			sound_warmup.covered = true
			sound_warmup.may_decode = _may_work
		add_child(sound_warmup)

## Whether files of the runs are still to be read, in a build that reads them all at boot.
func is_reading_files() -> bool:
	return run_preload != null and not (run_preload.is_done() and _run_files.is_done())


## Loads what RunPreload has not reached yet, while the screen is covered before the run.
func finish_preload() -> void:
	if run_preload != null and not run_preload.is_done():
		run_preload.finish()

func is_fading() -> bool:
	return _is_fading

func _fade_in_arena_loading() -> void:
	_arena_loading_card.show_random_entry()
	_arena_loading_card.modulate.a = 0.0
	AudioManager.hush_music(fade_duration)
	show_loading(true)
	var fade_in := create_tween().set_ignore_time_scale(true)
	fade_in.tween_property(_arena_loading_card, "modulate:a", 1.0, fade_duration)
	await fade_in.finished

## Gets the packs of a page that is built on the run (the co-op rooms) behind the loading card, which stays until that page
## has opened. False when the network failed and the player chose to go back: then the card is gone again.
func bring_page_packs(scene_path: String) -> bool:
	await _fade_in_arena_loading()
	if await bring_run_packs(scene_path):
		return true
	await hide_arena_loading()
	return false

func wait_for_arena_load(status: Callable) -> void:
	await _fade_in_arena_loading()

	# Hold the card while resources load. Finish any extra display time before
	# swapping scenes so the arena countdown cannot run during that extra wait.
	var reveal_after := TimeManager.real_time + arena_hold_seconds()
	if await wait_for_load(status) != ResourceLoader.THREAD_LOAD_LOADED:
		return
	while TimeManager.real_time < reveal_after:
		await get_tree().process_frame

## How long the arena card stays at least. None on the Web run that still has to warm its shaders:
## the card stays up through that wait, so there is time to read it without holding it first.
func arena_hold_seconds() -> float:
	if _run_still_warms():
		return 0.0
	return ARENA_LOADING_MINIMUM_SECONDS

## True while the first Web run still has its shaders to compile under the opening fade.
func _run_still_warms() -> bool:
	return OS.has_feature("web") and warm_shaders_on_first_run and not _shaders_warmed

func hide_arena_loading() -> void:
	AudioManager.unhush_music()
	var fade_out := create_tween().set_ignore_time_scale(true)
	fade_out.tween_property(_arena_loading_card, "modulate:a", 0.0, fade_duration)
	await fade_out.finished
	clear_arena_loading()

## Takes the arena card and its spinner off at once, without the fade.
func clear_arena_loading() -> void:
	AudioManager.unhush_music()
	_arena_loading_card.hide()
	hide_loading()

## On Web, the HTML spinner keeps turning while the page's main thread is busy.
func show_loading(immediate := false) -> void:
	if _loading_shown and (not immediate or use_html_spinner):
		return
	_loading_shown = true
	if use_html_spinner:
		JavaScriptBridge.eval("window.gr8ShowLoading && window.gr8ShowLoading()")
	else:
		_loading.start(immediate)

func hide_loading() -> void:
	_loading_shown = false
	_loading.stop()
	if use_html_spinner:
		JavaScriptBridge.eval("window.gr8HideLoading && window.gr8HideLoading()")

func is_loading_shown() -> bool:
	return _loading_shown

## Shows the spinner early (the menu calls it when the fox looks back at the door) if there will be
## a wait: the run scene is still loading, or this is the Web build, where building it blocks.
func show_loading_if(status: Callable) -> void:
	if use_html_spinner or status.call() == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		show_loading()

## Waits until status (returns a ResourceLoader.ThreadLoadStatus) is no longer in progress and
## returns its last value. The spinner shows only when the first check is still loading, and always
## on the Web build, where building the loaded scene still blocks the page for a while. On success
## it stays on until change_scene has drawn the new scene; any other result hides it here.
func wait_for_load(status: Callable) -> ResourceLoader.ThreadLoadStatus:
	var result: ResourceLoader.ThreadLoadStatus = status.call()
	if result != ResourceLoader.THREAD_LOAD_IN_PROGRESS and not use_html_spinner:
		return result
	show_loading()
	# One frame first, so the Web page paints its spinner before the load blocks the main thread.
	await get_tree().process_frame
	while result == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		result = status.call()
	if result != ResourceLoader.THREAD_LOAD_LOADED:
		hide_loading()
	return result

func open_dialog(dialog: Control) -> bool:
	if has_dialog() or dialogs_held:
		dialog.queue_free()
		return false
	_dialog_holder.add_child(dialog)
	return true

## Unlike open_dialog, a notice is never dropped: it waits until no dialog is open
## and no fade is running, so one sent right before a screen change still shows.
func show_notice(title_key: StringName, body_key: StringName, params: Dictionary = {}) -> void:
	var dialog := DIALOG_SCENE.instantiate()
	dialog.setup_notice(title_key, body_key, params)
	_queue_notice(dialog)

## A NoticeDialog built by the caller (tone, short lines, value rows), queued like show_notice.
func show_notice_dialog(dialog: NoticeDialog) -> void:
	_queue_notice(dialog)

## A save problem: the lines say what happened, the note what the action does. Without an
## action it is a plain notice.
func _show_save_notice(tone: StringName, prefix: String, action_key: StringName = &"", action: Callable = Callable()) -> void:
	var dialog := NOTICE_SCENE.instantiate() as NoticeDialog
	dialog.setup(tone, StringName(prefix + ".title"), [tr(StringName(prefix + ".line1")), tr(StringName(prefix + ".line2"))],
		[], tr(StringName(prefix + ".note")))
	if action.is_valid():
		dialog.set_buttons(action_key, &"dialog.close")
		dialog.confirmed.connect(func() -> void: action.call())
	else:
		dialog.set_buttons(&"dialog.ok")
	_queue_notice(dialog)

func _queue_notice(dialog: Control) -> void:
	_pending_notices.append(dialog)
	_open_next_notice.call_deferred()

func has_dialog() -> bool:
	return _dialog_holder.get_child_count() > 0

## A sell or repair dialog is open, so starting the wave must wait.
func has_transaction_dialog() -> bool:
	for dialog in _dialog_holder.get_children():
		if dialog.has_method(&"is_transaction") and dialog.is_transaction():
			return true
	return false

func close_top_dialog() -> void:
	if not has_dialog():
		return
	var dialog := _dialog_holder.get_child(-1)
	if dialog.has_method(&"cancel"):
		dialog.cancel()
	else:
		dialog.queue_free()

func close_all_dialogs() -> void:
	for dialog in _dialog_holder.get_children():
		dialog.queue_free()

func _open_next_notice() -> void:
	if _is_fading or dialogs_held or has_dialog() or _pending_notices.is_empty():
		return
	_dialog_holder.add_child(_pending_notices.pop_front())

func _on_save_failed(reason: StringName) -> void:
	push_warning("ScreenManager: save failed (%s)" % reason)
	match reason:
		SaveManager.REASON_CORRUPT:
			_show_save_notice(NoticeDialog.DANGER, "dialog.save_corrupt", &"dialog.save_corrupt.new", SaveManager.start_new_save)
		SaveManager.REASON_WRITE_ERROR:
			_show_save_notice(NoticeDialog.WARNING, "dialog.save_failed", &"dialog.save_failed.retry", SaveManager.save)
		SaveManager.REASON_VERSION_TOO_NEW:
			_show_save_notice(NoticeDialog.WARNING, "dialog.save_too_new")
		_:
			_show_save_notice(NoticeDialog.WARNING, "dialog.save_blocked")

## SaveManager loads before this node listens, so a failure from that first load is missed.
## Wait for the first screen change: the fade has closed all dialogs by then and the notice
## opens on the new screen.
func _watch_startup_load_failure() -> void:
	if SaveManager.load_failure == &"":
		return
	if screen_changed.is_connected(_show_startup_load_failure):
		return
	screen_changed.connect(_show_startup_load_failure, CONNECT_ONE_SHOT)

func _show_startup_load_failure(_scene_path: String) -> void:
	if SaveManager.load_failure == &"":
		return
	_on_save_failed(SaveManager.load_failure)

func _on_run_recovered(prestige_gain: int) -> void:
	show_notice(&"dialog.run_recovered.title", &"dialog.run_recovered.body", {"value": prestige_gain})

func _tween_fade(target_alpha: float, seconds := fade_duration) -> void:
	# Real time: ignores Engine.time_scale (x2/x3) and keeps running while paused.
	var tween := create_tween()
	tween.set_ignore_time_scale(true)
	tween.tween_property(_fade, "color:a", target_alpha, seconds)
	if _arena_loading_card.visible and target_alpha == 0.0:
		tween.parallel().tween_property(_arena_loading_card, "modulate:a", 0.0, seconds)
	await tween.finished
