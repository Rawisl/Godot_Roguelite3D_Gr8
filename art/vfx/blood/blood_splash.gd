class_name BloodSplash
extends BloodPicture
## Blood thrown up by a blow: a sheet that tears into strings and drops, drawn frame by frame and turned to the camera. Each
## one is mirrored and turned a little, so that no two in a row are seen to be the same.

const BURST := preload("res://art/materials/blood_splash_burst.tres")
const CROWN := preload("res://art/materials/blood_splash_crown.tres")
const FRAMES := 16.0
const TIME := 0.55
## The frames before this one are only a lump: seen for a moment they look like a ball.
const FIRST := 2.6

var _wait := 0.0

static var _square: QuadMesh


## Thrown out to all sides of a point in the air. metres is how far it reaches.
static func burst(parent: Node, at: Vector3, metres: float, look: DemonFxLook, time: float = TIME) -> BloodSplash:
	CoopMode.echo(&"blood_splash", &"burst", [parent, at, metres, look, time])
	return _throw(parent, at, metres * 2.0, look, time, BURST, randf() * TAU, 0.0)


## Thrown up from the ground, that many metres high.
static func crown(parent: Node, at: Vector3, metres: float, look: DemonFxLook, time: float = TIME) -> BloodSplash:
	CoopMode.echo(&"blood_splash", &"crown", [parent, at, metres, look, time])
	return _throw(parent, at, metres * 1.25, look, time, CROWN, randf_range(-0.22, 0.22), 1.0)


static func _throw(parent: Node, at: Vector3, size: float, look: DemonFxLook, time: float, material: Material, roll: float, stands: float) -> BloodSplash:
	if _square == null:
		_square = QuadMesh.new()
	var splash := BloodSplash.new()
	splash.name = "Splash"
	splash.mesh = _square
	splash.material_override = material
	# No two of a row set off in the same instant.
	splash._wait = randf() * time * 0.14
	splash.seconds = maxf(time, 0.05) + splash._wait
	splash.extra_cull_margin = size
	splash.scale = Vector3.ONE * size
	splash.begin(parent, at, look)
	splash.put(&"roll", roll)
	splash.put(&"stands", stands)
	splash.put(&"mirror", 1.0 if randf() < 0.5 else -1.0)
	splash.put(&"seed", randf())
	splash.put(&"detail", clampf(size * 0.32, 0.8, 3.0))
	return splash


## Quick at first, then it hangs and falls.
func show_at(_share: float) -> void:
	visible = age >= _wait
	put(&"frame", lerpf(FIRST, FRAMES, ease(clampf((age - _wait) / maxf(seconds - _wait, 0.01), 0.0, 1.0), 0.72)))
