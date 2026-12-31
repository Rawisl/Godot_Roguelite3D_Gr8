class_name TwinTornadoField
extends SwordFxPart
## Draws every whirlwind of the twin blades there is (TwinTornado). Each is a wide funnel of violet ribbons that wind up
## round it, with pale arcs of wind further out, torn rings on the ground and a soft light. Each of those four is one
## MultiMesh for all the whirlwinds together, so five of them cost no more draw calls than one.
## "Reduce flashing" dims the column of light at the end and leaves out the white.

## The most it draws at once: a big one and four small ones, and what is left of those before them.
const MOST := 10
## How many places the loose bits are shared out between: as many as sword_fx_particles.gdshader has room for.
const BIT_PLACES := 8

@export var reduced_power := 0.3

var _all: Array[TwinTornado] = []
var _reduce_flash := false

@onready var _funnel := $Funnel as MultiMeshInstance3D
@onready var _wind := $Wind as MultiMeshInstance3D
@onready var _ground := $Ground as MultiMeshInstance3D
@onready var _glow := $Glow as MultiMeshInstance3D
@onready var _bits := $Bits as GPUParticles3D
@onready var _burst_bits := $LastBits as GPUParticles3D


func _ready() -> void:
	super()
	top_level = true
	global_transform = Transform3D.IDENTITY
	_fill(_funnel, TwinTornadoMesh.funnel())
	_fill(_wind, TwinTornadoMesh.wind())
	_fill(_ground, TwinTornadoMesh.ground())
	_fill(_glow, TwinTornadoMesh.glow())
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	EventBus.settings_changed.connect(_on_settings_changed)
	_show_all()


## A new one that rises at a place on the ground and goes along way, in metres a second.
func raise(at: Vector3, way: Vector3, size := Vector2.ONE) -> TwinTornado:
	var one: TwinTornado = null
	for other in _all:
		if other.is_free():
			one = other
			break
	if one == null:
		# More than it can draw: the oldest gives way.
		one = TwinTornado.new() if _all.size() < MOST else _all.pop_front()
		_all.append(one)
	one.rise(at, way, size)
	_thin_out()
	_bits.emitting = ParticleBudget.has_room(get_tree(), roundi(_bits.amount * _bits.amount_ratio), true)
	_show_all()
	return one


func _process(delta: float) -> void:
	if not visible:
		return
	super(delta)
	advance(delta)


## Moves every whirlwind on by so many seconds.
func advance(delta: float) -> void:
	var struck: Array[TwinTornado] = []
	for one in _all:
		if not one.is_free() and one.tick(delta):
			struck.append(one)
	if not struck.is_empty():
		_scatter(_burst_bits, struck)
		_burst(_burst_bits)
	_show_all()


func _show_all() -> void:
	var there: Array[TwinTornado] = _all.filter(func(one: TwinTornado) -> bool: return not one.is_free())
	visible = not there.is_empty()
	if not visible:
		_bits.emitting = false
		return
	for i in there.size():
		var one := there[i]
		var body := one.body()
		var torn: float = body[0]
		var over: Vector2 = body[2]
		var white: float = body[1] * (reduced_power if _reduce_flash else 1.0)
		var custom := Color(one.grown(), one.strike_age(), one.lean.x, one.lean.y)
		var color := Color(torn, white, one.broken_age(), one.own)
		var still := Transform3D(Basis.from_scale(Vector3(one.size.x, one.size.y, one.size.x)), one.at)
		_put(_funnel, i, still.scaled_local(Vector3(over.x, over.y, over.x)) if torn < 1.0 else still.scaled_local(Vector3.ONE * 0.001), custom, color)
		for part: MultiMeshInstance3D in [_wind, _ground, _glow]:
			_put(part, i, still, custom, color)
	for part: MultiMeshInstance3D in [_funnel, _wind, _ground, _glow]:
		part.multimesh.visible_instance_count = there.size()
	for part: MultiMeshInstance3D in [_ground, _glow]:
		ShaderParams.set_param(part, &"power", reduced_power if _reduce_flash else 1.0)
	var alive: Array[TwinTornado] = there.filter(func(one: TwinTornado) -> bool: return not one.is_ending())
	if alive.is_empty():
		_bits.emitting = false
	else:
		_scatter(_bits, alive)


static func _put(part: MultiMeshInstance3D, index: int, place: Transform3D, custom: Color, color: Color) -> void:
	part.multimesh.set_instance_transform(index, place)
	part.multimesh.set_instance_custom_data(index, custom)
	part.multimesh.set_instance_color(index, color)


## Shares the bits of an emitter out between some of them.
static func _scatter(emitter: GPUParticles3D, between: Array[TwinTornado]) -> void:
	var spots := PackedVector4Array()
	for one in between.slice(0, BIT_PLACES):
		spots.append(Vector4(one.at.x, one.at.y, one.at.z, one.size.x))
	_set_motion(emitter, &"spot_count", spots.size())
	spots.resize(BIT_PLACES)
	_set_motion(emitter, &"spots", spots)


static func _fill(part: MultiMeshInstance3D, mesh: Mesh) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = MOST
	many.visible_instance_count = 0
	part.multimesh = many


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_reduce_flash = value == true
