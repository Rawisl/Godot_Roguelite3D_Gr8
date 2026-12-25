class_name AfterImageSkill
extends TimedSkill
## After Image: a press dashes the commander forward along the aim, as far as and with the invulnerability of a
## dodge, with no cast time, and leaves an image of the commander where the dash began. BURST_DELAY seconds later
## the image bursts: every enemy within radius of it takes damage once. The skill keeps up to MAX_STACKS charges
## (SkillRunner): one is used a press and one comes back each third of the cooldown; after a dash the next one
## waits for the dash and DASH_RECOVERY seconds. The image is left on the field: it bursts even when the commander
## dies or enters Commander mode. It never moves or holds an enemy. Its moment for the sound is "burst". A single
## tier skill.

## Game seconds from the dash to the burst of its image.
const BURST_DELAY := 0.5
## Charges the skill keeps (SkillRunner reads this).
const MAX_STACKS := 3
## Game seconds the commander recovers after a dash before the skill can dash again, on top of the dash itself.
const DASH_RECOVERY := 0.05
## Images one cast leaves (the picture sizes its rings from it).
const MAX_IMAGES := 1

## The image was left: which one (always 0 in a cast) and where.
signal image_left(index: int, origin: Vector3)
## The image burst. main_beat is true when it hit an enemy: the only beat that shakes the camera.
signal burst(index: int, point: Vector3, main_beat: bool)

var _origin := Vector3.ZERO
var _left := false
var _burst_at := INF
var _done := false


func effect_length() -> float:
	return 0.0


func _ready() -> void:
	super._ready()
	_origin = caster.global_position


## The images waiting to burst: {index, origin, made, at}. The effect draws them from this.
func image_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _left and not _done:
		out.append({"index": 0, "origin": _origin, "made": _burst_at - BURST_DELAY, "at": _burst_at})
	return out


## The reach of the burst.
func reach() -> float:
	return value(&"radius")


## False: the skill takes no dodges any more, a press is all it is.
func is_active() -> bool:
	return false


func _advance(_from: float, to: float) -> bool:
	if not _left:
		_left = true
		_burst_at = elapsed + BURST_DELAY
		image_left.emit(0, _origin)
		_dash()
	if to < _burst_at:
		return true
	_burst()
	return false


## The commander dashes along the aim: with the dodge's length and invulnerability, and no dodge cooldown.
func _dash() -> void:
	if not caster.has_method(&"start_skill_dash"):
		return
	var aim: Variant = caster.get(&"aim_dir")
	var flat := Vector3(aim.x, 0.0, aim.z) if aim is Vector3 else Vector3.ZERO
	caster.call(&"start_skill_dash", flat.normalized() if not flat.is_zero_approx() else Vector3.FORWARD)


func _burst() -> void:
	_done = true
	EventBus.skill_moment.emit(data.id, &"burst", _origin)
	var landed := 0
	for enemy in targets_in_circle(_origin, reach()):
		if not is_instance_valid(enemy):
			continue
		hit(enemy, value(&"damage"), TimedSkill.flat_dir(_origin, enemy))
		landed += 1
	burst.emit(0, _origin, landed > 0)
