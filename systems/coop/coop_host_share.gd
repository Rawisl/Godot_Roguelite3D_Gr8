class_name CoopHostShare
extends RefCounted
## What the other players of a co-op run are told of the units this player's demon sword called up (DemonHost): each
## one once as it comes up, then where they all are and what their bodies do, several times a second. The units run on
## this machine alone; the others show pictures of them (CoopHostCopies).

## Seconds between two words of where they are.
const EVERY := 0.1
## A unit's number goes over the wire as a byte and starts over.
const NUMBERS := 255

var _last := 0
## [unit's HeroAlly, its number, how its clips are numbered, its poses] of those told of and still up.
var _told: Array[Array] = []
var _wait := 0.0


func came(ally: HeroAlly) -> void:
	var unit := ally.unit
	var type := CoopProtocol.UNIT_SCENES.find(unit.scene_file_path)
	if type < 0:
		return
	_last = _last % NUMBERS + 1
	# The pictures build every clip as they are set up; counted without them the two sides would number them unlike.
	if unit.has_method(&"make_all_clips"):
		unit.call(&"make_all_clips")
	_told.append([ally, _last, CoopServer._index_clips(unit.anim_player), pose_names(unit)])
	CoopMode.tell_card(&"rampage", &"come", [unit.global_position, unit.rotation.y, _last, type, unit.is_elite, unit.scale.x, unit.spawn_wave])


## The poses of a boss that is moved by them, none for any other unit; the same list on both sides.
static func pose_names(unit: Enemy) -> Array[StringName]:
	for node: Node in unit.find_children("*", "Node3D", true, false):
		if node is DemonBossModel:
			return (node as DemonBossModel).pose_names()
	return []


func tick(delta: float) -> void:
	_told = _told.filter(func(one: Array) -> bool: return DemonHost._is_out(one[0]))
	if _told.is_empty():
		_wait = 0.0
		return
	_wait -= delta
	if _wait > 0.0:
		return
	# Half a frame of slack: the frames of a tenth of a second never add up to it exactly.
	_wait += EVERY - delta * 0.5
	var rows: Array[Dictionary] = []
	for one in _told.slice(maxi(0, _told.size() - CoopProtocol.HOST_MOST)):
		var unit := (one[0] as HeroAlly).unit
		var row := CoopServer.body_row(unit, one[2])
		row["number"] = one[1]
		# A boss of the dark point has no clips: the byte of one says which pose it holds.
		if unit is DemonBoss:
			var pose := (one[3] as Array[StringName]).find((unit as DemonBoss).pose)
			row["clip"] = pose if pose >= 0 else 255
		rows.append(row)
	CoopMode.tell_host(rows)
