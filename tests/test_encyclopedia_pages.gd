extends Node

## Automated test runner for the encyclopedia pages:
## - every page of the index (and every tab of a boss page) renders with all its text translated:
##   no raw locale key and no {placeholder} left on the paper
## - every skill of the reward pool has a page in the index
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
	await test_pages_render()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func test_reward_pool_in_index() -> void:
	var skills: Array = INDEX["encyclopedia.ky_nang"]
	for data: SkillData in REWARD_POOL.skills:
		_check("skill.%s.name" % data.id in skills, "reward_pool_in_index: %s has a page" % data.id)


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
			var views: int = 3 if group == "hud.offscreen.boss" else content.tutorial_titles().size() if group == "encyclopedia.huong_dan_choi" else 1
			for view in views:
				if view > 0:
					content.show_view(view)
				await get_tree().process_frame
				var leftover := _leftover_text(content)
				_check(leftover.is_empty(), "pages_render: %s/%s view %d has all text translated %s" % [group, item, view, leftover])
				if group == "encyclopedia.huong_dan_choi":
					_check(_has_picture(content), "pages_render: guide %s view %d shows its gameplay picture" % [item, view])
			if group == "encyclopedia.ky_nang":
				var data := load("res://data/skills/%s.tres" % item.trim_prefix("skill.").trim_suffix(".name")) as SkillData
				if data != null and data.kind == SkillData.Kind.ACTIVE:
					_check(_playing_clips(content) == 2, "pages_render: %s plays a clip at both tiers" % item)
			elif group == "panel.weapon.title":
				_check(_playing_clips(content) == 1, "pages_render: %s plays its swing clip" % item)
	book.queue_free()


## True when the page shows a picture (a TextureRect with a texture), not the "Minh họa" cell.
func _has_picture(root: Node) -> bool:
	for node in root.find_children("*", "TextureRect", true, false):
		if (node as TextureRect).texture != null and (node as TextureRect).texture.get_width() > 200:
			return true
	return false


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
