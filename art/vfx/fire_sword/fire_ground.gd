class_name FireGround
extends SwordFxPart
## The strips of ground the fire sword's last blow sets on fire: scorched earth with molten cracks, flames that
## stand all over them and sparks that keep rising. They light up as the blow's waves (FireWave) run along them,
## are white-hot behind the waves, burn on steadily and go out all at once when they stop hurting. A MultiMesh
## draws every strip of a blow in one go.
## BurningGround places them and deals the damage; the fire covers the ground that hurts, so it also shows with
## "Reduce flashing" on.

## Metres of ground one flame stands on, and the same on a phone.
@export var flame_area := 0.55
@export var phone_flame_area := 0.95
## Metres across and up of the biggest flame.
@export var flame_size := Vector2(0.95, 1.35)
## Seconds the fire takes to go out at the end.
@export var fade_time := 0.6
## Share of the sparks that go on rising once the wave has passed.
@export_range(0.0, 1.0) var steady_share := 0.3
## Metres of the strip behind the wave that throw sparks.
@export var spark_length := 3.0

const GROUND_LIFT := 0.05

var _age := -1.0
var _length := 0.0
var _width := 0.0
var _life := 0.0
var _spread_time := 0.7

@onready var _ground := $Ground as MultiMeshInstance3D
@onready var _flames := $Flames as MultiMeshInstance3D
@onready var _bits := $Bits as GPUParticles3D


func _ready() -> void:
	super()
	hide()


func is_playing() -> bool:
	return _age >= 0.0


## Burns from now on for life seconds. at is where it starts, its z along the middle strip; turns are the ways of all of
## them, in radians round that one. It has burnt for age seconds already.
func burn(at: Transform3D, turns: PackedFloat32Array, length: float, width: float, life: float, spread_time: float,
		age := 0.0) -> void:
	global_transform = at
	if not is_equal_approx(length, _length) or not is_equal_approx(width, _width):
		_length = length
		_width = width
		_ground.multimesh = SwordFxPart.many(_ground_mesh())
		_flames.multimesh = SwordFxPart.many(_flame_mesh())
	_life = life
	_spread_time = spread_time
	_age = age
	for part: MultiMeshInstance3D in [_ground, _flames]:
		part.multimesh.instance_count = turns.size()
		for i in turns.size():
			part.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, turns[i]), Vector3.ZERO))
		ShaderParams.set_param(part, &"seed", randf())
		ShaderParams.set_param(part, &"whole", length)
		ShaderParams.set_param(part, &"half_width", width * 0.5)
		ShaderParams.set_param(part, &"spread_time", spread_time)
		ShaderParams.set_param(part, &"life", life)
		ShaderParams.set_param(part, &"fade_time", fade_time)
	SwordFxPart.fan_out(_bits, turns)
	show()
	_thin_out()
	_bits.restart()
	_bits.emitting = ParticleBudget.has_room(get_tree(), roundi(_bits.amount * _bits.amount_ratio), true)
	_show_age()


## Goes out from now, as at the end of its time.
func put_out() -> void:
	if _age < 0.0:
		return
	_age = maxf(_age, _life)
	_show_age()


func _process(delta: float) -> void:
	super(delta)
	if _age < 0.0:
		return
	_age += delta
	if _age >= _life + fade_time:
		_age = -1.0
		_bits.emitting = false
		hide()
		return
	_show_age()


func _show_age() -> void:
	ShaderParams.set_param(_ground, &"now", _age)
	ShaderParams.set_param(_flames, &"now", _age)
	var reach := _length * BurningGround.spread(_age / _spread_time)
	var spreading := _age < _spread_time
	if not spreading and _bits.emitting:
		_thin_out()
		_bits.amount_ratio *= steady_share
	if _age > _life - 0.3:
		_bits.emitting = false
	_set_motion(_bits, &"from_point", Vector3(0.0, 0.06, maxf(reach - spark_length, 0.0) if spreading else 0.3))
	_set_motion(_bits, &"to_point", Vector3(0.0, 0.1, reach))


func _ground_mesh() -> ArrayMesh:
	var half := _width * 0.5
	var sheet := MeshRows.new()
	sheet.quad([Vector3(-half, GROUND_LIFT, 0), Vector3(half, GROUND_LIFT, 0), Vector3(-half, GROUND_LIFT, _length), Vector3(half, GROUND_LIFT, _length)],
			[Vector2(-half, 0), Vector2(half, 0), Vector2(-half, _length), Vector2(half, _length)], Vector2.ZERO)
	return sheet.done()


## One card for each flame, all four corners at its foot: the shader spreads them to face the camera.
func _flame_mesh() -> ArrayMesh:
	var sheet := MeshRows.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var step := sqrt(phone_flame_area if PhoneInput.enabled else flame_area)
	var across := maxi(roundi(_width / step), 1)
	var along := maxi(roundi(_length / step), 1)
	for z in along:
		for x in across:
			var u := (x + 0.5 + rng.randf_range(-0.38, 0.38)) / across
			var foot := Vector3((u - 0.5) * _width * 0.86, GROUND_LIFT, (z + 0.5 + rng.randf_range(-0.45, 0.45)) / along * _length)
			# None in the corners, where the scorched ground is rounded off.
			if Vector2(maxf(absf(foot.x) - _width * 0.25, 0.0), maxf(absf(foot.z - _length * 0.5) - _length * 0.5 + _width * 0.25, 0.0)).length() > _width * 0.25:
				continue
			var size := rng.randf_range(0.55, 1.0) * lerpf(0.65, 1.0, 1.0 - absf(u - 0.5) * 2.0)
			sheet.quad([foot, foot, foot, foot], [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)], Vector2(size, rng.randf()))
	var mesh := sheet.done()
	mesh.custom_aabb = AABB(Vector3(-_width * 0.5 - 0.5, 0.0, -0.5), Vector3(_width + 1.0, flame_size.y + 0.3, _length + 1.0))
	ShaderParams.set_param(_flames, &"flame_size", flame_size)
	return mesh
