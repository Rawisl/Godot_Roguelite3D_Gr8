extends "res://levels/inferno/bosses/entrances/inferno_entrance.gd"
## Tàn Kỳ stands in a storm of fire that comes down on the field. The bearer raises the standard inside it and
## drives it into the ground: the storm is torn open, ash rolls out in rings and the banner catches light.

const STYLE := &"tan_ky"
const TITLE := "res://ui/screens/bulwark_intro/inferno/tan_ky_title.png"
const SHOT := {"from": -40.0, "to": -18.0, "drift": 8.0, "pitch": [8.0, -2.0, -7.0], "shown": [12.0, 11.0, 8.4],
		"focus": [3.4, 2.9, 2.4], "kicks": [0.2, 0.55, 0.85], "again": [0.16], "clear": 4.0, "shade": 0.6}
const ACTS := [[0.58, &"break", 1.7, 2.3], [LAND, &"break", 2.3, 2.52], [1.3, &"break", 2.52, 2.9],
		[2.0, &"break", 2.9, 3.5], [TOTAL, &"break", 3.5, 4.2]]
const TWISTER := preload("res://levels/inferno/bosses/shaders/twister.gdshader")
## The storm: radius at the foot, at the top, height, how fast it turns.
const SHELLS := [[1.5, 3.6, 8.0, 2.4], [0.9, 2.5, 7.0, -3.4]]
## On the model at rest: the butt of the pole, and the middle of the banner.
const BUTT := Vector3(0.93, 0.02, 0.26)
const CLOTH := Vector3(1.6, 3.9, 0.4)
## It is made out in the storm from here on.
const SEEN := 0.3
## Seconds after the blow that the second and third rings leave.
const RINGS: Array[float] = [0.16, 0.34]

var _ground: ShaderMaterial
var _storm: Node3D
var _winds: Array[ShaderMaterial] = []
var _drawn: CPUParticles3D
var _flames: Array[MeshInstance3D] = []
var _blow := Vector3.ZERO


func _build() -> void:
	_ground = _floor(15.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	_flames = _tongues(8)
	_storm = Node3D.new()
	add_child(_storm)
	for shell: Array in SHELLS:
		var wall := CylinderMesh.new()
		wall.bottom_radius = shell[0]
		wall.top_radius = shell[1]
		wall.height = shell[2]
		wall.radial_segments = 28
		wall.rings = 14
		wall.cap_top = false
		wall.cap_bottom = false
		var wind := ShaderMaterial.new()
		wind.shader = TWISTER
		wind.set_shader_parameter(&"spin", shell[3])
		_winds.append(wind)
		_add(wall, wind, _storm).position.y = shell[2] * 0.5
	_drawn = InfernoFx.rising(2.4 * _size, some(60), _color, 0.9, 0.18)
	_drawn.initial_velocity_min = 4.0
	_drawn.initial_velocity_max = 9.0
	add_child(_drawn)
	(_boss.get_node(^"Model") as Node3D).visible = false
	_sound(&"inf_golem_storm")


func _each(t: float) -> void:
	(_boss.get_node(^"Model") as Node3D).visible = t > SEEN
	# It reaches down from the sky, narrows round the bearer, and is thrown wide by the blow.
	var down := smoothstep(0.0, 0.34, t)
	var torn := 1.0 - pow(1.0 - between(LAND, LAND + 0.4, t), 2.0)
	_storm.scale = Vector3(lerpf(1.25, 0.95, between(0.3, LAND, t)) + 1.5 * torn, lerpf(1.0, 0.45, torn),
			lerpf(1.25, 0.95, between(0.3, LAND, t)) + 1.5 * torn) * _size
	_storm.position.y = 9.0 * (1.0 - down) * _size
	_storm.visible = torn < 1.0
	for wind in _winds:
		wind.set_shader_parameter(&"fade", 1.0 - torn)
	_drawn.emitting = t < LAND
	var cloth := _held("banner1", CLOTH)
	var lit := between(LAND, LAND + 0.25, t) * (1.0 - between(1.95, TOTAL, t))
	for i in _flames.size():
		var across := _left() * (float(i % 4) / 3.0 - 0.5) * 0.9 * _size
		_burn(_flames[i], cloth + across + Vector3.DOWN * float(i / 4) * 0.55 * _size, Vector3.UP, lit * 0.45, lit * 0.95)
	_light.position = _chest() + _ahead() * 1.6 * _size if t < LAND else cloth
	_heat = 6.0 * down if t < LAND else 3.0 + 4.0 * lit
	_ground.set_shader_parameter(&"reach", 0.4 * down if _since < 0.0 else 0.4 + 0.6 * _out(0.7))
	_ground.set_shader_parameter(&"wave", _out(0.7) if _since >= 0.0 and _since < 0.7 else -1.0)
	_ground.set_shader_parameter(&"strength", 0.7 * down if _since < 0.0 else clampf(1.8 - _since * 0.85, 0.0, 1.0))


func _burst() -> void:
	_blow = _held("standard", BUTT)
	_blow.y = 0.0
	_boom(STYLE)
	_sound(&"inf_blast")
	Fx.flash(self, global_position + _blow + Vector3.UP * 0.5, _color.lerp(Color.WHITE, 0.55), 4.4 * _size, 0.24)
	Fx.ring(self, global_position + _blow, 5.0 * _size, _color, 0.45)
	_jet(_blow + Vector3.UP * 0.2, Vector3.UP, 34, 4.0, 11.0, 55.0)
	_dust(56, 15.0)
	_split(_blow, 4.0, 2.2)
	for i in RINGS.size():
		cue(LAND + RINGS[i], func() -> void:
			Fx.ring(self, global_position + _blow, (7.0 + 2.0 * i) * _size, _color.darkened(0.2 * i), 0.6))
