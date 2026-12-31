@tool
extends EditorExportPlugin
## Makes the first download of a web build small. After the export the pack is written again as several: index.pck with
## what the menu needs, and one for each map and for what the maps share (PackPlan says which file goes where), which the
## game fetches when a run asks for them (LevelPacks). Pictures, sounds and models nothing names are left out.
## The music goes beside the page too, as the .m4a copies of export_templates/music/, which the page plays (WebMusicPlayer).
## itch.io also refuses a file over 200 MB, so index.pck is cut into parts and the page is told their names;
## export_templates/game_web.html then hands the engine the parts as one stream.

const PackFile := preload("res://addons/web_pck_split/pack_file.gd")
const PackPlan := preload("res://addons/web_pck_split/pack_plan.gd")
const LevelPacks := preload("res://systems/run/level_pack_list.gd")
const WebMusic := preload("res://common/web_music_player.gd")
const MUSIC_COPIES := "res://export_templates/music/"
## The page holds this until it is told the tracks.
const MUSIC_MARKER := "/*gr8-music*/null"
## Biggest part written.
const PART_BYTES := 100 * 1024 * 1024
## Biggest file itch.io takes.
const MOST_BYTES := 200 * 1000 * 1000
const COPY_BYTES := 4 * 1024 * 1024
## The page holds this until it is given the parts.
const MARKER := "/*gr8-pck-split*/null"

## What of the page fetches the packs of the maps: a page without it needs everything in index.pck.
const FETCHER := "window.gr8Packs"

var _page := ""


func _get_name() -> String:
	return "WebPackSplit"


func _export_begin(features: PackedStringArray, _is_debug: bool, path: String, _flags: int) -> void:
	_page = ""
	# The phone HUD preview is one page with everything in it.
	if features.has("web") and not features.has("phone_hud_preview") and path.get_extension() == "html":
		_page = "res://".path_join(path) if path.is_relative_path() else path


func _export_end() -> void:
	if _page.is_empty():
		return
	var page := _page
	_page = ""
	var base := page.get_basename()
	var pack := base + ".pck"
	_remove_parts(base)
	_remove_level_packs(base)
	var is_split := FileAccess.get_file_as_string(page).contains(FETCHER) and _split_levels(page)
	var file := FileAccess.open(pack, FileAccess.READ)
	if file == null or (file.get_length() <= PART_BYTES and not is_split):
		return
	var html := FileAccess.get_file_as_string(page)
	if not html.contains(MARKER):
		push_warning("Web pack split: %s has no %s, so %s is left whole." % [page, MARKER, pack])
		return
	var names := PackedStringArray()
	var sizes := PackedInt64Array()
	var left := file.get_length()
	while left > 0:
		var part := "%s.part%d.pck" % [base, names.size()]
		var out := FileAccess.open(part, FileAccess.WRITE)
		var size := mini(left, PART_BYTES)
		var written := 0
		while out != null and written < size:
			var chunk := file.get_buffer(mini(size - written, COPY_BYTES))
			if chunk.is_empty() or not out.store_buffer(chunk):
				break
			written += chunk.size()
		if written != size:
			push_error("Web pack split: could not write %s; %s is left whole." % [part, pack])
			out = null
			_remove_parts(base)
			return
		out.close()
		names.append(part.get_file())
		sizes.append(size)
		left -= size
	file.close()
	var told := "/*gr8-pck-split*/" + JSON.stringify({"pack": pack.get_file(), "parts": names, "sizes": sizes})
	var out_page := FileAccess.open(page, FileAccess.WRITE)
	if out_page == null or not out_page.store_string(html.replace(MARKER, told)):
		push_error("Web pack split: could not write %s; %s is left whole." % [page, pack])
		_remove_parts(base)
		return
	out_page.close()
	DirAccess.remove_absolute(pack)
	print("Web pack split: %s in %d parts." % [pack.get_file(), names.size()])


## Writes the packs of the maps beside index.pck, and index.pck again without them. On any trouble it stays whole, which
## works like a build from before the split.
func _split_levels(page: String) -> bool:
	var base := page.get_basename()
	var whole := PackFile.new(base + ".pck")
	if not whole.error.is_empty():
		push_error("Web pack split: %s; the build stays in one pack." % whole.error)
		return false
	var by_source := whole.by_source()
	var shipped := PackedStringArray(by_source.keys())
	shipped.remove_at(shipped.find(""))
	var plan := PackPlan.new(shipped)
	var moved := {}
	var list := {}
	var music := _copy_music(page, shipped)
	for path: String in music:
		for entry: PackFile.Entry in by_source[path]:
			moved[entry] = true
	for name in plan.own:
		var chosen: Array[PackFile.Entry] = []
		var stamp := PackedByteArray()
		for path in plan.own[name]:
			for entry: PackFile.Entry in by_source[path]:
				if not moved.has(entry):
					moved[entry] = true
					chosen.append(entry)
					stamp.append_array(entry.md5)
		# The name follows the content, so a browser never pairs an old pack with a new page.
		var file := "%s.%s.%s.pck" % [base, name, stamp.hex_encode().md5_text().left(8)]
		if not whole.write(file, chosen):
			push_error("Web pack split: could not write %s; the build stays in one pack." % file)
			_remove_level_packs(base)
			return false
		var size := FileAccess.get_size(file)
		if size > MOST_BYTES:
			push_warning("Web pack split: %s is over the 200 MB itch.io takes." % file.get_file())
		list[name] = {"file": file.get_file(), "size": size}
		print("Web pack split: %s, %.1f MB." % [file.get_file(), size / 1e6])
	for path in plan.unused:
		print("Web pack split: left out, nothing names it: %s" % path)
		for entry: PackFile.Entry in by_source[path]:
			moved[entry] = true
	var rest := whole.entries.filter(func(entry: PackFile.Entry) -> bool: return not moved.has(entry))
	rest.append(PackFile.make_entry(LevelPacks.LIST.trim_prefix("res://"), JSON.stringify(list).to_utf8_buffer()))
	var smaller := base + ".pck.new"
	var written := whole.write(smaller, rest)
	whole.close()
	if not written or DirAccess.rename_absolute(smaller, base + ".pck") != OK:
		push_error("Web pack split: could not write %s; the build stays in one pack." % smaller)
		DirAccess.remove_absolute(smaller)
		_remove_level_packs(base)
		return false
	print("Web pack split: %s, %.1f MB." % [base.get_file() + ".pck", FileAccess.get_size(base + ".pck") / 1e6])
	_tell_size(page)
	if not music.is_empty():
		var html := FileAccess.get_file_as_string(page)
		var out := FileAccess.open(page, FileAccess.WRITE)
		out.store_string(html.replace(MUSIC_MARKER, "/*gr8-music*/" + JSON.stringify(music)))
	return true


## Puts the copies of the tracks beside the page and gives track -> file. A track without a copy stays in the packs, and so
## do all of them with a page that cannot play them.
func _copy_music(page: String, shipped: PackedStringArray) -> Dictionary:
	var music := {}
	if not FileAccess.get_file_as_string(page).contains(MUSIC_MARKER):
		return music
	for path in shipped:
		var copy := MUSIC_COPIES + WebMusic.copy_name(path)
		if path.get_extension() != "ogg" or not FileAccess.file_exists(copy):
			continue
		var file := "%s.music_%s.%s.m4a" % [page.get_basename(), copy.get_file().get_basename(), FileAccess.get_md5(copy).left(8)]
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(copy), ProjectSettings.globalize_path(file)) != OK:
			push_error("Web pack split: could not write %s; its track stays in the packs." % file)
			continue
		music[path] = file.get_file()
		print("Web pack split: %s, %.1f MB, played by the page." % [file.get_file(), FileAccess.get_size(file) / 1e6])
	return music


## The page's bar goes by the size the export noted for the whole pack.
func _tell_size(page: String) -> void:
	var html := FileAccess.get_file_as_string(page)
	var pack := page.get_basename() + ".pck"
	var noted := RegEx.create_from_string("(\"%s\":)\\d+" % pack.get_file().replace(".", "\\."))
	var out := FileAccess.open(page, FileAccess.WRITE)
	out.store_string(noted.sub(html, "${1}%d" % FileAccess.get_size(pack)))


func _remove_level_packs(base: String) -> void:
	var old := RegEx.create_from_string("^%s\\.\\w+\\.[0-9a-f]{8}\\.(pck|m4a)$" % base.get_file().replace(".", "\\."))
	for file in DirAccess.get_files_at(base.get_base_dir()):
		if old.search(file) != null:
			DirAccess.remove_absolute(base.get_base_dir().path_join(file))


## Parts an earlier export left beside the page: they would be uploaded with the new build.
func _remove_parts(base: String) -> void:
	var index := 0
	while FileAccess.file_exists("%s.part%d.pck" % [base, index]):
		DirAccess.remove_absolute("%s.part%d.pck" % [base, index])
		index += 1
