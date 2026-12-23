extends Node3D
## A rain of arrows on a circle of ground, left in the world: it comes after delay seconds, lasts
## duration and hurts the commander inside in even ticks. It does not need its archer any more.

const ARROW_MATERIAL := preload("res://art/materials/enemy_arrow_rain.tres")
const ZONE_MATERIAL := preload("res://art/materials/enemy_arrow_rain_zone.tres")
const ARROW_COUNT := 28
const ARROW_SIZE := Vector3(0.05, 0.8, 0.05)
const FALL_FROM := 6.0
const FALL_SECONDS := 0.35

var radius := 1.0
var delay := 0.0
var duration := 1.0
var ticks := 1
var damage := 1
var damage_type := Enums.DamageType.PHYSICAL
var source: Node

var _time := 0.0
var _ticks_done := 0
var _arrows: MultiMeshInstance3D
var _zone: MeshInstance3D
var _spots: Array[Vector3] = []


func _ready() -> void:
	add_to_group(&"enemy_skill_object")
	_build_zone()
	_build_arrows()
	_show()


func _physics_process(delta: float) -> void:
	tick(delta * TimeManager.arena_scale_for(self))


func tick(delta: float) -> void:
	_time += delta
	while _ticks_done < ticks and _time >= delay + duration * _ticks_done / ticks:
		_ticks_done += 1
		_strike()
	if _time >= delay + duration:
		queue_free()
		return
	_show()


func _strike() -> void:
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	if hero == null:
		return
	var away := hero.global_position - global_position
	away.y = 0.0
	if away.length() > radius:
		return
	var from: Node = source if is_instance_valid(source) else null
	SkillEnemy.hurt_commander(hero, damage, damage_type, from, 0.0, away)


func _build_zone() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	disc.rings = 0
	_zone = MeshInstance3D.new()
	_zone.mesh = disc
	_zone.material_override = ZONE_MATERIAL
	_zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zone.position.y = 0.03
	add_child(_zone)


func _build_arrows() -> void:
	var shaft := BoxMesh.new()
	shaft.size = ARROW_SIZE
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = shaft
	mesh.instance_count = ARROW_COUNT
	for i in ARROW_COUNT:
		var turn := randf() * TAU
		_spots.append(Vector3(cos(turn), 0.0, sin(turn)) * radius * sqrt(randf()))
	_arrows = MultiMeshInstance3D.new()
	_arrows.multimesh = mesh
	_arrows.material_override = ARROW_MATERIAL
	_arrows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_arrows)


## The first arrows leave the sky just before the rain starts; each falls again and again.
func _show() -> void:
	_zone.visible = _time >= delay
	_arrows.visible = _time >= delay - FALL_SECONDS
	if not _arrows.visible:
		return
	for i in ARROW_COUNT:
		var fallen := fposmod((_time - delay) / FALL_SECONDS + float(i) / ARROW_COUNT, 1.0)
		var at := _spots[i] + Vector3.UP * FALL_FROM * (1.0 - fallen)
		_arrows.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
