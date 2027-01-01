class_name VortexGrenadeSkill
extends ThrownBombSkill
## The Archer's vortex grenade, after the gravity shell of the cannon (GravityShot): where it lands it opens a field for
## duration seconds that drags the enemies in it to its middle and deals damage to each in HITS even parts. It never
## explodes. Bosses and units nothing can push take the damage but stay put.

const HITS := 4
## The pull moves enemies in steps of this many game seconds.
const PULL_STEP := 0.05
const PULL_STOP := 0.5
const FLOAT_HEIGHT := 1.1
const LIFT := 0.07
const FIELD_MATERIAL := preload("res://art/materials/tower_gravity_field.tres")

var _field: MeshInstance3D
var _age := 0.0
var _next_pull := 0.0
var _hits_done := 0


func _land() -> void:
	EventBus.sfx_requested.emit(&"tower_gravity_field", global_position, -1)
	_ball.position = Vector3.UP * FLOAT_HEIGHT
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * value(&"radius") * 2.0
	_field = MeshInstance3D.new()
	_field.mesh = plane
	_field.material_override = FIELD_MATERIAL
	_field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_field.position.y = LIFT
	add_child(_field)
	ShaderParams.set_param(_field, &"radius", value(&"radius"))
	_draw(0.0)


func _after(delta: float) -> bool:
	_age += delta
	var time := value(&"duration")
	var share := clampf(_age / time, 0.0, 1.0)
	_draw(share)
	# Every step that came due, as one slide: a second slide in the same tick would replace the first.
	var steps := 0
	while _next_pull <= _age and _next_pull < time:
		_next_pull += PULL_STEP
		steps += 1
	if steps > 0:
		TimedSkill.pull_towards(targets_in_circle(global_position, value(&"radius")), global_position,
				value(&"pull_speed") * PULL_STEP * steps, PULL_STEP * steps, PULL_STOP)
	# One part at the end of each equal slice of the time.
	while _hits_done < mini(floori(share * HITS + 0.001), HITS):
		_hits_done += 1
		for enemy in targets_in_circle(global_position, value(&"radius")):
			hit(enemy, value(&"damage") / HITS, TimedSkill.flat_dir(enemy.global_position, self))
	return share < 1.0


func _draw(share: float) -> void:
	# Opens fast, closes fast.
	var open := smoothstep(0.0, 0.12, share) * (1.0 - smoothstep(0.88, 1.0, share))
	_ball.scale = Vector3.ONE * lerpf(1.0, 1.9, open) * maxf(1.0 - smoothstep(0.9, 1.0, share), 0.01)
	ShaderParams.set_param(_field, &"game_time", _age)
	ShaderParams.set_param(_field, &"fade", open)
