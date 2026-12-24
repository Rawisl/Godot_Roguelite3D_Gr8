@tool
extends EditorExportPlugin
## itch.io refuses a web build with a file over 200 MB in it. After a web export whose pack is
## bigger than a part, the pack is cut into parts, index.pck is removed, and the page is told the
## part names; export_templates/game_web.html then hands the engine the parts as one stream. The
## bytes are the same, so nothing in the game changes.

## Biggest part written, and the biggest pack left whole.
const PART_BYTES := 100 * 1024 * 1024
const COPY_BYTES := 4 * 1024 * 1024
## The page holds this until it is given the parts.
const MARKER := "/*gr8-pck-split*/null"

var _page := ""


func _get_name() -> String:
	return "WebPackSplit"


func _export_begin(features: PackedStringArray, _is_debug: bool, path: String, _flags: int) -> void:
	_page = ""
	if features.has("web") and path.get_extension() == "html":
		_page = "res://".path_join(path) if path.is_relative_path() else path


func _export_end() -> void:
	if _page.is_empty():
		return
	var page := _page
	_page = ""
	var base := page.get_basename()
	var pack := base + ".pck"
	_remove_parts(base)
	var file := FileAccess.open(pack, FileAccess.READ)
	if file == null or file.get_length() <= PART_BYTES:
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


## Parts an earlier export left beside the page: they would be uploaded with the new build.
func _remove_parts(base: String) -> void:
	var index := 0
	while FileAccess.file_exists("%s.part%d.pck" % [base, index]):
		DirAccess.remove_absolute("%s.part%d.pck" % [base, index])
		index += 1
