extends MultiMeshInstance3D
## Pieces that come off a dragon: scraps of shadow, links of a broken chain. They are thrown, drop to the ground, bounce
## once and shrink away. One mesh drawn many times, no bodies. Only a picture. Runs on arena time.

const GRAVITY := 14.0
## Share of its speed a piece keeps after it hit the ground, up and along.
const BOUNCE := 0.35
const FLOOR := 0.1
## One piece in so many kicks up dust as it lands.
const DUST_EVERY := 5
const TINY := 0.001

## Game seconds a piece lasts, and how long before its end it starts to shrink.
@export var life: float = 1.0
@export var shrink_time: float = 0.35

var _spots: Array[Vector3] = []
var _speeds: Array[Vector3] = []
var _axes: Array[Vector3] = []
## Game seconds after its start a piece reaches the ground.
var _lands: Array[float] = []
var _lag := 0.0
var _size := 1.0
var _age := 0.0
var _dust: DemonFxLook
var _dusted := 0


## One piece from each spot, thrown with push and up to spray metres a second any other way. With a lag they come off
## one after the other, the last so many game seconds after the first. Call it once it is in the tree.
func fling(spots: Array[Vector3], piece: Mesh, look: Material, push: Vector3, spray: float, lag: float = 0.0, size: float = 1.0) -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = look
	_spots = spots
	_lag = lag
	_size = size
	var pieces := MultiMesh.new()
	pieces.transform_format = MultiMesh.TRANSFORM_3D
	pieces.mesh = piece
	pieces.instance_count = spots.size()
	multimesh = pieces
	for spot in spots:
		var aside := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.3, 1.0)
		var speed := push * randf_range(0.6, 1.2) + (aside + Vector3.UP * randf() * 0.6) * spray
		_speeds.append(speed)
		_axes.append(Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 1.0).normalized())
		_lands.append((speed.y + sqrt(speed.y * speed.y + 2.0 * GRAVITY * maxf(spot.y - FLOOR, 0.0))) / GRAVITY)
	_show()


## Pieces that land kick up dust of this look.
func raise_dust(look: DemonFxLook) -> void:
	_dust = look


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _lag + life:
		queue_free()
		return
	_show()
	_puff_landed()


func _show() -> void:
	ShaderParams.set_param(self, &"heat", 1.0 - _age / (_lag + life))
	for i in _spots.size():
		var age := _age_of(i)
		var size := _size * clampf((life - age) / shrink_time, TINY, 1.0) if age >= 0.0 else TINY
		var turn := Basis(_axes[i], minf(maxf(age, 0.0), _lands[i]) * 9.0 + i).scaled(Vector3.ONE * size)
		multimesh.set_instance_transform(i, Transform3D(turn, _place(i, maxf(age, 0.0))))


func _age_of(index: int) -> float:
	return _age - _lag * index / maxf(_spots.size(), 1.0)


func _place(index: int, age: float) -> Vector3:
	var speed := _speeds[index]
	var fallen := minf(age, _lands[index])
	var at := _spots[index] + speed * fallen + Vector3.DOWN * GRAVITY * 0.5 * fallen * fallen
	var after := age - fallen
	if after <= 0.0:
		return at
	var up := absf(speed.y - GRAVITY * fallen) * BOUNCE
	var hop := maxf(up * after - GRAVITY * 0.5 * after * after, 0.0)
	return at + Vector3(speed.x, 0.0, speed.z) * BOUNCE * after + Vector3.UP * hop


func _puff_landed() -> void:
	if _dust == null or _dusted >= _spots.size() or _age_of(_dusted) < _lands[_dusted]:
		return
	DemonDust.puff_at(get_parent(), _place(_dusted, _lands[_dusted]), _dust)
	_dusted += DUST_EVERY
