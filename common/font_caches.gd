class_name FontCaches
extends RefCounted
## Drops the glyphs the UI fonts have drawn so far. A font keeps a glyph texture for every text
## size it has drawn, and a run draws many sizes (scaled labels, damage numbers, popups), so after
## a run the fonts hold tens of MB that the next screen mostly does not use. On the web that memory
## is never handed back to the browser, so clearing it at a screen change lets the next screen
## reuse it instead of asking for more. Each glyph is drawn again the first time it shows, which is
## cheap for these bitmap fonts and happens behind the screen fade.
##
## A canvas item keeps the draw commands of its last redraw, glyph textures included, so every
## canvas item still in the tree is redrawn after a clear: one that is not would keep pointing at
## the freed textures and show its text as white blocks.

const FONT_PATHS: Array[String] = [
	"res://ui/theme/fonts/BeVietnamPro-Bold.ttf",
	"res://ui/theme/fonts/BeVietnamPro-Italic.ttf",
	"res://ui/theme/fonts/BeVietnamPro-Light.ttf",
	"res://ui/theme/fonts/BeVietnamPro-Regular.ttf",
	"res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf",
	"res://ui/theme/fonts/Cinzel.ttf",
	"res://ui/theme/fonts/CormorantSC-Bold.ttf",
]


## Clears every loaded UI font and the engine fallback font, then redraws every canvas item under
## root (the whole tree when null). Returns how many fonts were cleared.
static func clear(root: Node = null) -> int:
	var cleared := 0
	for font in loaded_fonts():
		for index in font.get_cache_count():
			font.clear_size_cache(index)
		cleared += 1
	if root == null:
		var tree := Engine.get_main_loop() as SceneTree
		root = tree.root if tree != null else null
	if root != null:
		redraw(root)
	return cleared


## Asks root and every canvas item below it to draw again.
static func redraw(root: Node) -> void:
	if root is CanvasItem:
		(root as CanvasItem).queue_redraw()
	for item in root.find_children("*", "CanvasItem", true, false):
		(item as CanvasItem).queue_redraw()


## The UI fonts already in memory; a font nothing has loaded yet has nothing to clear.
static func loaded_fonts() -> Array[FontFile]:
	var fonts: Array[FontFile] = []
	for path in FONT_PATHS:
		if not ResourceLoader.has_cached(path):
			continue
		var font := ResourceLoader.load(path) as FontFile
		if font != null and not fonts.has(font):
			fonts.append(font)
	var fallback := ThemeDB.fallback_font as FontFile
	if fallback != null and not fonts.has(fallback):
		fonts.append(fallback)
	return fonts


## How many text sizes the given fonts hold glyphs for; tests use it to see a clear worked.
static func size_count(fonts: Array[FontFile]) -> int:
	var total := 0
	for font in fonts:
		for index in font.get_cache_count():
			total += font.get_size_cache_list(index).size()
	return total
