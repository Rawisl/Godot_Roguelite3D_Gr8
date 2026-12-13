class_name SkillKindsCard
extends CenterCard
## In the tutorial run, as the buy-a-skill step starts, this card shows the four kinds of card the
## skill drawer sells: active skills, passive skills, stat cards and tower cards, each with two real
## icons, and how the tier letter and buying a card again work.


func _ready() -> void:
	super()
	var service := get_tree().get_first_node_in_group(&"tutorial") as TutorialService
	if service != null:
		service.step_changed.connect(_on_step_changed)


func _on_step_changed(step: StringName) -> void:
	if step == TutorialService.SKILL:
		open(true)
