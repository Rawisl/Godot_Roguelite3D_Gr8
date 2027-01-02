class_name BloodCloud
extends MultiMeshInstance3D
## A cloud of blood thick enough to hide a body. It wells up round it, may be carried to another place along a bent way,
## and thins out again. Drops are drawn out behind it. Runs on arena time.

const LOOK := preload("res://art/materials/blood_cloud.tres")
const PUFFS := 26
const TRAIL := 0.22

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _bend := Vector3.ZERO
var _size := Vector2.ONE
var _close := 0.2
var _travel := 0.4
var _open := 0.35
var _age := 0.0
var _look: DemonFxLook
var _own: Array[Vector4] = []
var _drops_in := 0.0
## Out of sight while it is carried.
var _carried: Node3D


## size is its width and height in metres. It takes close seconds to shut, travel seconds on its way and open to be gone.
## bend is how far to the side its way bows out.
static func carry(parent: Node, from: Vector3, to: Vector3, size: Vector2, close: float, travel: float, open: float, bend: float,
		look: DemonFxLook) -> BloodCloud:
	CoopMode.echo(&"blood_cloud", &"carry", [parent, from, to, size, close, travel, open, bend, look])
	var cloud := BloodCloud.new()
	cloud.name = "BloodCloud"
	cloud._from = from
	cloud._to = to
	cloud._bend = (to - from).cross(Vector3.UP).normalized() * bend + Vector3.UP * absf(bend) * 0.35
	cloud._size = size
	cloud._close = maxf(close, 0.01)
	cloud._travel = maxf(travel, 0.01)
	cloud._open = maxf(open, 0.01)
	cloud._look = look
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.material_override = LOOK
	cloud.extra_cull_margin = 6.0
	cloud.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	cloud.multimesh = BloodShapes.many(quad, PUFFS)
	for i in PUFFS:
		# x and z round its middle, y its height, w how late it is on the way.
		var angle := i * 1.93
		var out := sqrt(fposmod(i * 0.77 + 0.1, 1.0))
		cloud._own.append(Vector4(cos(angle) * out, fposmod(i * 0.618, 1.0), sin(angle) * out, fposmod(i * 0.37, 1.0)))
	parent.add_child(cloud)
	cloud.global_transform = Transform3D.IDENTITY
	look.paint(cloud)
	cloud._show()
	CoopMode.track(cloud)
	return cloud


## Hides a body as soon as it has closed over it, and shows it again where it opens, or when it is gone too soon.
func hide_in_it(body: Node3D) -> BloodCloud:
	CoopMode.refine(self, &"hide_in_it", [body])
	_carried = body
	return self


func _exit_tree() -> void:
	_let_out()


func _let_out() -> void:
	if is_instance_valid(_carried):
		_carried.visible = true
	_carried = null


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _age >= _close + _travel + _open:
		queue_free()
		return
	_show()
	if is_instance_valid(_carried) and _age > _close * 0.8:
		if _age < _close + _travel:
			_carried.visible = false
		else:
			_let_out()
	_drops_in -= delta
	if _age > _close and _age < _close + _travel and _drops_in <= 0.0:
		_drops_in = 0.07
		var share := (_age - _close) / _travel
		var way := _place(minf(share + 0.05, 1.0)) - _place(share)
		if way.length() > 0.02:
			BloodSpray.throw(get_parent(), BloodSpray.Kind.DROP, _place(share) + Vector3.UP * _size.y * 0.45, way, 4, _look, 9.0, 16.0, _size.x * 0.3)


func _place(share: float) -> Vector3:
	share = smoothstep(0.0, 1.0, clampf(share, 0.0, 1.0))
	return _from.lerp(_to, share) + _bend * sin(share * PI)


func _show() -> void:
	ShaderParams.set_param(self, &"clock", _age)
	var shut := clampf(_age / _close, 0.0, 1.0)
	var gone := clampf((_age - _close - _travel) / _open, 0.0, 1.0)
	var travelled := (_age - _close) / _travel
	# On its way it is drawn together, and thinner.
	var tight := lerpf(1.0, 0.62, sin(clampf(travelled, 0.0, 1.0) * PI))
	for i in PUFFS:
		var own := _own[i]
		var middle := _place(travelled - own.w * TRAIL * (1.0 if travelled < 1.0 else maxf(0.0, 1.0 - gone * 4.0)))
		# It wells up from the ground, and thins out from there.
		var there := clampf(shut * 1.8 - own.y * 0.8, 0.0, 1.0) * (1.0 - clampf(gone * 1.7 - (1.0 - own.y) * 0.7, 0.0, 1.0))
		var out := Vector3(own.x, 0.0, own.z) * _size.x * 0.42 * tight * (1.0 + gone * 0.6)
		var turn := _age * 1.6 + own.w * 3.0
		out = out.rotated(Vector3.UP, turn)
		var at := middle + out + Vector3.UP * (0.3 + own.y * (_size.y - 0.6)) * lerpf(0.75, 1.0, tight)
		var big := _size.x * lerpf(0.58, 0.86, own.w) * lerpf(0.4, 1.0, there) * tight
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(big, 0.01)), at))
		multimesh.set_instance_custom_data(i, Color(there, own.w, 0.0, 0.0))
