class_name ThunderBolts
extends Node3D
## The columns of lightning the lightning sword's dragon calls down (ThunderDragon). Each strikes one place, and as
## it lands every enemy whose hurt box lies within its radius takes one hit of it. Every column hurts by itself, so
## where enemies stand close together two of them overlap and hurt twice. The hits do not push, stagger or start a
## chain. The looks are the ThunderColumn children, the longest unused one first.

## Seconds from the call to the hits: the column is on the ground by then (thunder_sword_column.gdshader).
const LAND_TIME := 0.06

## Metres above the ground an enemy may be touched.
@export var hit_height := 2.0
@export var sounds: Array[AudioStream] = []
## Seconds between two sounds of columns, at the least.
@export var sound_every := 0.09

var _due: Array[Column] = []
var _circle := CylinderShape3D.new()
var _query: HitboxQuery
var _looks: Array[ThunderColumn] = []
var _since_sound := INF
var _last_sound := 0

@onready var _audio := $Sound as AudioStreamPlayer


class Column:
	var at := Vector3.ZERO
	var radius := 0.0
	var raw := 0.0
	var dealt_mult := 1.0
	var damage_type := Enums.DamageType.MAGIC
	var source: Node3D
	var age := 0.0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_query = SkillGeometry.make_query(_circle, &"thunder_bolts")
	for child in get_children():
		if child is ThunderColumn:
			_looks.append(child)
	set_physics_process(false)


## Calls a column down on a place on the ground, for source.
func call_down(at: Vector3, radius: float, raw: float, dealt_mult: float, damage_type: Enums.DamageType, source: Node3D) -> void:
	var column := Column.new()
	column.at = at
	column.radius = radius
	column.raw = raw
	column.dealt_mult = dealt_mult
	column.damage_type = damage_type
	column.source = source
	_due.append(column)
	set_physics_process(true)
	var look: ThunderColumn = _looks.pop_front()
	_looks.append(look)
	look.strike(at, radius)


func _process(delta: float) -> void:
	_since_sound += delta


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	for column in _due:
		column.age += delta
		if column.age >= LAND_TIME:
			_land(column)
	_due = _due.filter(func(column: Column) -> bool: return column.age < LAND_TIME)
	if _due.is_empty():
		set_physics_process(false)


func _land(column: Column) -> void:
	_sound()
	var world := get_world_3d()
	if world == null or column.radius <= 0.0 or column.raw <= 0.0 or not is_instance_valid(column.source):
		return
	_circle.radius = column.radius
	_circle.height = hit_height
	for enemy in SkillGeometry.damageable(_query.hit(world.direct_space_state, SkillGeometry.standing_transform(column.at, hit_height))):
		var info := DamageInfo.outgoing(column.raw, column.dealt_mult, column.damage_type, column.source)
		info.is_weapon_effect = true
		info.is_area = true
		enemy.call(&"take_damage", info)


func _sound() -> void:
	if sounds.is_empty() or _since_sound < sound_every:
		return
	_since_sound = 0.0
	_last_sound = (_last_sound + randi_range(1, maxi(sounds.size() - 1, 1))) % sounds.size()
	_audio.stream = sounds[_last_sound]
	_audio.pitch_scale = randf_range(1.0 - SwordFx.SKILL_SFX.PITCH_JITTER, 1.0 + SwordFx.SKILL_SFX.PITCH_JITTER)
	_audio.play()
