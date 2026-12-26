class_name KillFeelConfig
extends Resource
## How far the body of an enemy flies when it is struck down (CorpseFlight), by the blow that killed it. Metres and game
## seconds. A death without a blow, or by damage over time, moves nothing.

@export_group("Metres by blow")
## A sword swing: metres for each metre the swing pushes a living enemy (DamageInfo.sword_knockback), so the last blow of a
## combo and a heavy sword throw further.
@export var per_sword_push: float = 1.9
@export var skill: float = 2.6
## A heavy hit of a skill (DamageInfo.heavy_number).
@export var heavy_skill: float = 3.8
## What the sword sets off beside its blade: a chain of lightning, a whirlwind.
@export var weapon_effect: float = 1.6
## A tower's shot, and a blast.
@export var shot: float = 0.8
@export var blast: float = 1.9
@export_group("Flight")
## Share of it for a heavy unit, one a sword does not nudge (EnemyData.sword_nudge 0).
@export_range(0.0, 1.0) var heavy_share: float = 0.45
## Most a flight is off its metres, either way, so a crowd does not fall in a row.
@export_range(0.0, 0.5) var scatter: float = 0.18
@export var time: float = 0.46
## Height of the hop, as a share of the metres, and the most of it.
@export var hop_share: float = 0.3
@export var hop_most: float = 1.1


func metres_of(blow: DamageInfo) -> float:
	if blow == null or blow.is_dot or blow.is_true:
		return 0.0
	if not blow.is_from_commander():
		return blast if blow.is_area else shot
	if blow.is_skill or blow.is_passive:
		return heavy_skill if blow.heavy_number else skill
	return blow.sword_knockback * per_sword_push if blow.sword_knockback > 0.0 else weapon_effect
