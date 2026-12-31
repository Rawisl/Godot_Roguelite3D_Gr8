class_name ReminderArrows
extends Control
## The arrow of PlayReminders, in every run of an account that has not used them yet, but the tutorial, the training room and the lessons of the
## lesson board: under the speed buttons, the button that calls the wave early or the weather's icon,
## pointing up, with the words past its tail in short lines. It breathes like the guide's arrows. Every
## reminder comes in a break between waves only, raises that break to BeginnerData.remind_break seconds (the one to
## call the wave, which comes again in later breaks, only its first time in a run) and
## goes when the break ends; nothing stops and nothing dims. In the beginner run it waits while a lesson lights something or stops
## the fight. The alerts wait while it shows and come after it (AlertLayer); an urgent one shows at once
## and the arrow steps aside for it. The third-person view has no arrow: one that is up hides when the player switches to
## it and is back, with the time it had left, when they switch back; if the break ended meanwhile, in the next break.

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
## Widest a line of the words may get before it wraps, on a PC and on a phone.
@export var words_width := 560.0
@export var words_width_phone := 640.0

## The game's other lessons and notes on the HUD: no reminder comes while one of them shows, and the
## ones that come on their own (BeginnerViewToast, BossArmorIntro) wait for a reminder to go.
@export var notices: Array[Control] = []
## The alerts: an urgent one takes the arrow's place while it shows.
@export var alerts: AlertLayer

var _reminders: PlayReminders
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
## A break between two waves runs, and one was already raised for the reminder to call the wave.
var _in_break := false
## Its clock ran last frame.
var _clock_ran := false
var _raised_for_call := false
## The third-person view shows: no arrow does.
var _aside := false


func _ready() -> void:
	add_to_group(GROUP)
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


## True while an arrow has the player's attention: the alerts that can wait do (AlertLayer).
static func holds_alerts(tree: SceneTree) -> bool:
	for node in tree.get_nodes_in_group(GROUP):
		var arrows := node as ReminderArrows
		if WORDS.has(arrows.showing()) and not arrows._aside:
			return true
	return false


## True while a reminder is up, also one an urgent alert hides for a moment: no cards rise over it (RewardTray).
func holds_cards() -> bool:
	return showing() != &"" and not _aside


## The queue of this run, null where no reminder is wanted.
func reminders() -> PlayReminders:
	return _reminders


func _process(_delta: float) -> void:
	if _reminders == null:
		return
	if _reminders.all_learned() and _reminders.showing() == &"":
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
	_aside = rig != null and rig.is_third_person()
	var shown := _shown_now
	shown[PlayReminders.SPEED] = not _aside and _shown(speed_buttons) and (_run == null or _run.allows_speed())
	# Never before wave 1 has come: the opening break has nothing to call early yet.
	shown[PlayReminders.CALL] = not _aside and _shown(start_button) and not (start_button as BaseButton).disabled \
			and (_wave_manager.current_wave > 1 or _wave_manager.waves_cleared > 0) \
			and (_run == null or not _run.expects_weapon_lesson())
	shown[PlayReminders.WEATHER] = not _aside and _shown(chip)
	# BeginnerViewToast says it, in the middle of the screen, once no card lies there; a phone has no other view.
	var covered := RewardTray.covers_screen(get_tree())
	shown[PlayReminders.VIEW] = not PhoneInput.enabled and not covered and rig != null and rig.corridor_chase != null \
			and _wave_manager.current_wave >= VIEW_FROM_WAVE and (_run == null or not _run.locks_view(true)) \
			and not _in_town()
	var used := _used_now
	used[PlayReminders.SPEED] = TimeManager.get_time_scale() > 1
	used[PlayReminders.CALL] = _called
	used[PlayReminders.WEATHER] = chip != null and chip.is_tip_shown()
	used[PlayReminders.VIEW] = rig != null and rig.is_third_person_chosen()
	_called = false
	_could_call = _shown(start_button) and not (start_button as BaseButton).disabled
	var in_break := _wave_manager.wave_state == Enums.WaveState.PREP
	var runs := _break_runs()
	if in_break and not _in_break:
		_reminders.new_break()
	elif runs and not _clock_ran:
		_reminders.restart_wait()
	if runs:
		_reminders.note_break_left(_wave_manager.wave_timer / maxf(Engine.time_scale, 0.001))
	_in_break = in_break
	_clock_ran = runs
	var before := _reminders.showing()
	# So does the note about the view while cards lie where it stands.
	if (_aside and WORDS.has(before)) or (before == PlayReminders.VIEW and covered):
		_reminders.step_aside(used)
		if _reminders.showing() != &"" and _wave_manager.wave_state != Enums.WaveState.PREP:
			_reminders.put_back()
		hide()
		return
	if before != &"" and _wave_manager.wave_state != Enums.WaveState.PREP:
		_reminders.end_showing()
	elif in_break and _is_teaching():
		_reminders.give_way()
	_reminders.update(shown, used, runs and _is_free(), RewardTray.shows_cards(get_tree()))
	var is_call := _reminders.showing() == PlayReminders.CALL
	if before == &"" and _reminders.showing() != &"" and not (is_call and _raised_for_call):
		_raised_for_call = _raised_for_call or is_call
		# Raised, never cut: with only a few seconds left the player could not read the arrow and act on it.
		_wave_manager.wave_timer = maxf(_wave_manager.wave_timer, RunLoader.beginner_data().remind_break)
	visible = _reminders.showing() != &"" and not TimeManager.is_paused and not _is_alerted()
	if visible:
		queue_redraw()


func _on_wave_called() -> void:
	_called = _called or _could_call


## An urgent alert is up: it goes before the arrow.
func _is_alerted() -> bool:
	return alerts != null and alerts.shows_urgent()


## Nothing else on screen asks for the player: no pause, no dialog, no urgent alert, and in the beginner
## run nothing lit, no gift on its way and the fight moving.
func _is_free() -> bool:
	if TimeManager.is_paused or ScreenManager.has_dialog() or _is_alerted():
		return false
	for notice in notices:
		if _shown(notice):
			return false
	return not _is_teaching()


## A lesson of the run has the player: something is lit, a gift is on its way or the fight stands still.
func _is_teaching() -> bool:
	if _run == null:
		return false
	return (pointer != null and pointer.is_lighting()) or _run.overlay != BeginnerSteps.OFF \
			or _run.gift != &"" or _run.stage.is_fight_frozen()


## A break between waves whose clock runs.
func _break_runs() -> bool:
	return _wave_manager.wave_state == Enums.WaveState.PREP and not _wave_manager.clock_held \
			and not _wave_manager.wait_for_early_call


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


func _shown(control: Control) -> bool:
	return control != null and control.is_visible_in_tree()


func _draw() -> void:
	var target := _target()
	if _reminders == null or not _shown(target):
		return
	var push := sin(TimeManager.real_time * 4.0) * 6.0
	var rect := get_global_transform().affine_inverse() * target.get_global_rect()
	var tip := Vector2(rect.get_center().x, rect.end.y + arrow_gap - push)
	TownArrow.draw_head(self, tip, Vector2.UP, arrow_length, arrow_color, arrow_outline)
	_draw_words(Vector2(rect.get_center().x, rect.end.y + arrow_gap + arrow_length + 20.0))


## The words in centred lines under this point, kept on the screen.
func _draw_words(top: Vector2) -> void:
	var words: Array = WORDS[_reminders.showing()]
	var caption := tr(words[1] if PhoneInput.enabled else words[0])
	var px := 38 if PhoneInput.enabled else 34
	var font := get_theme_default_font()
	var widest := 0.0
	for line in caption.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var width := minf(ceilf(widest) + 1.0, words_width_phone if PhoneInput.enabled else words_width)
	var at := Vector2(top.x - width * 0.5, top.y + font.get_ascent(px))
	at.x = clampf(at.x, 16.0, maxf(16.0, size.x - width - 16.0))
	draw_multiline_string_outline(font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, width, px, -1, 10, BeginnerPointer.CAPTION_OUTLINE)
	draw_multiline_string(font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, width, px, -1, BeginnerPointer.CAPTION_COLOR)
