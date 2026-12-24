class_name ThunderGather
extends SwordGlint
## The lightning sword held up to the sky for its last blow: lightning comes down out of the sky from all round and
## runs into its point, one bolt after another, until the blade is brought down.

## Seconds the first bolt waits, between two of them, and a bolt shows.
@export var first_after := 0.0
@export var between := 0.035
@export var bolt_time := 0.13
## Metres above the point the bolts come from, and how far round it.
@export var height := 8.5
@export var spread := 3.4

var _bolts: Array[MeshInstance3D] = []
## Where each bolt comes from, as seen from the point.
var _skies: Array[Vector3] = []


func _ready() -> void:
	super()
	var band := MeshRows.new()
	# The shader lays it from the point to the sky.
	band.quad([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Vector3.ONE], [Vector2(0, -1), Vector2(1, -1), Vector2(0, 1), Vector2(1, 1)], Vector2.ZERO)
	var quad := band.done()
	for node in $Bolts.get_children():
		_bolts.append(node as MeshInstance3D)
		_bolts[-1].mesh = quad
	_skies.resize(_bolts.size())


func play(at: Vector3, rate := 1.0, blade: SwordBlade = null) -> void:
	super(at, rate, blade)
	var turn := randf() * TAU
	for i in _bolts.size():
		var round_ := turn + TAU * i / _bolts.size() + randf_range(-0.4, 0.4)
		_skies[i] = Vector3(cos(round_) * spread, height, sin(round_) * spread) * randf_range(0.8, 1.15)
		ShaderParams.set_param(_bolts[i], &"seed", randf())
	_show_bolts()


func _process(delta: float) -> void:
	super(delta)
	if is_playing():
		_show_bolts()


func _show_bolts() -> void:
	for i in _bolts.size():
		var lived := (_age - first_after - i * between) / bolt_time
		_bolts[i].visible = lived >= 0.0 and lived < 1.0
		# From the sky down to the point, wherever that is by now.
		ShaderParams.set_param(_bolts[i], &"way", _skies[i])
		ShaderParams.set_param(_bolts[i], &"age", clampf(lived, 0.0, 1.0))
