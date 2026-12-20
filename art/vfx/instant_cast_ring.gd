class_name InstantCastRing
extends RefCounted
## The thin ring that opens under the commander's feet the moment an instant skill (one with no cast
## clip) is pressed, so the player sees the key was taken. It is a floor ring sprite; the effect of the
## skill owns the SkillSprites it is drawn in and passes the size, life and colour it wants.


## Opens the ring of size metres across at the foot of origin; it runs out and fades over life seconds.
static func play(sprites: SkillSprites, origin: Vector3, size: float, life: float, color: Color, lift := 0.06) -> void:
	if sprites == null:
		return
	sprites.spawn(SkillSprites.KIND_RING, Vector3(origin.x, origin.y + lift, origin.z), Vector3.ZERO, size, life, color)
