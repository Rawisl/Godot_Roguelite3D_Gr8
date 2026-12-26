extends Node
## The end of the Demon Lord, beat by beat: the blow goes through it and light breaks out of its body, its knees give, it
## holds out a hand and goes over on its face; then it burns to ash from its limbs in, the souls it ate get away, and what
## is left in its heart goes up in one last fire. DemonLordModel.fall() moves the body through it. Only a picture: the
## fight is over by the time it begins. Runs on arena time.

const SOUL := preload("res://entities/enemy/demon/boss/demon_lord/lord_soul.tscn")
const ASH := preload("res://art/materials/demon_lord_ash.tres")
const EYE := preload("res://art/materials/demon_eye.tres")
const DEAD_EYE := preload("res://art/materials/demon_lord_plate.tres")
const VIOLET := preload("res://art/vfx/demon/looks/lord_void.tres")
## Seconds from the blow on: its knees strike the ground, its heart races, its body comes down, and it starts to burn.
const KNEES_AT := 0.78
const HEART_AT := 1.45
const DOWN_AT := 2.62
const BURN_AT := 3.0
## A death that is none burns from here, for so long, and no further than that share.
const FALSE_BURN_AT := 2.7
const FALSE_BURN_TIME := 1.1
const FALSE_BURNT := 0.72
## Seconds it burns for, and it stays after that for its last sound to die away.
const BURN_TIME := 2.0
const OVER_AFTER := 1.5
## Seconds light takes to break out all over it.
const SPLIT_TIME := 1.6
const SOULS := 7
## Metres its heart lies over the ground and ahead of its feet once it is down.
const HEART_DOWN := Vector2(1.0, 1.5)

var _lord: DemonLord
var _age := 0.0
## [second, what happens], in order.
var _beats: Array[Array] = []
## What its body is made of from now on, one for each colour it had.
var _ash: Dictionary[Material, ShaderMaterial] = {}
var _leaks: Array[AbyssSparks] = []
var _breast: Node3D
## It only looks dead: it burns no further than that, and undo() takes all of it back.
var _is_false := false
## [mesh, surface, the material laid over it before].
var _skins: Array[Array] = []


func start(lord: DemonLord, is_false: bool = false) -> void:
	name = "Death"
	_is_false = is_false
	_lord = lord
	lord.add_child(self)
	lord.lift = 0.0
	_breast = lord.model().find_child("Body", true, false) as Node3D
	_turn_to_ash()
	_struck()
	if _is_false:
		_beats = [[KNEES_AT, _on_its_knees], [HEART_AT, _heart_races], [DOWN_AT, _comes_down], [FALSE_BURN_AT, _catches_fire]]
		return
	_beats = [[KNEES_AT, _on_its_knees], [HEART_AT, _heart_races], [DOWN_AT, _comes_down], [BURN_AT, _catches_fire],
			[BURN_AT + BURN_TIME, _last_fire], [BURN_AT + BURN_TIME + OVER_AFTER, lord.queue_free]]
	for i in SOULS:
		_beats.append([BURN_AT + 0.25 + (BURN_TIME - 0.5) * i / SOULS, _free_a_soul.bind(i)])
	_beats.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## It stops where it is: from now on show_ash() says how much of it is ash.
func hand_over() -> void:
	set_process(false)
	for leak in _leaks:
		leak.flow(false)


func show_ash(share: float) -> void:
	_paint_ash(share, share * FALSE_BURNT)


## Its body as it was before it fell.
func undo() -> void:
	set_process(false)
	for skin in _skins:
		if is_instance_valid(skin[0]):
			(skin[0] as MeshInstance3D).set_surface_override_material(skin[1], skin[2])
	for leak in _leaks:
		leak.queue_free()
	queue_free()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(_lord)
	while not _beats.is_empty() and _age >= _beats[0][0]:
		(_beats.pop_front()[1] as Callable).call()
	var burnt := clampf((_age - BURN_AT) / BURN_TIME, 0.0, 1.0)
	if _is_false:
		burnt = clampf((_age - FALSE_BURN_AT) / FALSE_BURN_TIME, 0.0, 1.0) * FALSE_BURNT
	_paint_ash(smoothstep(0.0, SPLIT_TIME, _age) * (0.82 + 0.18 * sin(_age * 11.0)), burnt)


func _paint_ash(split: float, burnt: float) -> void:
	for ash: ShaderMaterial in _ash.values():
		ash.set_shader_parameter(&"heart", _heart())
		ash.set_shader_parameter(&"split", split)
		ash.set_shader_parameter(&"burnt", burnt)


func _heart() -> Vector3:
	return _breast.to_global(Vector3(0.0, 1.0, 0.3)) if _breast != null else _lord.breast()


func _level() -> Node:
	return _lord.get_parent()


func _look() -> DemonFxLook:
	return _lord.look_of_fx()


## Its flesh keeps its colour, and can split and burn; its eyes go out.
func _turn_to_ash() -> void:
	for mesh: MeshInstance3D in _lord.model().find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or mesh.is_in_group(HitReactionManager.NO_FLASH_GROUP):
			continue
		for i in mesh.mesh.get_surface_count():
			var was := mesh.get_active_material(i)
			_skins.append([mesh, i, mesh.get_surface_override_material(i)])
			if mesh.mesh.surface_get_material(i) == EYE:
				mesh.set_surface_override_material(i, DEAD_EYE)
				continue
			if not _ash.has(was):
				var ash := ASH.duplicate() as ShaderMaterial
				var skin := was as ShaderMaterial
				for value: StringName in [&"albedo_color", &"rim_color"]:
					var colour: Variant = skin.get_shader_parameter(value) if skin != null else null
					if colour != null:
						ash.set_shader_parameter(value, colour)
				_ash[was] = ash
			mesh.set_surface_override_material(i, _ash[was])


func _struck() -> void:
	var at := _heart()
	AbyssFlash.light(_level(), at, _look(), 16.0, 7.0, 0.5)
	_lord.ripple(at, 7.0, _look())
	AbyssSparks.throw(_level(), AbyssSparks.Kind.EMBER, at, -_lord._facing() + Vector3.UP * 0.6, 34, _look(), 14.0, 50.0, 0.6)
	AbyssSparks.throw(_level(), AbyssSparks.Kind.SMOKE, at, -_lord._facing() + Vector3.UP * 0.4, 12, _look(), 5.0, 45.0, 0.6)
	_lord.feel(&"death_struck", true, at)
	# From now on fire and smoke leak out of it wherever it has split.
	for kind: AbyssSparks.Kind in [AbyssSparks.Kind.MOTE, AbyssSparks.Kind.SMOKE]:
		var leak := AbyssSparks.stream(_breast if _breast != null else _lord.model(), kind, 30 if kind == AbyssSparks.Kind.MOTE else 12, _look())
		leak.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		leak.emission_box_extents = Vector3(1.4, 1.5, 0.7)
		leak.position = Vector3.UP
		leak.initial_velocity_max = 1.8
		leak.flow(true)
		_leaks.append(leak)


func _on_its_knees() -> void:
	_lord.sound(&"kneel", _lord.global_position)
	var ahead := _lord._facing()
	for side: float in [-0.6, 0.6]:
		var at := _lord.feet() + ahead * 0.5 + ahead.cross(Vector3.UP) * side
		AbyssSparks.throw(_level(), AbyssSparks.Kind.SMOKE, at + Vector3.UP * 0.15, Vector3.UP * 0.4 + ahead, 6, _look(), 3.0, 80.0, 0.4)
	AbyssRupture.burst(_level(), _lord.feet() + ahead * 0.5, 1.8, 5, _look(), 0.6).with_stones(4, 6).smoulder(1.6)
	_lord.feel(&"death_knees", true, _lord.global_position)


func _heart_races() -> void:
	for i in 3:
		_beats.push_front([_age + 0.05 + 0.24 * (2 - i), func() -> void:
			_lord.sound(&"heart", _heart())
			_lord.model().feed_core(0.4)
			_lord.ripple(_heart(), 3.0, _look())])
	AbyssSparks.gather(_level(), _heart(), 4.5, 0.75, 26, VIOLET)


func _comes_down() -> void:
	var at := _lord.feet() + _lord._facing() * HEART_DOWN.y * _lord.big()
	_lord.sound(&"fall_body", at)
	AbyssShock.roll(_level(), at + Vector3.UP * 0.05, 7.0, _look(), 0.9, 0.55)
	AbyssRupture.burst(_level(), at, 3.6, 8, _look(), 0.9).with_stones(10, 14).smoulder(3.2)
	AbyssSparks.throw(_level(), AbyssSparks.Kind.SMOKE, at + Vector3.UP * 0.2, Vector3.UP * 0.5, 14, _look(), 5.0, 90.0, 1.2)
	_lord.feel(&"death_falls", true, at)


func _catches_fire() -> void:
	_lord.sound(&"burn_out", _heart())
	for leak in _leaks:
		leak.initial_velocity_max = 3.4
	# Low fire all along the body where it lies, dying down as there is less of it.
	var from := _lord.feet() - _lord._facing() * 1.6
	AbyssBlaze.strip(_level(), from, _lord._facing(), 6.4, 3.4, _look(), BURN_TIME + 0.2, 0.7, 1.7)


## One of those it ate, up and away.
func _free_a_soul(i: int) -> void:
	var soul := SOUL.instantiate() as LordGhost
	_level().add_child(soul)
	var out := Vector3.BACK.rotated(Vector3.UP, i * 2.4)
	soul.clings = 0.0
	soul.fly(_heart() + out * 0.6, _heart() + out * 3.6 + Vector3.UP * randf_range(8.0, 11.0), 0.0, randf_range(1.2, 1.6))
	AbyssSparks.throw(_level(), AbyssSparks.Kind.MOTE, _heart(), Vector3.UP, 6, VIOLET, 3.0, 50.0, 0.8)


func _last_fire() -> void:
	for leak in _leaks:
		leak.flow(false)
	var at := _lord.feet() + _lord._facing() * HEART_DOWN.y * _lord.big()
	_lord.model().hide()
	AbyssFire.rise(_level(), at, 9.0, 1.4, _look(), 1.1)
	AbyssFire.rise(_level(), at, 4.0, 2.2, VIOLET, 0.8)
	AbyssShock.roll(_level(), at + Vector3.UP * 0.05, 9.0, VIOLET, 1.0, 0.7)
	AbyssFlash.light(_level(), at + Vector3.UP * HEART_DOWN.x * _lord.big(), _look(), 20.0, 8.0, 0.8)
	_lord.ripple(at + Vector3.UP * HEART_DOWN.x * _lord.big(), 11.0, VIOLET)
	AbyssSparks.throw(_level(), AbyssSparks.Kind.MOTE, at + Vector3.UP, Vector3.UP, 40, _look(), 8.0, 45.0, 1.4)
	AbyssSparks.throw(_level(), AbyssSparks.Kind.SMOKE, at + Vector3.UP, Vector3.UP, 16, _look(), 4.0, 60.0, 1.4)
	_lord.feel(&"death_burns", true, at)
