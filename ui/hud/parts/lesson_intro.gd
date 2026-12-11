class_name LessonIntro
extends CenterCard
## The card that opens each tutorial lesson, before its first step: which lesson it is, why it
## matters in a real run (cause), how it is done (teach); its button starts the practice, the
## lesson's steps. The run waits behind it, and the lesson only starts once it is closed.

## On phones: the text size of why and how, of their headings, and how wide the card reads.
@export var phone_text_size := 28
@export var phone_heading_size := 22
@export var phone_text_width := 900.0

## Group TutorialService finds the card by: with it, a lesson waits for the Practice button.
const GROUP := &"lesson_intro"

var _service: TutorialService
var _shown := false


func _ready() -> void:
	add_to_group(GROUP)
	super()
	if PhoneInput.enabled:
		for label: Label in [%Why, %How]:
			label.add_theme_font_size_override(&"font_size", phone_text_size)
			label.custom_minimum_size.x = phone_text_width
		for label: Label in [%WhyTitle, %HowTitle, %Kicker]:
			label.add_theme_font_size_override(&"font_size", phone_heading_size)
	_service = get_tree().get_first_node_in_group(&"tutorial") as TutorialService
	if _service == null:
		return
	_service.step_changed.connect(_on_step_changed)
	# The run waits behind the card; the lesson itself starts when the card closes.
	closed.connect(_service.start_practice)
	EventBus.run_started.connect(func() -> void: _shown = false)


func _on_step_changed(step: StringName) -> void:
	if _shown or not TutorialService.is_step(step):
		return
	_shown = true
	var lesson := _service.lesson()
	var id := String(lesson.id)
	var number := TutorialService.LESSONS.find(lesson) + 1
	%Kicker.text = UiFormat.tr_fmt(&"tutorial.lesson.kicker_required" if lesson.get("required", false)
		else &"tutorial.lesson.kicker", {"n": number})
	%Title.text = tr("tutorial.lesson.%s.title" % id)
	%Why.text = tr("tutorial.lesson.%s.why" % id)
	var how := "tutorial.lesson.%s.how" % id
	# Phones have their own way to say it where the keys differ.
	if PhoneInput.enabled and tr("phone." + how) != "phone." + how:
		how = "phone." + how
	%How.text = UiFormat.tr_fmt(StringName(how), {
		"move": TutorialHint.cap_text([&"move_up", &"move_left", &"move_down", &"move_right"]),
		"skills": TutorialHint.cap_text([&"skill_1", &"skill_2", &"skill_3"]),
		"view": TutorialHint.cap_text(&"view_toggle"),
		"interact": TutorialHint.cap_text(&"interact"),
		"repair": TutorialHint.cap_text(&"emergency_repair"),
		"potion": TutorialHint.cap_text(TownSupplies.ACTION_POTION),
		"scroll": TutorialHint.cap_text(TownSupplies.ACTION_SCROLL),
	})
	open.call_deferred()
