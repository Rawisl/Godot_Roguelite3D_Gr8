extends Node
## FontCaches: clearing drops the glyph sizes a font has drawn, and text still draws afterwards.

var _passed := 0
var _failed := 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		# Glyphs are drawn only when a frame is drawn; run this test with a window.
		print("test_font_caches skipped: needs a window")
		get_tree().quit(0)
		return
	var font := load(FontCaches.FONT_PATHS[0]) as FontFile
	_check(font != null, "a UI font loads")
	_check(FontCaches.loaded_fonts().has(font), "a loaded UI font is listed")
	var label := Label.new()
	label.text = "Wave 6 / 30 Chơi"
	label.add_theme_font_override(&"font", font)
	add_child(label)
	for size in [17, 23, 41]:
		label.add_theme_font_size_override(&"font_size", size)
		await RenderingServer.frame_post_draw
	var fonts: Array[FontFile] = [font]
	_check(FontCaches.size_count(fonts) >= 3, "drawing three sizes keeps three glyph sizes")
	_check(FontCaches.clear() >= 1, "clear reports the fonts it cleared")
	_check(FontCaches.size_count(fonts) == 0, "clear drops every glyph size")
	label.add_theme_font_size_override(&"font_size", 29)
	await RenderingServer.frame_post_draw
	_check(FontCaches.size_count(fonts) >= 1, "text draws again after a clear")
	# A label left as it is (no new size, no new text) must still draw again after a clear.
	FontCaches.clear()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_check(FontCaches.size_count(fonts) >= 1, "a label left untouched draws again after a clear")
	print("test_font_caches done: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", what)
	else:
		_failed += 1
		print("FAIL ", what)
