extends MarginContainer

const MOBILE_LAYOUT := preload("res://ui/mobile/menu_layout.tres")
const LOGIN_SCENE := preload("res://ui/screens/login.tscn")
const CREDITS_SCENE := preload("res://ui/screens/credits.tscn")
const ROOM_SCRIPT := preload("res://levels/menu_room/menu_room.gd")
const TEXT_BUTTON := preload("res://levels/menu_room/menu_room_text_button.gd")
const SMITHY_UNLOCKED_SCENE := preload("res://ui/screens/smithy_unlocked_dialog.tscn")
const UPDATE_LOG_SCENE := preload("res://ui/screens/update_log.tscn")
const SKIP_GRACE := 0.3
## Loaded when the shop opens, not with the menu: a constant would keep the shop and its 6 MB
## street painting in memory through every run.
const SHOP_SCENE_PATH := "res://ui/screens/meta_shop.tscn"
const LESSON_BOARD := preload("res://ui/screens/lesson_board.tscn")
const CHEST_SCREEN := preload("res://ui/screens/chest_screen.tscn")
const COLLECTION_SCREEN := preload("res://ui/screens/skill_collection_screen.tscn")
const UPGRADE_SCREEN := preload("res://ui/screens/skill_upgrade_screen.tscn")
## Loaded when it opens: it brings every ally hero with it.
const ALLY_SCREEN_PATH := "res://ui/screens/ally_screen.tscn"
## Canvas layer of the lesson board: over the menu, under the dialogs that ask to start a lesson.
const BOARD_LAYER := 40

var _rows: Array[TEXT_BUTTON] = []
## Rows of the mode page, which takes the place of the menu rows after Play.
var _mode_rows: Array[TEXT_BUTTON] = []
## Rows of the campaign's maps, which take the place of the mode rows after Campaign.
var _map_rows: Array[TEXT_BUTTON] = []
## Rows of the cards page, which takes the place of the menu rows after Cards: the deck and the upgrades.
var _card_rows: Array[TEXT_BUTTON] = []
## True from the Play press until the run takes over: any press then skips the cinematic.
var _starting_run := false
var _run_started := 0.0
## True while the menu hands over to the run or the shop, so a second press does nothing.
var _leaving_menu := false
## The shop while it sits on the board behind the bar, null otherwise.
var _shop: Node
## Newest versions of the update log, newest first; empty hides the UPDATE button.
var _update_entries: Array[UpdateLogEntry] = []
## The lesson board while it is open.
var _board: LessonBoard
## The chest screen while it is open.
var _chest_screen: ChestScreen
var _collection_screen: SkillCollectionScreen
var _upgrade_screen: SkillUpgradeScreen
var _ally_screen: AllyScreen

## Height on the lettering plane of the first menu row, and the step down to each next row. The last row of the
## first page must end inside the lettering, or it is not drawn.
@export var row_top := 0.4
@export var row_step := 0.15
@export_group("Colours")
## Ambient light in the menu room behind the main menu.
@export var room_ambient := Color("#a1a6b4")
@export_group("")

@onready var _room: ROOM_SCRIPT = $Room
@onready var _layout: Control = %Layout
@onready var _title: Label3D = %Title
@onready var _menu_page: Control = %Rows
@onready var _mode_page: Control = %Modes
@onready var _campaign: Button = %Campaign
@onready var _endless: Button = %Endless
@onready var _nightmare: Button = %Nightmare
@onready var _cave: Button = %Cave
@onready var _mode_back: Button = %ModeBack
@onready var _map_page: Control = %CampaignMaps
@onready var _citadel_map: Button = %CitadelMap
@onready var _inferno_map: Button = %InfernoMap
@onready var _dark_point_map: Button = %DarkPointMap
@onready var _map_back: Button = %CampaignBack
@onready var _play: Button = %Play
@onready var _replay_row: Button = %ReplayTutorial
@onready var _training_row: Button = %Training
@onready var _meta_shop: Button = %MetaShop
@onready var _chests_row: Button = %Chests
@onready var _cards_row: Button = %Cards
@onready var _allies_row: Button = %Allies
@onready var _card_page: Control = %CardPage
@onready var _collection_row: Button = %Collection
@onready var _upgrade_row: Button = %Upgrades
@onready var _card_back: Button = %CardBack
@onready var _settings: Button = %Settings
@onready var _account: Button = %Account
@onready var _leaderboard: Button = %Leaderboard
@onready var _credits: Button = %Credits
@onready var _quit: Button = %Quit
@onready var _update_log: Button = %UpdateLog
@onready var _skip_hint: Label = %SkipHint

func _ready() -> void:
	GameState.warm_run_scene()
	var environment := (_room.get_node("WorldEnvironment") as WorldEnvironment).environment
	environment.ambient_light_color = room_ambient
	environment.ambient_light_energy = 0.26
	(_room.get_node("Vignette") as CanvasLayer).layer = 0
	_title.text = tr(&"menu.title").to_upper()
	_play.text = tr(&"menu.play")
	_replay_row.text = tr(&"menu.tutorial")
	_training_row.text = tr(&"menu.training")
	_meta_shop.text = tr(&"menu.meta_shop")
	_refresh_chests_row()
	_cards_row.text = tr(&"menu.cards")
	_allies_row.text = tr(&"menu.allies")
	_settings.text = tr(&"menu.settings")
	_account.text = tr(&"menu.account")
	_name_corner_button(_leaderboard, &"menu.leaderboard")
	_name_corner_button(_credits, &"menu.credits")
	_quit.text = tr(&"menu.quit")
	_rows.assign([_play, _replay_row, _training_row, _meta_shop, _chests_row, _cards_row, _allies_row, _settings, _quit])
	for button: Button in [_play, _replay_row, _training_row, _meta_shop, _chests_row, _cards_row, _allies_row, _leaderboard, _settings, _credits, _quit, _account, _update_log]:
		button.mouse_entered.connect(AudioManager.play.bind(&"menu_select"))
	_bind_rows(_rows)
	_set_up_modes()
	_set_up_card_page()
	_play.pressed.connect(_open_modes)
	_replay_row.pressed.connect(_open_lessons)
	_training_row.pressed.connect(_open_training)
	_set_up_training()
	_meta_shop.pressed.connect(_open_shop)
	_chests_row.pressed.connect(_open_chests)
	_cards_row.pressed.connect(_open_card_page)
	_allies_row.pressed.connect(_open_allies)
	SaveManager.save_loaded.connect(_refresh_chests_row)
	_settings.pressed.connect(GameState.change_state.bind(GameState.AppState.SETTINGS))
	_account.pressed.connect(_on_account_pressed)
	_leaderboard.pressed.connect(GameState.change_state.bind(GameState.AppState.LEADERBOARD))
	AuthService.session_changed.connect(_on_session_changed)
	GameState.session_restore_failed.connect(_on_session_restore_failed)
	_refresh_account()
	_credits.pressed.connect(_open_credits)
	_quit.pressed.connect(GameState.quit_game)
	%Encyclopedia.tooltip_text = tr("encyclopedia.bach_khoa_toan_thu")
	%Encyclopedia.accessibility_name = %Encyclopedia.tooltip_text
	BookDiscovery.changed.connect(_refresh_book_badge)
	SaveManager.save_loaded.connect(_refresh_book_badge)
	_refresh_book_badge()
	%Encyclopedia.pressed.connect(_open_book)
	_update_log.pressed.connect(_open_update_log)
	for button: Button in [_update_log, %Encyclopedia, _credits, _leaderboard]:
		# Hovering moves keyboard focus too, so only one button is ever highlighted.
		button.mouse_entered.connect(button.grab_focus)
	SaveManager.save_loaded.connect(_refresh_unread)
	_apply_update_entries(UpdateLogEntry.load_latest())
	if PhoneInput.enabled:
		var corner: Array[Button] = [_update_log, %Encyclopedia, _credits, _leaderboard]
		var fit_mobile := MOBILE_LAYOUT.apply.bind(_layout, corner)
		_layout.resized.connect(fit_mobile)
		for button in corner:
			button.visibility_changed.connect(fit_mobile)
		fit_mobile.call()
	_play.grab_focus()
	if RunLoader.open_lessons:
		RunLoader.open_lessons = false
		_open_lessons.call_deferred()
	elif GameState.open_shop_in_menu:
		GameState.open_shop_in_menu = false
		_open_shop(true)
	elif RunLoader.beginner_done():
		_auto_open_update_log()
	if SaveManager.has_smithy_news():
		_tell_smithy_news()

## The first menu after the campaign was won.
func _tell_smithy_news() -> void:
	while is_inside_tree() and (ScreenManager.is_fading() or ScreenManager.has_dialog()):
		await get_tree().process_frame
	if is_inside_tree() and ScreenManager.open_dialog(SMITHY_UNLOCKED_SCENE.instantiate()):
		SaveManager.mark_smithy_news_read()

func _bind_rows(rows: Array[TEXT_BUTTON]) -> void:
	for i in range(rows.size()):
		rows[i].bind_to_plane(%TextPlane, %TextCamera, row_top - row_step * i)
		rows[i].emphasis_changed.connect(_space_rows.bind(rows))


func _space_rows(rows: Array[TEXT_BUTTON]) -> void:
	var below := 0.0
	for row in rows:
		if row.visible:
			below += row.extra_half_height
	var above := 0.0
	for row in rows:
		if row.visible:
			below -= row.extra_half_height
			row.set_row_offset(below - above)
			above += row.extra_half_height

## Any key, mouse button or pad button skips the walk to the door. The press that started the run
## (and its key repeat) is ignored for a moment so it cannot skip its own cinematic.
func _unhandled_input(event: InputEvent) -> void:
	if not _starting_run or not event.is_pressed() or event.is_echo():
		return
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return
	if TimeManager.real_time - _run_started < SKIP_GRACE:
		return
	# skip() emits left_room, which resumes _start_run at once and can take the menu out of the
	# tree, so the viewport is taken and the press consumed first.
	var viewport := get_viewport()
	viewport.set_input_as_handled()
	if _room.can_skip:
		_skip_hint.hide()
	_room.skip()

#region Mode page
func _set_up_modes() -> void:
	_mode_back.text = tr(&"menu.back")
	_mode_rows.assign([_campaign, _endless, _nightmare, _mode_back])
	_map_back.text = tr(&"menu.back")
	_map_rows.assign([_citadel_map, _cave, _inferno_map, _dark_point_map, _map_back])
	var modes: Dictionary[Button, StringName] = {_endless: GameModeData.ENDLESS, _nightmare: GameModeData.NIGHTMARE,
		_citadel_map: GameModeData.CAMPAIGN, _cave: GameModeData.CAVE,
		_inferno_map: GameModeData.INFERNO, _dark_point_map: GameModeData.DARK_POINT}
	for button: Button in modes:
		button.text = tr(GameModeData.load_mode(modes[button]).name_key)
		button.pressed.connect(_pick_mode.bind(modes[button]))
	_campaign.text = tr(&"mode.campaign_page")
	for button: Button in _mode_rows + _map_rows:
		button.mouse_entered.connect(AudioManager.play.bind(&"menu_select"))
	_campaign.pressed.connect(_open_campaign)
	_mode_back.pressed.connect(_close_modes)
	_map_back.pressed.connect(_close_campaign)
	_bind_rows(_mode_rows)
	_bind_rows(_map_rows)
	_refresh_mode_locks()
	SaveManager.save_loaded.connect(_refresh_mode_locks)


func _refresh_mode_locks() -> void:
	_endless.set_dimmed(not RunLoader.mode_unlocked(GameModeData.ENDLESS))
	_nightmare.set_dimmed(not RunLoader.mode_unlocked(GameModeData.NIGHTMARE))
	_cave.set_dimmed(not RunLoader.mode_unlocked(GameModeData.CAVE))
	_inferno_map.set_dimmed(not RunLoader.mode_unlocked(GameModeData.INFERNO))
	_dark_point_map.set_dimmed(not RunLoader.mode_unlocked(GameModeData.DARK_POINT))


func _open_modes() -> void:
	if _leaving_menu or ScreenManager.is_fading() or ScreenManager.has_dialog():
		return
	_menu_page.hide()
	_mode_page.show()
	_title.text = tr(&"mode.title").to_upper()
	_campaign.grab_focus()


func _close_modes() -> void:
	_mode_page.hide()
	_menu_page.show()
	_title.text = tr(&"menu.title").to_upper()
	_play.grab_focus()


## The campaign is a list of maps in story order, each a mode of its own with its run scene.
func _open_campaign() -> void:
	if _leaving_menu or ScreenManager.has_dialog():
		return
	_mode_page.hide()
	_map_page.show()
	_title.text = tr(&"mode.campaign_page").to_upper()
	_citadel_map.grab_focus()


func _close_campaign() -> void:
	_map_page.hide()
	_mode_page.show()
	_title.text = tr(&"mode.title").to_upper()
	_campaign.grab_focus()


## A locked mode says what opens it. The campaign plays the guided waves until the account has learned
## them, and the conditional lessons come in every mode (RunLoader.build_player_config).
func _pick_mode(id: StringName) -> void:
	if _leaving_menu or ScreenManager.has_dialog():
		return
	var mode := GameModeData.load_mode(id)
	if not RunLoader.mode_unlocked(id):
		ScreenManager.show_notice(mode.name_key, mode.locked_key)
		return
	RunLoader.mode_id = id
	_start_run()
#endregion


## The training room row stays dim until the account has played a real run to its end; pressing it
## then says when it opens.
func _set_up_training() -> void:
	var unlocked := RunLoader.training_unlocked()
	_training_row.set_dimmed(not unlocked)
	_training_row.tooltip_text = "" if unlocked else tr(&"menu.training_locked")
	if not SaveManager.save_loaded.is_connected(_set_up_training):
		SaveManager.save_loaded.connect(_set_up_training)


func _open_training() -> void:
	if not RunLoader.training_unlocked():
		ScreenManager.show_notice(&"menu.training", &"menu.training_locked")
		return
	RunLoader.start_training = true
	_start_run(true)
	if not _leaving_menu:
		RunLoader.start_training = false


func _open_lessons() -> void:
	if _board != null or _leaving_menu or ScreenManager.has_dialog():
		return
	var layer := CanvasLayer.new()
	layer.layer = BOARD_LAYER
	add_child(layer)
	_board = LESSON_BOARD.instantiate() as LessonBoard
	layer.add_child(_board)
	_board.lesson_picked.connect(_start_lesson)
	_board.closed.connect(func() -> void:
		_board = null
		layer.queue_free()
		_replay_row.grab_focus())


## A lesson picked on the board: the board goes and the lesson's run loads, without the fox's walk.
func _start_lesson(id: StringName) -> void:
	if RunLoader.practice_lock(id) != &"":
		return
	RunLoader.lesson = id
	_start_run(true)
	if not _leaving_menu:
		RunLoader.lesson = &""
		return
	if _board != null:
		_board.close()

## quiet skips the fox's walk to the door: the screen fades to white, then the loading card shows.
## The mode page sets the mode first (RunLoader.build_player_config).
func _start_run(quiet := false) -> void:
	if _leaving_menu or GameState.current != GameState.AppState.MAIN_MENU or ScreenManager.is_fading():
		return
	if OS.has_feature("phone_hud_preview"):
		_leaving_menu = GameState.change_state(GameState.AppState.RUN_LOADING)
		return
	if GameState.run_load_status() in [ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, ResourceLoader.THREAD_LOAD_FAILED]:
		GameState.take_warmed_run()
	# Also swaps the load when the account's tutorial flag changed since it started.
	GameState.warm_run_scene()
	if GameState.run_load_status() == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ScreenManager.show_notice(&"loading.failed.title", &"loading.failed.body")
		return
	_leaving_menu = true
	var opening_path := "" if quiet else _opening_path(RunLoader.scene_path())
	if not opening_path.is_empty():
		# With the run: loaded once the run is there, its pictures would hold the loading card still.
		ResourceLoader.load_threaded_request(opening_path, "PackedScene")
	_layout.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var fade := create_tween()
	fade.tween_property(_layout, ^"modulate:a", 0.0, 0.22)
	fade.tween_callback(_layout.hide)
	# The spinner can start as the fox looks back, before the screen turns white.
	_room.glanced_back.connect(ScreenManager.show_loading_if.bind(GameState.run_load_status), CONNECT_ONE_SHOT)
	if quiet:
		_room.fade_to_white()
	else:
		_starting_run = true
		_run_started = TimeManager.real_time
		_skip_hint.text = tr(&"menu.skip_hint")
		# The walk can only be skipped once the fox has gone a little way: the hint shows from then.
		_room.skip_available.connect(_skip_hint.show, CONNECT_ONE_SHOT)
		_room.leave()
	await _room.left_room
	_starting_run = false
	_skip_hint.hide()
	await ScreenManager.wait_for_arena_load(GameState.run_load_status)
	var scene := GameState.take_warmed_run()
	var opening: PackedScene = null
	if not opening_path.is_empty():
		opening = ResourceLoader.load_threaded_get(opening_path) as PackedScene
	if scene == null:
		await ScreenManager.hide_arena_loading()
		ScreenManager.change_scene(GameState.SCENES[GameState.AppState.MAIN_MENU])
		ScreenManager.show_notice(&"loading.failed.title", &"loading.failed.body")
		return
	RunLoader.hand_over(RunLoader.build_player_config())
	GameState.change_state(GameState.AppState.RUN, scene, false, opening)

## The comic of a story map, shown once the run is ready behind the loading card (ScreenManager.change_scene),
## so the fight follows it at once. Only fresh runs from the menu pass here. Restarts go straight to run_loading.
func _opening_path(path: String) -> String:
	if RunLoader.mode_id in [GameModeData.ENDLESS, GameModeData.NIGHTMARE]:
		return ""
	return {
		RunLoader.RUN_SCENE: "res://levels/arena/comic/arena_intro.tscn",
		RunLoader.CAVE_SCENE: "res://levels/cave/comic/cave_intro.tscn",
		RunLoader.DARK_POINT_SCENE: "res://levels/dark_point/comic/dark_point_intro.tscn",
		RunLoader.INFERNO_SCENE: "res://levels/inferno/comic/inferno_intro.tscn",
	}.get(path, "")

## The menu fades out while the room camera glides to the bar, then the shop opens. instant skips
## the fade and the glide: the screen opens straight on the shop.
func _open_shop(instant := false) -> void:
	if _leaving_menu or GameState.current != GameState.AppState.MAIN_MENU:
		return
	if not instant and ScreenManager.is_fading():
		return
	_leaving_menu = true
	_layout.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	if instant:
		_layout.modulate.a = 0.0
		_layout.hide()
	else:
		var fade := create_tween()
		fade.tween_property(_layout, ^"modulate:a", 0.0, 0.22)
		fade.tween_callback(_layout.hide)
	await _room.go_to_shop(instant)
	_shop = (load(SHOP_SCENE_PATH) as PackedScene).instantiate()
	_shop.in_room = true
	_shop.board_rect = _room.shop_board_rect
	_shop.closed.connect(_close_shop)
	add_child(_shop)

## Back from the shop: the crates go, the camera glides back and the menu returns.
func _close_shop() -> void:
	if _shop == null:
		return
	_shop.queue_free()
	_shop = null
	await _room.return_from_shop()
	_layout.show()
	var fade := create_tween()
	fade.tween_property(_layout, ^"modulate:a", 1.0, 0.22)
	await fade.finished
	_layout.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_leaving_menu = false
	_meta_shop.grab_focus()

## The Chests row shows a red dot while a chest waits to be opened.
func _refresh_chests_row() -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	var held := 0
	for chest_id in ChestScreen.CHEST_IDS:
		held += SkillCollection.chest_count(meta, chest_id)
	_chests_row.text = tr(&"menu.chests")
	_chests_row.badge = held > 0


## The menu fades out and the room camera glides to the chest spot, then the chest screen opens over the
## room; its chest falls out of a portal there.
func _open_chests() -> void:
	if _chest_screen != null or _collection_screen != null or _upgrade_screen != null or _leaving_menu or ScreenManager.has_dialog() \
			or ScreenManager.is_fading():
		return
	_leaving_menu = true
	_layout.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var fade := create_tween()
	fade.tween_property(_layout, ^"modulate:a", 0.0, 0.22)
	fade.tween_callback(_layout.hide)
	# Built before the camera sets off, so there is less to do as it arrives.
	var screen := CHEST_SCREEN.instantiate() as ChestScreen
	await _room.go_to_chests()
	var layer := CanvasLayer.new()
	layer.layer = BOARD_LAYER
	add_child(layer)
	_chest_screen = screen
	_chest_screen.room = _room
	layer.add_child(_chest_screen)
	_chest_screen.closed.connect(_close_chests.bind(layer))


## Back from the chest screen: the camera glides back and the menu returns.
func _close_chests(layer: CanvasLayer) -> void:
	_chest_screen = null
	layer.queue_free()
	_refresh_chests_row()
	_refresh_upgrade_dots()
	await _room.return_from_chests()
	_layout.show()
	var fade := create_tween()
	fade.tween_property(_layout, ^"modulate:a", 1.0, 0.22)
	await fade.finished
	_layout.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_leaving_menu = false
	_chests_row.grab_focus()


## The menu fades out and the room camera glides to the door, where the ally heroes stand about.
func _open_allies() -> void:
	if _ally_screen != null or _leaving_menu or ScreenManager.is_fading() or ScreenManager.has_dialog():
		return
	_leaving_menu = true
	_layout.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var fade := create_tween()
	fade.tween_property(_layout, ^"modulate:a", 0.0, 0.22)
	fade.tween_callback(_layout.hide)
	var layer := CanvasLayer.new()
	layer.layer = BOARD_LAYER
	_ally_screen = (load(ALLY_SCREEN_PATH) as PackedScene).instantiate() as AllyScreen
	_ally_screen.room = _room
	layer.add_child(_ally_screen)
	layer.hide()
	add_child(layer)
	_ally_screen.closed.connect(_close_allies.bind(layer))
	await _room.go_to_view(_ally_screen.stage.lineup_camera)
	layer.show()


## Back from the ally heroes: the camera glides back and the menu returns.
func _close_allies(layer: CanvasLayer) -> void:
	_ally_screen = null
	_room.set_door_ajar(false)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	layer.hide()
	await _room.return_from_view()
	layer.queue_free()
	_layout.show()
	var fade := create_tween()
	fade.tween_property(_layout, ^"modulate:a", 1.0, 0.22)
	await fade.finished
	_layout.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_leaving_menu = false
	_allies_row.grab_focus()


#region Cards page
func _set_up_card_page() -> void:
	_collection_row.text = tr(&"menu.collection")
	_upgrade_row.text = tr(&"menu.upgrades")
	_card_back.text = tr(&"menu.back")
	_card_rows.assign([_collection_row, _upgrade_row, _card_back])
	for button: Button in _card_rows:
		button.mouse_entered.connect(AudioManager.play.bind(&"menu_select"))
	_bind_rows(_card_rows)
	_collection_row.pressed.connect(_open_collection)
	_upgrade_row.pressed.connect(_open_upgrades)
	_card_back.pressed.connect(_close_card_page)
	_refresh_upgrade_dots()
	SaveManager.save_loaded.connect(_refresh_upgrade_dots)


func _open_card_page() -> void:
	if _leaving_menu or ScreenManager.is_fading() or ScreenManager.has_dialog():
		return
	_menu_page.hide()
	_card_page.show()
	_title.text = tr(&"menu.cards").to_upper()
	_collection_row.grab_focus()


func _close_card_page() -> void:
	_card_page.hide()
	_menu_page.show()
	_title.text = tr(&"menu.title").to_upper()
	_cards_row.grab_focus()


## The skill collection screen over the menu room, on the same layer as the chest screen.
func _open_collection() -> void:
	if _collection_screen != null or _upgrade_screen != null or _chest_screen != null or _leaving_menu or ScreenManager.has_dialog():
		return
	var layer := CanvasLayer.new()
	layer.layer = BOARD_LAYER
	add_child(layer)
	_collection_screen = COLLECTION_SCREEN.instantiate() as SkillCollectionScreen
	layer.add_child(_collection_screen)
	_collection_screen.closed.connect(func() -> void:
		_collection_screen = null
		layer.queue_free()
		_refresh_upgrade_dots()
		_collection_row.grab_focus())


## The Upgrade row, and the Cards row that leads to it, show a red dot while a card has the shards for its next level.
func _refresh_upgrade_dots() -> void:
	_upgrade_row.badge = SkillUpgradeScreen.has_upgrade(SaveManager.get_section(SaveManager.META))
	_cards_row.badge = _upgrade_row.badge


## The upgrade screen over the menu room, on the same layer as the deck.
func _open_upgrades() -> void:
	if _upgrade_screen != null or _collection_screen != null or _chest_screen != null or _leaving_menu or ScreenManager.has_dialog():
		return
	var layer := CanvasLayer.new()
	layer.layer = BOARD_LAYER
	add_child(layer)
	_upgrade_screen = UPGRADE_SCREEN.instantiate() as SkillUpgradeScreen
	layer.add_child(_upgrade_screen)
	_upgrade_screen.closed.connect(func() -> void:
		_upgrade_screen = null
		layer.queue_free()
		_refresh_upgrade_dots()
		_upgrade_row.grab_focus())
#endregion


## A button of the top right corner is only an icon: its name is the tooltip.
func _name_corner_button(button: Button, key: StringName) -> void:
	button.tooltip_text = tr(key)
	button.accessibility_name = button.tooltip_text


## Esc in the shop, on the mode page, on the campaign's maps and on the cards page does what their Back button does. False
## otherwise, so that Esc reaches the page open over the menu (lessons, deck, chests), which closes itself.
func go_back() -> bool:
	if _shop != null:
		_shop.go_back()
	elif _map_page.visible and not _leaving_menu:
		_close_campaign()
	elif _mode_page.visible and not _leaving_menu:
		_close_modes()
	elif _card_page.visible and _collection_screen == null and _upgrade_screen == null and not _leaving_menu:
		_close_card_page()
	else:
		return false
	return true

## Opens over the menu on the dialog layer, so Esc and the dimmed backdrop work like a dialog.
func _open_login() -> void:
	var login := LOGIN_SCENE.instantiate()
	if ScreenManager.open_dialog(login):
		login.tree_exited.connect(_on_login_closed)

## Team and asset credits, over the menu on the dialog layer like the login form.
func _open_credits() -> void:
	var credits := CREDITS_SCENE.instantiate()
	if ScreenManager.open_dialog(credits):
		credits.tree_exited.connect(_on_credits_closed)

## Names the newest version on the UPDATE button; no versions hides it.
func _apply_update_entries(list: Array[UpdateLogEntry]) -> void:
	_update_entries = list
	_update_log.visible = not list.is_empty()
	var version := str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	if not list.is_empty():
		_update_log.tooltip_text = UiFormat.tr_fmt(&"update_log.button", {"version": list[0].version})
		if version.is_empty():
			version = list[0].version
	if not version.is_empty():
		(%Version as Label).text = UiFormat.tr_fmt(&"menu.build_version", {"version": version.trim_prefix("v")})

	_refresh_unread()

func _refresh_unread() -> void:
	var count := 0
	for entry in _update_entries:
		for section in entry.sections():
			if not SaveManager.has_read_update_section("%s/%s" % [entry.version, section.id]):
				count += 1
	_update_log.set("unread", count)
	_update_log.accessibility_name = _update_log.tooltip_text + " · " + UiFormat.tr_fmt(&"update_log.unread", {"count": count})

## Update log over the menu on the dialog layer, like the credits. False when it did not open.
func _refresh_book_badge() -> void:
	var count := BookDiscovery.unread_count()
	%Encyclopedia.set("unread", count)
	%Encyclopedia.tooltip_text = tr("encyclopedia.bach_khoa_toan_thu") + " · " + UiFormat.tr_fmt(&"bestiary.discovered", {"count": BookDiscovery.discovered_count()})
	%Encyclopedia.accessibility_name = %Encyclopedia.tooltip_text + " · " + UiFormat.tr_fmt(&"update_log.unread", {"count": count})

func _open_book() -> void:
	var book := preload("res://ui/screens/encyclopedia.tscn").instantiate()
	if ScreenManager.open_dialog(book):
		book.tree_exited.connect(func():
			if is_inside_tree(): %Encyclopedia.grab_focus())

func _open_update_log() -> bool:
	if _update_entries.is_empty():
		return false
	var update_log: UpdateLog = UPDATE_LOG_SCENE.instantiate()
	update_log.entries = _update_entries
	update_log.section_read.connect(_refresh_unread)
	if not ScreenManager.open_dialog(update_log):
		return false
	update_log.tree_exited.connect(_on_update_log_closed)
	return true

## First menu visit of a launch, unless the newest version was skipped. System notices (a save
## problem, a recovered run) come first: the log waits for the fade and for every open dialog to close.
func _auto_open_update_log() -> void:
	if _update_entries.is_empty():
		return
	if not UpdateLog.should_auto_open(_update_entries[0].version, SaveManager.get_update_log_skipped()):
		return
	# The menu can leave the tree mid-wait (a scene swap), so the tree comes from the autoload.
	var tree := ScreenManager.get_tree()
	while ScreenManager.is_fading():
		await tree.process_frame
	# Notices queued during the fade open on the frame it ends.
	await tree.process_frame
	if not is_inside_tree():
		return
	ScreenManager.dialog_context_changed.connect(_try_auto_open_update_log)
	_try_auto_open_update_log()

func _try_auto_open_update_log() -> void:
	# A closing dialog is still in the holder when the signal fires, so look again next frame.
	await ScreenManager.get_tree().process_frame
	if not is_inside_tree() or _leaving_menu or UpdateLog.auto_opened_this_launch or ScreenManager.has_dialog():
		return
	if ScreenManager.dialog_context_changed.is_connected(_try_auto_open_update_log):
		ScreenManager.dialog_context_changed.disconnect(_try_auto_open_update_log)
	if _open_update_log():
		UpdateLog.auto_opened_this_launch = true

func _on_update_log_closed() -> void:
	if _update_log.is_inside_tree():
		_update_log.grab_focus()

func _on_credits_closed() -> void:
	if _credits.is_inside_tree():
		_credits.grab_focus()

## Keyboard focus comes back to the button that opened the form.
func _on_login_closed() -> void:
	if _account.is_inside_tree():
		_account.grab_focus()

## Hidden when online features are off. Signed in, the button names the account.
func _refresh_account() -> void:
	_account.visible = AuthService.is_available()
	_leaderboard.visible = AuthService.is_available()
	_quit.focus_neighbor_bottom = _quit.get_path_to(_account if _account.visible else _play)
	if AuthService.is_signed_in():
		_account.text = UiFormat.tr_fmt(&"menu.account_signed_in", {"name": _account_name()})
	else:
		_account.text = tr(&"menu.account")

func _account_name() -> String:
	return AuthService.email if AuthService.display_name.is_empty() else AuthService.display_name

## Signed in, the button opens the Account tab in Settings, where sign out and sync live.
func _on_account_pressed() -> void:
	if AuthService.is_signed_in():
		GameState.settings_tab = &"account"
		GameState.change_state(GameState.AppState.SETTINGS)
	else:
		_open_login()

func _on_session_changed(_signed_in: bool) -> void:
	_refresh_account()

## Offline with a saved session keeps the player signed in, so the button still names the account.
func _on_session_restore_failed(_error: StringName) -> void:
	_refresh_account()
