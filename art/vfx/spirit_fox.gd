class_name SpiritFox
extends Node3D
## A ghost fox of the Spirit Fox card: a three-tailed fox of blue fire that runs at the commander's side (side_offset). As its next hunt comes near
## it grows, brightens and crouches; then it springs at an enemy in an arc with a trail of fire behind it, and comes back running.
## Time is game time.

const FIRE := preload("res://art/materials/passive_spirit_fox.tres")
## The hips, the hind ones first: a pair a moment apart, front and hind against each other.
const HIPS: Array[Vector3] = [Vector3(-0.075, 0.47, 0.26), Vector3(0.075, 0.47, 0.26), Vector3(-0.08, 0.47, -0.12), Vector3(0.08, 0.47, -0.12)]
const TRAIL := preload("res://art/materials/passive_trail_fox.tres")

@export var side_offset := Vector3(1.35, 0.0, 0.25)
@export var follow_speed := 6.0
@export var pounce_speed := 24.0
@export var pounce_height := 1.2
## Seconds it gathers itself before it leaves the ground, out of the seconds until the bite.
@export var crouch_time := 0.12
@export var stride_speed := 13.0
## Size just after a hunt and right before the next.
@export var small := 0.95
@export var big := 1.3
@export var ember_color := Color(0.3, 0.7, 1.0)
@export var ember_gap := 0.09
@export var trail_width := 0.55
@export var trail_life := 0.3

var master: Node3D
## How near the next hunt is, 0 to 1.
var charge := 0.0
var _body: MeshInstance3D
var _legs: MultiMesh
var _sprites: SkillSprites
var _trail: PassiveRibbon
var _anchor: Node3D
var _time := 0.0
var _stride := 0.0
var _pace := 0.0
var _ember_wait := 0.0
## The pounce: {prey (untyped: may be freed), from, to, age, time}; empty while it follows.
var _leap := {}


func _ready() -> void:
	top_level = true
	_sprites = SkillSprites.new()
	_sprites.top_level = true
	add_child(_sprites)
	var fire := FIRE.duplicate() as ShaderMaterial
	_body = _part(PassiveShapes.fox(), fire, Vector3.ZERO)
	# The four legs in one draw call.
	_legs = MultiMesh.new()
	_legs.transform_format = MultiMesh.TRANSFORM_3D
	_legs.mesh = PassiveShapes.fox_leg()
	_legs.instance_count = HIPS.size()
	var legs := MultiMeshInstance3D.new()
	legs.multimesh = _legs
	legs.material_override = fire
	legs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	legs.custom_aabb = AABB(Vector3(-0.6, -0.2, -0.8), Vector3(1.2, 1.2, 1.6))
	add_child(legs)
	if is_instance_valid(master):
		global_position = master.global_position + side_offset


func _part(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	node.position = at
	add_child(node)
	return node


## Foxes that run together are each a third of a stride and a breath apart; nth is which one this is.
func step_ahead(nth: int) -> void:
	_stride = TAU * nth / 3.0
	_time = 1.7 * nth


## Leaps at prey. Returns the game seconds until it bites.
func pounce(prey: Node3D) -> float:
	var time := crouch_time + maxf(global_position.distance_to(prey.global_position) / pounce_speed, 0.1)
	_leap = {"prey": prey, "from": global_position, "to": prey.global_position, "age": 0.0, "time": time}
	return time


func is_pouncing() -> bool:
	return not _leap.is_empty()


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if not is_instance_valid(master):
		return
	var before := global_position
	if is_pouncing():
		_fly(delta)
	else:
		_follow(delta)
	var way := global_position - before
	way.y = 0.0
	_pace = lerpf(_pace, clampf(way.length() / maxf(delta, 0.0001) / 5.0, 0.0, 1.0), minf(1.0, delta * 10.0))
	if way.length() > 0.004:
		rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), minf(1.0, delta * 12.0))
	scale = Vector3.ONE * lerpf(small, big, charge)
	_run(delta)
	var fire := _body.material_override as ShaderMaterial
	fire.set_shader_parameter(&"game_time", _time)
	fire.set_shader_parameter(&"heat", 1.0 if is_pouncing() else charge * charge * 0.7)
	_ember_wait -= delta
	if _ember_wait <= 0.0:
		_ember_wait = ember_gap
		var tail := global_transform * Vector3(sin(_time * 5.0) * 0.25, 1.05, 0.95)
		_sprites.spawn(SkillSprites.KIND_SPARK, tail, Vector3.UP * 0.7, 0.1, 0.45, ember_color, 1.0)


func _fly(delta: float) -> void:
	_leap.age = float(_leap.age) + delta
	var age := float(_leap.age)
	var from: Vector3 = _leap.from
	var prey = _leap.prey
	if is_instance_valid(prey):
		_leap.to = prey.global_position
	var to: Vector3 = _leap.to
	if age < crouch_time:
		# It turns to its prey and sinks on its haunches.
		_body.rotation.x = -0.22 * age / crouch_time
		rotation.y = lerp_angle(rotation.y, atan2(from.x - to.x, from.z - to.z), minf(1.0, delta * 25.0))
		global_position = from - Vector3.UP * 0.1 * age / crouch_time
		return
	if _trail == null:
		_leave_ground()
	var share := clampf((age - crouch_time) / maxf(float(_leap.time) - crouch_time, 0.01), 0.0, 1.0)
	# Slow off the ground, fastest as it strikes.
	var gone := share * share * 0.45 + share * 0.55
	global_position = from.lerp(to, gone) + Vector3.UP * sin(PI * gone) * pounce_height
	_body.rotation.x = lerpf(0.3, -0.4, gone)
	if share >= 1.0:
		_land()


func _leave_ground() -> void:
	_anchor = Node3D.new()
	add_child(_anchor)
	_anchor.position = Vector3(0.0, 0.6, 0.3)
	_trail = PassiveRibbon.follow(self, _anchor, TRAIL, trail_width * scale.x, trail_life)
	for i in 5:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 5.0)
		_sprites.spawn(SkillSprites.KIND_GLOW, global_position + out * 0.2, out * 1.8 + Vector3.UP * 0.5, 0.45, 0.35, ember_color, 3.0)


func _land() -> void:
	_leap = {}
	_body.rotation.x = 0.0
	# The trail runs out by itself once its anchor is gone.
	if is_instance_valid(_anchor):
		_anchor.queue_free()
	_anchor = null
	_trail = null


func _follow(delta: float) -> void:
	var facing: Vector3 = master.call(&"model_facing") if master.has_method(&"model_facing") else Vector3.FORWARD
	var spot := master.global_position + Basis(Vector3.UP, atan2(-facing.x, -facing.z)) * side_offset
	global_position = global_position.lerp(spot, 1.0 - exp(-follow_speed * delta))
	if _pace < 0.08:
		rotation.y = lerp_angle(rotation.y, atan2(-facing.x, -facing.z), minf(1.0, delta * 4.0))


## A gallop: the pairs swing against each other and the body rocks over them. Standing, it breathes.
func _run(delta: float) -> void:
	_stride += delta * stride_speed * maxf(_pace, 0.0)
	var flying := is_pouncing() and float(_leap.age) >= crouch_time
	for i in HIPS.size():
		var hind := i < 2
		var beat := sin(_stride + (0.0 if hind else PI * 0.85) + 0.45 * (i % 2))
		var swing := (-0.9 if hind else 1.0) if flying else beat * 0.85 * _pace
		_legs.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, swing), HIPS[i]))
	if not is_pouncing():
		_body.position.y = absf(sin(_stride)) * 0.09 * _pace + sin(_time * 2.2) * 0.012
		_body.rotation.x = sin(_stride + 0.7) * 0.1 * _pace - charge * charge * 0.08
