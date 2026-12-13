class_name BeginnerLoot
extends CenterCard
## As the beginner run lets the player fight on their own (wave 2), this card tells what killing
## enemies brings: experience, gold and Mithril, each with what it is for. Looks like HazardIntro.

var _told := false
var _run: BeginnerRun


func _ready() -> void:
	super()
	set_process(false)
	_run = BeginnerRun.find(get_tree())
	if _run != null and _run.practice.is_empty():
		_run.step_changed.connect(_on_step_changed)


func _on_step_changed(step: StringName) -> void:
	# The lessons in a fight come back to the same step.
	set_process(step == BeginnerSteps.FREE and not _told)


func _process(_delta: float) -> void:
	if _run.prompt_pending() or _run.is_busy() or TimeManager.is_paused or ScreenManager.has_dialog():
		return
	set_process(false)
	_told = true
	open()
