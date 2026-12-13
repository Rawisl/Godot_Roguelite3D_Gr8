class_name HazardIntro
extends CenterCard
## The first time an account's commander lands in the Hazard room, once the room is shown, this
## card explains the fight with three pictures: cut the pillars in order, dodge the beams, then
## finish the stunned boss. Once per account (a guide flag in the save).

const SEEN_KEY := "hazard_intro"


func _ready() -> void:
	super()
	EventBus.hazard_trial_crossing_finished.connect(_on_room_shown)


func _on_room_shown() -> void:
	if RunLoader.lesson == &"hazard":
		open()
		return
	if SaveManager.has_seen_guide_page(SEEN_KEY):
		return
	SaveManager.mark_guide_page_seen(SEEN_KEY)
	open()
