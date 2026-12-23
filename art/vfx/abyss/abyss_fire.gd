class_name AbyssFire
extends Node3D
## A burst or a pillar of the abyss's fire in the round: a white-hot core in a rolling red body, black smoke torn off its
## rim. It shoots up, holds and is eaten away from the ground.

const LOOK := preload("res://art/materials/abyss_fire.tres")
const CORE := preload("res://art/materials/abyss_fire_core.tres")

var _body: MeshInstance3D
var _core: MeshInstance3D
var _seconds := 0.6
var _age := 0.0
var _turn := 0.0
var _bearer: Node3D


## height and radius in metres; it lives for seconds.
static func rise(parent: Node, at: Vector3, height: float, radius: float, look: DemonFxLook, seconds: float = 0.6) -> AbyssFire:
	var fire := AbyssPool.take(parent, AbyssFire) as AbyssFire
	fire.name = "Fire"
	fire._build()
	fire.global_position = at
	fire._body.scale = Vector3(radius, height, radius)
	fire._core.scale = Vector3(radius * 0.42, height * 0.85, radius * 0.42)
	fire._seconds = maxf(seconds, 0.1)
	fire._age = 0.0
	fire._turn = randf() * 20.0
	fire._bearer = null
	for part: MeshInstance3D in [fire._body, fire._core]:
		look.paint(part)
	fire._show()
	AbyssSparks.throw(parent, AbyssSparks.Kind.SMOKE, at + Vector3.UP * height * 0.35, Vector3.UP, clampi(roundi(height * 1.5), 3, 9), look,
			height * 0.9, 25.0, radius * 0.9)
	return fire


func carried_by(body: Node3D) -> AbyssFire:
	_bearer = body
	return self


func _build() -> void:
	if _body != null:
		return
	_body = _part(LOOK, 12, 9)
	_core = _part(CORE, 8, 6)


func _part(material: Material, sides: int, rows: int) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = AbyssShapes.sleeve(sides, rows)
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		_bearer = null
		AbyssPool.give_back(self)
		return
	if is_instance_valid(_bearer):
		global_position = _bearer.global_position
	_show()


func _show() -> void:
	var share := _age / _seconds
	var risen := 1.0 - pow(1.0 - minf(share / 0.22, 1.0), 3.0)
	for part: MeshInstance3D in [_body, _core]:
		ShaderParams.set_param(part, &"power", maxf(risen, 0.01) * (1.0 - smoothstep(0.75, 1.0, share)))
		ShaderParams.set_param(part, &"clock", _turn + _age)
	ShaderParams.set_param(_body, &"gone", smoothstep(0.4, 1.0, share) * 1.2)
	# The core burns out first.
	ShaderParams.set_param(_core, &"gone", smoothstep(0.25, 0.75, share) * 1.3)
