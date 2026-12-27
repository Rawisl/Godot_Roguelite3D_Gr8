class_name WinningOutro
extends CanvasLayer
## Plays once when the run is won, before the victory panel. It starts from the battle as it is: the
## camera comes down on the fox where it stands, in a warm light, and the battlefield gives way to the
## dark of the intro film around it, where the same fox stands in the same place of the picture, facing
## the same way, and only then turns up its road. There the monsters are beaten one kind after another and everyone protected
## comes home (Homecoming). It darkens around the number of runs played, which starts to go up as at a
## lost run, falls back and turns golden. Then the figure of the intro film is there again, with one
## line that says what is ahead, and the battle is back as it was. show_at() draws any moment of it;
## the game stands meanwhile (TimeManager VICTORY_OUTRO).

signal finished

## Seconds a key, button or finger is held to skip, to leave it in black then, and to show the word.
const SKIP_HOLD := 1.0
const SKIP_FADE := 0.4
const SKIP_HINT := 2.5
const MAX_STEP := 0.1

# The moments of the film, in its own seconds.
const DAWN_FROM := 0.8
const DAWN_TO := 3.0
const PUSH_FROM := 0.2
const PUSH_TO := 2.9
## Seconds the battlefield takes to give way to the dark, from Homecoming.STAGE_FROM.
const DARK_SECONDS := 1.8
const CLOSE_FROM := 42.4
const CLOSE_SECONDS := 1.6
const NUMBER_FROM := 43.4
const COUNT_AT := 44.3
const FALL_AT := 44.85
const GOLD_AT := 45.2
## The dark opens again on the figure, and the number goes up out of the way.
const OPEN_FROM := Homecoming.OPEN
const OPEN_SECONDS := 1.8
const WORDS_FROM := Homecoming.FIGURE + Homecoming.APPEAR + 0.1
const BLACK_FROM := 53.8
const END := 55.6
## The speech nobody can read: [speaker, from, to, metres above the ground, letters].
const BUBBLES: Array[Array] = [
	[&"safe_mother", 24.9, 26.2, 1.8, 7], [&"smith", 27.6, 28.9, 1.8, 8], [&"child", 29.6, 31.4, 1.2, 6],
	[&"father", 32.9, 34.8, 1.9, 8], [&"mother", 34.0, 35.4, 1.8, 6],
]
## Sounds of the moments outside the fights.
const CUES: Array[Array] = [
	[Homecoming.STAGE_FROM, &"film_ripple_fox"], [Homecoming.FINALE, &"boss_enraged"],
	[Homecoming.STRIKE, &"fortress_heavy_hit"], [Homecoming.RED_GONE, &"film_glitch"], [Homecoming.FAMILY, &"film_ripple_people"],
	[Homecoming.VILLAGE, &"film_ripple_people"], [Homecoming.CHILDREN, &"film_ripple_people"], [Homecoming.PARENTS, &"film_ripple_people"],
	[34.0, &"film_heartbeat"], [Homecoming.FADE_FROM, &"film_whisper"], [COUNT_AT, &"film_tick"], [GOLD_AT, &"film_heartbeat"], [OPEN_FROM, &"film_flame"], [WORDS_FROM, &"film_whisper"],
]

## Share of a step the number goes up before it falls back.
const PEEK := 0.45
## Letters of the line written per second.
const WRITING := 17.0

## Metres the picture is high where the camera ends on the fox, for a fox of the film's size.
const VIEW := 7.5
## Where the camera looks from, when the battle has no camera of its own.
const CAMERA_OFFSET := Vector3(16.0, 14.0, 11.0)
## Metres from the middle of the fortress to where the fox stands when there is no commander.
const FRONT := 6.0

## Game seconds the fallen boss is seen before the film.
@export var wait_seconds := 2.0
## Real seconds the black takes to lift off the battle at the end.
@export var lift_seconds := 1.4

var time := 0.0
var playing := false
## Runs played before the one just won.
var runs := 0
## Seconds later than here that the way home and all after it come, in a film that has more before them.
var shift := 0.0
var skip_held := 0.0
var skip_hint_left := 0.0
var _held: Dictionary[String, bool] = {}
var _away := false
var _leaving := 0.0
## From the first picture until the battle is given back.
var _busy := false
## The track of the battle, to go back to.
var _battle_music: AudioStream
var _still := false
## The dark hides the whole battle, which is not drawn meanwhile.
var _covers := false
var _ink: Color

var _fortress: Node3D
var _camera: Camera3D
var _previous_camera: Camera3D
var _from: Transform3D
var _to: Transform3D
var _from_size := VIEW
var _to_size := VIEW
var _lens := Vector2.ZERO
## Where the fox stands and which way it faces.
var _stand: Transform3D
var _stage: Node3D
var _hero: IntroFilmFigure
var _hidden_layers: Array[CanvasLayer] = []
var _commander: Node3D
var _dialogs_were_held := false

@onready var _dawn: TextureRect = %Dawn
@onready var _home: Homecoming = %Home
@onready var _dark: TextureRect = %Dark
@onready var _screen: ColorRect = %Screen
@onready var _number: LoopNumber = %Number
@onready var _words: LoopNumber = %Words
@onready var _black: ColorRect = %Black


func _ready() -> void:
	visible = false
	_ink = _number.ink
	_screen.material = _screen.material.duplicate()
	_dark.texture = _home.get_texture()


## Waits for the fallen boss to be seen, plays, and returns once the battle is back.
func play(fortress: Node3D) -> void:
	await TimeManager.wait_pausable_real(wait_seconds)
	open(fortress)
	playing = true
	await finished


## Stops the battle and sets the stage, at the first moment of the film.
func open(fortress: Node3D) -> void:
	_fortress = fortress
	_still = GameState.get_setting(&"reduced_motion", false) == true
	_home.calm = GameState.get_setting(&"reduce_flash", false) == true
	_home.still = _still
	# Drawn as sharp as the battle, in the pixels of the window.
	_home.size = Vector2i(get_window().size).max(Vector2i.ONE * 2)
	_home.msaa_3d = get_viewport().msaa_3d
	_home.scaling_3d_scale = get_viewport().scaling_3d_scale
	runs = maxi(int(SaveManager.get_section(SaveManager.PROFILE)["stats"]["total_runs"]), 0)
	TimeManager.reset_time_scale()
	TimeManager.request_pause(TimeManager.REASON_VICTORY_OUTRO)
	_dialogs_were_held = ScreenManager.dialogs_held
	ScreenManager.dialogs_held = true
	_busy = true
	_battle_music = AudioManager.current_music()
	if AudioManager.music != null:
		AudioManager.play_music(AudioManager.music.winning_outro)
	_clear_the_view()
	_set_stage()
	_set_camera()
	_home.opening_pitch = asin(clampf(_to.basis.z.y, -1.0, 1.0))
	# Turned to the camera of the dark as it is to the battle's.
	var faced := atan2(_stand.basis.z.x, _stand.basis.z.z)
	_home.opening_yaw = Homecoming.YAW + faced - atan2(_to.basis.z.x, _to.basis.z.z)
	visible = true
	show_at(0.0)


func _process(delta: float) -> void:
	if not playing or _away:
		return
	delta = minf(delta, MAX_STEP)
	_watch_skip(delta)
	if _leaving > 0.0:
		_leaving -= delta
		_black.color.a = maxf(_black.color.a, 1.0 - maxf(_leaving, 0.0) / SKIP_FADE)
		_show_hint()
		if _leaving <= 0.0:
			_end()
		return
	show_at(time + delta)
	if time >= END + shift:
		_end()


## Nothing pressed now reaches the battlefield; a press held long enough skips the film.
func _input(event: InputEvent) -> void:
	if not _busy:
		return
	var source := ""
	if event is InputEventKey:
		source = "key %d" % (event as InputEventKey).physical_keycode
	elif event is InputEventMouseButton:
		source = "mouse %d" % (event as InputEventMouseButton).button_index
	elif event is InputEventJoypadButton:
		source = "joypad %d %d" % [event.device, (event as InputEventJoypadButton).button_index]
	elif event is InputEventScreenTouch:
		source = "finger %d" % (event as InputEventScreenTouch).index
	if not source.is_empty():
		if event.is_pressed():
			_held[source] = true
			_away = false
			skip_hint_left = SKIP_HINT
		else:
			_held.erase(source)
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# A key let go in another window is never heard of.
		_held.clear()
		_away = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_away = false


## Freed in the middle, as when the battlefield is left: nothing stays stopped or hidden.
func _exit_tree() -> void:
	if _busy:
		_restore()
		_release()


func show_at(moment: float) -> void:
	for cue in CUES:
		_sound(cue[0], moment, cue[1])
	for from in Homecoming.FIGHTS:
		_sound(from, moment, &"film_ripple_enemy")
		_sound(from + Homecoming.HIT, moment, &"enemy_hit")
	for index in Homecoming.LOOPS:
		var hit := Homecoming.FIGHTS[index] + Homecoming.HIT
		_sound(hit + Homecoming.RISE, moment, &"film_ripple_fox")
		_sound(hit + Homecoming.ARRIVE, moment, &"film_flame")
	_sound(Homecoming.FIGHTS[-1] + Homecoming.HIT + 0.6, moment, &"table_collapse")
	time = moment
	_show_battle()
	_show_home()
	_cover_battle(_dark.modulate.a >= 1.0)


func _show_battle() -> void:
	_place_camera()
	_hero.show_at(time)
	_dawn.modulate.a = smoothstep(DAWN_FROM, DAWN_TO, time)


## The way home and all that follows it, in the seconds of this film.
func _show_home() -> void:
	var moment := time
	time = moment - shift
	_show_dark()
	_show_number()
	_show_bubbles()
	_words.written = int(maxf(0.0, time - WORDS_FROM) * WRITING)
	_words.alpha = smoothstep(WORDS_FROM, WORDS_FROM + 0.2, time)
	_black.color.a = smoothstep(BLACK_FROM, END, time)
	time = moment
	_words.time = time
	_show_hint()


func _cover_battle(covers: bool) -> void:
	if covers == _covers:
		return
	_covers = covers
	if covers:
		WorldCover.cover(get_viewport())
	else:
		WorldCover.uncover(get_viewport())


## Asks for a sound when the film passes its moment.
func _sound(due: float, moment: float, id: StringName) -> void:
	if time < due and moment >= due:
		EventBus.sfx_requested.emit(id, Vector3.ZERO, -1)


## The stage of the dark is drawn only while it shows.
func _show_dark() -> void:
	var shown := smoothstep(Homecoming.STAGE_FROM, Homecoming.STAGE_FROM + DARK_SECONDS, time)
	_dark.visible = shown > 0.0
	_dark.modulate.a = shown
	_home.render_target_update_mode = SubViewport.UPDATE_ALWAYS if shown > 0.0 else SubViewport.UPDATE_DISABLED
	if shown > 0.0:
		_home.show_at(time)


func _show_bubbles() -> void:
	_words.bubbles.clear()
	for index in range(BUBBLES.size()):
		var bubble: Array = BUBBLES[index]
		var from: float = bubble[1]
		var to: float = bubble[2]
		if time < from or time > to:
			continue
		var alpha := clampf(minf((time - from) / 0.2, (to - time) / 0.35), 0.0, 1.0)
		var point := _home.speaker_point(bubble[0], bubble[3])
		_words.bubbles.append([point, bubble[4], alpha, index, int((time - from) * IntroFilmOverlay.WRITING) + 1])


func _show_number() -> void:
	var shown := smoothstep(NUMBER_FROM, NUMBER_FROM + 0.4, time)
	var gilded := smoothstep(GOLD_AT, GOLD_AT + 0.6, time)
	var peek := 0.0 if _still else PEEK * (smoothstep(COUNT_AT, COUNT_AT + 0.4, time) - smoothstep(FALL_AT, FALL_AT + 0.2, time))
	_number.before = runs
	_number.value = runs + peek
	_number.alpha = shown
	_number.ink = _ink.lerp(_number.gold, gilded)
	var opened := smoothstep(OPEN_FROM, OPEN_FROM + OPEN_SECONDS, time)
	_number.rise = opened
	_number.queue_redraw()
	var closed := smoothstep(CLOSE_FROM, CLOSE_FROM + CLOSE_SECONDS, time) * (1.0 - opened)
	# The shader copies the whole picture, so it is there only when it has something to do.
	_screen.visible = closed > 0.0
	var material := _screen.material as ShaderMaterial
	material.set_shader_parameter(&"closed", closed)
	material.set_shader_parameter(&"light", shown * lerpf(0.5, 1.0, gilded))


func _show_hint() -> void:
	_words.hint = clampf(skip_hint_left / 0.4, 0.0, 1.0)
	_words.held = skip_held
	_words.queue_redraw()


func _watch_skip(delta: float) -> void:
	var pressing := not _held.is_empty()
	skip_hint_left = SKIP_HINT if pressing else maxf(0.0, skip_hint_left - delta)
	skip_held = minf(skip_held + delta / SKIP_HOLD, 1.0) if pressing else 0.0
	if skip_held >= 1.0 and _leaving <= 0.0 and time < BLACK_FROM + shift:
		_leaving = SKIP_FADE


## In black: the battle comes back as it was, then the black lifts and the game goes on.
func _end() -> void:
	playing = false
	_black.color.a = 1.0
	for node: CanvasItem in [_dawn, _dark, _screen, _number, _words]:
		node.visible = false
	_home.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# Not when it is freed in the middle: leaving the battlefield picks its own music.
	AudioManager.play_music(_battle_music)
	_restore()
	var lift := create_tween().set_ignore_time_scale(true)
	lift.tween_property(_black, "color:a", 0.0, lift_seconds)
	await lift.finished
	_busy = false
	_release()
	finished.emit()
	queue_free()


func _release() -> void:
	ScreenManager.dialogs_held = _dialogs_were_held
	TimeManager.release_pause(TimeManager.REASON_VICTORY_OUTRO)


func _clear_the_view() -> void:
	for node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var canvas := node as CanvasLayer
		if canvas != self and canvas.visible:
			canvas.hide()
			_hidden_layers.append(canvas)


func _restore() -> void:
	_cover_battle(false)
	for canvas in _hidden_layers:
		if is_instance_valid(canvas):
			canvas.show()
	_hidden_layers.clear()
	if is_instance_valid(_commander):
		_commander.show()
	_commander = null
	if is_instance_valid(_previous_camera) and _previous_camera.is_inside_tree():
		_previous_camera.make_current()
	for node: Node in [_camera, _stage]:
		if is_instance_valid(node):
			node.queue_free()


## A copy of the fox takes the commander's place, as big and facing the same way, so that it can stand
## at ease and turn while the game is stopped. With no commander on the field it stands before the fortress.
func _set_stage() -> void:
	_stage = Node3D.new()
	get_parent().add_child(_stage)
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	var model: Node3D = null
	var toward := Vector3(CAMERA_OFFSET.x, 0.0, CAMERA_OFFSET.z).normalized()
	_stand = Transform3D(Basis(Vector3.UP, atan2(toward.x, toward.z)).scaled(Vector3.ONE * IntroFilmFigure.FOX_SIZE),
			_fortress.global_position + Vector3(FRONT, 0.0, 0.0))
	if commander != null and commander.visible:
		_commander = commander
		model = commander.get_node_or_null(^"AimPivot/Model/CommanderModel/Fox") as Node3D
		if model != null:
			_stand = model.global_transform
		else:
			_stand = Transform3D(Basis(Vector3.UP, commander.global_rotation.y).scaled(Vector3.ONE * IntroFilmFigure.FOX_SIZE),
					commander.global_position)
		commander.hide()
	_hero = IntroFilmFigure.create(IntroFilmFigure.FOX, 1.0, "Idle_A", 1.0, null)
	_stage.add_child(_hero)
	_hero.global_transform = _stand
	if model != null:
		_dress(model)


## The copy wears what the commander's own model wears.
func _dress(model: Node3D) -> void:
	for node in _hero.find_children("*", "MeshInstance3D", true, false):
		var worn := model.find_child(String(node.name), true, false) as MeshInstance3D
		if worn != null:
			(node as MeshInstance3D).material_override = worn.material_override


## The camera keeps the angle of the battle's, so nothing swings: it only comes down on the fox.
func _set_camera() -> void:
	_previous_camera = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	get_parent().add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	# As big in the picture as the fox of the dark is, whatever size the commander is.
	var size := _stand.basis.get_scale().y / IntroFilmFigure.FOX_SIZE
	var target := _stand.origin + Vector3.UP * Homecoming.OPENING_HEIGHT * size
	_to_size = VIEW * size
	_from_size = _to_size
	_from = Transform3D(Basis.IDENTITY, target + CAMERA_OFFSET).looking_at(target)
	if _previous_camera != null:
		_camera.environment = _previous_camera.environment
		_camera.far = _previous_camera.far
		_camera.projection = _previous_camera.projection
		_camera.fov = _previous_camera.fov
		_camera.near = _previous_camera.near
		_camera.keep_aspect = _previous_camera.keep_aspect
		_lens = Vector2(_previous_camera.h_offset, _previous_camera.v_offset)
		_from = _previous_camera.global_transform
		if _previous_camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
			_from_size = _previous_camera.size
	var back := _from.basis.z.normalized()
	var distance := (_from.origin - target).dot(back)
	if _camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		distance = _to_size / (2.0 * tan(deg_to_rad(_camera.fov) * 0.5))
	_to = Transform3D(_from.basis, target + back * distance)
	_camera.make_current()


func _place_camera() -> void:
	var push := 1.0 if _still else smoothstep(PUSH_FROM, PUSH_TO, time)
	_camera.global_transform = _from.interpolate_with(_to, push)
	_camera.size = lerpf(_from_size, _to_size, push)
	_camera.h_offset = _lens.x * (1.0 - push)
	_camera.v_offset = _lens.y * (1.0 - push)

