class_name DragonKeys
extends RefCounted
## Reads the motions of one dragon: what each part of its body does, as keys in time. A motion is
##     "wind": [[share of the wind-up, keys], ...]    "blow": [[seconds after the blow, keys], ...]
##     "release": [seconds, keys]    "hold", "ease": seconds    "stays": true
## and a table of them stands in a script of its own for each dragon (BlackDragonMotions...).

var motions: Dictionary[StringName, Dictionary]

var _neck_parts := 0
var _tail_parts := 0
var _tracks: Dictionary[StringName, Dictionary] = {}


func _init(p_motions: Dictionary[StringName, Dictionary], neck_parts: int, tail_parts: int) -> void:
	motions = p_motions
	_neck_parts = neck_parts
	_tail_parts = tail_parts


func has_blow(motion: StringName) -> bool:
	return not (motions[motion]["blow"] as Array).is_empty()


## Bone -> its keys in this motion: [whether it counts from the blow, time, value] each.
func tracks_of(motion: StringName) -> Dictionary:
	if _tracks.has(motion):
		return _tracks[motion]
	var tracks := {}
	var parts: Dictionary = motions.get(motion, {})
	for part: String in ["wind", "blow"]:
		for key: Array in parts.get(part, []):
			var keys := spelled_out(key[1])
			for bone: String in keys:
				(tracks.get_or_add(bone, []) as Array).append([part == "blow", key[0], keys[bone]])
	_tracks[motion] = tracks
	return tracks


## Neck and Tail stand for each of their parts.
func spelled_out(keys: Dictionary) -> Dictionary:
	var out := {}
	for bone: String in keys:
		if bone == "Neck" or bone == "Tail":
			for i in (_neck_parts if bone == "Neck" else _tail_parts):
				out["%s%d" % [bone, i + 1]] = keys[bone]
		else:
			out[bone] = keys[bone]
	return out


## The value of a track at so many seconds: wind is how long the wind-up takes, blown the second the blow fell, INF while
## it has not.
static func value_at(track: Array, seconds: float, wind: float, blown: float) -> Vector3:
	var before := 0.0
	var value := Vector3.ZERO
	for key: Array in track:
		var at: float = blown + key[1] if key[0] else minf(key[1] * wind, blown)
		if at == INF:
			break
		if seconds < at:
			return value.lerp(key[2], smoothstep(0.0, 1.0, (seconds - before) / maxf(at - before, 0.001)))
		before = at
		value = key[2]
	return value


## The second the last key of a motion falls at.
func last_key(motion: StringName, wind: float, blown: float) -> float:
	var blows: Array = (motions.get(motion, {}) as Dictionary).get("blow", [])
	return wind if blows.is_empty() else blown + (blows[-1][0] as float)
