class_name NecromancerPosture
extends RefCounted
## Gives each form of the Necromancer its own way of carrying himself, laid over the shared rig's
## clips at run time: the Soul Caller stoops and beckons, the Underlord stands tall with his free
## hand spread, and moves slower. Looks only; how long a move takes does not change.

const LIBRARY := &"posture"
const KEYS_PER_SECOND := 12.0

## Bone -> [held offset, swing, phase], degrees. +X on the trunk and head bows them.
const STOOP := {
	"spine": [Vector3(9, 0, 0), Vector3(2, 0, 0), 0.0],
	"chest": [Vector3(15, 0, 0), Vector3(3, 0, 0), 0.5],
	"head": [Vector3(-16, 0, 0), Vector3(3, 12, 0), 1.2],
}
const BECKON := {
	"upperarm.l": [Vector3(0, 0, -48), Vector3(0, 0, 6), 0.0],
	"lowerarm.l": [Vector3(0, 0, -55), Vector3(0, 0, 18), 1.6],
}
const PROUD := {
	"spine": [Vector3(-7, 0, 0), Vector3(2, 0, 0), 0.0],
	"chest": [Vector3(-11, 0, 0), Vector3(4, 0, 0), 0.4],
	"head": [Vector3(13, 0, 0), Vector3(2, 0, 0), 2.0],
}
const SPREAD := {
	"upperarm.l": [Vector3(62, 0, 45), Vector3(7, 0, 0), 0.0],
	"lowerarm.l": [Vector3(0, 0, -22), Vector3(0, 0, 9), 1.0],
	"upperarm.r": [Vector3(14, 0, 0), Vector3(3, 0, 0), 0.6],
}

## Look -> clip -> [bone offsets, stretch of the clip, loops of it in one sway].
const POSES := {
	&"soul_caller": {
		&"general/Idle_A": [[STOOP, BECKON], 1.0, 2],
		&"move/Walking_A": [[STOOP, BECKON], 1.0, 1],
		&"ranged/Ranged_Magic_Spellcasting": [[STOOP], 1.0, 1],
		&"ranged/Ranged_Magic_Spellcasting_Long": [[STOOP], 1.0, 1],
		&"ranged/Ranged_Magic_Shoot": [[STOOP], 1.0, 1],
		&"ranged/Ranged_Magic_Summon": [[STOOP], 1.0, 1],
		&"ranged/Ranged_Magic_Raise": [[STOOP], 1.0, 1],
	},
	&"underlord": {
		&"general/Idle_A": [[PROUD, SPREAD], 1.0, 2],
		&"move/Walking_A": [[PROUD, SPREAD], 1.45, 1],
		&"ranged/Ranged_Magic_Spellcasting": [[PROUD, SPREAD], 1.0, 1],
		&"ranged/Ranged_Magic_Spellcasting_Long": [[PROUD, SPREAD], 1.0, 1],
		&"ranged/Ranged_Magic_Shoot": [[PROUD], 1.0, 1],
		&"ranged/Ranged_Magic_Summon": [[PROUD], 1.0, 1],
		&"ranged/Ranged_Magic_Raise": [[PROUD], 1.0, 1],
	},
}


## The name to play for base in this look: base itself for a clip that is not posed.
static func clip(player: AnimationPlayer, base: StringName, look: StringName) -> StringName:
	var poses: Dictionary = POSES.get(look, {})
	if not poses.has(base) or not player.has_animation(base):
		return base
	var name := StringName("%s_%s" % [look, String(base).get_file()])
	var made := StringName("%s/%s" % [LIBRARY, name])
	if player.has_animation(made):
		return made
	if not player.has_animation_library(LIBRARY):
		player.add_animation_library(LIBRARY, AnimationLibrary.new())
	var pose: Array = poses[base]
	player.get_animation_library(LIBRARY).add_animation(name, _make(player.get_animation(base), pose[0], pose[1], pose[2]))
	return made


static func _make(base: Animation, sets: Array, stretch: float, loops: int) -> Animation:
	var offsets := {}
	for set_: Dictionary in sets:
		offsets.merge(set_)
	var looping := base.loop_mode != Animation.LOOP_NONE
	var repeats := loops if looping else 1
	var out := Animation.new()
	out.length = base.length * stretch * repeats
	out.loop_mode = base.loop_mode
	var keys := maxi(2, ceili(out.length * KEYS_PER_SECOND))
	for track in base.get_track_count():
		var kind := base.track_get_type(track)
		if kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_POSITION_3D:
			continue
		var path := base.track_get_path(track)
		var made := out.add_track(kind)
		out.track_set_path(made, path)
		var offset: Array = offsets.get(String(path.get_concatenated_subnames()), [])
		for key in keys + 1:
			var time := out.length * key / keys
			var at := time / stretch
			if at > base.length:
				at = fmod(at, base.length)
			if kind == Animation.TYPE_POSITION_3D:
				out.position_track_insert_key(made, time, base.position_track_interpolate(track, at))
				continue
			var turn := base.rotation_track_interpolate(track, at)
			if not offset.is_empty():
				var phase := TAU * key / keys + float(offset[2])
				var degrees: Vector3 = (offset[0] as Vector3) + (offset[1] as Vector3) * sin(phase)
				turn = turn * Quaternion.from_euler(degrees * (PI / 180.0))
			out.rotation_track_insert_key(made, time, turn)
	return out
