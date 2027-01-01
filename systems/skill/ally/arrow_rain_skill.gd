class_name ArrowRainSkill
extends StrikeZoneSkill
## The Archer's arrow rain: arrows fall all over the spot and stand in the ground for a moment.

const RING_MATERIAL := preload("res://art/materials/ally_arrow_rain_ring.tres")
const ARROW := preload("res://contents/assets/characters/commander/Assets/gltf/arrow_bow.gltf")
## Arrows in use at once; each falls again after it stood.
const ARROWS := 26
const FALL_HEIGHT := 11.0
const FALL_TIME := 0.32
const STAND_TIME := 0.45
## Metres over the ground the middle of a standing arrow is, and its lean.
const STAND_HEIGHT := 0.5
const LEAN := Vector3(0.18, -1.0, 0.1)

var _arrows: Array[Node3D] = []
var _falls: Array[float] = []


func _ready() -> void:
	super._ready()
	for i in ARROWS:
		var arrow := ARROW.instantiate() as Node3D
		arrow.visible = false
		add_child(arrow)
		# Its head is at the +Z end.
		arrow.basis = Basis.looking_at(-LEAN.normalized(), Vector3.FORWARD)
		_arrows.append(arrow)
		# When it starts to fall, spread over one round so the first ones land with the first hit.
		_falls.append(WARN_TIME - FALL_TIME + (FALL_TIME + STAND_TIME) * i / ARROWS)


func _ring_material() -> Material:
	return RING_MATERIAL


func _process(_delta: float) -> void:
	for i in ARROWS:
		var arrow := _arrows[i]
		var age := elapsed - _falls[i]
		if age >= FALL_TIME + STAND_TIME:
			_falls[i] += FALL_TIME + STAND_TIME
			age = elapsed - _falls[i]
			arrow.visible = false
		if age < 0.0 or (not arrow.visible and _falls[i] + FALL_TIME > end_time()):
			continue
		if not arrow.visible:
			var away := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * value(&"radius") * 0.95 * sqrt(randf())
			arrow.set_meta(&"at", away + Vector3.UP * STAND_HEIGHT)
			arrow.visible = true
		var left := 1.0 - clampf(age / FALL_TIME, 0.0, 1.0)
		arrow.position = (arrow.get_meta(&"at") as Vector3) - LEAN * FALL_HEIGHT * left
