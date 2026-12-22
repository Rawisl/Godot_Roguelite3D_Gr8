extends Node

## Automated test runner for the encyclopedia pages:
## - every page of the index (and every tab of a boss page) renders with all its text translated:
##   no raw locale key and no {placeholder} left on the paper
## - every skill of the reward pool has a page in the index
## - every boss of data/bosses has a page in the index
## - every page and tab shows body text; enemy and boss pages show their portrait, not the
##   "Minh họa" placeholder, and every boss Attacks tab has at least one attack card
## - each active skill page plays a clip at both tiers of its card, each sword page one swing clip

const ENCYCLOPEDIA := preload("res://ui/screens/encyclopedia.tscn")
const CLIP := preload("res://ui/screens/encyclopedia_clip.gd")
const INDEX := preload("res://ui/screens/encyclopedia_index.gd").INDEX
const REWARD_POOL := preload("res://data/config/reward_pool.tres")
## Prefixes of locale keys that must never reach the paper as they are.
const KEY_PREFIXES: Array[String] = ["bestiary.", "encyclopedia.", "skill.", "weapon.", "enemy.", "tower.", "damage.", "reward."]

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	print("\n=======================================================")
	print("              AUTOMATED ENCYCLOPEDIA PAGES TEST        ")
	print("=======================================================")
	test_reward_pool_in_index()
	test_bosses_in_index()
	await test_pages_render()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func test_reward_pool_in_index() -> void:
	var skills: Array = INDEX["encyclopedia.ky_nang"]
	for data: SkillData in REWARD_POOL.skills:
		_check("skill.%s.name" % data.id in skills, "reward_pool_in_index: %s has a page" % data.id)


## The index lists the bosses by hand, in the book's order: a new boss file must not be left out.
func test_bosses_in_index() -> void:
	var bosses: Array = INDEX["hud.offscreen.boss"]
	for file in ResourceLoader.list_directory(BossData.BOSS_DIR):
		var data := load(BossData.BOSS_DIR + file) as BossData
		if data != null:
			_check(data.display_name_key in bosses, "bosses_in_index: %s has a page" % data.id)


func test_pages_render() -> void:
	var book := ENCYCLOPEDIA.instantiate()
	add_child(book)
	# The book's own opening would keep turning the sheet to its first page under the test.
	book.leaving = true
	await get_tree().process_frame
	var sheet = book.get_node("%Sheet")
	var content = sheet.content
	content.preview_all_pages = true
	for group: String in INDEX:
		var items: Array = INDEX[group]
		for item: String in (items if not items.is_empty() else [group]):
			sheet.set_page(group, item)
			var views: int = 3 if group == "hud.offscreen.boss" else 1
			for view in views:
				if view > 0:
					content.show_view(view)
				await get_tree().process_frame
				var leftover := _leftover_text(content)
				_check(leftover.is_empty(), "pages_render: %s/%s view %d has all text translated %s" % [group, item, view, leftover])
				# The "Not met yet" slot is a question mark on purpose: no body to show.
				_check(item == "encyclopedia.chua_gap" or _paragraphs(content) > 0, "pages_render: %s/%s view %d shows body text" % [group, item, view])
				if view == 0 and group in ["encyclopedia.quan_dich", "hud.offscreen.boss"] and item != "encyclopedia.chua_gap":
					_check(not _has_placeholder(content), "pages_render: %s shows its portrait" % item)
				if view == 1 and group == "hud.offscreen.boss":
					_check(_attack_cards(content) > 0, "pages_render: %s lists its attacks" % item)
			if group == "encyclopedia.ky_nang":
				var data := load("res://data/skills/%s.tres" % item.trim_prefix("skill.").trim_suffix(".name")) as SkillData
				if data != null and data.kind == SkillData.Kind.ACTIVE and not data.single_tier:
					_check(await _clips_loaded(content, 2), "pages_render: %s plays a clip at both tiers" % item)
			elif group == "panel.weapon.title":
				_check(await _clips_loaded(content, 1), "pages_render: %s plays its swing clip" % item)
	book.queue_free()


## Raw keys or placeholders in the text of the page, empty when there are none.
func _leftover_text(root: Node) -> PackedStringArray:
	var found := PackedStringArray()
	for node in root.find_children("*", "", true, false):
		var text := ""
		if node is Label or node is Button:
			text = node.text
		elif node is RichTextLabel:
			text = (node as RichTextLabel).get_parsed_text()
		if text.contains("{") and text.contains("}"):
			found.append(text)
			continue
		for prefix in KEY_PREFIXES:
			if text.begins_with(prefix) and not text.contains(" "):
				found.append(text)
				break
	return found


## Paragraphs of body text on the page (titles and headings are Labels).
func _paragraphs(root: Node) -> int:
	var count := 0
	for node in root.find_children("*", "RichTextLabel", true, false):
		if not (node as RichTextLabel).get_parsed_text().strip_edges().is_empty():
			count += 1
	return count


func _has_placeholder(root: Node) -> bool:
	var placeholder := tr(&"encyclopedia.minh_hoa")
	for node in root.find_children("*", "Label", true, false):
		if (node as Label).text == placeholder:
			return true
	return false


## Attack cards of a boss Attacks tab: the blocks whose body is indented under the name.
func _attack_cards(root: Node) -> int:
	var count := 0
	for node in root.find_children("*", "VBoxContainer", true, false):
		if node.has_meta(&"indent_body"):
			count += 1
	return count


## Sheets load on a worker thread, so the clips get a few frames to show before they are counted.
func _clips_loaded(root: Node, expected: int) -> bool:
	for i in 300:
		if _playing_clips(root) == expected:
			return true
		await get_tree().process_frame
	return _playing_clips(root) == expected


func _playing_clips(root: Node) -> int:
	var count := 0
	for clip in root.find_children("*", "TextureRect", true, false):
		if clip.get_script() == CLIP and (clip as TextureRect).texture != null:
			count += 1
	return count


func _check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL: ", what)
