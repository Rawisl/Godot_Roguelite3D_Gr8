class_name HazardGuideButton
extends Button
## The round "?" left of the speed button while the commander is in the Hazard room: it opens the
## Hazard card again, and the card shrinks back into it when closed. Hidden outside the room.

## The card it opens; it flies to and from this button.
@export var card: CenterCard
## The speed button on the top right, which the button sits beside, at its size (phones scale it).
@export var speed_button: Control
## Space between the speed button and this one, as a share of the button's height: the phone row
## spaces its round buttons wider than the desktop corner.
@export var gap_ratio := 0.19
@export var phone_gap_ratio := 0.52


func _ready() -> void:
	hide()
	focus_mode = Control.FOCUS_NONE
	tooltip_text = tr(&"hud.hazard.guide")
	pressed.connect(_on_pressed)
	EventBus.hazard_trial_crossing_finished.connect(show)
	EventBus.hazard_trial_exited.connect(hide.unbind(5))
	EventBus.run_started.connect(hide)
	if card != null:
		card.home = self
	visibility_changed.connect(_place)
	# After the phone layout restyled the speed button.
	_match_phone_style.call_deferred()


func _process(_delta: float) -> void:
	if visible:
		_place()


## Left of the speed button and as tall, wherever the phone layout put it.
func _place() -> void:
	if speed_button == null:
		return
	var anchor := speed_button.get_global_rect()
	var base := maxf(custom_minimum_size.y, 1.0)
	scale = Vector2.ONE * anchor.size.y / base
	var gap := anchor.size.y * (phone_gap_ratio if PhoneInput.enabled else gap_ratio)
	global_position = Vector2(anchor.position.x - gap - anchor.size.y, anchor.position.y)


## On phones the corner buttons are dark discs with a gold rim: take the speed button's look.
func _match_phone_style() -> void:
	if not PhoneInput.enabled or speed_button == null:
		return
	var cycle := speed_button.get_node_or_null(^"Cycle") as Button
	if cycle == null:
		return
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		add_theme_stylebox_override(state, cycle.get_theme_stylebox(&"pressed" if state == &"pressed" else &"normal"))
	var rim := speed_button.get(&"triangle_color") as Color
	for color: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		add_theme_color_override(color, rim)


func _on_pressed() -> void:
	if card != null and not card.visible:
		card.open()
