class_name SfxEntry
extends Resource
## One sound effect that AudioManager plays by id.

## A full pool drops the lowest first; T1 is never dropped.
enum Priority {
	UNIT = 0,
	TOWER = 1,
	BOSS = 2,
	COMMANDER = 3,
	T1 = 4,
}

@export var id: StringName
@export var stream: AudioStream
## &"SFX" for gameplay sounds, which stop on Pause. &"UI" for buttons and alerts, which keep playing.
@export var bus: StringName = &"SFX"
@export var volume_db: float = 0.0
## Used when a request passes a negative priority.
@export var priority: Priority = Priority.UNIT
## Other takes of the same sound; each play picks one of them or stream.
@export var variants: Array[AudioStream] = []
## Real seconds before this sound plays again, for one that repeats densely. 0 keeps the
## AudioManager's repeat window.
@export var min_gap: float = 0.0
## Copies heard at once. 0 keeps the AudioManager's max_instances.
@export var max_instances: int = 0
## A sound of the crowd (tower shots, deaths, hits by towers): all of them share the AudioManager's
## max_crowd_voices, so a late wave does not bury the commander's own sounds.
@export var crowd: bool = false
## A sound of the world outside the Hazard Trial room (tower shots, blows on the towers): not
## played while the commander is inside.
@export var muted_in_room: bool = false
## Dips the music by this many dB (negative) for duck_time real seconds. 0 leaves it alone.
@export var duck_db: float = 0.0
@export var duck_time: float = 0.0


func pick_stream() -> AudioStream:
	var index := randi_range(-1, variants.size() - 1)
	return stream if index < 0 else variants[index]
