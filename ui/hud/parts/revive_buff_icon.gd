class_name ReviveBuffIcon
extends PanelContainer
## Placeholder look: the revive buff in effect and the game seconds it still has, or that it
## waits for the gate. Draws only from EventBus signals.

var _label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.theme_type_variation = &"HudLabel"
	add_child(_label)
	EventBus.revive_buff_changed.connect(_on_buff_changed)
	EventBus.run_started.connect(hide)
	hide()


func _on_buff_changed(id: StringName, seconds_left: float, running: bool) -> void:
	visible = id != &""
	if not visible:
		return
	var key := &"hud.revive.running" if running else &"hud.revive.waiting"
	_label.text = UiFormat.tr_fmt(key, {"buff": RevivePick.buff_text(id),
			"seconds": ceili(seconds_left - CommanderRevive.EPSILON)})
