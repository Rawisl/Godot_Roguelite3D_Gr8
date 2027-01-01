class_name StrikeZoneSkill
extends TimedSkill
## Base of the skills that pour down on a spot for a while: the blizzard of the Mage and the arrow rain of the Archer.
## After WARN_TIME every enemy within radius is hit with damage once per interval, for duration seconds.

## Game seconds the ring shows before the first hit, and those it takes to fade.
const WARN_TIME := 0.4
const FADE_TIME := 0.35
const RING_LIFT := 0.05
## Room outside the radius for the glow, in metres.
const RING_MARGIN := 1.0

var _ring: MeshInstance3D
var _hits := 0


func _ready() -> void:
	super._ready()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (value(&"radius") + RING_MARGIN)
	_ring = MeshInstance3D.new()
	_ring.mesh = plane
	_ring.material_override = _ring_material()
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = RING_LIFT
	add_child(_ring)
	_draw_ring(0.0)


func _advance(_from: float, to: float) -> bool:
	_draw_ring(to)
	var interval := value(&"interval")
	while WARN_TIME + _hits * interval <= to and _hits * interval < value(&"duration") - 0.01:
		_hits += 1
		for enemy in targets_in_circle(global_position, value(&"radius")):
			var lost := hit(enemy, value(&"damage"), TimedSkill.flat_dir(global_position, enemy))
			if caster is AllyHero:
				(caster as AllyHero).drain(lost)
			if is_instance_valid(enemy):
				_struck(enemy)
	return to < end_time() + FADE_TIME


## Game seconds after the cast when it stops coming down.
func end_time() -> float:
	return WARN_TIME + value(&"duration")


func _ring_material() -> Material:
	return null


## What else a hit does to an enemy.
func _struck(_enemy: Node3D) -> void:
	pass


func _draw_ring(at: float) -> void:
	ShaderParams.set_param(_ring, &"radius", value(&"radius") * lerpf(0.3, 1.0, ease(clampf(at / WARN_TIME, 0.0, 1.0), 0.4)))
	ShaderParams.set_param(_ring, &"fade", clampf(1.0 - (at - end_time()) / FADE_TIME, 0.0, 1.0))
