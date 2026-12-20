class_name ReminderArrows
extends Control
## The arrow of PlayReminders, in every run of an account that has not used them yet, but the tutorial, the training room and the lessons of the
## lesson board: under the speed buttons, the button that calls the wave early or the weather's icon,
## pointing up, with the words past its tail. It breathes like the guide's arrows. When the early
## call's arrow comes in a break, the break is set to BeginnerData.remind_call_break seconds; nothing
## stops. In the beginner run it waits while a lesson lights something or stops the fight.
## The first time an account gets each of these arrows, the rest of the screen also dims around what it
## points at for focus_time seconds (palette `beginner_light`), the words over the dim; then the dim
## fades and the arrow and words stay to the end of the reminder.

## The words under each arrow, on a PC and on a phone. The view has no arrow (BeginnerViewToast).
const WORDS := {
	PlayReminders.SPEED: [&"beginner.remind.speed", &"phone.beginner.remind.speed"],
	PlayReminders.CALL: [&"beginner.countdown2.caption", &"phone.beginner.countdown2.caption"],
	PlayReminders.WEATHER: [&"beginner.weather.where", &"phone.beginner.weather"],
}

const GROUP := &"reminder_arrows"
## The third-person view joins the queue once the run reaches this wave.
const VIEW_FROM_WAVE := 3

@export var speed_buttons: Control
@export var start_button: Control
## The beginner run's light: no arrow comes while it lights something.
@export var pointer: BeginnerPointer
## Palette `beginner_guide`, as the guide's other arrows.
@export var arrow_color := Color("#12deff")
@export var arrow_outline := Color(0.05, 0.04, 0.03, 0.9)
@export var arrow_length := 54.0
## Between the bottom of what it points at and the arrow's tip.
@export var arrow_gap := 10.0

## The game's other lessons and notes on the HUD: no reminder comes while one of them shows, and the
## ones that come on their own (BeginnerViewToast, BossArmorIntro) wait for a reminder to go.
@export var notices: Array[Control] = []

## Seconds the screen stays dim around the button, the first time only.
@export var focus_time := 2.0
## Palette `beginner_light`.
@export var focus_line := Color("#FFC83D")
@export var focus_dim := Color(0.0, 0.0, 0.0, 0.74)
@export var focus_fade := 0.3

var _reminders: PlayReminders
## Pausable real time the dim around the button ends at.
var _focus_until := -INF
var _wave_manager: WaveManager
var _run: BeginnerRun
## Looked up again only while missing: the weather's icon and the camera come after this node.
var _chip: WeatherChip
var _rig: CameraRig
var _hero: Node
## Filled again each frame for PlayReminders.update, not made anew.
var _shown_now: Dictionary = {}
var _used_now: Dictionary = {}
## The early call was pressed since the last frame while it could go through.
var _called := false
## The button to call the wave early showed and took presses last frame. Read when it is pressed: the
## wave manager may have answered the press, and shut the button, before this hears of it.
var _could_call := false


func _ready() -> void:
	add_to_group(GROUP)
	# Over the alerts in the corner, which would hide the words.
	z_index = 5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	set_process(false)
	_look_for_run.call_deferred()


func _exit_tree() -> void:
	if EventBus.next_wave_requested.is_connected(_on_wave_called):
		EventBus.next_wave_requested.disconnect(_on_wave_called)


## Once the run's nodes are all in the tree; it stays off when unwanted, or when the account has used
## them all.
func _look_for_run() -> void:
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	_wave_manager = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	_run = get_tree().get_first_node_in_group(BeginnerRun.GROUP) as BeginnerRun
	if run_state != null and _wave_manager != null and not run_state.is_tutorial \
			and not run_state.is_training and (_run == null or _run.practice.is_empty()):
		_reminders = PlayReminders.new(RunLoader.beginner_data())
		EventBus.next_wave_requested.connect(_on_wave_called)
		set_process(not _reminders.all_learned())


## True while a reminder's arrow is on the screen of the tree.
static func is_up(tree: SceneTree) -> bool:
	for node in tree.get_nodes_in_group(GROUP):
		if (node as CanvasItem).is_visible_in_tree():
			return true
	return false


func showing() -> StringName:
	return _reminders.showing() if _reminders != null else &""


## The queue of this run, null where no reminder is wanted.
func reminders() -> PlayReminders:
	return _reminders


func _process(_delta: float) -> void:
	if _reminders == null:
		return
	if _reminders.all_learned() and _reminders.showing() == &"" and TimeManager.pausable_real_time >= _focus_until:
		# Every one used: nothing is left to watch for the rest of the run.
		hide()
		set_process(false)
		return
	if not is_instance_valid(_chip):
		_chip = get_tree().get_first_node_in_group(WeatherChip.GROUP) as WeatherChip
	if not is_instance_valid(_rig):
		_rig = get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	var chip := _chip
	var rig := _rig
	var shown := _shown_now
	shown[PlayReminders.SPEED] = _shown(speed_buttons) and (_run == null or _run.allows_speed())
	# Never before wave 1 has come: the opening break has nothing to call early yet.
	shown[PlayReminders.CALL] = _shown(start_button) and not (start_button as BaseButton).disabled \
			and (_wave_manager.current_wave > 1 or _wave_manager.waves_cleared > 0)
	shown[PlayReminders.WEATHER] = _shown(chip)
	# BeginnerViewToast says it, in the middle of the screen; a phone has no other view.
	shown[PlayReminders.VIEW] = not PhoneInput.enabled and rig != null and rig.corridor_chase != null \
			and _wave_manager.current_wave >= VIEW_FROM_WAVE and (_run == null or not _run.locks_view(true)) \
			and not _in_town()
	var used := _used_now
	used[PlayReminders.SPEED] = TimeManager.get_time_scale() > 1
	used[PlayReminders.CALL] = _called
	used[PlayReminders.WEATHER] = chip != null and chip.is_tip_shown()
	used[PlayReminders.VIEW] = rig != null and rig.is_third_person_chosen()
	_called = false
	_could_call = _shown(start_button) and not (start_button as BaseButton).disabled
	var before := _reminders.showing()
	_reminders.update(shown, used, _is_free())
	if _reminders.showing() == PlayReminders.CALL and before != PlayReminders.CALL:
		_set_break(RunLoader.beginner_data().remind_call_break)
	var now_showing := _reminders.showing()
	if now_showing != before:
		_focus_until = -INF
		var key := StringName("remind_focus_" + String(now_showing))
		if now_showing != &"" and now_showing != PlayReminders.VIEW and not BeginnerRun.is_learned(key):
			BeginnerRun.mark_learned(key)
			_focus_until = TimeManager.pausable_real_time + focus_time
	visible = _reminders.showing() != &"" and not TimeManager.is_paused
	if visible:
		queue_redraw()


func _on_wave_called() -> void:
	_called = _called or _could_call


## Nothing else on screen asks for the player: no pause, no dialog, and in the beginner run nothing lit,
## no gift on its way and the fight moving.
func _is_free() -> bool:
	if TimeManager.is_paused or ScreenManager.has_dialog():
		return false
	for notice in notices:
		if _shown(notice):
			return false
	if _run == null:
		return true
	return (pointer == null or not pointer.is_lighting()) and _run.overlay == BeginnerSteps.OFF \
			and _run.gift == &"" and not _run.stage.is_fight_frozen()


## The break before the next wave is set to these seconds, a held clock left alone. Set, not capped: a
## break with only a few seconds left is lengthened on purpose, so the player has time to read the arrow
## and press the button.
func _set_break(seconds: float) -> void:
	if _wave_manager.wave_state == Enums.WaveState.PREP and not _wave_manager.clock_held \
			and not _wave_manager.wait_for_early_call:
		_wave_manager.wave_timer = seconds




func _target() -> Control:
	match _reminders.showing():
		PlayReminders.SPEED:
			return speed_buttons
		PlayReminders.CALL:
			return start_button
		PlayReminders.WEATHER:
			return _chip
	return null


## Inside the quarter, where the view cannot change.
func _in_town() -> bool:
	if not is_instance_valid(_hero):
		_hero = get_tree().get_first_node_in_group(&"commander")
	return _hero != null and _hero.get(&"town_state") != null and _hero.town_state.in_town


## The dim around the button the first time, fading out at its end.
func _draw_focus(hole: Rect2) -> void:
	var left := _focus_until - TimeManager.pausable_real_time
	if left <= 0.0:
		return
	var strength := clampf(left / focus_fade, 0.0, 1.0)
	var dim := focus_dim
	dim.a *= strength
	var screen := Rect2(Vector2.ZERO, size)
	hole = hole.intersection(screen)
	draw_rect(Rect2(0, 0, size.x, hole.position.y), dim)
	draw_rect(Rect2(0, hole.end.y, size.x, size.y - hole.end.y), dim)
	draw_rect(Rect2(0, hole.position.y, hole.position.x, hole.size.y), dim)
	draw_rect(Rect2(hole.end.x, hole.position.y, size.x - hole.end.x, hole.size.y), dim)
	var line := focus_line
	line.a *= strength
	draw_rect(hole, line, false, 4.0)


func _shown(control: Control) -> bool:
	return control != null and control.is_visible_in_tree()


func _draw() -> void:
	var target := _target()
	if _reminders == null or not _shown(target):
		return
	var push := sin(TimeManager.real_time * 4.0) * 6.0
	var rect := get_global_transform().affine_inverse() * target.get_global_rect()
	_draw_focus(rect.grow(10.0))
	var tip := Vector2(rect.get_center().x, rect.end.y + arrow_gap - push)
	TownArrow.draw_head(self, tip, Vector2.UP, arrow_length, arrow_color, arrow_outline)
	var words: Array = WORDS[_reminders.showing()]
	var caption := tr(words[1] if PhoneInput.enabled else words[0])
	var px := 38 if PhoneInput.enabled else 34
	var font := get_theme_default_font()
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2(rect.get_center().x - width * 0.5, rect.end.y + arrow_gap + arrow_length + 20.0 + px)
	at.x = clampf(at.x, 16.0, maxf(16.0, size.x - width - 16.0))
	draw_string_outline(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 10, BeginnerPointer.CAPTION_OUTLINE)
	draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, BeginnerPointer.CAPTION_COLOR)
