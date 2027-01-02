@tool
class_name RunWarmup
extends Resource
## What only the map of one mode shows: held back from the boot (ShaderWarmupList.defers), so a player of the other maps
## never waits for it, and drawn by LateWarmup in the light of that map. The opening paths go behind the card that covers
## the run as it opens; the paths of a boss go one boss ahead of it, so no wait holds more than one boss.
## All paths are beginnings of paths, as in ShaderWarmupList.

@export var mode: StringName
@export var opening: PackedStringArray = []
## Boss id -> what its fight shows. Two bosses may name the same files: they are drawn once.
@export var bosses: Dictionary[StringName, PackedStringArray] = {}
## Boss id -> what it reads from disk as it comes: its sounds and the lettering of its name. Files, or folders with a
## slash at the end. Read behind the card as well (LateWarmup): some dozens of them held the first frame of an intro.
@export var reads: Dictionary[StringName, PackedStringArray] = {}


func holds(path: String) -> bool:
	if _reach(path, opening) > 0:
		return true
	for id in bosses:
		if _reach(path, bosses[id]) > 0:
			return true
	return false


## Whether the opening draws path. The longer beginning wins: a folder here leaves out what a boss names inside it, and
## a file here is not left to a boss that names its whole family.
func opens_with(path: String) -> bool:
	var reach := _reach(path, opening)
	if reach == 0:
		return false
	for id in bosses:
		if _reach(path, bosses[id]) > reach:
			return false
	return true


func boss_shows(path: String, id: StringName) -> bool:
	return bosses.has(id) and _reach(path, bosses[id]) > 0 and not opens_with(path)


## Length of the longest of these beginnings path has, 0 with none.
static func _reach(path: String, starts: PackedStringArray) -> int:
	var longest := 0
	for start in starts:
		if start.length() > longest and path.begins_with(start):
			longest = start.length()
	return longest
