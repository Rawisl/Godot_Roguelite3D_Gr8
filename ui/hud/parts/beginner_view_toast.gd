class_name BeginnerViewToast
extends PanelContainer
## From the wait after the wave the Battlecry was handed over in, a note in the middle of the screen asks
## the player to try the third-person view. It stays until the player switches the view once, then never
## comes back. An account that left before that sees it in its next run. It steps aside while the card
## drawer is open or a reminder's arrow shows (ReminderArrows), and comes back after.

const LESSON := &"view"

## The key is written in this colour.
@export var key_color := Color("#ff4444")
@export var fade_time := 0.25

var _run: BeginnerRun
var _rig: CameraRig

@onready var _try := %Try as RichTextLabel


func _ready() -> void:
	hide()
	modulate.a = 0.0
	_run = BeginnerRun.find(get_tree())
	if _run == null or not _run.practice.is_empty() or PhoneInput.enabled or BeginnerRun.is_learned(LESSON):
		set_process(false)
		return
	EventBus.run_ended.connect(_stop.unbind(2))


func _process(delta: float) -> void:
	if _rig == null:
		_rig = get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
		if _rig == null or _rig.corridor_chase == null:
			return
	if _rig.is_third_person_chosen():
		BeginnerRun.mark_learned(LESSON)
		_stop()
		return
	var due := not _run.locks_view(false) and not _run.stage.town().in_town and not _run.is_busy() \
			and not TimeManager.is_paused and not ScreenManager.has_dialog() and not _drawer_open() \
			and not ReminderArrows.is_up(get_tree())
	if due and not visible:
		var key := OS.get_keycode_string(_rig.view_toggle_key)
		_try.text = "[center]%s[/center]" % tr(&"beginner.view_toast.try").format(
				{"key": "[color=#%s]%s[/color]" % [key_color.to_html(false), key]})
		show()
	modulate.a = move_toward(modulate.a, 1.0 if due else 0.0, delta / fade_time)
	if not due and modulate.a <= 0.0:
		hide()


func _drawer_open() -> bool:
	var drawer := get_tree().get_first_node_in_group(&"reward_drawer")
	return drawer != null and bool(drawer.get(&"opened"))


func _stop() -> void:
	set_process(false)
	var fade := create_tween()
	fade.tween_property(self, ^"modulate:a", 0.0, fade_time)
	fade.tween_callback(hide)
