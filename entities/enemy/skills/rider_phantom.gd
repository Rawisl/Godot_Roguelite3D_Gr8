extends Node3D
## The ghost of a Rider: it appears where the charge began, warns a strip toward where the commander
## stands then, rides that line once and fades. It lives in the world and outlives the rider.

const MODEL_SCENE := preload("res://contents/assets/characters/enemy and boss/rider/rider_model.tscn")
const Fx := preload("res://art/vfx/enemy_move_fx.gd")
const MATERIAL := preload("res://art/materials/enemy_shade_phantom.tres")
const WIND_LOOK := preload("res://art/materials/enemy_wind_phantom.tres")
## Share of the body that stays smoke once it has taken shape.
const SMOKE := 0.22
const WARNING := &"enemy_charge"

## Seconds of fading out after the charge.
@export var fade_time := 0.3

var width := 0.0
var speed := 0.0
var damage := 0
var knockback := 0.0
var damage_type := Enums.DamageType.PHYSICAL

var _source: Node = null
var _from := Vector3.ZERO
var _end := Vector3.ZERO
var _way := Vector3.FORWARD
var _windup := 0.0
var _age := 0.0
var _fade_left := 0.0
var _travelled := 0.0
## Whom the ride has already run over.
var _hit: Array[Node3D] = []
var _for_ally := false
## Id of the unit behind it, which may be gone by the time it hits.
var _unit_id: StringName = &""
var _material: ShaderMaterial
var _wind: MeshInstance3D


## Call before the phantom is added to the tree.
func setup(source: Node, from: Vector3, end: Vector3, windup: float, p_speed: float, p_width: float) -> void:
	_source = source
	_for_ally = BattleSide.is_ally(source)
	_unit_id = DamageInfo.enemy_id_of(source)
	_from = from
	_end = end
	_windup = windup
	speed = p_speed
	width = p_width
	var flat := Vector3(end.x - from.x, 0.0, end.z - from.z)
	if flat.length_squared() > 0.001:
		_way = flat.normalized()


func _ready() -> void:
	add_to_group(&"enemy_skill_object")
	global_position = _from
	rotation.y = atan2(_way.x, _way.z)
	_material = MATERIAL.duplicate() as ShaderMaterial
	_material.set_shader_parameter(&"dissolve", 1.0)
	var model := MODEL_SCENE.instantiate()
	add_child(model)
	for node in model.find_children("*", "GeometryInstance3D", true, false):
		var mesh := node as GeometryInstance3D
		mesh.material_override = _material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fade_left = fade_time
	EventBus.sfx_requested.emit(&"phantom_rise", _from, -1)
	if not _for_ally:
		EventBus.melee_telegraph_started.emit(WARNING, _from, _way, _length(), 0.0, width, _windup)


func _exit_tree() -> void:
	if _age < _windup:
		EventBus.telegraph_cancelled.emit(WARNING, _from)


func _physics_process(delta: float) -> void:
	tick(delta * TimeManager.arena_scale_for(self))


func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	_age += delta
	if _age < _windup:
		# Smoke rising into the shape of a rider.
		_material.set_shader_parameter(&"dissolve", lerpf(1.0, SMOKE, _age / _windup))
		return
	if _wind == null:
		EventBus.sfx_requested.emit(&"phantom_charge", _from, -1)
		_wind = Fx.wind(self, Vector3(0.0, 0.8, 1.5), 1.7, 6.5, WIND_LOOK)
	if _travelled >= _length():
		_fade_left -= delta
		var left := clampf(_fade_left / maxf(fade_time, 0.001), 0.0, 1.0)
		_material.set_shader_parameter(&"dissolve", lerpf(1.0, SMOKE, left))
		ShaderParams.set_param(_wind, &"fade", left)
		# It comes apart as it goes on, it does not stop first.
		global_position += _way * speed * 0.4 * delta
		if _fade_left <= 0.0:
			queue_free()
		return
	var next := minf((_age - _windup) * speed, _length())
	_strike(next - _travelled)
	_travelled = next
	Fx.blow(_wind, next)
	global_position = _from + _way * next


func _length() -> float:
	return Vector2(_end.x - _from.x, _end.z - _from.z).length()


## Hits the commander, or whomever else it rides at, once if this step of the ride passes over it.
func _strike(step: float) -> void:
	var from: Node = _source if is_instance_valid(_source) else null
	for foe in BattleSide.foes(get_tree(), _for_ally):
		var offset := foe.global_position - (_from + _way * _travelled)
		if foe in _hit or not SkillEnemy.in_strip(offset, _way, step + width * 0.5, width):
			continue
		_hit.append(foe)
		SkillEnemy.hurt_commander(foe, damage, damage_type, from, knockback, _way, false, false, _unit_id)
