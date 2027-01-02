extends PanelContainer
## A screen when opened from MainMenu, an overlay when opened from Pause.

signal closed

const TAB_KEYS := [&"settings.tab.graphics", &"settings.tab.audio", &"settings.tab.gameplay",
		&"settings.tab.accessibility", &"settings.tab.account"]
## Tab names for GameState.settings_tab, in the same order as TAB_KEYS.
const TAB_IDS := [&"graphics", &"audio", &"gameplay", &"accessibility", &"account"]

var is_overlay: bool = false

@onready var _tabs: TabContainer = %Tabs
@onready var _back: Button = %Back
@onready var _graphics: Control = %TabGraphics
## Seven quick taps on the title switch the testers' log on a phone, whose link cannot carry ?diag on itch.io.
var _log_switch: WebDiagnostics.TapSwitch


func _ready() -> void:
	WorldCover.add(self)
	for i in TAB_KEYS.size():
		_tabs.set_tab_title(i, tr(TAB_KEYS[i]))
	_back.text = tr(&"menu.back")
	_back.pressed.connect(go_back)
	_move_keep_panel()
	# Opened for one tab (the menu's account button asks for the Account tab), then back to normal.
	var tab := TAB_IDS.find(GameState.settings_tab)
	if tab != -1 and tab < _tabs.get_tab_count():
		_tabs.current_tab = tab
	GameState.settings_tab = &""
	if OS.has_feature("web"):
		_log_switch = WebDiagnostics.TapSwitch.new($Margin/Content/Title, ScreenManager)
	_tabs.tab_changed.connect(func(_tab: int) -> void: CapsText.apply(self))
	CapsText.apply(self)
	_back.grab_focus(true)

## The Keep / Revert question sits under the tab frame, level with Back, so it never needs scrolling
## to and stays in sight on every tab.
func _move_keep_panel() -> void:
	var keep := _graphics.get_node("%KeepPanel") as Control
	var footer := CenterContainer.new()
	footer.name = "Footer"
	footer.custom_minimum_size.y = _back.custom_minimum_size.y
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tabs.get_parent().add_child(footer)
	keep.reparent(footer, false)

func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED or not is_node_ready():
		return
	# New language: put the strings back, then upper-case them again.
	for i in TAB_KEYS.size():
		_tabs.set_tab_title(i, tr(TAB_KEYS[i]))
	_back.text = tr(&"menu.back")
	CapsText.apply(self)

## Leaving is when settings.cfg is written. A window change still waiting for Keep goes back first.
func go_back() -> void:
	_graphics.revert_pending()
	GameState.save_settings()
	if is_overlay:
		closed.emit()
	else:
		GameState.change_state(GameState.AppState.MAIN_MENU)
