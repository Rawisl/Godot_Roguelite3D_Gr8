class_name ThunderShockLook
extends SwordFxPart
## The shock wave of the lightning sword's dragon (ThunderShock): a thick front of lightning that runs out over the
## ground, crooked lines trailing behind it and a low fence of lightning standing on it. The whole ring is one mesh of
## one material, so a wave costs one draw call, and none between two of them. Only the band behind the front is drawn,
## not the ground inside.
## It can also be drawn in from out there to the middle, as strength is gathered (draw_in).
## "Reduce flashing" makes it a dim one that holds still.

## Pieces the ring is made of.
const PIECES := 56

## Seconds it takes to go out once it has run its way.
@export var fade_time := 0.26
## Metres the band is wide and the fence is high.
@export var band := 2.7
@export var fence := 1.7
## How bright it is with "Reduce flashing" on.
@export var calm_brightness := 0.45

var _age := -1.0
var _run_time := 0.4
var _radius := 0.0
var _inward := false

@onready var _ring := $Ring as MeshInstance3D


func _ready() -> void:
	super()
	top_level = true
	_ring.mesh = _ring_pieces()
	ShaderParams.set_param(_ring, &"band", band)
	ShaderParams.set_param(_ring, &"fence", fence)
	hide()


## The ground's band and the fence, told apart by UV2.x. UV is the share of the way round and 0 to 1 from the band's
## back to its front, or up the fence; the shader puts them where the front is (thunder_sword_shock.gdshader).
static func _ring_pieces() -> ArrayMesh:
	var rows := MeshRows.new()
	for upright: float in [0.0, 1.0]:
		for i in PIECES:
			var from := float(i) / PIECES
			var to := float(i + 1) / PIECES
			rows.quad([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO],
					[Vector2(from, 0.0), Vector2(to, 0.0), Vector2(from, 1.0), Vector2(to, 1.0)], Vector2(upright, 0.0))
	return rows.done()


func is_playing() -> bool:
	return _age >= 0.0


## Runs out from a place on the ground, radius metres in so many seconds.
func send(at: Vector3, radius: float, run_time: float) -> void:
	global_position = at
	_radius = radius
	_run_time = maxf(run_time, 0.01)
	_age = 0.0
	_inward = false
	# The mesh itself has no size: the shader gives it one.
	_ring.custom_aabb = AABB(Vector3(-radius, -0.5, -radius), Vector3(radius * 2.0, fence + 1.0, radius * 2.0))
	var calm: bool = GameState.get_setting(&"reduce_flash", false) == true
	ShaderParams.set_param(_ring, &"brightness", calm_brightness if calm else 1.05)
	ShaderParams.set_param(_ring, &"jumps", 0.0 if calm else 22.0)
	ShaderParams.set_param(_ring, &"seed", randf())
	_show_it()
	show()


## Runs in from radius metres to a place on the ground in so many seconds.
func draw_in(at: Vector3, radius: float, run_time: float) -> void:
	send(at, radius, run_time)
	_inward = true
	_show_it()


## The strength is not gathered after all.
func give_up() -> void:
	if _inward:
		_age = -1.0
		_inward = false
		hide()


func _process(delta: float) -> void:
	if _age < 0.0:
		return
	super(delta)
	_age += delta
	if _age >= _run_time + (0.0 if _inward else fade_time):
		_age = -1.0
		hide()
		return
	_show_it()


func _show_it() -> void:
	if _inward:
		var come := clampf(_age / _run_time, 0.0, 1.0)
		ShaderParams.set_param(_ring, &"front", lerpf(_radius, 0.6, come * come))
		ShaderParams.set_param(_ring, &"gone", 1.0 - smoothstep(0.0, 0.3, come))
		return
	ShaderParams.set_param(_ring, &"front", ThunderShock.front_share(_age / _run_time) * _radius)
	ShaderParams.set_param(_ring, &"gone", clampf((_age - _run_time * 0.6) / (fade_time + _run_time * 0.4), 0.0, 1.0))
