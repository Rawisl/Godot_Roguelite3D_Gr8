class_name BossFeel
extends Resource
## The feel of a boss's fight: a cue for each moment that has weight, and how far it carries. BossFeelPlayer plays it.

## Moment -> its cue: the id of a move for its blow, or a name the boss gives (its armour breaks, it falls...). A moment that
## is not here is not felt.
@export var cues: Dictionary[StringName, BossFeelCue] = {}
## The cues that move the camera: one or two moves of the boss, and the turns of its fight and its death. The others only hold
## the game still. Empty for all of them.
@export var shaking: Array[StringName] = []
## Metres from the commander within which a blow is felt whole, those from which on it is felt least, and how much that is.
@export var near: float = 14.0
@export var far: float = 34.0
@export_range(0.0, 1.0) var far_share: float = 0.35
## Metres from the commander within which a blow that only strikes the ground still holds the game.
@export var ground_stop_reach: float = 14.0
## Share of the shakes kept while "Reduce flashing" is on; there is no hit stop then.
@export_range(0.0, 1.0) var reduced_share: float = 0.5


func moves_camera(cue: StringName) -> bool:
	return shaking.is_empty() or shaking.has(cue)


func find_cue(cue: StringName) -> BossFeelCue:
	return cues.get(cue)
