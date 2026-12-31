class_name AllyFigure
extends Node3D
## An ally hero as it stands about in the tavern: only its model out of the hero's scene, which walks, turns and shakes
## its head. Its front looks along +Z.

const ANIM_IDLE := &"general/Idle_A"
const BLEND := 0.18
## What a click has to hit, before the figure's scale.
const BODY := AABB(Vector3(-0.55, 0.0, -0.45), Vector3(1.1, 1.95, 0.9))

## Metres a second it walks, and seconds it takes to turn.
@export var walk_speed := 2.3
@export var turn_time := 0.25

var data: AllyData
var walk_clip := &"move/Walking_A"

var _anim: AnimationPlayer
var _motion: Tween


static func of(hero: AllyData) -> AllyFigure:
	var made := AllyFigure.new()
	made.data = hero
	made.name = String(hero.id).to_pascal_case()
	var whole := hero.scene.instantiate()
	var model := whole.get_node(^"%AimPivot").get_child(0)
	model.owner = null
	model.get_parent().remove_child(model)
	whole.free()
	made.add_child(model)
	made._anim = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	return made


func _ready() -> void:
	_anim.play(ANIM_IDLE)
	# Not all of them breathe in step.
	_anim.seek(fmod(absf(hash(name)) * 0.001, _anim.current_animation_length), true)


## Puts it there at once.
func stand(at: Transform3D) -> void:
	_stop()
	position = at.origin
	rotation.y = at.basis.get_euler().y
	_anim.play(ANIM_IDLE, BLEND)


## Walks there and turns the way at looks. Returns the moment it stands.
func walk_to(at: Transform3D) -> void:
	_stop()
	var way := at.origin - position
	way.y = 0.0
	if way.length() < 0.05:
		stand(at)
		return
	_anim.play(walk_clip, BLEND)
	_motion = create_tween()
	_motion.tween_property(self, ^"rotation:y", rotation.y + angle_difference(rotation.y, atan2(way.x, way.z)), turn_time * 0.6)
	_motion.parallel().tween_property(self, ^"position", at.origin, way.length() / walk_speed)
	_motion.tween_callback(_anim.play.bind(ANIM_IDLE, BLEND))
	var last := at.basis.get_euler().y
	_motion.tween_method(func(weight: float) -> void: rotation.y = lerp_angle(rotation.y, last, weight), 0.0, 1.0, turn_time)
	await _motion.finished


## Turns on the spot to look this way.
func turn_to(yaw: float, time: float) -> void:
	_stop()
	_anim.play(ANIM_IDLE, BLEND)
	_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_motion.tween_property(self, ^"rotation:y", rotation.y + angle_difference(rotation.y, yaw), time)


## Seconds walk_to() takes to there.
func walk_time(at: Vector3) -> float:
	var way := at - position
	return Vector2(way.x, way.z).length() / walk_speed + turn_time


## No: it turns a little to one side and the other.
func refuse() -> void:
	_stop()
	var from := rotation.y
	_motion = create_tween()
	for side: float in [0.35, -0.35, 0.22, 0.0]:
		_motion.tween_property(self, ^"rotation:y", from + side, 0.09)


## Shows what it does with its weapon once.
func flourish() -> void:
	_anim.play(data.attack_clips[0], BLEND)
	_anim.queue(ANIM_IDLE)


func is_moving() -> bool:
	return _motion != null and _motion.is_running()


## Where its name floats.
func head() -> Vector3:
	return to_global(Vector3(0.0, 2.05, 0.0))


## Metres along a ray to it, INF when the ray misses.
func hit_by(from: Vector3, to: Vector3) -> float:
	var hit: Variant = BODY.intersects_segment(to_local(from), to_local(to))
	return from.distance_to(to_global(hit)) if hit != null else INF


func _stop() -> void:
	if _motion != null:
		_motion.kill()
	_motion = null
