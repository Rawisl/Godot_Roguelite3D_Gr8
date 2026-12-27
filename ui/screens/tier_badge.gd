class_name TierBadge
extends Control
## Rarity tier of a reward card, beside its icon: a dark rhombus with a faint white sheen, edged and
## lettered in a gradient of the tier colour (art/materials/tier_letter.tres). The letter is as large
## as the rhombus allows while it stays inside the edge, leans to the right and has a soft white shine
## behind it. A halo of the tier colour glows round the rhombus, wider and brighter for a higher tier,
## and on the high tiers a light streak sweeps across it every few seconds (still with Reduced motion).
## The rhombus is as wide as it is tall: the control's size.

const LETTERS: Array[String] = ["C", "B", "A", "S"]
const GRADIENT: ShaderMaterial = preload("res://art/materials/tier_letter.tres")
const SQRT2 := sqrt(2.0)

## Inside of the rhombus, and the white sheen over it: strongest at the top, gone at the bottom.
@export var face_color := Color("1c1f26")
@export var face_sheen := Color(1, 1, 1, 0.16)
## Edge width as a share of the rhombus' width.
@export var edge_ratio := 0.07
## Upper bound of the letter's capitals as a share of the rhombus' height; the fit inside the edge
## usually decides first.
@export var letter_ratio := 0.6
## Room kept between the letter (with its shine) and the edge, as a share of the half width.
@export var letter_margin := 0.02
## How far the letter leans right: sideways shift per pixel of height.
@export var lean := 0.32
## The gradient of the edge and the letter: the tier colour lifted toward white at the top, darkened
## at the bottom.
@export var top_light := 0.45
@export var bottom_dark := 0.4
## White shine behind the letter: colour and how far it spreads, as a share of the letter height.
@export var shine_color := Color(1, 1, 1, 0.5)
@export var shine_spread := 0.05
## Halo of the tier colour round the rhombus, by tier C, B, A, S: how far it reaches past the edge
## (share of the width) and its strength next to the edge.
@export var glow_reach: Array[float] = [0.05, 0.12, 0.2, 0.28]
@export var glow_alpha: Array[float] = [0.15, 0.3, 0.45, 0.6]
@export var glow_layers := 8
## Light streak across the rhombus from this tier up (2 = A): seconds between two streaks, seconds a
## streak takes to cross, its width (share of the rhombus' width), slant and colour.
@export var sweep_from_tier := 2
@export var sweep_period := 2.5
@export var sweep_time := 0.6
@export var sweep_width := 0.28
@export var sweep_slant := 0.5
@export var sweep_color := Color(1, 1, 1, 0.5)

var tier := 0
var font: Font
var _edge := Control.new()
var _shine := Control.new()
var _letter := Control.new()
var _sweep := Control.new()
var _reduced_motion := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reduced_motion = GameState.get_setting(&"reduced_motion", false) == true
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduced_motion":
			_reduced_motion = value == true
			_sweep.queue_redraw())
	_edge.name = "Edge"
	_shine.name = "Shine"
	_letter.name = "Letter"
	_sweep.name = "Sweep"
	for part: Control in [_edge, _shine, _letter, _sweep]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(part)
	_edge.material = GRADIENT.duplicate()
	_letter.material = GRADIENT.duplicate()
	_edge.draw.connect(_draw_edge)
	_shine.draw.connect(_draw_shine)
	_letter.draw.connect(_draw_letter)
	_sweep.draw.connect(_draw_sweep)
	resized.connect(_redraw)

func _process(_delta: float) -> void:
	if sweeping():
		_sweep.queue_redraw()

## True while this tier's streak runs: a high tier, shown, and Reduced motion off.
func sweeping() -> bool:
	return tier >= sweep_from_tier and not _reduced_motion and is_visible_in_tree()

## Reach (share of the width) and strength of this tier's halo.
func glow() -> Vector2:
	var t := clampi(tier, 0, mini(glow_reach.size(), glow_alpha.size()) - 1)
	return Vector2(glow_reach[t], glow_alpha[t])

func show_tier(value: int, letter_font: Font) -> void:
	tier = clampi(value, 0, LETTERS.size() - 1)
	font = letter_font
	_redraw()

func letter() -> String:
	return LETTERS[tier]

func top_color() -> Color:
	return TierRing.color(tier).lerp(Color.WHITE, top_light)

func bottom_color() -> Color:
	return TierRing.color(tier).darkened(bottom_dark)

## The largest letter whose leaning box and shine fit inside the edge: font size, width, capital
## height and baseline, centred in the rhombus.
func layout() -> Dictionary:
	if font == null or size.x <= 0.0:
		return {}
	var probe := 100
	var cap_per_size := font.get_ascent(probe) * 0.72 / probe  # capitals are about 72% of the ascent
	var aspect := font.get_string_size(letter(), HORIZONTAL_ALIGNMENT_LEFT, -1, probe).x / (cap_per_size * probe)
	var half := size.x * 0.5
	var room := half - size.x * edge_ratio * sqrt(2.0) - half * letter_margin
	# A box of width aspect * cap, leaning, fits a rhombus when its top right corner does:
	# (aspect / 2 + lean / 2 + spread) * cap + (1 / 2 + spread) * cap <= room.
	var cap := room / (aspect * 0.5 + lean * 0.5 + 0.5 + 2.0 * shine_spread)
	cap = minf(cap, size.y * letter_ratio)
	var font_size := maxi(roundi(cap / cap_per_size), 1)
	cap = font_size * cap_per_size
	var width := font.get_string_size(letter(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline := Vector2(half - width * 0.5, size.y * 0.5 + cap * 0.5)
	return {"font_size": font_size, "width": width, "cap": cap, "baseline": baseline}

func _redraw() -> void:
	for part: Control in [_edge, _letter]:
		var mat := part.material as ShaderMaterial
		mat.set_shader_parameter(&"top_color", top_color())
		mat.set_shader_parameter(&"bottom_color", bottom_color())
	(_edge.material as ShaderMaterial).set_shader_parameter(&"top_y", 0.0)
	(_edge.material as ShaderMaterial).set_shader_parameter(&"bottom_y", size.y)
	var lay := layout()
	if not lay.is_empty():
		(_letter.material as ShaderMaterial).set_shader_parameter(&"top_y", lay["baseline"].y - lay["cap"])
		(_letter.material as ShaderMaterial).set_shader_parameter(&"bottom_y", lay["baseline"].y)
	queue_redraw()
	for part: Control in [_edge, _shine, _letter, _sweep]:
		part.queue_redraw()

## The rhombus' corners, moved in by inset (out for a negative one).
func _corners(inset: float) -> PackedVector2Array:
	var w := size.x
	var h := size.y
	return PackedVector2Array([Vector2(w * 0.5, inset), Vector2(w - inset, h * 0.5), Vector2(w * 0.5, h - inset),
			Vector2(inset, h * 0.5)])

## The halo, then the dark face with its sheen: the top corner takes the full sheen, the side corners
## half, the bottom none.
func _draw() -> void:
	var halo := glow()
	var colour := TierRing.color(tier)
	var layers := maxi(glow_layers, 1)
	# All of it is one draw call.
	var mesh := WoodMesh.new(get_canvas_item())
	for i in layers:
		# Outermost layer first; each one adds a little, so the halo is strongest at the edge.
		var reach := size.x * halo.x * (1.0 - float(i) / layers)
		colour.a = halo.y / layers
		mesh.fill(_corners(-reach), colour)
	mesh.shaded(_corners(0.0), face_color.blend(face_sheen), face_color)
	mesh.flush()

func _draw_edge() -> void:
	var line := size.x * edge_ratio
	var mesh := WoodMesh.new(_edge.get_canvas_item())
	# From the middle of the line to its rim along the axes, as its sides are slanted, and to the end of its soft edge.
	var middle := line * 0.5
	var rim := (line - WoodMesh.FEATHER) * SQRT2 * 0.5
	var soft := (line + WoodMesh.FEATHER) * SQRT2 * 0.5
	var clear := Color(1.0, 1.0, 1.0, 0.0)
	mesh.band(_corners(middle - soft), _corners(middle - rim), clear, Color.WHITE)
	mesh.band(_corners(middle - rim), _corners(middle + rim), Color.WHITE, Color.WHITE)
	mesh.band(_corners(middle + rim), _corners(middle + soft), Color.WHITE, clear)
	mesh.flush()

## Leans the letter right about the centre: the top moves right, the bottom left.
func _lean(part: Control) -> void:
	part.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-lean, 1), Vector2(lean * size.y * 0.5, 0)))

func _draw_shine() -> void:
	var lay := layout()
	if lay.is_empty():
		return
	_lean(_shine)
	var spread: float = lay["cap"] * shine_spread
	for i in 8:
		var offset := Vector2.from_angle(TAU * i / 8.0) * spread
		_shine.draw_string(font, lay["baseline"] + offset, letter(), HORIZONTAL_ALIGNMENT_LEFT, -1, lay["font_size"], shine_color)

## The streak: nested slanted strips, brighter in the middle, cut to the inside of the edge.
func _draw_sweep() -> void:
	if not sweeping():
		return
	var phase := fmod(TimeManager.real_time, sweep_period) / sweep_time
	if phase >= 1.0:
		return
	var colour := sweep_color
	colour.a /= 3.0
	var mesh := WoodMesh.new(_sweep.get_canvas_item())
	for piece in sweep_pieces(phase):
		mesh.fill(piece, colour)
	mesh.flush()

## What shows of the streak at a phase of its way across (0 to 1). As it touches or leaves a corner the cut
## can be a sliver too thin to be made into triangles; drawing one is an error, and nobody would see it.
func sweep_pieces(phase: float) -> Array[PackedVector2Array]:
	var w := size.x
	var h := size.y
	var inside := _corners(w * edge_ratio)
	var centre := lerpf(-w * 0.4, w * 1.4, phase)
	var slant := h * sweep_slant * 0.5
	var pieces: Array[PackedVector2Array] = []
	for share: float in [1.0, 0.6, 0.3]:
		var half := w * sweep_width * 0.5 * share
		var strip := PackedVector2Array([Vector2(centre - half + slant, 0), Vector2(centre + half + slant, 0),
				Vector2(centre + half - slant, h), Vector2(centre - half - slant, h)])
		for piece in Geometry2D.intersect_polygons(strip, inside):
			if not Geometry2D.triangulate_polygon(piece).is_empty():
				pieces.append(piece)
	return pieces

func _draw_letter() -> void:
	var lay := layout()
	if lay.is_empty():
		return
	_lean(_letter)
	_letter.draw_string(font, lay["baseline"], letter(), HORIZONTAL_ALIGNMENT_LEFT, -1, lay["font_size"], Color.WHITE)
