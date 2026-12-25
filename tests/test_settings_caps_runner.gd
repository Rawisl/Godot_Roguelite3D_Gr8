extends Node
## Test for the readable Settings text: the rough wood theme on the content, the bright title, and the
## capital letters on labels, buttons, dropdown items and tab titles (the e-mail keeps its case,
## and a button that a tab rewrites later is fixed again when the tab changes).
## Not shipped. Run with F6 or headless, prints OK/FAIL per case then quits.

const SETTINGS_SCENE := preload("res://ui/screens/settings.tscn")

var _pass := 0
var _fail := 0


func _ready() -> void:
	await _run()
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _run() -> void:
	var settings := SETTINGS_SCENE.instantiate()
	add_child(settings)
	await get_tree().process_frame
	await get_tree().process_frame
	var back: Button = settings.get_node("%Back")
	var title: Label = settings.get_node("%Title")
	var tabs: TabContainer = settings.get_node("%Tabs")

	test_settings_content_uses_the_rough_wood(back, tabs)
	test_rows_keep_the_font_of_the_wood_theme(tabs)
	test_title_stands_out_on_the_wood(title)
	test_labels_render_in_capitals(settings)
	test_back_button_is_the_one_of_every_screen(back)
	test_tab_titles_are_upper_case(settings, tabs)
	test_dropdown_items_are_upper_case(settings)
	test_numbers_stay_the_same(settings)
	test_email_keeps_its_case(settings)
	await test_a_button_changed_later_is_fixed_on_tab_change(settings, tabs)
	test_helper_is_idempotent(settings, tabs)
	settings.queue_free()


func test_settings_content_uses_the_rough_wood(back: Button, tabs: TabContainer) -> void:
	_check("settings content is of rough wood", back.get_theme_stylebox(&"normal") is ChestPlate
		and tabs.get_theme_stylebox(&"panel") is ChestBoard and tabs.get_theme_stylebox(&"tab_selected") is ChestPlate)
	var words := tabs.get_theme_color(&"font_color", &"Label")
	_check("the words are light on the dark board", words.get_luminance() > 0.6)


func test_rows_keep_the_font_of_the_wood_theme(tabs: TabContainer) -> void:
	var font := tabs.get_theme_font(&"font", &"Label")
	_check("rough wood theme leaves the font from the wood theme",
		font != null and font.resource_path.ends_with("castle_serif_vi.tres"))


func test_title_stands_out_on_the_wood(title: Label) -> void:
	var mat := title.material as ShaderMaterial
	var outline := title.get_node("%TitleOutline") as Label
	_check("the title is bright all over, hardly cracked, with a dark edge", mat != null
		and float(mat.get_shader_parameter(&"crack_cut")) <= 0.3
		and (mat.get_shader_parameter(&"stone_light") as Color).get_luminance() > 0.7
		and (mat.get_shader_parameter(&"stone_dark") as Color).get_luminance() > 0.7
		and outline.get_theme_color(&"font_outline_color").get_luminance() < 0.1)


func test_labels_render_in_capitals(settings: Node) -> void:
	var bad: Array[String] = []
	for label in _all(settings, "Label"):
		var l := label as Label
		if l.is_in_group(&"keep_case") or _under_keep_case(l):
			continue
		if not l.uppercase:
			bad.append(String(l.name))
	_check("labels render in capitals (%s)" % ", ".join(bad), bad.is_empty())


func test_back_button_is_the_one_of_every_screen(back: Button) -> void:
	_check("back is the shared button, with its words as on the other screens",
		back is WoodBackButton and back.text == tr(&"menu.back"))


func test_tab_titles_are_upper_case(settings: Node, tabs: TabContainer) -> void:
	var ok: bool = tabs.get_tab_count() == settings.TAB_KEYS.size()
	for i in tabs.get_tab_count():
		if tabs.get_tab_title(i) != tr(settings.TAB_KEYS[i]).to_upper():
			ok = false
	_check("tab titles are upper case", ok)


func test_dropdown_items_are_upper_case(settings: Node) -> void:
	var graphics: Node = settings.get_node("%TabGraphics")
	var count := 0
	var ok := true
	for node in _all(graphics, "OptionButton"):
		var list := node as OptionButton
		for i in list.item_count:
			count += 1
			if list.get_item_text(i) != list.get_item_text(i).to_upper():
				ok = false
	_check("dropdown items are upper case (%d items)" % count, ok and count > 0)


func test_numbers_stay_the_same(settings: Node) -> void:
	var resolution: OptionButton = settings.get_node("%TabGraphics/%Resolution")
	var has_res := false
	for i in resolution.item_count:
		var text := resolution.get_item_text(i)
		if text.contains("1280") and text.contains("720"):
			has_res = true
	var percent := false
	for node in _all(settings.find_child("TabAudio", true, false), "Label"):
		if (node as Label).text.ends_with("%"):
			percent = true
	_check("numbers stay the same", has_res and percent)


func test_email_keeps_its_case(settings: Node) -> void:
	var email: Label = settings.find_child("EmailValue", true, false)
	var account: Label = settings.find_child("AccountValue", true, false)
	_check("e-mail keeps its case", email.is_in_group(&"keep_case") and not email.uppercase
		and account.is_in_group(&"keep_case") and not account.uppercase)


func test_a_button_changed_later_is_fixed_on_tab_change(settings: Node, tabs: TabContainer) -> void:
	var button := Button.new()
	button.text = "quay lại"
	settings.get_node("Margin").add_child(button)
	tabs.current_tab = 1
	await get_tree().process_frame
	_check("a button changed later is fixed on tab change", button.text == "QUAY LẠI")


func test_helper_is_idempotent(settings: Node, tabs: TabContainer) -> void:
	var before := tabs.get_tab_title(0)
	CapsText.apply(settings)
	CapsText.apply(settings)
	_check("helper is idempotent", tabs.get_tab_title(0) == before)


func _all(root: Node, type_name: String) -> Array[Node]:
	return root.find_children("*", type_name, true, false)


func _under_keep_case(node: Node) -> bool:
	var parent := node.get_parent()
	while parent != null:
		if parent.is_in_group(&"keep_case"):
			return true
		parent = parent.get_parent()
	return false


func _check(case_name: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[test] OK   ", case_name)
	else:
		_fail += 1
		print("[test] FAIL ", case_name)
