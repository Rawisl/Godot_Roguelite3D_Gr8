extends Node
## A card that pauses the run must give its hold back when the run is left. HazardIntro opens a
## moment after the room is shown: a player who left in that moment got it on the way out, the card
## was freed with the run while still up, and the menu stayed paused.

const HAZARD_INTRO: PackedScene = preload("res://ui/hud/parts/hazard_intro.tscn")
const BEGINNER_ZOOM: PackedScene = preload("res://ui/hud/parts/beginner_zoom.tscn")
const COMMANDER_STATUS: PackedScene = preload("res://ui/hud/parts/commander_status.tscn")
## Seconds the room stays shown before the card opens, in place of the real half second.
const SEEN_TIME := 0.05

var passes := 0
var fails := 0


class HeroInRoom extends Node:
	func is_in_hazard_room() -> bool:
		return true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var lesson := RunLoader.lesson
	var state := GameState.current
	# The room's own lesson shows the card without reading or writing the save.
	RunLoader.lesson = &"hazard"
	await test_card_opens_in_a_run()
	await test_run_left_while_the_card_waits()
	await test_card_freed_while_up()
	await test_closed_card_leaves_other_holds()
	await test_zoom_freed_while_up()
	RunLoader.lesson = lesson
	GameState.current = state
	TimeManager.reset()
	print("\nResult: %d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("  [PASS] ", label)
	else:
		fails += 1
		print("  [FAIL] ", label)


func test_card_opens_in_a_run() -> void:
	var rig := _start_crossing()
	await _wait_past_the_card()
	var card: HazardIntro = rig.card
	assert_true(card.visible and TimeManager.has_pause_reason(TimeManager.REASON_GUIDE), "In a run the card opens and pauses")
	await _drop(rig)


func test_run_left_while_the_card_waits() -> void:
	var rig := _start_crossing()
	# What GameState.change_state does as a run is left, before the screen has faded out.
	GameState.current = GameState.AppState.MAIN_MENU
	TimeManager.reset()
	await _wait_past_the_card()
	var card: HazardIntro = rig.card
	assert_true(not card.visible, "A run left while the card waits: it stays closed")
	assert_true(not get_tree().paused, "And nothing is paused")
	await _drop(rig)


func test_card_freed_while_up() -> void:
	var rig := _start_crossing()
	await _wait_past_the_card()
	await _drop(rig)
	assert_true(not TimeManager.has_pause_reason(TimeManager.REASON_GUIDE) and not get_tree().paused,
		"A card freed while up gives its hold back")


func test_closed_card_leaves_other_holds() -> void:
	TimeManager.request_pause(TimeManager.REASON_GUIDE)
	var card := HAZARD_INTRO.instantiate() as HazardIntro
	add_child(card)
	card.queue_free()
	await get_tree().process_frame
	assert_true(TimeManager.has_pause_reason(TimeManager.REASON_GUIDE), "A card that never opened releases nothing")
	TimeManager.release_pause(TimeManager.REASON_GUIDE)


func test_zoom_freed_while_up() -> void:
	var screen := Control.new()
	screen.size = Vector2(1280, 720)
	add_child(screen)
	var status := COMMANDER_STATUS.instantiate() as Control
	screen.add_child(status)
	var zoom := BEGINNER_ZOOM.instantiate() as BeginnerZoom
	zoom.commander_status = status
	screen.add_child(zoom)
	zoom._on_bar_shown(&"hero", true, 40, 80, 100)
	assert_true(TimeManager.has_pause_reason(TimeManager.REASON_GUIDE), "The enlarged bar pauses the run")
	screen.queue_free()
	await get_tree().process_frame
	assert_true(not TimeManager.has_pause_reason(TimeManager.REASON_GUIDE) and not get_tree().paused,
		"An enlarged bar freed midway gives its hold back")


## A run with the commander in the room and the card just told the room is shown.
func _start_crossing() -> Dictionary:
	TimeManager.reset()
	GameState.current = GameState.AppState.RUN
	var hero := HeroInRoom.new()
	hero.add_to_group(&"commander")
	add_child(hero)
	var card := HAZARD_INTRO.instantiate() as HazardIntro
	card.room_seen_time = SEEN_TIME
	add_child(card)
	EventBus.hazard_trial_crossing_finished.emit()
	return {"hero": hero, "card": card}


func _wait_past_the_card() -> void:
	await get_tree().create_timer(SEEN_TIME * 4.0, true, false, true).timeout


func _drop(rig: Dictionary) -> void:
	(rig.card as Node).queue_free()
	(rig.hero as Node).queue_free()
	await get_tree().process_frame
