class_name GuidePages
extends Node
## Opens the encyclopedia on the right page the first time the player meets a mechanic: the
## Commander mode, the Hazard Trial room, each boss and each weapon gained. Each page opens by
## itself once per account (a flag in the save). The game pauses while the page is open, like
## the pause menu, and Esc or Back closes it. A page waits while the game is already paused (boss
## intro, weapon pick, pause menu), while another dialog is open, and while the tutorial still
## asks for its two towers, so it never stacks on another screen or cuts the tutorial short.

const ENCYCLOPEDIA_SCENE := preload("res://ui/screens/encyclopedia.tscn")
const ENCYCLOPEDIA := preload("res://ui/screens/encyclopedia.gd")
const HOW_TO_PLAY := "encyclopedia.huong_dan_choi"

## Off: request() queues nothing, so no page opens by itself. The HUD scene turns it off for now;
## the rest of the system stays as it was, ready to be switched back on.
@export var enabled: bool = true

## Pages waiting to open, as [group, item], oldest first.
var queue: Array[Array] = []
var _open: Control
var _hazard_crossing := false


func _ready() -> void:
	add_to_group(&"guide_pages")
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.commander_mode_changed.connect(func(mode: StringName) -> void:
		if mode == &"COMMANDER":
			request(HOW_TO_PLAY, "encyclopedia.hai_che_do_chi_huy"))
	EventBus.hazard_trial_entered.connect(func(_wave: int, _types: Array) -> void:
		request(HOW_TO_PLAY, "hud.hazard.title"))
	EventBus.hazard_trial_crossing_started.connect(func(_origin: Vector3) -> void: _hazard_crossing = true)
	EventBus.hazard_trial_crossing_finished.connect(func() -> void: _hazard_crossing = false)
	EventBus.hazard_trial_crossing_cancelled.connect(func() -> void: _hazard_crossing = false)
	EventBus.boss_intro_started.connect(func(boss_id: StringName, _wave: int) -> void:
		request("hud.offscreen.boss", "enemy.%s" % boss_id))
	EventBus.weapon_gained.connect(func(weapon_id: StringName) -> void:
		if weapon_id != &"sword_base":
			request("panel.weapon.title", "weapon.%s.name" % weapon_id))
	EventBus.run_started.connect(_on_run_started)


## Queues a page unless this account has seen it or the encyclopedia has no such page.
func request(group: String, item: String) -> bool:
	if not enabled:
		return false
	var key := "%s/%s" % [group, item]
	if SaveManager.has_seen_guide_page(key) or not _has_page(group, item):
		return false
	for waiting: Array in queue:
		if waiting == [group, item]:
			return false
	queue.append([group, item])
	return true


func is_open() -> bool:
	return is_instance_valid(_open)


func _process(_delta: float) -> void:
	if queue.is_empty() or is_open() or not _can_open():
		return
	var page: Array = queue.pop_front()
	_open_page(page[0], page[1])


func _can_open() -> bool:
	if _hazard_crossing or GameState.current != GameState.AppState.RUN or TimeManager.is_paused or ScreenManager.has_dialog():
		return false
	var tutorial := get_tree().get_first_node_in_group(&"tutorial") as TutorialService
	return tutorial == null or not tutorial.is_wave_locked()


func _open_page(group: String, item: String) -> void:
	var book := ENCYCLOPEDIA_SCENE.instantiate()
	if not ScreenManager.open_dialog(book):
		queue.push_front([group, item])
		return
	_open = book
	SaveManager.mark_guide_page_seen("%s/%s" % [group, item])
	TimeManager.request_pause(TimeManager.REASON_GUIDE)
	book.closed.connect(_on_closed)
	book.tree_exited.connect(_on_closed)
	book.call_deferred(&"open_page", group, item)


func _on_closed() -> void:
	if _open == null:
		return
	_open = null
	TimeManager.release_pause(TimeManager.REASON_GUIDE)


## A page left over from the last run would open over the new one.
func _on_run_started() -> void:
	queue.clear()
	_hazard_crossing = false


static func _has_page(group: String, item: String) -> bool:
	var index: Dictionary = ENCYCLOPEDIA.INDEX
	return index.has(group) and (item == group or item in index[group])
