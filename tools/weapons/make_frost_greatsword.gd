extends "res://tools/weapons/weapon_maker.gd"
## Builds the ice greatsword (Hàn Sương Trọng Kiếm): a very broad blade with a core of dark steel plates linked like a chain,
## an ice gem on each, plates of ice for edges with a notch at every link, a short point with a rune under it, a
## slab of a guard with a stripe of ice and a round pommel.
## Run: godot --headless --path . -s res://tools/weapons/make_frost_greatsword.gd

const OUTPUT := "res://contents/assets/weapons/frost_greatsword.res"
const MATERIALS: Dictionary[StringName, String] = {
	&"ice": "res://art/materials/frost_sword_crust.tres",
}
## All but the ice is one surface; its material holds these colours side by side.
const MATERIAL := "res://contents/assets/weapons/materials/wpn_frost.tres"
const COLORS: Array[StringName] = [&"steel", &"grip", &"gem"]
## Heights of the plates' middles and of the links between them, and where the blade ends.
const PLATES: Array[float] = [0.66, 1.08, 1.50]
const LINKS: Array[float] = [0.87, 1.29, 1.71]
const POINT := 2.32
const SHOULDER := 1.96
## Half the width of the blade at a plate, and of its steel core at a plate and at a link.
const WIDE := 0.27
const CORE := 0.155
const CORE_LINK := 0.105
const THICK := 0.075


func _build() -> int:
	for i in PLATES.size():
		_steel_plate(PLATES[i])
		_edges(PLATES[i], 0.44 if i == 0 else LINKS[i - 1] + 0.075, LINKS[i] - 0.075)
		_link(LINKS[i])
	_point()
	_guard()
	_grip()
	return _save(OUTPUT, MATERIALS, COLORS, MATERIAL)


## An octagon of steel with a square gem standing out of both its faces.
func _steel_plate(y: float) -> void:
	var cut := 0.075
	_slab(&"steel", [Vector2(-CORE + cut, y - 0.165), Vector2(CORE - cut, y - 0.165), Vector2(CORE, y - 0.165 + cut), Vector2(CORE, y + 0.165 - cut),
			Vector2(CORE - cut, y + 0.165), Vector2(-CORE + cut, y + 0.165), Vector2(-CORE, y + 0.165 - cut), Vector2(-CORE, y - 0.165 + cut)],
			_flat(THICK), 0.5, 0.028)
	_slab(&"gem", _square(Vector2(0, y), 0.05), _flat(THICK + 0.03), 0.8, 0.018)


func _link(y: float) -> void:
	_slab(&"steel", [Vector2(-CORE_LINK, y - 0.075), Vector2(CORE_LINK, y - 0.075), Vector2(CORE_LINK, y + 0.075), Vector2(-CORE_LINK, y + 0.075)],
			_flat(THICK * 0.72), 0.35, 0.02)
	for turn: float in [1.0, -1.0]:
		var shape := PackedVector2Array([Vector2(CORE_LINK - 0.01, y - 0.085), Vector2(0.205, y - 0.085), Vector2(0.205, y + 0.085), Vector2(CORE_LINK - 0.01, y + 0.085)])
		_slab(&"ice", shape if turn > 0.0 else _mirrored(shape), _edge(CORE_LINK, 0.205, 0.045), 0.16, 0.012, 0.05)


## The ice beside a plate, on both edges: broad, with its corners cut off at the notches.
func _edges(y: float, from: float, to: float) -> void:
	var inner := CORE - 0.02
	for turn: float in [1.0, -1.0]:
		var shape := PackedVector2Array([Vector2(inner, from), Vector2(WIDE - 0.035, from), Vector2(WIDE, from + 0.035), Vector2(WIDE, to - 0.035),
				Vector2(WIDE - 0.035, to), Vector2(inner, to)])
		_slab(&"ice", shape if turn > 0.0 else _mirrored(shape), _edge(inner, WIDE, 0.062), 0.62 + (y - 1.0) * 0.1, 0.014, 0.12)


## Half the thickness of the ice at a place: full by the core, sharp at the edge.
static func _edge(inner: float, outer: float, thick: float) -> Callable:
	return func(point: Vector2) -> float: return lerpf(thick, 0.012, clampf((absf(point.x) - inner) / (outer - inner), 0.0, 1.0))


func _point() -> void:
	var foot := LINKS[-1] + 0.075
	# Steel under the rune, which stands out of it: a bar, a cross piece and a head like an arrow's.
	_slab(&"steel", [Vector2(-CORE + 0.05, foot), Vector2(CORE - 0.05, foot), Vector2(CORE, foot + 0.05), Vector2(CORE, foot + 0.17), Vector2(0, foot + 0.34),
			Vector2(-CORE, foot + 0.17), Vector2(-CORE, foot + 0.05)], _flat(THICK), 0.5, 0.025)
	var high := _flat(THICK + 0.022)
	_slab(&"gem", [Vector2(-0.02, foot + 0.03), Vector2(0.02, foot + 0.03), Vector2(0.02, foot + 0.15), Vector2(-0.02, foot + 0.15)], high, 0.8, 0.008)
	_slab(&"gem", [Vector2(-0.075, foot + 0.12), Vector2(0.075, foot + 0.12), Vector2(0.075, foot + 0.165), Vector2(-0.075, foot + 0.165)], high, 0.8, 0.008)
	_slab(&"gem", [Vector2(-0.045, foot + 0.165), Vector2(0.045, foot + 0.165), Vector2(0, foot + 0.235)], high, 0.8, 0.008)
	# The ice round it, up to the point: an edge and a slant on each side.
	for turn: float in [1.0, -1.0]:
		var side := PackedVector2Array([Vector2(CORE - 0.02, foot + 0.01), Vector2(WIDE - 0.035, foot + 0.01), Vector2(WIDE, foot + 0.045), Vector2(WIDE, SHOULDER), Vector2(CORE - 0.02, SHOULDER)])
		var slant := PackedVector2Array([Vector2(CORE - 0.02, SHOULDER - 0.01), Vector2(WIDE, SHOULDER), Vector2(0, POINT), Vector2(0, SHOULDER + 0.15)])
		_slab(&"ice", side if turn > 0.0 else _mirrored(side), _edge(CORE - 0.02, WIDE, 0.062), 0.62, 0.014, 0.1)
		var sharp := func(at: Vector2) -> float: return lerpf(0.012, 0.062, clampf((POINT - at.y - absf(at.x) * (POINT - SHOULDER) / WIDE) / 0.2, 0.0, 1.0))
		_slab(&"ice", slant if turn > 0.0 else _mirrored(slant), sharp, 0.78, 0.0, 0.08)


func _guard() -> void:
	_slab(&"steel", [Vector2(-0.30, 0.25), Vector2(0.30, 0.25), Vector2(0.36, 0.30), Vector2(0.36, 0.40), Vector2(0.31, 0.45), Vector2(0.06, 0.45), Vector2(0, 0.48),
			Vector2(-0.06, 0.45), Vector2(-0.31, 0.45), Vector2(-0.36, 0.40), Vector2(-0.36, 0.30)], _flat(0.13), 0.5, 0.025)
	_slab(&"gem", [Vector2(-0.368, 0.325), Vector2(0.368, 0.325), Vector2(0.368, 0.372), Vector2(-0.368, 0.372)], _flat(0.137), 0.7)


func _grip() -> void:
	_rod(&"grip", [Vector2(-0.42, 0.05), Vector2(0.26, 0.055)])
	for y: float in [-0.30, -0.15, 0.0, 0.15]:
		_rod(&"steel", [Vector2(y - 0.018, 0.062), Vector2(y + 0.018, 0.062)])
	_rod(&"steel", [Vector2(-0.67, 0.06), Vector2(-0.63, 0.10), Vector2(-0.55, 0.125), Vector2(-0.47, 0.10), Vector2(-0.43, 0.065)])
	_rod(&"gem", [Vector2(-0.565, 0.13), Vector2(-0.535, 0.13)])


static func _square(at: Vector2, half: float) -> PackedVector2Array:
	return [at + Vector2(-half, -half), at + Vector2(half, -half), at + Vector2(half, half), at + Vector2(-half, half)]
