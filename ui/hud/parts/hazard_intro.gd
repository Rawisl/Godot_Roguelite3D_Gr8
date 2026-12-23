class_name HazardIntro
extends CenterCard
## The first time an account's commander lands in the Hazard room, once the room is shown, this
## card explains the fight with three pictures: cut the pillars in order, dodge the beams, then
## finish the stunned boss. Once per account (a guide flag in the save).
## The card waits until the room has been drawn and seen for room_seen_time, so a slow phone that
## ends the crossing in one long frame still shows the room before the card covers it.

const SEEN_KEY := "hazard_intro"

## Real seconds the room stays on screen before the card opens over it.
@export var room_seen_time := 0.5


func _ready() -> void:
	super()
	EventBus.hazard_trial_crossing_finished.connect(_on_room_shown)


func _on_room_shown() -> void:
	if RunLoader.lesson != &"hazard":
		if SaveManager.has_seen_guide_page(SEEN_KEY):
			return
		SaveManager.mark_guide_page_seen(SEEN_KEY)
	if DisplayServer.get_name() != "headless":
		for i in 2:
			await RenderingServer.frame_post_draw
	await get_tree().create_timer(room_seen_time, true, false, true).timeout
	# The player may have left the run while the card waited; the screen is still fading out.
	if GameState.current != GameState.AppState.RUN:
		return
	var hero := get_tree().get_first_node_in_group(&"commander")
	if hero != null and hero.has_method(&"is_in_hazard_room") and hero.call(&"is_in_hazard_room"):
		open()
