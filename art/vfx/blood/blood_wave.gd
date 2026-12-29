class_name BloodWave
extends BloodPicture
## A ring of blood that runs out from a point. The kinds are told apart by more than their size: THIN is quick and low,
## THORN has teeth, SIGNS carries the writing of the rite, MIST is only what is left in the air, SURGE stands up from the
## ground as a wall. With inward it runs from the rim to the middle.

enum Kind { THIN, THORN, SIGNS, MIST, SURGE }

const LOOKS: Dictionary[Kind, Material] = {
	Kind.THIN: preload("res://art/materials/blood_wave_thin.tres"),
	Kind.THORN: preload("res://art/materials/blood_wave_thorn.tres"),
	Kind.SIGNS: preload("res://art/materials/blood_wave_signs.tres"),
	Kind.MIST: preload("res://art/materials/blood_wave_mist.tres"),
	Kind.SURGE: preload("res://art/materials/blood_surge.tres"),
}

var _kind := Kind.THIN
var _metres := 1.0
var _wait := 0.0
var _inward := false
var _tall := 0.7


## Runs out to metres in time, wait game seconds from now.
static func run(parent: Node, at: Vector3, kind: Kind, metres: float, time: float, look: DemonFxLook, wait: float = 0.0,
		inward: bool = false, tall: float = 0.7) -> BloodWave:
	CoopMode.echo(&"blood_wave", &"run", [parent, at, kind, metres, time, look, wait, inward, tall])
	var wave := BloodWave.new()
	wave.name = "BloodWave"
	wave._kind = kind
	wave._metres = metres
	wave._wait = wait
	wave._inward = inward
	wave._tall = tall
	wave.seconds = wait + time
	wave.mesh = AbyssShapes.shock() if kind == Kind.SURGE else ground_mesh(metres * 1.08)
	wave.material_override = LOOKS[kind]
	wave.begin(parent, Vector3(at.x, maxf(at.y, 0.0) + (0.02 if kind == Kind.SURGE else 0.07 + 0.008 * kind), at.z), look)
	wave.put(&"seed", randf() * 9.0)
	return wave


func show_at(_share: float) -> void:
	visible = age >= _wait
	if not visible:
		return
	var share := clampf((age - _wait) / maxf(seconds - _wait, 0.01), 0.0, 1.0)
	var out := 1.0 - pow(1.0 - share, 2.0)
	if _inward:
		out = 1.0 - share * share
	var left := 1.0 - smoothstep(0.6, 1.0, share) if not _inward else smoothstep(0.0, 0.2, share)
	put(&"left", left)
	if _kind == Kind.SURGE:
		scale = Vector3(maxf(out, 0.05) * _metres, _tall * sin(PI * clampf(share * 0.9 + 0.1, 0.0, 1.0)), maxf(out, 0.05) * _metres)
	else:
		put(&"front", maxf(out, 0.01) / 1.08)
