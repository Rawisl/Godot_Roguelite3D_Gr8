class_name DragonBreath
extends MultiMeshInstance3D
## The breath of the Black Dragon: soft sheets of violet fire that pour out of its mouth over a strip or a slice of a cone,
## heat in the middle, black at the rim, smoke and embers off its sides. It widens all the way and lets go of the mouth at
## the end. It follows the mouth; the ground it falls on stays. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/dragon_breath.tres")
## Sheets for each metre it reaches, and of those the share that is the fire and the share that is the heat.
const DENSITY := 4.6
const FIRE := 0.5
const HEAT := 0.24
const RUN_TIME := 0.13
const GONE_TIME := 0.3
## Share of the way at which it comes down on the ground.
const TOUCH := 0.5

var _mouth: Node3D
var _seconds := 0.5
var _age := 0.0
var _light: OmniLight3D
var _halo: DragonHalo


## throat is half its width at the mouth in metres; fill below 1 keeps it narrower than the ground of the blow.
static func pour(parent: Node, mouth: Node3D, area: DemonArea, look: DemonFxLook, seconds: float, fill: float = 1.0, throat: float = 0.4) -> DragonBreath:
	CoopMode.echo(&"dragon_breath", &"pour", [parent, mouth, area, look, seconds, fill, throat])
	var breath := AbyssPool.take(parent, DragonBreath) as DragonBreath
	breath.name = "Breath"
	breath._mouth = mouth
	breath._seconds = maxf(seconds, RUN_TIME)
	breath._age = 0.0
	breath.global_position = area.origin * Vector3(1.0, 0.0, 1.0)
	breath.rotation.y = atan2(area.way.x, area.way.z)
	breath.extra_cull_margin = area.reach + 8.0
	breath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var half := area.width * 0.5 if area.shape != DemonArea.Shape.CONE else area.reach * sin(minf(deg_to_rad(area.arc_deg) * 0.5, 1.3))
	breath._fill(clampi(roundi(area.reach * DENSITY), 18, 72))
	look.paint(breath)
	ShaderParams.set_param(breath, &"reach", area.reach)
	ShaderParams.set_param(breath, &"half_width", half * fill)
	ShaderParams.set_param(breath, &"throat", throat)
	ShaderParams.set_param(breath, &"radial", 0.0)
	ShaderParams.set_param(breath, &"touch", TOUCH)
	breath._shine(look, area.reach)
	if is_instance_valid(breath._halo):
		breath._halo.queue_free()
	breath._halo = DragonHalo.burn(mouth, seconds, 4.2, look, 0.85)
	breath._show()
	var end := area.origin + area.way * area.reach
	AbyssSparks.throw(parent, AbyssSparks.Kind.EMBER, mouth.global_position, end - mouth.global_position, 16, look, 26.0, 9.0, 0.3)
	for side: float in [-1.0, 1.0]:
		var aside := area.way.cross(Vector3.UP) * side
		DragonSmoke.puff(parent, area.origin + area.way * area.reach * 0.55 + aside * half * fill + Vector3.UP * 0.6, (area.way + aside * 0.5 + Vector3.UP * 0.7), 5, look, 4.5, half * 0.6)
	CoopMode.track(breath)
	return breath


## Straight down from a mouth over the middle of a circle, and out over the ground to its edge.
static func bloom(parent: Node, mouth: Node3D, centre: Vector3, radius: float, look: DemonFxLook, seconds: float) -> DragonBreath:
	CoopMode.echo(&"dragon_breath", &"bloom", [parent, mouth, centre, radius, look, seconds])
	var breath := pour(parent, mouth, DemonArea.line(centre, Vector3.BACK, radius, 3.5), look, seconds, 1.0, 0.55)
	breath._fill(84)
	ShaderParams.set_param(breath, &"radial", 1.0)
	breath._light.position = Vector3(0.0, 2.5, 0.0)
	CoopMode.track(breath)
	return breath


## Swings it while it pours: from a point on the ground under the mouth, along way. touch is TOUCH's.
func aim(origin: Vector3, way: Vector3, reach: float, touch: float = TOUCH) -> void:
	CoopMode.refine(self, &"aim", [origin, way, reach, touch])
	global_position = origin * Vector3(1.0, 0.0, 1.0)
	rotation.y = atan2(way.x, way.z)
	ShaderParams.set_param(self, &"reach", reach)
	ShaderParams.set_param(self, &"touch", touch)
	_light.position.z = reach * 0.55


func _fill(count: int) -> void:
	if material_override == null:
		material_override = LOOK
	if multimesh == null:
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = DragonFlame.sheet()
	if multimesh.instance_count == count:
		return
	multimesh.instance_count = count
	for i in count:
		var share := (i + 0.5) / count
		var kind := 1.0 if share < HEAT else (0.5 if share < HEAT + FIRE else 0.0)
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(fposmod(i * 0.618034, 1.0), kind, fposmod(i * 0.381966 + share, 1.0), randf_range(0.75, 1.2)))


func _shine(look: DemonFxLook, reach: float) -> void:
	if _light == null:
		_light = OmniLight3D.new()
		_light.shadow_enabled = false
		add_child(_light)
	_light.visible = GameState.get_setting(&"reduce_flash", false) != true
	_light.light_color = look.glow.lerp(look.core, 0.3)
	_light.omni_range = clampf(reach * 0.75, 5.0, 11.0)
	_light.position = Vector3(0.0, 2.0, reach * 0.55)


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds + GONE_TIME:
		_mouth = null
		AbyssPool.give_back(self)
		return
	_show()


## Lets go of the mouth now.
func stop() -> void:
	CoopMode.refine(self, &"stop", [])
	_seconds = minf(_seconds, _age)
	if is_instance_valid(_halo):
		_halo.stop()


func _show() -> void:
	if is_instance_valid(_mouth) and _mouth.is_inside_tree():
		ShaderParams.set_param(self, &"mouth", to_local(_mouth.global_position))
	var gone := clampf((_age - _seconds) / GONE_TIME, 0.0, 1.0)
	ShaderParams.set_param(self, &"clock", _age)
	ShaderParams.set_param(self, &"share", minf(_age / RUN_TIME, 1.0))
	ShaderParams.set_param(self, &"gone", gone)
	_light.light_energy = 4.5 * minf(_age / RUN_TIME, 1.0) * (1.0 - gone) * (0.85 + 0.15 * sin(_age * 47.0))
