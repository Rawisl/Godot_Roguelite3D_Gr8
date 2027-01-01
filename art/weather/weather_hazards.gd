class_name WeatherHazards
extends Node3D
## What the weather does besides its multipliers: lightning in the rain, tornadoes in the sandstorm, units lost in
## the fog and the aura of the blood moon. The numbers of the fight are in the WeatherData of the weather
## (data/weather/); the exports here shape how they look and move. Runs on game time.

const COLUMN_SCENE := preload("res://art/vfx/thunder_sword/thunder_columns.tscn")
const TORNADO_SCENE := preload("res://art/vfx/twin_blades/twin_tornado_field.tscn")
const FIGHTING: Array[StringName] = [&"COMBAT", &"BOSS_COMBAT"]
const TELEGRAPH := &"weather_bolt"
const MOST_AURAS := 64
## Height of the cylinder a bolt strikes in.
const HIT_HEIGHT := 4.0

## Strikes and tornadoes outside a fight too, for the weather test scene.
@export var always_on := false
@export var bolt_sounds: Array[AudioStream] = []
@export var tornado_funnel: Material
@export var tornado_wind: Material
@export var tornado_ground: Material
@export var tornado_glow: Material
## Width and height of the tornado next to one of the twin blades.
@export var tornado_size := Vector2(1.6, 1.4)
## Metres from the commander a tornado rises, at least and at most.
@export var tornado_from := Vector2(8.0, 13.0)
## Degrees off the line to the commander it sets out on, and how far it turns every tornado_turn_every seconds.
@export var tornado_aim_spread := 50.0
@export var tornado_turn := 20.0
@export var tornado_turn_every := 2.0
## Seconds between two pulls, and how long each one lasts.
@export var pull_every := 0.1
@export var pull_time := 0.25
## Seconds between two looks at who is lost in the fog, and the metres inside the clear circle a unit walks back in
## before it shows again, so one on the edge does not flicker.
@export var fog_every := 0.15
@export var fog_edge := 0.6
## Seconds a unit takes to fade into the fog, or out of it.
@export var fog_fade := 0.4
## Units whose fade starts in one frame when a fog takes many at once.
@export var fog_fades_a_frame := 6
## The flames behind a unit under the blood moon and the ring at its feet, which the view from above needs.
@export var aura_material: Material
@export var aura_ring_material: Material

var _data: WeatherData
var _state: StringName = &""
var _in_room := false
var _over := false
var _bolt_rng := RandomNumberGenerator.new()
var _tornado_rng := RandomNumberGenerator.new()
var _bolt_left := 0.0
## Bolts warned of and not yet struck: {"at": Vector3, "left": float}.
var _pending: Array[Dictionary] = []
var _columns: ThunderColumns
var _field: TwinTornadoField
var _tornado: TwinTornado
var _tornado_at := Vector3.ZERO
var _tornado_way := Vector3.ZERO
var _tornado_left := 0.0
var _turn_left := 0.0
var _pull_left := 0.0
var _held := 0.0
var _has_blinded := false
var _veil := FogVeil.new()
var _fog_left := 0.0
var _auras: MultiMeshInstance3D
var _aura_rings: MultiMeshInstance3D
var _audio := AudioStreamPlayer.new()

@onready var _weather := get_parent() as WeatherController


func _ready() -> void:
	_state = GameState.wave_state
	_veil.fade_time = fog_fade
	_veil.copies_a_frame = fog_fades_a_frame
	EventBus.enemy_spawned.connect(_on_enemy_spawned)
	add_child(_veil)
	add_child(BlindVeil.new())
	_audio.bus = &"SFX"
	add_child(_audio)
	EventBus.weather_changed.connect(_on_weather_changed)
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.hazard_trial_entered.connect(_on_room_entered)
	EventBus.hazard_trial_exited.connect(_on_room_left)
	EventBus.run_ended.connect(_on_run_ended)


func _exit_tree() -> void:
	_veil.restore_all()


func _physics_process(delta: float) -> void:
	if _data == null or _in_room or _over:
		return
	if _data.hides_units:
		_update_fog(delta)
	if _data.unit_aura:
		_update_auras()
	if not always_on and not FIGHTING.has(_state):
		return
	if _data.bolt_gap.y > 0.0:
		_update_bolts(delta)
	if _data.tornado_gap.y > 0.0:
		_update_tornado(delta)


## Takes away everything the weather put on the field, at once.
func clear() -> void:
	_clear_hazards()
	_veil.restore_all()


func _clear_hazards() -> void:
	_pending.clear()
	_drop_tornado()
	for layer: MultiMeshInstance3D in [_auras, _aura_rings]:
		if layer != null:
			layer.multimesh.visible_instance_count = 0


## A bolt at once, warned of as usual.
func strike_now() -> void:
	_warn_bolt()


func tornado_now() -> void:
	_drop_tornado()
	_raise_tornado()


## Whether the fog hides this unit now, for tests.
func is_hiding(unit: Enemy) -> bool:
	return _veil.is_hiding(unit)


func aura_count() -> int:
	return _auras.multimesh.visible_instance_count if _auras != null else 0


func pending_bolts() -> Array[Dictionary]:
	return _pending


func has_tornado() -> bool:
	return _tornado != null


func tornado_position() -> Vector3:
	return _tornado_at


## Puts the tornado at a place going way, in metres a second; it keeps that way until its next turn.
func steer_tornado(at: Vector3, way: Vector3) -> void:
	if _tornado == null:
		_raise_tornado()
	if _tornado == null:
		return
	_tornado_at = at
	_tornado_way = way
	_tornado.move(at, way)


## Keeps the tornado on its way, for tests.
func turn_off_turning() -> void:
	_turn_left = INF


func tornado_time_left() -> float:
	return _tornado_left


func _on_weather_changed(_id: StringName, wave_index: int) -> void:
	_clear_hazards()
	# Units lost in the fog of before come back as it lifts, not all at a blink.
	_veil.show_all()
	_data = _weather.get_stats()
	_over = false
	var seed_value := _run_seed()
	_bolt_rng.seed = hash([seed_value, "weather_bolt", wave_index])
	_tornado_rng.seed = hash([seed_value, "tornado", wave_index])
	_fog_left = 0.0
	if _data == null:
		return
	_bolt_left = _bolt_rng.randf_range(_data.bolt_gap.x, _data.bolt_gap.y)
	_tornado_left = _tornado_rng.randf_range(_data.tornado_gap.x, _data.tornado_gap.y)


func _on_state_changed(new_state: StringName, _old_state: StringName) -> void:
	_state = new_state
	# The warning rings are wiped on a change of state: no bolt lands without one.
	_pending.clear()
	if not always_on and not FIGHTING.has(new_state) and _tornado != null:
		_drop_tornado()


func _on_room_entered(_wave_index: int, _enemy_types: Array) -> void:
	_in_room = true
	clear()


func _on_room_left(_result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
	_in_room = false


func _on_run_ended(_end_type: StringName, _summary: Dictionary) -> void:
	_over = true
	clear()


func _commander() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D


func _units() -> Array[Enemy]:
	var units: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as Enemy
		if unit != null and not unit.is_dead and not unit.is_ally and not unit.in_hazard_room:
			units.append(unit)
	return units


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _in_town(commander: Node3D) -> bool:
	return commander.has_method(&"is_in_town") and commander.call(&"is_in_town")


static func _dodging(commander: Node3D) -> bool:
	return commander.has_method(&"has_iframe") and commander.call(&"has_iframe")


#region Lightning
func _update_bolts(delta: float) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i]["left"] -= delta
		if _pending[i]["left"] <= 0.0:
			var at: Vector3 = _pending[i]["at"]
			_pending.remove_at(i)
			_strike(at)
	_bolt_left -= delta
	if _bolt_left <= 0.0:
		_bolt_left = _bolt_rng.randf_range(_data.bolt_gap.x, _data.bolt_gap.y)
		_warn_bolt()


func _warn_bolt() -> void:
	var commander := _commander()
	if commander == null or _data == null or _data.bolt_radius <= 0.0:
		return
	var angle := _bolt_rng.randf() * TAU
	var reach := sqrt(_bolt_rng.randf()) * _data.bolt_near
	var at := commander.global_position + Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)
	if _bolt_rng.randf() < _data.bolt_on_enemy_chance:
		var units := _units()
		if not units.is_empty():
			at = units[_bolt_rng.randi_range(0, units.size() - 1)].global_position
	_pending.append({"at": at, "left": _data.bolt_warning})
	EventBus.telegraph_started.emit(TELEGRAPH, at, _data.bolt_radius, _data.bolt_warning)


func _strike(at: Vector3) -> void:
	if _columns == null:
		_columns = COLUMN_SCENE.instantiate() as ThunderColumns
		add_child(_columns)
	_columns.strike(at, _data.bolt_radius)
	if not bolt_sounds.is_empty():
		_audio.stream = bolt_sounds[_bolt_rng.randi_range(0, bolt_sounds.size() - 1)]
		_audio.play()
	var commander := _commander()
	var max_hp := 100.0
	if commander != null:
		var health := commander.get(&"health") as HealthComponent
		if health != null:
			max_hp = health.max_hp
			_strike_commander(commander, at)
	var shape := SkillGeometry.make_cylinder(_data.bolt_radius, HIT_HEIGHT)
	var query := SkillGeometry.make_query(shape)
	var struck := query.hit(get_world_3d().direct_space_state, SkillGeometry.standing_transform(at, HIT_HEIGHT))
	var amount := maxi(1, roundi(max_hp * _data.bolt_hp_share * _data.bolt_enemy_mult))
	for node in SkillGeometry.damageable(struck):
		var unit := node as Enemy
		if unit == null or unit.is_ally:
			continue
		var info := DamageInfo.new(amount, Enums.DamageType.MAGIC, null)
		info.is_area = true
		unit.take_damage(info)
		if not unit.is_dead:
			unit.apply_stun(_data.bolt_stun)


func _strike_commander(commander: Node3D, at: Vector3) -> void:
	if _in_town(commander) or _flat_distance(commander.global_position, at) > _data.bolt_radius:
		return
	var dodged := _dodging(commander)
	var info := DamageInfo.new(1, Enums.DamageType.MAGIC, null)
	info.hp_share = _data.bolt_hp_share
	info.is_area = true
	info.cause = &"lightning"
	commander.call(&"take_damage", info)
	if not dodged and not info.parried:
		commander.call(&"apply_stun", _data.bolt_stun)
#endregion


#region Tornado
func _update_tornado(delta: float) -> void:
	if _tornado == null:
		_tornado_left -= delta
		if _tornado_left <= 0.0:
			_raise_tornado()
		return
	_tornado_left -= delta
	if _tornado_left <= 0.0:
		_drop_tornado()
		return
	_turn_left -= delta
	if _turn_left <= 0.0:
		_turn_left = tornado_turn_every
		_tornado_way = _tornado_way.rotated(Vector3.UP, deg_to_rad(_tornado_rng.randf_range(-tornado_turn, tornado_turn)))
	_tornado_at += _tornado_way * delta
	_tornado.move(_tornado_at, _tornado_way)
	_hold_commander(delta)


func _raise_tornado() -> void:
	var commander := _commander()
	if commander == null or _data == null or _data.tornado_time <= 0.0:
		return
	if _field == null:
		_field = TORNADO_SCENE.instantiate() as TwinTornadoField
		add_child(_field)
		var looks := {^"Funnel": tornado_funnel, ^"Wind": tornado_wind, ^"Ground": tornado_ground, ^"Glow": tornado_glow}
		for path: NodePath in looks:
			(_field.get_node(path) as GeometryInstance3D).material_override = looks[path]
	var angle := _tornado_rng.randf() * TAU
	var out := Vector3(cos(angle), 0.0, sin(angle))
	_tornado_at = commander.global_position + out * _tornado_rng.randf_range(tornado_from.x, tornado_from.y)
	var spread := deg_to_rad(_tornado_rng.randf_range(-tornado_aim_spread, tornado_aim_spread))
	_tornado_way = (-out).rotated(Vector3.UP, spread) * _data.tornado_speed
	_tornado = _field.raise(_tornado_at, _tornado_way, tornado_size)
	_tornado_left = _data.tornado_time
	_turn_left = tornado_turn_every
	_pull_left = 0.0
	_held = 0.0
	_has_blinded = false


func _drop_tornado() -> void:
	if _tornado == null:
		return
	# Torn apart without the column of light, which belongs to the sword.
	_tornado.split()
	_tornado = null
	_held = 0.0
	if _data != null:
		_tornado_left = _tornado_rng.randf_range(_data.tornado_gap.x, _data.tornado_gap.y)


func _hold_commander(delta: float) -> void:
	var commander := _commander()
	if commander == null or _in_town(commander):
		_held = 0.0
		return
	var distance := _flat_distance(commander.global_position, _tornado_at)
	_pull_left -= delta
	if _pull_left <= 0.0 and distance <= _data.tornado_pull_radius and commander.has_method(&"apply_pull"):
		_pull_left = pull_every
		commander.call(&"apply_pull", _tornado_at, _data.tornado_pull_speed, pull_time)
	if distance > _data.tornado_hold_radius or _dodging(commander):
		_held = 0.0
		return
	_held += delta
	if _held >= _data.tornado_blind_after and not _has_blinded:
		_has_blinded = true
		_held = 0.0
		EventBus.commander_blinded.emit(_data.tornado_blind)
#endregion


#region Fog and blood moon
func _update_fog(delta: float) -> void:
	_fog_left -= delta
	if _fog_left > 0.0:
		return
	_fog_left = fog_every
	var commander := _commander()
	if commander == null:
		return
	var reach := _weather.clear_radius()
	for unit in _units():
		var distance := _flat_distance(unit.global_position, commander.global_position)
		if unit.is_boss() or distance < reach - fog_edge:
			_veil.show_unit(unit)
		elif distance > reach:
			_veil.hide_unit(unit)


## One that comes into being out of sight is never seen first: it does not wait for the next look, nor fade.
func _on_enemy_spawned(node: Node) -> void:
	if _data == null or not _data.hides_units or _in_room or _over:
		return
	var unit := node as Enemy
	var commander := _commander()
	if unit == null or commander == null or unit.is_boss() or unit.is_ally or unit.in_hazard_room:
		return
	if _flat_distance(unit.global_position, commander.global_position) > _weather.clear_radius():
		_veil.hide_unit_at_once(unit)


func _update_auras() -> void:
	if _auras == null:
		var upright := QuadMesh.new()
		upright.size = Vector2.ONE
		_auras = _make_auras(upright, aura_material)
		var flat := PlaneMesh.new()
		flat.size = Vector2.ONE
		_aura_rings = _make_auras(flat, aura_ring_material)
	var count := 0
	for unit in _units():
		if count >= MOST_AURAS:
			break
		if unit.in_dark:
			continue
		var size := unit.elite_aura_size()
		var shape := Basis.from_scale(Vector3(size.x * 2.0, size.y, 1.0))
		_auras.multimesh.set_instance_transform(count,
				Transform3D(shape, unit.global_position + Vector3.UP * size.y * 0.5))
		var floor_shape := Basis.from_scale(Vector3(size.x * 2.0, 1.0, size.x * 2.0))
		_aura_rings.multimesh.set_instance_transform(count, Transform3D(floor_shape, unit.global_position))
		count += 1
	_auras.multimesh.visible_instance_count = count
	_aura_rings.multimesh.visible_instance_count = count


## One layer of the aura, drawn in one call for every unit.
func _make_auras(mesh: Mesh, material: Material) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = MOST_AURAS
	many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The instances move every frame and cover the whole field.
	node.custom_aabb = AABB(Vector3(-200.0, -10.0, -200.0), Vector3(400.0, 40.0, 400.0))
	add_child(node)
	return node
#endregion


func _run_seed() -> int:
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	return run_state.run_seed if run_state != null else 0
