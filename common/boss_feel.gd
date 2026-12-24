class_name BossFeel
extends Resource
## The feel of a boss's fight: a cue for each moment that has weight.

@export var cues: Array[BossFeelCue] = []
## Metres from the commander within which a blow is felt whole, those from which on it is felt least, and how much that is.
@export var near: float = 12.0
@export var far: float = 34.0
@export_range(0.0, 1.0) var far_share: float = 0.35
## Share of the shakes kept while "Reduce flashing" is on; there is no hit stop then.
@export_range(0.0, 1.0) var reduced_share: float = 0.5


func find_cue(cue_id: StringName) -> BossFeelCue:
	for cue in cues:
		if cue != null and cue.id == cue_id:
			return cue
	return null
