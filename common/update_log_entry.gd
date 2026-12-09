class_name UpdateLogEntry
extends Resource
## One game version in the update log. Every .tres in DATA_DIR is one version; the menu shows the
## newest MAX_SHOWN, so adding a version is a new file plus its text keys, no code change.

const DATA_DIR := "res://data/update_log/"
const MAX_SHOWN := 6

## Dotted numbers without the V, e.g. "1.2". Compared number by number, so 1.10 is newer than 1.9.
@export var version: String
@export var name_key: StringName  # locale key of the version name; the log titles show only the number
@export var date: String  # shown as written, e.g. "28/11/2026"
@export var new_features: Array[UpdateLogItem] = []
@export var qol: Array[UpdateLogItem] = []
@export var bug_fixes: Array[UpdateLogItem] = []
@export var graphics: Array[UpdateLogItem] = []


## Negative when a is older than b, 0 when equal, positive when a is newer.
static func compare_versions(a: String, b: String) -> int:
	var left := a.split(".")
	var right := b.split(".")
	for i in maxi(left.size(), right.size()):
		var x := left[i].to_int() if i < left.size() else 0
		var y := right[i].to_int() if i < right.size() else 0
		if x != y:
			return x - y
	return 0


## Newest first, cut to count.
static func sort_latest(entries: Array[UpdateLogEntry], count: int = MAX_SHOWN) -> Array[UpdateLogEntry]:
	var sorted := entries.duplicate()
	sorted.sort_custom(func(a: UpdateLogEntry, b: UpdateLogEntry) -> bool:
		return compare_versions(a.version, b.version) > 0)
	return sorted.slice(0, count)


## Every version in dir, newest MAX_SHOWN first. A missing folder gives an empty list.
static func load_latest(dir: String = DATA_DIR) -> Array[UpdateLogEntry]:
	var entries: Array[UpdateLogEntry] = []
	if not DirAccess.dir_exists_absolute(dir):
		return entries
	# Exported builds list resources as .tres.remap.
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file.trim_suffix(".remap"))
		if not path.ends_with(".tres"):
			continue
		var entry := load(path) as UpdateLogEntry
		if entry != null:
			entries.append(entry)
	return sort_latest(entries)


## Sections that have lines, in display order: New Feature, QoL, Bugs Fix, Graphic Quality.
func sections(include_empty := false) -> Array[Dictionary]:
	var all: Array[Dictionary] = [
		{"id": &"new", "title_key": &"update_log.section.new", "items": new_features},
		{"id": &"qol", "title_key": &"update_log.section.qol", "items": qol},
		{"id": &"bug", "title_key": &"update_log.section.bug", "items": bug_fixes},
		{"id": &"gfx", "title_key": &"update_log.section.gfx", "items": graphics},
	]
	if include_empty:
		return all
	return all.filter(func(section: Dictionary) -> bool: return not section.items.is_empty())
