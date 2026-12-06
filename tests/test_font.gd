extends Control
# Mọi ký tự game vẽ ra phải có sẵn trong font của dự án, không trông vào font của hệ điều hành
# (bản web không có). Mở bằng F6 để nhìn mẫu; chạy headless thì tự thoát.

const SAMPLE := "ằ ẫ ộ ữ đ Ằ Ẫ Ộ Ữ Đ"
const SENTENCE := "Đồng hồ tự bạo: lực lượng quân địch đã tiến sát cổng thành!"
const STRINGS := "res://data/locale/strings.csv"
const FONTS: Array[String] = ["BeVietnamPro-Regular", "BeVietnamPro-SemiBold", "BeVietnamPro-Bold", "CormorantSC-Bold"]
const SERIFS: Array[String] = ["castle_serif_vi", "notice_heading_vi"]

@export var regular: Font
@export var bold: Font

var _passes := 0
var _fails := 0


func _ready() -> void:
	var used := _used_characters()
	for font_name in FONTS:
		var font: Font = load("res://ui/theme/fonts/%s.ttf" % font_name)
		var missing := ""
		for c: String in used:
			if not font.has_char(c.unicode_at(0)):
				missing += c
		_check(missing.is_empty(), "%s có đủ %d ký tự của game%s" % [font_name, used.size(),
				"" if missing.is_empty() else ", thiếu: " + missing])
	var theme_font := (load("res://ui/theme/main_theme.tres") as Theme).default_font
	_check(theme_font != null and theme_font.resource_path.ends_with("ui_text.tres"), "theme chính dùng ui_text.tres")
	var lining := TextServerManager.get_primary_interface().name_to_tag("lining_figures")
	for serif in SERIFS:
		var variation := load("res://ui/theme/fonts/%s.tres" % serif) as FontVariation
		_check(variation.opentype_features.get(lining, 0) == 1, "%s dùng chữ số thẳng hàng" % serif)
		_check(is_zero_approx(variation.variation_embolden), "%s không làm đậm giả" % serif)
	# Lọc Nearest làm nét chữ chỗ dày chỗ mỏng khi cửa sổ không đúng 1920x1080.
	var filter: int = ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")
	_check(filter != Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST, "canvas không lọc texture kiểu Nearest")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passes, _fails])

	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	if shot != "":
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
	if shot != "" or DisplayServer.get_name() == "headless":
		get_tree().quit(0 if _fails == 0 else 1)


## Every character of the samples and of the string table, control characters left out.
func _used_characters() -> Dictionary:
	var used := {}
	var text := SAMPLE + SENTENCE + FileAccess.get_file_as_string(STRINGS)
	for c in text:
		var code := c.unicode_at(0)
		if code >= 32 and code != 0xFEFF:
			used[c] = true
	return used


func _check(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
		print("[PASS] %s" % label)
	else:
		_fails += 1
		printerr("[FAIL] %s" % label)
