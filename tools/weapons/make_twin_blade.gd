extends "res://tools/weapons/weapon_maker.gd"
## Builds one blade of the twin blades (Song Đao Phong Ba); both hands hold the same one. Short and broad: a pale
## steel blade in a dark rim, narrow at the guard, widest near its slanted point, with a violet cutting edge and a
## groove down the middle, a small dark guard and a reddish brown grip with a round pommel.
## Run: godot --headless --path . -s res://tools/weapons/make_twin_blade.gd

const OUTPUT := "res://contents/assets/weapons/twin_blade.res"
const MATERIALS: Dictionary[StringName, String] = {
	&"steel": "res://contents/assets/weapons/materials/wpn_twin_steel.tres",
	&"edge": "res://contents/assets/weapons/materials/wpn_twin_edge.tres",
	&"dark": "res://contents/assets/weapons/materials/wpn_twin_dark.tres",
	&"grip": "res://contents/assets/weapons/materials/wpn_twin_grip.tres",
}
## The back of the blade (x below 0) and its cutting edge at heights along it, then the point.
const HEIGHTS: Array[float] = [0.20, 0.42, 0.68, 0.94, 1.14]
const BACK: Array[float] = [-0.085, -0.095, -0.105, -0.112, -0.105]
const CUT: Array[float] = [0.095, 0.105, 0.135, 0.175, 0.185]
const POINT := Vector2(-0.075, 1.46)
const RIM := 0.026
const EDGE := 0.052
const THICK := 0.034


func _build() -> int:
	for i in HEIGHTS.size() - 1:
		_length(i, i + 1)
	_tip()
	_guard()
	_grip()
	return _save(OUTPUT, MATERIALS)


## A piece of the blade between two heights: the dark rim along the back, the steel and the violet edge.
func _length(low: int, high: int) -> void:
	var a := HEIGHTS[low]
	var b := HEIGHTS[high]
	_slab(&"dark", [Vector2(BACK[low] - RIM, a), Vector2(BACK[low] + 0.012, a), Vector2(BACK[high] + 0.012, b), Vector2(BACK[high] - RIM, b)],
			_flat(THICK * 1.15), 0.4)
	_slab(&"steel", [Vector2(BACK[low], a), Vector2(CUT[low] - EDGE, a), Vector2(CUT[high] - EDGE, b), Vector2(BACK[high], b)],
			_flat(THICK), 0.5)
	_slab(&"edge", [Vector2(CUT[low] - EDGE - 0.004, a), Vector2(CUT[low], a), Vector2(CUT[high], b), Vector2(CUT[high] - EDGE - 0.004, b)],
			_sharp(low, high), 0.7)


## Half the thickness of the cutting edge: as the blade at its foot, nothing at its rim.
static func _sharp(low: int, high: int) -> Callable:
	return func(at: Vector2) -> float:
		var rim := lerpf(CUT[low], CUT[high], clampf(inverse_lerp(HEIGHTS[low], HEIGHTS[high], at.y), 0.0, 1.0))
		return lerpf(0.004, THICK * 0.96, clampf((rim - at.x) / EDGE, 0.0, 1.0))


func _tip() -> void:
	var y := HEIGHTS[-1]
	var thin := func(at: Vector2) -> float: return lerpf(THICK, 0.006, clampf((at.y - y) / (POINT.y - y), 0.0, 1.0))
	_slab(&"dark", [Vector2(BACK[-1] - RIM, y), Vector2(BACK[-1] + 0.012, y), POINT, POINT + Vector2(-0.018, -0.01)], thin, 0.4)
	_slab(&"steel", [Vector2(BACK[-1], y), Vector2(CUT[-1] - EDGE, y), POINT], thin, 0.5)
	_slab(&"edge", [Vector2(CUT[-1] - EDGE - 0.004, y), Vector2(CUT[-1], y), POINT + Vector2(0.008, 0.012), POINT + Vector2(-0.006, -0.03)],
			func(at: Vector2) -> float: return 0.004 if at.x > CUT[-1] - 0.001 or at.y > POINT.y - 0.05 else THICK * 0.9, 0.75)


func _guard() -> void:
	_slab(&"dark", [Vector2(-0.17, 0.13), Vector2(0.17, 0.13), Vector2(0.20, 0.17), Vector2(0.17, 0.215), Vector2(-0.17, 0.215), Vector2(-0.20, 0.17)],
			_flat(0.07), 0.5, 0.018)
	_slab(&"edge", [Vector2(-0.035, 0.172), Vector2(0, 0.135), Vector2(0.035, 0.172), Vector2(0, 0.21)], _flat(0.082), 0.8, 0.01)


func _grip() -> void:
	_rod(&"grip", [Vector2(-0.26, 0.046), Vector2(-0.06, 0.055), Vector2(0.14, 0.046)])
	for y: float in [-0.17, -0.06, 0.05]:
		_rod(&"dark", [Vector2(y - 0.012, 0.058), Vector2(y + 0.012, 0.058)])
	_rod(&"dark", [Vector2(-0.36, 0.03), Vector2(-0.33, 0.062), Vector2(-0.29, 0.066), Vector2(-0.255, 0.05)])
