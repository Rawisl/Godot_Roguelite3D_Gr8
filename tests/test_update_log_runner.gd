extends Node
## Update log: the newest three versions load in order, empty sections drop out and every text
## key of the shipped log has a text. The dialog opens on the newest version, the arrows page
## through older ones and lock at each end, counts are drawn bold, the scroll bar stays hidden and
## the tick stores the skipped version. The menu button names the newest version and opens the
## log; the log opens by itself on the first menu visit of a launch only, not for a skipped version
## and it waits behind a notice that is already up. Headless: checks and quits.

const UPDATE_LOG_SCENE := preload("res://ui/screens/update_log.tscn")
const MAIN_MENU_SCENE := preload("res://ui/screens/main_menu.tscn")

var _pass := 0
var _fail := 0


class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}
	func has_data() -> bool: return not stored.is_empty()
	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)
	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		last_error = OK
		return OK


func _ready() -> void:
	# Keep the real save untouched: every write below goes to memory.
	var real_repo := SaveManager.repository
	var real_data := SaveManager.data.duplicate(true)
	var real_can_write := SaveManager.can_write
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	SaveManager.can_write = true

	_check_entries()
	await _check_dialog()
	await _check_menu()

	SaveManager.set_repository(real_repo)
	SaveManager.data = real_data
	SaveManager.can_write = real_can_write
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _check_dialog() -> void:
	var dialog: UpdateLog = UPDATE_LOG_SCENE.instantiate()
	add_child(dialog)
	await get_tree().process_frame
	var older: Button = dialog.get_node("%Older")
	var newer: Button = dialog.get_node("%Newer")
	var title: Label = dialog.get_node("%PageTitle")
	dialog.show_entries(UpdateLogEntry.sort_latest([_entry("1.0"), _entry("1.1"), _entry("1.2")]))
	_check("opens on the newest version", dialog.page == 0 and title.text.contains("V1.2"))
	_check("the page title has no brackets or colon", not title.text.contains("(") and not title.text.contains(":"))
	_check("the page title shows the number without the version name", title.text == "UPDATE LOG V1.2")
	_check("newer is locked on the newest", newer.disabled and not older.disabled)
	dialog.older()
	_check("older goes to the previous version", dialog.page == 1 and title.text.contains("V1.1"))
	dialog.older()
	dialog.older()
	_check("older stops at the oldest and locks", dialog.page == 2 and older.disabled and not newer.disabled)
	_press_action(&"ui_left")
	_check("the left arrow key goes back to the newer version", dialog.page == 1)
	_press_action(&"ui_right")
	_check("the right arrow key goes on to the older version", dialog.page == 2)
	# The arrows follow the dots: "<" (left) is the dot before, ">" (right) the dot after.
	_check("< is the left button and goes newer", newer.get("points_left") == true and newer.get_index() < older.get_index())
	_check("> is the right button and goes older", older.get("points_left") == false and older.get_index() > newer.get_index())
	var dots: Container = dialog.get_node("%Dots")
	_check("one dot per version", dots.get_child_count() == 3)

	dialog.show_entries(UpdateLogEntry.sort_latest([_entry("1.0")]))
	_check("a single version locks both arrows", older.disabled and newer.disabled)
	_check("the banner names the newest version by number only", (dialog.get_node("%Banner") as Label).text == "UPDATE V1.0!")

	var counted := _entry("1.4")
	var subs: Array[StringName] = [&"update_log.v0_8.new.1.sub1"]
	counted.new_features = [_item(2, &"update_log.v0_8.new.1", subs)]
	dialog.show_entries([counted])
	var paper = dialog.get_node("%Sections").get_child(0).get_node("SectionTitle")
	_check("visiting a page leaves its papers unread", paper.unread and not paper.button_pressed)
	paper.pressed.emit()
	_check("opening one paper marks only that section", SaveManager.has_read_update_section("1.4/new") and not SaveManager.has_read_update_section("1.4/qol"))
	_check("a paper opens its own large board", dialog.get_node("%Detail").visible and not dialog.get_node("%Panel").visible and dialog.get_node("%DetailTitle").text == paper.text)
	_check("extra details start folded", not dialog.get_node("%DetailLines").get_child(1).visible)
	dialog.get_node("%More").button_pressed = true
	_check("extra details expand on request", dialog.get_node("%DetailLines").get_child(1).visible)
	var rows := _rows_text(dialog)
	_check("a count is drawn bold before the text", rows.contains("[b]") and rows.contains("2[/color][/b] " + tr(&"update_log.v0_8.new.1")))
	_check("a main line starts with -", rows.contains("- [b]"))
	_check("a sub line starts with +", rows.contains("+ " + tr(&"update_log.v0_8.new.1.sub1")))
	dialog.cancel()
	_check("Esc returns to the same paper", dialog.get_node("%Panel").visible and paper.has_focus() and not paper.unread)
	await get_tree().create_timer(0.18).timeout
	_check("restoring focus without a pointer hover leaves the paper at normal size", paper.scale.is_equal_approx(Vector2.ONE) and paper.z_index == 0)
	var second = dialog.get_node("%Sections").get_child(1).get_node("SectionTitle")
	second.pressed.emit()
	_check("switching papers replaces the content", dialog.get_node("%DetailTitle").text == second.text and not _rows_text(dialog).contains(tr(subs[0])))
	dialog.get_node("%DetailBack").pressed.emit()
	_check("section titles show without a dash", _section_titles(dialog) == [tr(&"update_log.section.new"), tr(&"update_log.section.qol"), tr(&"update_log.section.bug"), tr(&"update_log.section.gfx")])
	_check("the scroll bar is hidden",
		(dialog.get_node("%Scroll") as ScrollContainer).vertical_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER)

	var skip: CheckBox = dialog.get_node("%Skip")
	_check("the tick starts off", not skip.button_pressed)
	skip.button_pressed = true
	_check("ticking stores the newest version", SaveManager.get_update_log_skipped() == "1.4")
	skip.button_pressed = false
	_check("unticking clears it", SaveManager.get_update_log_skipped() == "")
	SaveManager.set_update_log_skipped("1.4")
	dialog.show_entries([counted])
	_check("the tick shows a version skipped earlier", skip.button_pressed)
	SaveManager.set_update_log_skipped("")

	# The first dot is the newest version, the dots after it are older ones.
	dialog.show_entries(UpdateLogEntry.sort_latest([_entry("1.0"), _entry("1.1"), _entry("1.2")]))
	_check("on the newest version the first dot is lit", _lit_dot(dots, dialog) == 0)
	dialog.older()
	dialog.older()
	_check("on the oldest version the last dot is lit", _lit_dot(dots, dialog) == 2)

	# Two page turns in one frame still leave the page where the layout puts it.
	dialog.show_entries(UpdateLogEntry.sort_latest([_entry("1.0"), _entry("1.1"), _entry("1.2")]))
	await _frames(2)
	var head: Control = dialog.get_node("%Head")
	var sections: Control = dialog.get_node("%Sections")
	var head_rest := head.position.x
	var sections_rest := sections.position.x
	dialog._reduced_motion = false
	dialog.older()
	dialog.older()
	await get_tree().create_timer(UpdateLog.SLIDE_TIME + 0.2).timeout
	# Within a pixel: layout rounding differs a little from page to page, a stacked slide is 115 px off.
	_check("two quick page turns end at the resting place",
		absf(head.position.x - head_rest) < 1.0 and absf(sections.position.x - sections_rest) < 1.0)
	_check("two quick page turns end fully shown", is_equal_approx(head.modulate.a, 1.0) and is_equal_approx(sections.modulate.a, 1.0))
	dialog.queue_free()
	await get_tree().process_frame


## Index of the dot drawn with the "current" style.
func _lit_dot(dots: Container, dialog: UpdateLog) -> int:
	for i in dots.get_child_count():
		if (dots.get_child(i) as Control).get_theme_stylebox(&"panel") == dialog.dot_on_style:
			return i
	return -1


func _check_menu() -> void:
	UpdateLog.auto_opened_this_launch = false
	_check("auto opens when the newest is not skipped", UpdateLog.should_auto_open("1.2", ""))
	_check("does not auto open a skipped version", not UpdateLog.should_auto_open("1.2", "1.2"))
	_check("a newer version auto opens again", UpdateLog.should_auto_open("1.3", "1.2"))
	_check("no entries means no auto open", not UpdateLog.should_auto_open("", ""))
	UpdateLog.auto_opened_this_launch = true
	_check("it auto opens only once per launch", not UpdateLog.should_auto_open("1.2", ""))

	UpdateLog.auto_opened_this_launch = false
	SaveManager.set_update_log_skipped("")
	ScreenManager.close_all_dialogs()
	await get_tree().process_frame
	var menu: Control = MAIN_MENU_SCENE.instantiate()
	add_child(menu)
	await _frames(3)
	var button: Button = menu.get_node("%UpdateLog")
	var newest := UpdateLogEntry.load_latest()[0].version
	_check("the menu button names the newest version", button.visible and button.tooltip_text == "UPDATE V" + newest and int(button.get("unread")) > 0)
	_check("the first menu visit opens the log", ScreenManager.has_dialog() and UpdateLog.auto_opened_this_launch)
	var initial_count := int(button.get("unread"))
	var open_dialog := ScreenManager._dialog_holder.get_child(0)
	var papers := (open_dialog.get_node("%Sections") as Control).find_children("SectionTitle", "Button", true, false)
	var first_paper := papers.filter(func(paper: Button) -> bool: return not paper.disabled).front() as Button
	first_paper.pressed.emit()
	_check("opening a paper decrements the menu badge", button.get("unread") == initial_count - 1)
	open_dialog.cancel()
	first_paper.pressed.emit()
	_check("rereading a paper leaves the badge alone", button.get("unread") == initial_count - 1)
	ScreenManager.close_top_dialog()
	ScreenManager.close_top_dialog()
	await get_tree().process_frame
	_check("Esc closes it and focus returns to the button", not ScreenManager.has_dialog() and button.has_focus())
	button.pressed.emit()
	await get_tree().process_frame
	_check("the button opens the log", ScreenManager.has_dialog())
	ScreenManager.close_all_dialogs()
	menu.queue_free()
	await get_tree().process_frame

	var again: Control = MAIN_MENU_SCENE.instantiate()
	add_child(again)
	await _frames(3)
	_check("coming back to the menu does not open it again", not ScreenManager.has_dialog())
	var empty: Array[UpdateLogEntry] = []
	again._apply_update_entries(empty)
	_check("no versions hides the button", not (again.get_node("%UpdateLog") as Button).visible)
	_check("no versions never opens the log", not again._open_update_log() and not ScreenManager.has_dialog())
	again.queue_free()
	await get_tree().process_frame

	# A notice is already up when the menu loads: the log waits behind it, then opens once it closes.
	UpdateLog.auto_opened_this_launch = false
	var notice := Control.new()
	ScreenManager.open_dialog(notice)
	var blocked: Control = MAIN_MENU_SCENE.instantiate()
	add_child(blocked)
	await _frames(3)
	_check("an open notice keeps the log waiting", not UpdateLog.auto_opened_this_launch
		and ScreenManager._dialog_holder.get_child_count() == 1)
	notice.queue_free()
	await _frames(3)
	_check("the log opens once the notice closes", UpdateLog.auto_opened_this_launch
		and ScreenManager._dialog_holder.get_child(0) is UpdateLog)
	ScreenManager.close_all_dialogs()
	blocked.queue_free()
	await _frames(2)

	# Skipped version: the menu loads without the log.
	UpdateLog.auto_opened_this_launch = false
	SaveManager.set_update_log_skipped(newest)
	var skipped: Control = MAIN_MENU_SCENE.instantiate()
	add_child(skipped)
	await _frames(3)
	_check("a skipped version does not open on launch", not ScreenManager.has_dialog())
	SaveManager.set_update_log_skipped("")
	skipped.queue_free()
	await get_tree().process_frame

	# The menu is swapped out while the fade still runs (Play pressed at once): nothing opens, no error.
	UpdateLog.auto_opened_this_launch = false
	ScreenManager._is_fading = true
	var leaving: Control = MAIN_MENU_SCENE.instantiate()
	add_child(leaving)
	await _frames(2)
	# A scene swap takes the menu out of the tree first and frees it later.
	remove_child(leaving)
	await _frames(2)
	ScreenManager._is_fading = false
	await _frames(3)
	leaving.queue_free()
	_check("a menu left during the fade opens nothing", not UpdateLog.auto_opened_this_launch and not ScreenManager.has_dialog())


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _press_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _rows_text(dialog: Node) -> String:
	var parts := PackedStringArray()
	for label in dialog.get_node("%DetailLines").find_children("*", "RichTextLabel", true, false):
		parts.append((label as RichTextLabel).text)
	return "\n".join(parts)


func _section_titles(dialog: Node) -> Array:
	var titles := []
	for label in dialog.get_node("%Sections").find_children("SectionTitle", "Button", true, false):
		titles.append((label as Button).text)
	return titles


func _check_entries() -> void:
	_check("1.10 is newer than 1.9", UpdateLogEntry.compare_versions("1.10", "1.9") > 0)
	_check("1.9 is older than 1.10", UpdateLogEntry.compare_versions("1.9", "1.10") < 0)
	_check("equal versions compare to 0", UpdateLogEntry.compare_versions("1.2", "1.2") == 0)
	var seven: Array[UpdateLogEntry] = [_entry("1.0"), _entry("1.2"), _entry("1.10"), _entry("1.1"),
		_entry("1.3"), _entry("1.5"), _entry("1.4")]
	var latest := UpdateLogEntry.sort_latest(seven)
	_check("only the 6 newest are kept", latest.size() == 6)
	_check("newest first", latest.map(func(e: UpdateLogEntry) -> String: return e.version) == ["1.10", "1.5", "1.4", "1.3", "1.2", "1.1"])
	var partial := _entry("1.3")
	partial.qol = []
	partial.graphics = []
	_check("empty sections are left out, order kept",
		partial.sections().map(func(s: Dictionary) -> StringName: return s.id) == [&"new", &"bug"])
	var shipped := UpdateLogEntry.load_latest()
	_check("shipped entries load newest first",
		shipped.map(func(entry: UpdateLogEntry) -> String: return entry.version) == ["0.9.5", "0.9", "0.8", "0.7"])
	if shipped.size() == 4:
		_check("0.9.5 Hazard Trial has all four sections", tr(shipped[0].name_key) == "Hazard Trial"
			and shipped[0].sections().size() == 4 and shipped[0].new_features.size() == 9
			and shipped[0].qol.size() == 11 and shipped[0].bug_fixes.size() == 8 and shipped[0].graphics.size() == 10)
		_check("0.9 records the new key and 0.8 keeps the original key",
			tr(shipped[1].name_key) == "Alpha Test" and shipped[1].new_features.size() == 13
			and shipped[1].qol.size() == 17 and shipped[1].graphics.size() == 9 and shipped[1].bug_fixes.size() == 3
			and tr(shipped[1].qol[0].text_key).ends_with("F5 sang T")
			and tr(shipped[2].name_key) == "Demo" and tr(&"update_log.v0_8.qol.4").ends_with("(F5)"))
		_check("0.8 has all four sections", shipped[2].sections().size() == 4)
		_check("0.7 Prototype only has New Feature", tr(shipped[3].name_key) == "Prototype"
			and shipped[3].sections().map(func(s: Dictionary) -> StringName: return s.id) == [&"new"])
	_check("a missing folder gives no entries", UpdateLogEntry.load_latest("res://no_such_dir/").is_empty())
	var keys_ok := true
	for entry in shipped:
		keys_ok = keys_ok and _has_text(entry.name_key)
		for section in entry.sections():
			keys_ok = keys_ok and _has_text(section.title_key)
			for item: UpdateLogItem in section.items:
				keys_ok = keys_ok and _has_text(item.text_key)
				for sub in item.sub_keys:
					keys_ok = keys_ok and _has_text(sub)
	_check("every text key of the shipped log has a text", keys_ok)


func _has_text(key: StringName) -> bool:
	var ok := tr(key) != String(key)
	if not ok:
		print("    no text for: ", key)
	return ok


func _item(count: int, text_key: StringName, sub_keys: Array[StringName] = []) -> UpdateLogItem:
	var item := UpdateLogItem.new()
	item.count = count
	item.text_key = text_key
	item.sub_keys = sub_keys
	return item


## An entry with one line in every section.
func _entry(version: String) -> UpdateLogEntry:
	var entry := UpdateLogEntry.new()
	entry.version = version
	entry.name_key = &"update_log.v0_8.name"
	entry.date = "28/11/2026"
	entry.new_features = [_item(0, &"update_log.v0_8.new.3")]
	entry.qol = [_item(0, &"update_log.v0_8.qol.2")]
	entry.bug_fixes = [_item(0, &"update_log.v0_8.bug.1")]
	entry.graphics = [_item(0, &"update_log.v0_8.gfx.1")]
	return entry


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("OK   ", label)
	else:
		_fail += 1
		print("FAIL ", label)
