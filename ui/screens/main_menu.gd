extends MarginContainer

const LOGIN_SCENE := preload("res://ui/screens/login.tscn")
const CREDITS_SCENE := preload("res://ui/screens/credits.tscn")
const UPDATE_LOG_SCENE := preload("res://ui/screens/update_log.tscn")
const DRAWER_SLIDE_TIME := 0.2

var _drawer_open := false
var _drawer_tween: Tween
## Newest versions of the update log, newest first; empty hides the UPDATE button.
var _update_entries: Array[UpdateLogEntry] = []

@onready var _title: Label = %Title
@onready var _play: Button = %Play
@onready var _meta_shop: Button = %MetaShop
@onready var _settings: Button = %Settings
@onready var _account: Button = %Account
@onready var _leaderboard: Button = %Leaderboard
## The dark badge around the sync status, so its light text reads on the parchment.
@onready var _sync_status: Control = %SyncBadge
@onready var _account_hint: Label = %AccountHint
@onready var _credits: Button = %Credits
@onready var _quit: Button = %Quit
@onready var _prestige: Label = %Prestige
@onready var _record: Label = %Record
@onready var _drawer_clip: Control = %DrawerClip
@onready var _meta_panel: PanelContainer = %MetaPanel
@onready var _drawer_toggle: Button = %DrawerToggle
@onready var _update_log: Button = %UpdateLog

func _ready() -> void:
	_title.text = tr(&"menu.title")
	_play.text = tr(&"menu.play")
	_meta_shop.text = tr(&"menu.meta_shop")
	_settings.text = tr(&"menu.settings")
	_account.text = tr(&"menu.account")
	_leaderboard.text = tr(&"menu.leaderboard")
	_credits.text = tr(&"menu.credits")
	_quit.text = tr(&"menu.quit")
	_play.pressed.connect(GameState.change_state.bind(GameState.AppState.RUN_LOADING))
	_meta_shop.pressed.connect(GameState.change_state.bind(GameState.AppState.META_SHOP))
	_settings.pressed.connect(GameState.change_state.bind(GameState.AppState.SETTINGS))
	_account.pressed.connect(_on_account_pressed)
	_leaderboard.pressed.connect(GameState.change_state.bind(GameState.AppState.LEADERBOARD))
	AuthService.session_changed.connect(_on_session_changed)
	GameState.session_restore_failed.connect(_show_restore_problem)
	_refresh_account()
	_show_restore_problem(GameState.session_restore_error)
	_credits.pressed.connect(_open_credits)
	_quit.pressed.connect(get_tree().quit)
	_drawer_toggle.tooltip_text = tr(&"menu.stats_toggle")
	_drawer_toggle.pressed.connect(_toggle_drawer)
	_update_log.pressed.connect(_open_update_log)
	for button: Button in [_play, _meta_shop, _leaderboard, _settings, _account, _credits, _quit, _drawer_toggle, _update_log]:
		# Hovering moves keyboard focus too, so only one button is ever highlighted.
		button.mouse_entered.connect(button.grab_focus)
	_show_saved_meta()
	SaveManager.save_loaded.connect(_show_saved_meta)
	_set_drawer(false, false)
	_apply_update_entries(UpdateLogEntry.load_latest())
	_play.grab_focus()
	_auto_open_update_log()

## Prestige and best wave come from the save; a save that loads later refreshes them.
func _show_saved_meta() -> void:
	var profile := SaveManager.get_section(&"profile")
	_show_meta(int(profile.get("prestige_balance", 0)), int(profile.get("max_wave_cleared", 0)))

func _show_meta(prestige: int, max_wave_cleared: int) -> void:
	_prestige.text = UiFormat.tr_fmt(&"menu.prestige", {"value": prestige})
	if max_wave_cleared > 0:
		_record.text = UiFormat.tr_fmt(&"menu.record", {"wave": max_wave_cleared})
	else:
		_record.text = tr(&"menu.record_none")

func _toggle_drawer() -> void:
	_set_drawer(not _drawer_open, true)
	_drawer_toggle.grab_focus()

func _set_drawer(open: bool, animate: bool) -> void:
	_drawer_open = open
	_drawer_toggle.text = "‹" if open else "›"
	# Measured on each call so the panel fits whatever the labels currently say.
	var panel_size := _meta_panel.get_combined_minimum_size()
	_drawer_clip.custom_minimum_size.y = panel_size.y
	var width := panel_size.x if open else 0.0
	if _drawer_tween:
		_drawer_tween.kill()
	if not animate:
		_drawer_clip.custom_minimum_size.x = width
		return
	_drawer_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_drawer_tween.tween_property(_drawer_clip, "custom_minimum_size:x", width, DRAWER_SLIDE_TIME)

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
	if not list.is_empty():
		_update_log.text = UiFormat.tr_fmt(&"update_log.button", {"version": list[0].version})

## Update log over the menu on the dialog layer, like the credits. False when it did not open.
func _open_update_log() -> bool:
	if _update_entries.is_empty():
		return false
	var update_log: UpdateLog = UPDATE_LOG_SCENE.instantiate()
	update_log.entries = _update_entries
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
	if not is_inside_tree() or UpdateLog.auto_opened_this_launch or ScreenManager.has_dialog():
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
	_sync_status.visible = AuthService.is_available()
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
	_account_hint.visible = false
	_refresh_account()

## Offline with a saved session keeps the player signed in; any other failure means guest.
func _show_restore_problem(error: StringName) -> void:
	_account_hint.visible = error != &""
	if error == &"":
		return
	var offline := error == AuthService.ERR_OFFLINE and AuthService.is_signed_in()
	_account_hint.text = tr(&"menu.account_offline" if offline else &"menu.account_expired")
	_refresh_account()
