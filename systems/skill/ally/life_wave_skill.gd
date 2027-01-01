class_name LifeWaveSkill
extends TimedSkill
## The Healer's green wave: a ring runs out over the ground from where it was cast to radius, and each enemy its front
## reaches is hit once with damage and slides push metres outward. Bosses and units no blow can move are only hit.

## Metres a second the front runs.
const SPEED := 14.0
## Game seconds a push takes.
const PUSH_TIME := 0.3
const FADE_TIME := 0.2
const RING_LIFT := 0.06
## Share of the ring's square its front runs to (reach of the ripple shader).
const EDGE_REACH := 0.93
const WAVE_MATERIAL := preload("res://art/materials/ally_heal_wave.tres")

var _ring: MeshInstance3D
var _reached: Dictionary[int, bool] = {}


func _ready() -> void:
	super._ready()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * value(&"radius") / EDGE_REACH
	_ring = MeshInstance3D.new()
	_ring.mesh = plane
	_ring.material_override = WAVE_MATERIAL
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = RING_LIFT
	add_child(_ring)
	ShaderParams.set_param(_ring, &"reach", EDGE_REACH)
	_draw_ring(0.0)


func _advance(from: float, to: float) -> bool:
	var radius := value(&"radius")
	_draw_ring(to)
	if from * SPEED < radius:
		for enemy in targets_in_circle(global_position, minf(to * SPEED, radius)):
			if _reached.has(enemy.get_instance_id()):
				continue
			_reached[enemy.get_instance_id()] = true
			hit(enemy, value(&"damage"), TimedSkill.flat_dir(global_position, enemy))
			if is_instance_valid(enemy):
				TimedSkill.push_out([enemy] as Array[Node3D], global_position, value(&"push"), PUSH_TIME)
	return to < radius / SPEED + FADE_TIME


func _draw_ring(at: float) -> void:
	var run := value(&"radius") / SPEED
	ShaderParams.set_param(_ring, &"progress", clampf(at / run, 0.0, 1.0))
	ShaderParams.set_param(_ring, &"fade", clampf(1.0 - (at - run) / FADE_TIME, 0.0, 1.0))
