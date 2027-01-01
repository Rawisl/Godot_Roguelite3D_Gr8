class_name BeginnerViewToast
extends PanelContainer
## A note in the middle of the screen asks the player to try the third-person view, on a PC, when its turn
## in the reminders comes (PlayReminders.VIEW: once the run reached wave 3). It goes with its turn or once
## the view is switched; switched once, it never comes back. While the card drawer is open or cards stand over the
## fight it is gone at once, its time standing still (ReminderArrows), and comes back after them.

const LESSON := &"view"

## The key is written in this colour.
@export var key_color := Color("#ff4444")
@export var fade_time := 0.25

var _rig: CameraRig

@onready var _try := %Try as RichTextLabel


func _ready() -> void:
	hide()
	modulate.a = 0.0
	if PhoneInput.enabled or BeginnerRun.is_learned(LESSON):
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
	if RewardTray.covers_screen(get_tree()):
		modulate.a = 0.0
		hide()
		return
	var arrows := get_tree().get_first_node_in_group(ReminderArrows.GROUP) as ReminderArrows
	var due := arrows != null and arrows.showing() == PlayReminders.VIEW \
			and not TimeManager.is_paused and not ScreenManager.has_dialog()
	if due and not visible:
		var key := OS.get_keycode_string(_rig.view_toggle_key)
		_try.text = "[center]%s[/center]" % tr(&"beginner.view_toast.try").format(
				{"key": "[color=#%s]%s[/color]" % [key_color.to_html(false), key]})
		show()
	modulate.a = move_toward(modulate.a, 1.0 if due else 0.0, delta / fade_time)
	if not due and modulate.a <= 0.0:
		hide()


func _stop() -> void:
	set_process(false)
	var fade := create_tween()
	fade.tween_property(self, ^"modulate:a", 0.0, fade_time)
	fade.tween_callback(hide)
