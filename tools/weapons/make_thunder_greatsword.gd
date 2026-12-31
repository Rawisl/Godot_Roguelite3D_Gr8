extends "res://tools/weapons/weapon_maker.gd"
## Builds the lightning greatsword, what Lôi Kiếm turns into after its last blow: as broad and long as the ice greatsword,
## a core of dark steel with a bolt of lightning let into both its faces, edges of violet steel in teeth like the barbs of a
## bolt, a forked point, horns for a guard and a gem in the pommel.
## Run: godot --headless --path . -s res://tools/weapons/make_thunder_greatsword.gd

const OUTPUT := "res://contents/assets/weapons/thunder_greatsword.res"
## All of it is one surface; its material holds these colours side by side.
const MATERIAL := "res://contents/assets/weapons/materials/wpn_thunder.tres"
const COLORS: Array[StringName] = [&"steel", &"grip", &"edge", &"bolt"]
## Heights where the teeth of the edge begin, the last where the point does, and where the blade ends.
const TEETH: Array[float] = [0.46, 0.78, 1.1, 1.42, 1.76]
const POINT := 2.34
## Half the width of the steel core, of the edge at the foot of a tooth and at its barb.
const CORE := 0.13
const FOOT := 0.21
const BARB := 0.3
const THICK := 0.07
## The corners of the bolt on the faces, and half its width.
const BOLT: Array[Vector2] = [Vector2(-0.05, 0.5), Vector2(0.055, 0.8), Vector2(-0.045, 0.9), Vector2(0.06, 1.22), Vector2(-0.045, 1.32),
		Vector2(0.05, 1.64), Vector2(-0.04, 1.74), Vector2(0.0, 2.06)]
const BOLT_HALF := 0.024


func _build() -> int:
	_slab(&"steel", [Vector2(-CORE, 0.42), Vector2(CORE, 0.42), Vector2(CORE, 1.8), Vector2(0.0, 2.12), Vector2(-CORE, 1.8)], _flat(THICK), 0.5, 0.03)
	for i in BOLT.size() - 1:
		_stroke(BOLT[i], BOLT[i + 1], BOLT_HALF * (1.0 if i < BOLT.size() - 2 else 0.7))
	for i in TEETH.size() - 1:
		for turn: float in [1.0, -1.0]:
			# The barbs of the two edges do not stand level.
			_tooth(TEETH[i] + (0.0 if turn > 0.0 else -0.06), TEETH[i + 1] + (0.0 if turn > 0.0 else -0.06), turn)
	_point()
	_guard()
	_grip()
	return _save(OUTPUT, {}, COLORS, MATERIAL)


## One stretch of the bolt, standing out of both faces.
func _stroke(from: Vector2, to: Vector2, half: float) -> void:
	var side := (to - from).normalized().orthogonal() * half
	var along := (to - from).normalized() * half
	_slab(&"bolt", [from - along - side, to + along - side, to + along + side, from - along + side], _flat(THICK + 0.022), 0.8, 0.006)


## A tooth of an edge: it widens upward to a barb and is cut in under it.
func _tooth(from: float, to: float, turn: float) -> void:
	var inner := CORE - 0.02
	var shape := PackedVector2Array([Vector2(inner, from), Vector2(FOOT, from + 0.02), Vector2(BARB, to - 0.03), Vector2(BARB - 0.02, to), Vector2(inner, to - 0.05)])
	_slab(&"edge", shape if turn > 0.0 else _mirrored(shape), _sharp(inner, BARB), 0.6, 0.012)


## Half the thickness of an edge at a place: full by the core, sharp outside.
static func _sharp(inner: float, outer: float) -> Callable:
	return func(point: Vector2) -> float: return lerpf(0.058, 0.01, clampf((absf(point.x) - inner) / (outer - inner), 0.0, 1.0))


## Two prongs, one longer than the other.
func _point() -> void:
	var foot := TEETH[-1]
	var long := PackedVector2Array([Vector2(CORE - 0.02, foot - 0.02), Vector2(FOOT + 0.02, foot), Vector2(0.17, foot + 0.3), Vector2(0.0, POINT), Vector2(-0.02, foot + 0.3)])
	var short := PackedVector2Array([Vector2(-CORE + 0.02, foot - 0.08), Vector2(-FOOT - 0.02, foot - 0.06), Vector2(-0.17, foot + 0.38), Vector2(-0.05, foot + 0.24)])
	_slab(&"edge", long, _flat(0.05), 0.7, 0.03)
	_slab(&"edge", short, _flat(0.05), 0.7, 0.025)


func _guard() -> void:
	_slab(&"steel", [Vector2(-0.16, 0.24), Vector2(0.16, 0.24), Vector2(0.2, 0.36), Vector2(0.0, 0.5), Vector2(-0.2, 0.36)], _flat(0.12), 0.5, 0.025)
	for turn: float in [1.0, -1.0]:
		var horn := PackedVector2Array([Vector2(0.13, 0.25), Vector2(0.34, 0.3), Vector2(0.42, 0.52), Vector2(0.32, 0.4), Vector2(0.15, 0.38)])
		_slab(&"steel", horn if turn > 0.0 else _mirrored(horn), _flat(0.075), 0.5, 0.018)
	_slab(&"bolt", [Vector2(0.0, 0.28), Vector2(0.055, 0.35), Vector2(0.0, 0.43), Vector2(-0.055, 0.35)], _flat(0.14), 0.8, 0.014)


func _grip() -> void:
	_rod(&"grip", [Vector2(-0.42, 0.05), Vector2(0.26, 0.055)])
	for y: float in [-0.30, -0.15, 0.0, 0.15]:
		_rod(&"steel", [Vector2(y - 0.018, 0.062), Vector2(y + 0.018, 0.062)])
	_rod(&"steel", [Vector2(-0.66, 0.045), Vector2(-0.6, 0.1), Vector2(-0.48, 0.1), Vector2(-0.42, 0.062)], 6)
	_rod(&"bolt", [Vector2(-0.57, 0.108), Vector2(-0.51, 0.108)], 6)
