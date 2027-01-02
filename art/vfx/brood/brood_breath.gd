class_name BroodBreath
extends MultiMeshInstance3D
## The breath of the Brood Queen: a stream of tongues of fire from her mouth over the cone of the blow, white where it
## leaves her, violet, nearly black at its end and along its sides. It follows the mouth; its ground stays where the blow
## fell. Once the mouth is shut what is in the air flies on. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/brood_queen_breath.tres")
## Tongues in the stream for each metre it is long, and the most of them.
const DENSITY := 5.5
const MOST := 72

var _mouth: Node3D
var _seconds := 0.5
var _age := 0.0
var _glow: BroodGlow
## Seconds one tongue flies.
var _flight := 0.4


static func pour(parent: Node, mouth: Node3D, area: DemonArea, look: DemonFxLook, seconds: float, throat: float = 0.32) -> BroodBreath:
	CoopMode.echo(&"brood_breath", &"pour", [parent, mouth, area, look, seconds, throat])
	var breath := BroodBreath.new()
	breath.name = "Breath"
	breath._mouth = mouth
	breath._seconds = seconds
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = BroodFire.card()
	many.instance_count = clampi(roundi(area.reach * DENSITY), 16, MOST)
	for i in many.instance_count:
		# The golden ratio spreads them over the flight and over the cone at once.
		var aside := fposmod(i * 0.618, 1.0) * 2.0 - 1.0
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, Color((i + 0.5) / many.instance_count, signf(aside) * pow(absf(aside), 0.8), fposmod(i * 0.755, 1.0), randf_range(0.7, 1.15) * (1.0 - 0.25 * absf(aside))))
	breath.multimesh = many
	breath.material_override = LOOK
	breath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader lays it out: the box of the mesh says nothing about where it is.
	breath.custom_aabb = AABB(Vector3(-area.reach, -2.0, -area.reach), Vector3(area.reach * 2.0, 10.0, area.reach * 2.0))
	parent.add_child(breath)
	breath.global_position = area.origin
	breath.rotation.y = atan2(area.way.x, area.way.z)
	look.paint(breath)
	# A small breath is made of small tongues.
	var against := clampf(area.reach / 12.0, 0.3, 1.0)
	var tongue: Vector2 = ShaderParams.get_param(breath, &"tongue")
	ShaderParams.set_param(breath, &"tongue", tongue * against)
	ShaderParams.set_param(breath, &"height", (ShaderParams.get_param(breath, &"height") as float) * against)
	breath._flight = 1.2 / (ShaderParams.get_param(breath, &"pace") as float)
	ShaderParams.set_param(breath, &"half_arc", deg_to_rad(area.arc_deg) * 0.5)
	ShaderParams.set_param(breath, &"reach", area.reach)
	ShaderParams.set_param(breath, &"throat", throat)
	AbyssSparks.throw(parent, AbyssSparks.Kind.EMBER, mouth.global_position, area.way + Vector3.UP * 0.08, clampi(roundi(area.reach * 2.5), 6, 30), look, area.reach * 1.9, area.arc_deg * 0.42, throat)
	AbyssSparks.throw(parent, AbyssSparks.Kind.SMOKE, area.origin + area.way * area.reach * 0.55 + Vector3.UP, area.way + Vector3.UP * 0.6, clampi(roundi(area.reach), 3, 12), look, area.reach * 0.35, 40.0, area.reach * 0.25)
	breath._glow = BroodGlow.hang(mouth, area.reach * 0.32, look, 0.9)
	breath._show()
	CoopMode.track(breath)
	return breath


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds + _flight:
		queue_free()
		return
	if _age >= _seconds and is_instance_valid(_glow):
		_glow.let_go()
	_show()


func _exit_tree() -> void:
	if is_instance_valid(_glow):
		_glow.queue_free()


func _show() -> void:
	if is_instance_valid(_mouth) and _mouth.is_inside_tree():
		ShaderParams.set_param(self, &"mouth", to_local(_mouth.global_position))
	ShaderParams.set_param(self, &"clock", _age)
	ShaderParams.set_param(self, &"shut_at", maxf(_seconds - 0.05, 0.05))
