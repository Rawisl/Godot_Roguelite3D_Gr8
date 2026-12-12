class_name BeginnerLoot
extends CenterCard
## As the beginner run lets the player fight on their own (wave 2), this card tells what killing
## enemies brings: experience, gold and Mithril, each with what it is for. Looks like HazardIntro.

var _told := false


func _ready() -> void:
	super()
	var run := BeginnerRun.find(get_tree())
	if run != null:
		run.step_changed.connect(_on_step_changed)


func _on_step_changed(step: StringName) -> void:
	# The lessons in a fight come back to the same step.
	if step == BeginnerSteps.FREE and not _told:
		_told = true
		open()
