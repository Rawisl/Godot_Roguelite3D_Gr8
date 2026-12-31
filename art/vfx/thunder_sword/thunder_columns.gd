class_name ThunderColumns
extends SwordFxPart
## The columns of lightning the lightning sword's dragon calls down (ThunderBolts). Of each a white beam strikes and
## breaks up into strands, its foot opens into pointed rays, a wave of crooked lines runs out over the ground as far as
## it hurts, and a black cracked mark stays for a moment. All the beams are one MultiMesh and all that lies on the
## ground another, so ten columns cost no more draw calls than one.
## "Reduce flashing" makes them dim ones that hold still and leaves out the sparks.

## The most that show at once; one more takes the place of the oldest.
const MOST := 10
## Seconds one takes down to the ground (see thunder_sword_column.gdshader): its foot opens then.
const FALL_TIME := 0.03
## `life` of its shader, where the material says nothing else.
const BEAM_LIFE := 0.42

@export var height := 10.0
@export var half_width := 0.95
## Seconds until the mark on the ground is gone.
@export var life := 1.7
## Half the size of the mark's quad.
@export var mark_quad := 1.4
## How bright it is with "Reduce flashing" on.
@export var calm_brightness := 0.5
## How many strikes throw sparks at once: each costs a draw call.
@export_range(1, 4) var spark_sets := 4

var _built_for := -1.0
## Seconds a beam shows, of its material: far shorter than the mark on the ground, and none is drawn once all are gone.
var _beam_life := 0.0
var _there: Array[Column] = []

@onready var _beam := $Beam as MultiMeshInstance3D
@onready var _ground := $Ground as MultiMeshInstance3D
## The sparks of one strike each, the longest unused first.
@onready var _bits: Array[GPUParticles3D] = [$Bits1, $Bits2, $Bits3, $Bits4]


class Column:
	var at := Vector3.ZERO
	var age := 0.0
	var own := 0.0


func _ready() -> void:
	super()
	top_level = true
	global_transform = Transform3D.IDENTITY
	_bits.resize(spark_sets)
	var row := MeshRows.new()
	row.quad([Vector3(-half_width, 0, 0), Vector3(half_width, 0, 0), Vector3(-half_width, height, 0), Vector3(half_width, height, 0)],
			[Vector2(-1, 0), Vector2(1, 0), Vector2(-1, height), Vector2(1, height)], Vector2.ZERO)
	_beam.multimesh = _many(row.done())
	_ground.multimesh = _many(null)
	ShaderParams.set_param(_beam, &"half_width", half_width)
	ShaderParams.set_param(_beam, &"height", height)
	ShaderParams.set_param(_ground, &"mark_size", mark_quad * 0.77)
	ShaderParams.set_param(_ground, &"scorch_time", life - FALL_TIME)
	var shown: Variant = (_beam.material_override as ShaderMaterial).get_shader_parameter(&"life")
	_beam_life = float(shown) if shown != null else BEAM_LIFE
	hide()


static func _many(mesh: Mesh) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = MOST
	many.visible_instance_count = 0
	return many


## How many show now.
func count() -> int:
	return _there.size()


## Strikes a place on the ground; the wave runs out radius metres.
func strike(at: Vector3, radius: float) -> void:
	if radius != _built_for:
		_built_for = radius
		_ground.multimesh.mesh = ThunderStrike.ground_pieces(radius, mark_quad, FALL_TIME)
		ShaderParams.set_param(_ground, &"wave_size", radius)
	if _there.size() >= MOST:
		_there.pop_front()
	var column := Column.new()
	column.at = at
	column.own = randf()
	_there.append(column)
	var calm: bool = GameState.get_setting(&"reduce_flash", false) == true
	for part: MultiMeshInstance3D in [_beam, _ground]:
		ShaderParams.set_param(part, &"brightness", calm_brightness if calm else 1.05)
		ShaderParams.set_param(part, &"jumps", 0.0 if calm else 22.0)
	show()
	if not calm:
		var next: GPUParticles3D = _bits.pop_front()
		_bits.append(next)
		next.global_position = at
		_burst(next)
	_show_them()


func _process(delta: float) -> void:
	if _there.is_empty():
		return
	super(delta)
	for column in _there:
		column.age += delta
	_there = _there.filter(func(column: Column) -> bool: return column.age < life)
	if _there.is_empty():
		hide()
	_show_them()


func _show_them() -> void:
	for part: MultiMeshInstance3D in [_beam, _ground]:
		for i in _there.size():
			var column := _there[i]
			part.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, column.at))
			part.multimesh.set_instance_custom_data(i, Color(column.age, column.own, 0.0, 0.0))
		part.multimesh.visible_instance_count = _there.size()
	_beam.visible = not _there.is_empty() and _there.back().age < _beam_life
