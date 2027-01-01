class_name AllyFigure
extends Node3D
## An ally hero as it stands about in the tavern: only its model out of the hero's scene, which walks, turns and shakes
## its head. Its front looks along +Z.

const ANIM_IDLE := &"general/Idle_A"
const BLEND := 0.18
## What a click has to hit, before the figure's scale.
const BODY := AABB(Vector3(-0.55, 0.0, -0.45), Vector3(1.1, 1.95, 0.9))

## Sitting, waving and the like, which only some of the models bring along.
const PASTIMES := preload("res://contents/assets/characters/additional animations/Animations/gltf/Rig_Medium/Rig_Medium_Simulation.glb")
const ARRIVAL := preload("res://levels/menu_room/hero_arrival.tscn")

## Metres a second it walks, and seconds it takes to turn.
@export var walk_speed := 2.3
@export var turn_time := 0.25
## Seconds it takes to grow out of the light, and to go up in it.
@export var appear_time := 0.4
@export var vanish_time := 0.26

var data: AllyData
var walk_clip := &"move/Walking_A"

var _anim: AnimationPlayer
var _motion: Tween
var _showing: Tween
## Size of the model as it stands.
var _whole := Vector3.ONE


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
	if not made._anim.has_animation_library(&"simulation"):
		made._anim.add_animation_library(&"simulation", PASTIMES)
	return made


func _ready() -> void:
	_whole = (get_child(0) as Node3D).scale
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


## Does this over and over where it stands, whether or not the clip loops by itself.
func pose(clip: StringName) -> void:
	_anim.play(clip)
	_anim.seek(fmod(absf(hash(name)) * 0.001, _anim.current_animation_length), true)
	if _anim.get_animation(clip).loop_mode == Animation.LOOP_NONE:
		_anim.animation_finished.connect(func(done: StringName) -> void: _anim.play(done, BLEND))


## Comes out of a flash of light after a moment.
func appear(delay: float) -> void:
	hide()
	_restart_showing(delay)
	var body := get_child(0) as Node3D
	_showing.tween_callback(func() -> void:
		_flash()
		body.scale = _whole * Vector3(0.5, 0.05, 0.5)
		show())
	_showing.tween_property(body, ^"scale", _whole, appear_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Goes up in a flash of light after a moment.
func vanish(delay: float) -> void:
	if not visible:
		return
	_restart_showing(delay)
	_showing.tween_callback(_flash)
	_showing.tween_property(get_child(0), ^"scale", _whole * Vector3(0.05, 1.5, 0.05), vanish_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_showing.tween_callback(hide)


func _restart_showing(delay: float) -> void:
	if _showing != null:
		_showing.kill()
	_showing = create_tween()
	_showing.tween_interval(delay)


func _flash() -> void:
	var light := ARRIVAL.instantiate() as Node3D
	get_parent().add_child(light)
	light.transform = Transform3D(Basis.IDENTITY.scaled(scale), position)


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
