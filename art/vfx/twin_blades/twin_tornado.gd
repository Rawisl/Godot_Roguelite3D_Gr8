class_name TwinTornado
extends SwordFxPart
## One whirlwind of the twin blades (Song Đao Phong Ba), only what it looks like; SwordTornadoes moves it and drags the
## enemies with it. It is a wide funnel of violet ribbons that wind up round it, with pale arcs of wind further out and
## torn rings on the ground, and it leans back from the way it goes.
## It ends by a rhythm of its own: it squats wide, is drawn up tall and thin, a column of light strikes, it swells once
## more and breaks up into long dark arcs that turn on and go out one after another, the lowest last.
## "Reduce flashing" dims the column and leaves out the white.

## Seconds from its first breath to its full size.
@export var grow_time := 0.24
## Seconds into its end: drawn wide until, drawn thin until (the light strikes then), swollen until, and all gone.
@export var squat_at := 0.10
@export var strike_at := 0.19
@export var swell_at := 0.31
@export var gone_at := 0.98
## Metres its top hangs back for each metre a second it goes, and at the most.
@export var lean_share := 0.075
@export var lean_max := 0.55
@export var reduced_power := 0.3

var _age := -1.0
var _end_age := -1.0
var _way := Vector3.ZERO
var _lean := Vector2.ZERO
var _struck := false
var _reduce_flash := false

@onready var _funnel := $Funnel as MeshInstance3D
@onready var _wind := $Wind as MeshInstance3D
@onready var _ground := $Ground as MeshInstance3D
@onready var _glow := $Glow as MeshInstance3D
@onready var _bits := $Bits as GPUParticles3D
@onready var _burst_bits := $LastBits as GPUParticles3D
@onready var _solid: Array[MeshInstance3D] = [_funnel, _wind, _ground, _glow]


func _ready() -> void:
	super()
	top_level = true
	_funnel.mesh = TwinTornadoMesh.funnel()
	_wind.mesh = TwinTornadoMesh.wind()
	_ground.mesh = _flat_piece(2.6)
	_glow.mesh = _upright_piece(3.4, 5.2)
	_bits.top_level = true
	_bits.global_transform = Transform3D.IDENTITY
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	EventBus.settings_changed.connect(_on_settings_changed)
	hide()


func is_free() -> bool:
	return _age < 0.0


func is_ending() -> bool:
	return _end_age >= 0.0


## True from the moment the light strikes: it holds nobody any more.
func has_struck() -> bool:
	return _struck


## Rises at a place on the ground and goes along way.
func rise(at: Vector3, way: Vector3) -> void:
	_age = 0.0
	_end_age = -1.0
	_struck = false
	_lean = Vector2.ZERO
	_way = way
	global_transform = Transform3D(Basis.IDENTITY, at)
	for mesh in _solid:
		ShaderParams.set_param(mesh, &"strike_age", -1.0)
	ShaderParams.set_param(_wind, &"broken_age", -1.0)
	ShaderParams.set_param(_funnel, &"torn", 0.0)
	ShaderParams.set_param(_funnel, &"flash", 0.0)
	_funnel.show()
	show()
	_thin_out()
	_bits.emitting = ParticleBudget.has_room(get_tree(), roundi(_bits.amount * _bits.amount_ratio), true)
	_show_age()


## Where it is now and how fast it goes, in metres a second.
func move(at: Vector3, speed: Vector3) -> void:
	global_position = at
	_way = speed


## Begins its end, unless it has begun.
func end() -> void:
	if _age >= 0.0 and _end_age < 0.0:
		_end_age = 0.0


## Gone at once, without its end.
func vanish() -> void:
	_age = -1.0
	_bits.emitting = false
	hide()


func _process(delta: float) -> void:
	super(delta)
	if _age < 0.0:
		return
	_age += delta
	if _end_age >= 0.0:
		_end_age += delta
		if _end_age >= gone_at:
			vanish()
			return
		if not _struck and _end_age >= strike_at:
			_struck = true
			_bits.emitting = false
			_burst(_burst_bits)
	var back := (Vector2(-_way.x, -_way.z) * lean_share).limit_length(lean_max)
	_lean = _lean.lerp(back if _end_age < 0.0 else Vector2.ZERO, 1.0 - exp(-6.0 * delta))
	_show_age()


func _show_age() -> void:
	var grown := smoothstep(0.0, grow_time, _age)
	# It overshoots a little as it comes up.
	var size := Vector2(lerpf(0.35, 1.0, grown) + sin(PI * clampf(_age / (grow_time * 1.6), 0.0, 1.0)) * 0.1, lerpf(0.15, 1.0, grown))
	var torn := 0.0
	var flash := 0.0
	if _end_age >= swell_at:
		var share := clampf((_end_age - swell_at) / 0.16, 0.0, 1.0)
		size = Vector2(lerpf(1.4, 1.6, share), lerpf(1.12, 1.2, share))
		torn = lerpf(0.25, 1.0, share)
		flash = 0.5 * (1.0 - share)
	elif _end_age >= strike_at:
		var share := smoothstep(strike_at, swell_at, _end_age)
		size = Vector2(lerpf(0.3, 1.4, share), lerpf(1.5, 1.12, share))
		torn = 0.25 * share
		flash = lerpf(1.0, 0.5, share)
	elif _end_age >= squat_at:
		var share := smoothstep(squat_at, strike_at, _end_age)
		size = Vector2(1.3, 0.76).lerp(Vector2(0.3, 1.5), share)
		flash = share * 0.8
	elif _end_age >= 0.0:
		size = size.lerp(Vector2(1.3, 0.76), smoothstep(0.0, squat_at, _end_age))
	if _reduce_flash:
		flash *= reduced_power
	_funnel.scale = Vector3(size.x, size.y, size.x)
	_funnel.visible = torn < 1.0
	ShaderParams.set_param(_funnel, &"torn", torn)
	ShaderParams.set_param(_funnel, &"flash", flash)
	var strike_age := _end_age - strike_at if _end_age >= strike_at else -1.0
	for mesh in _solid:
		ShaderParams.set_param(mesh, &"grown", grown)
		ShaderParams.set_param(mesh, &"lean", _lean)
		ShaderParams.set_param(mesh, &"strike_age", strike_age)
	for mesh: MeshInstance3D in [_ground, _glow]:
		ShaderParams.set_param(mesh, &"power", reduced_power if _reduce_flash else 1.0)
	ShaderParams.set_param(_wind, &"broken_age", _end_age - swell_at + 0.04 if _end_age >= swell_at - 0.04 else -1.0)
	_set_motion(_bits, &"from_point", global_position + Vector3.UP * 0.1)
	_set_motion(_bits, &"to_point", global_position + Vector3.UP * 2.3)


## A flat piece on the ground with UV in metres from its middle.
static func _flat_piece(half: float) -> ArrayMesh:
	var rows := MeshRows.new()
	rows.quad([Vector3(-half, 0.05, -half), Vector3(half, 0.05, -half), Vector3(-half, 0.05, half), Vector3(half, 0.05, half)],
			[Vector2(-half, -half), Vector2(half, -half), Vector2(-half, half), Vector2(half, half)], Vector2.ZERO)
	return rows.done()


## An upright piece with UV in metres from its foot; its shader turns it to the camera.
static func _upright_piece(half: float, tall: float) -> ArrayMesh:
	var rows := MeshRows.new()
	rows.quad([Vector3(-half, -0.3, 0.0), Vector3(half, -0.3, 0.0), Vector3(-half, tall, 0.0), Vector3(half, tall, 0.0)],
			[Vector2(-half, -0.3), Vector2(half, -0.3), Vector2(-half, tall), Vector2(half, tall)], Vector2.ZERO)
	return rows.done()


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_reduce_flash = value == true
