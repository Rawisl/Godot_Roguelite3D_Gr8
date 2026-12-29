extends Node3D
## Burning ground an enemy leaves behind: it burns the commander standing in it every tick as damage
## over time and fades out at the end. It lives in the world, so it outlives the unit that left it.

const MATERIAL := preload("res://art/materials/enemy_fire_pool.tres")
## Room the flat mesh keeps outside the radius for the soft edge.
const EDGE_MARGIN := 0.2
const TIME_EPSILON := 0.0001

## Seconds of fading out at the end.
@export var fade_time := 0.5
## Height above the floor, enough not to flicker into it.
@export var lift := 0.06

var radius := 0.0
var seconds := 0.0
var tick_interval := 0.5
var damage := 0
## Left by a unit that fights for the commander: it burns the wild units.
var for_ally := false
## Id of the unit behind it, which may be gone by the time it hits.
var unit_id: StringName = &""

var _source: Node = null
var _age := 0.0
var _clock := 0.0
var _material: ShaderMaterial


## Call before the pool is added to the tree.
func setup(source: Node, p_radius: float, p_seconds: float, p_tick_interval: float, p_damage: int) -> void:
	_source = source
	for_ally = BattleSide.is_ally(source)
	unit_id = DamageInfo.enemy_id_of(source)
	radius = p_radius
	seconds = p_seconds
	tick_interval = maxf(p_tick_interval, 0.05)
	damage = p_damage


func _ready() -> void:
	add_to_group(&"enemy_skill_object")
	_material = MATERIAL.duplicate() as ShaderMaterial
	_material.set_shader_parameter(&"radius", radius)
	_material.set_shader_parameter(&"flicker", 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (radius + EDGE_MARGIN)
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.material_override = _material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position.y = lift
	add_child(mesh)


func _physics_process(delta: float) -> void:
	tick(delta * TimeManager.arena_scale_for(self))


func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	var step := minf(delta, seconds - _age)
	_age += delta
	_clock += step
	while _clock >= tick_interval - TIME_EPSILON:
		_clock -= tick_interval
		_burn()
	_material.set_shader_parameter(&"game_time", _age)
	_material.set_shader_parameter(&"fade", clampf((seconds - _age) / maxf(fade_time, 0.001), 0.0, 1.0))
	if _age >= seconds - TIME_EPSILON:
		queue_free()


func _burn() -> void:
	var from: Node = _source if is_instance_valid(_source) else null
	for foe in BattleSide.foes(get_tree(), for_ally):
		var away := foe.global_position - global_position
		away.y = 0.0
		if away.length() <= radius and foe.get(&"is_dodging") != true:
			SkillEnemy.hurt_commander(foe, damage, Enums.DamageType.MAGIC, from, 0.0, away, true, false, unit_id)
