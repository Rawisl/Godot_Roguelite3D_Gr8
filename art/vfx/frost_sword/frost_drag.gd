class_name FrostDrag
extends SwordFxPart
## What the ice greatsword leaves on the ground while its tip is dragged along (FoxSwordCarry): a furrow whose edges
## freeze over and thaw again, chips of ice that are thrown up and cold mist that stays behind.

## Metres between two places of the furrow, half its width, and seconds until a place of it is gone.
@export var step := 0.12
@export var half_width := 0.17
@export var life := 1.5
## Metres a second the tip has to move for anything to come off it.
@export var least_speed := 1.2
## Share of the tip's speed the chips keep.
@export var chip_push := 0.45

const GROUND_LIFT := 0.035
## Metres the tip moves in one frame that are a placement, not a move.
const PLACED_FROM := 2.0


## A place the tip came by; the first one of a furrow is not joined to the one before.
class Place:
	var at: Vector3
	var side: Vector3
	var along: float
	var born: float
	var first: bool


var _places: Array[Place] = []
var _along := 0.0
var _last_tip := Vector3.INF
var _speed := Vector3.ZERO
var _down := false
var _band := ImmediateMesh.new()

@onready var _fx := get_parent() as SwordFx
@onready var _furrow := $Furrow as MeshInstance3D
@onready var _chips := $Chips as GPUParticles3D
@onready var _mist := $Mist as GPUParticles3D


func _ready() -> void:
	super()
	process_priority = 11
	top_level = true
	global_transform = Transform3D.IDENTITY
	_furrow.mesh = _band
	ShaderParams.set_param(_furrow, &"life", life)


func is_dragging() -> bool:
	return _down


func _process(delta: float) -> void:
	super(delta)
	if delta <= 0.0:
		return
	_follow(delta)
	while not _places.is_empty() and clock - _places[0].born > life:
		_places.pop_front()
	_draw_furrow()


func _follow(delta: float) -> void:
	var blade := _fx.blade
	var held := is_instance_valid(blade) and _fx.carry != null and _fx.carry.is_dragging()
	var tip := blade.tip() if held else Vector3.INF
	if held:
		tip.y = blade.floor_y
	if held and _last_tip.is_finite() and tip.distance_to(_last_tip) < PLACED_FROM:
		_speed = _speed.lerp((tip - _last_tip) / delta, 1.0 - exp(-18.0 * delta))
	else:
		_speed = Vector3.ZERO
	var was_down := _down
	_down = held and _speed.length() > least_speed
	_last_tip = tip
	if _chips.emitting != _down:
		_thin_out()
	for emitter: GPUParticles3D in [_chips, _mist]:
		emitter.emitting = _down and ParticleBudget.has_room(get_tree(), 0, true)
	if not _down:
		return
	for emitter: GPUParticles3D in [_chips, _mist]:
		_set_motion(emitter, &"from_point", tip + Vector3.UP * 0.05)
		_set_motion(emitter, &"to_point", tip + Vector3.UP * 0.05 - _speed.normalized() * 0.3)
	_set_motion(_chips, &"push", _speed * chip_push)
	_set_motion(_mist, &"push", _speed * 0.12)
	var from := _places[-1].at if was_down and not _places.is_empty() else Vector3.INF
	if from.is_finite() and from.distance_to(tip) < step:
		return
	var place := Place.new()
	place.at = tip + Vector3.UP * GROUND_LIFT
	place.first = not from.is_finite()
	place.side = Vector3.UP.cross(_speed).normalized()
	_along += 0.0 if place.first else from.distance_to(place.at)
	place.along = _along
	place.born = clock
	_places.append(place)


func _draw_furrow() -> void:
	_band.clear_surfaces()
	var i := 0
	while i < _places.size():
		var end := i + 1
		while end < _places.size() and not _places[end].first:
			end += 1
		if end - i >= 2:
			_band.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for k in range(i, end):
				# It starts and ends in a point.
				var wide := clampf(float(mini(k - i, end - 1 - k)) / 2.0, 0.0, 1.0) * 0.8 + 0.2
				for side: float in [-1.0, 1.0]:
					_band.surface_set_uv(Vector2(_places[k].along, side))
					_band.surface_set_uv2(Vector2(_places[k].born, 0.0))
					_band.surface_add_vertex(_places[k].at + _places[k].side * side * half_width * wide)
			_band.surface_end()
		i = end
