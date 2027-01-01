@tool
extends RefCounted
## A Godot pack (.pck) on disk: reads its file list and writes some of its files as a pack of their own, byte for byte.
## Only the packs this engine version writes, not encrypted; anything else is refused.

const MAGIC := 0x43504447
const VERSION := 4
const FLAG_ENCRYPTED := 1
const FLAG_RELATIVE := 2
const ALIGN := 32
const COPY_BYTES := 4 * 1024 * 1024
const LISTING_AT := 32


class Entry:
	var path: String
	var offset: int
	var size: int
	var md5: PackedByteArray
	var flags: int
	## What to write instead of the bytes in the pack, for a file added to it.
	var content := PackedByteArray()


var entries: Array[Entry] = []
var error := ""

var _file: FileAccess
var _head: PackedByteArray
var _converted := RegEx.create_from_string("\"res://(\\.godot/[^\"]+)\"")


func _init(pack: String) -> void:
	_file = FileAccess.open(pack, FileAccess.READ)
	if _file == null:
		error = "cannot open %s" % pack
		return
	if _file.get_32() != MAGIC or _file.get_32() != VERSION:
		error = "%s is not a pack of version %d" % [pack, VERSION]
		return
	_file.seek(20)
	if _file.get_32() != FLAG_RELATIVE:
		error = "%s has flags this does not know" % pack
		return
	var base := _file.get_64()
	var listing := _file.get_64()
	_file.seek(0)
	_head = _file.get_buffer(base)
	_file.seek(listing)
	for i in _file.get_32():
		var entry := Entry.new()
		entry.path = _file.get_buffer(_file.get_32()).get_string_from_utf8()
		entry.offset = base + _file.get_64()
		entry.size = _file.get_64()
		entry.md5 = _file.get_buffer(16)
		entry.flags = _file.get_32()
		if entry.flags & FLAG_ENCRYPTED or entry.offset + entry.size > listing:
			error = "cannot read %s in %s" % [entry.path, pack]
			return
		entries.append(entry)
	if _file.get_position() != _file.get_length():
		error = "the file list does not end %s" % pack


## Lets go of the file on disk, so another can take its name.
func close() -> void:
	_file = null


func read(entry: Entry) -> PackedByteArray:
	if not entry.content.is_empty():
		return entry.content
	_file.seek(entry.offset)
	return _file.get_buffer(entry.size)


## The files of the project the pack holds, each with the entries that make it up: its own, the .import or .remap that
## stands for it and the converted file these lead to. The engine's own lists come under "".
func by_source() -> Dictionary[String, Array]:
	var by_path := {}
	for entry in entries:
		by_path[entry.path] = entry
	var found: Dictionary[String, Array] = {}
	var taken := {}
	for entry in entries:
		if entry.path.begins_with(".godot/"):
			continue
		var made: Array = [entry]
		var path := entry.path
		if path.get_extension() in ["import", "remap"]:
			path = path.get_basename()
			for hit in _converted.search_all(read(entry).get_string_from_utf8()):
				var to: Entry = by_path.get(hit.get_string(1))
				if to != null and not to in made:
					made.append(to)
					taken[to.path] = true
		elif path.get_extension() == "gdc":
			path = path.trim_suffix("c")
		(found.get_or_add("res://" + path, []) as Array).append_array(made)
	found[""] = entries.filter(func(entry: Entry) -> bool: return entry.path.begins_with(".godot/") and not taken.has(entry.path))
	return found


static func make_entry(path: String, content: PackedByteArray) -> Entry:
	var entry := Entry.new()
	entry.path = path
	entry.size = content.size()
	entry.content = content
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_MD5)
	hash.update(content)
	entry.md5 = hash.finish()
	return entry


## Writes these entries to a new pack; false when the disk refuses. Files with the same bytes are written once: many
## models come with a copy of one picture each.
func write(to: String, chosen: Array[Entry]) -> bool:
	var out := FileAccess.open(to, FileAccess.WRITE)
	if out == null:
		return false
	out.store_buffer(_head)
	var base := _head.size()
	var places := PackedInt64Array()
	var known := {}
	for entry in chosen:
		var same := [entry.md5, entry.size]
		if known.has(same):
			places.append(known[same])
			continue
		_pad(out)
		places.append(out.get_position() - base)
		known[same] = places[-1]
		if not entry.content.is_empty():
			out.store_buffer(entry.content)
			continue
		_file.seek(entry.offset)
		var left := entry.size
		while left > 0:
			var chunk := _file.get_buffer(mini(left, COPY_BYTES))
			if chunk.is_empty():
				return false
			out.store_buffer(chunk)
			left -= chunk.size()
	_pad(out)
	var listing := out.get_position()
	out.store_32(chosen.size())
	for i in chosen.size():
		var entry := chosen[i]
		var name := entry.path.to_utf8_buffer()
		name.resize(name.size() + posmod(-name.size(), 4))
		out.store_32(name.size())
		out.store_buffer(name)
		out.store_64(places[i])
		out.store_64(entry.size)
		out.store_buffer(entry.md5)
		out.store_32(entry.flags)
	out.seek(LISTING_AT)
	out.store_64(listing)
	return out.get_error() == OK


static func _pad(out: FileAccess) -> void:
	var gap := posmod(-out.get_position(), ALIGN)
	if gap > 0:
		var zeros := PackedByteArray()
		zeros.resize(gap)
		out.store_buffer(zeros)
