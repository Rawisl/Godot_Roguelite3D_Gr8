class_name ChainBoltFx
extends Node3D
## The bolt of Chain Bolt, drawn from a live ChainBoltSkill so the picture can never drift from the logic: each
## struck signal adds one leg, one MultiMesh instance of a jagged bolt (skill_chain_bolt.gdshader), six at most. The
## first leg starts at the commander's left paw, a jump runs from the enemy struck before to the next at chest
## height, and a repeat strike on one enemy (or a bolt that finds none) is a short bolt coming down on it. Every leg
## shows at once and fades out over the material's fade_life, and each is wider and brighter than the one before.
## A small flash grows at each strike. The last strike is the main beat (flash light, camera shake, hit stop, once),
## then a few small arcs crawl on the last enemy for ARC_LIFE seconds. Time is game time, so it holds on Pause;
## flicker 0 (Reduce flashing) keeps the bolt still, lowers the core and the flashes and drops half the arcs. Frees
## itself once the chain is over and everything has gone.

const SKILL_ID := &"chain_bolt"

@export var bolt_material: ShaderMaterial = preload("res://art/materials/skill_chain_bolt.tres")
@export_group("Shape")
## Width of the first and of the last leg in metres; the legs in between grow in equal steps.
@export var first_width := 0.5
@export var last_width := 1.1
## Brightness of the first and of the last leg.
@export var first_gain := 0.7
@export var last_gain := 1.3
## Height of the chest an enemy is struck at.
@export var chest_height := 1.0
## Where the left paw is: height, metres to the left of the commander and metres ahead of it.
@export var paw_height := 1.2
@export var paw_side := 0.35
@export var paw_ahead := 0.25
## Height a repeat bolt comes down from, and how far it leans to the side.
@export var drop_height := 3.0
@export var drop_lean := 0.8
@export_group("Sprites")
## The flash at a strike: size of the first and of the last, and seconds.
@export var flash_first_size := 0.8
@export var flash_last_size := 1.8
@export var flash_life := 0.2
@export_range(0.0, 1.0) var reduced_core := 0.6
@export_group("Arcs")
## Small arcs crawling on the last enemy: how many, seconds they last, their size, how far they circle and turn.
@export var arc_count := 6
@export var arc_life := 0.3
@export var arc_size := 0.28
@export var arc_radius := 0.45
@export var arc_turn := 14.0
@export var arc_rise := 1.2

var _skill: ChainBoltSkill
var _feel: SkillFeelFx
var _tier := 0
var _flicker := 1.0
var _time := 0.0
var _fade_life := 0.25
var _over := false
var _sprites: SkillSprites
var _legs_node: MultiMeshInstance3D
## One entry per leg: from, to (world), the fx second it struck, its index.
var _legs: Array[Dictionary] = []
var _light := Color.WHITE
var _core := Color.WHITE
var _rng := RandomNumberGenerator.new()


## skill is the live ChainBoltSkill; feel plays the main beat; flicker is 1, or 0 to keep the bolt still.
func setup(skill: ChainBoltSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	_rng.randomize()
	bolt_material = bolt_material.duplicate() as ShaderMaterial
	bolt_material.set_shader_parameter(&"flicker", flicker)
	_light = bolt_material.get_shader_parameter(&"light_color")
	_core = bolt_material.get_shader_parameter(&"core_color")
	_fade_life = float(bolt_material.get_shader_parameter(&"fade_life"))
	if flicker <= 0.0:
		_core = _core * reduced_core
		_core.a = 1.0
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_legs()
	skill.struck.connect(_on_struck)
	skill.finished.connect(_on_finished)


## The legs: one MultiMesh of ChainBoltSkill.STRIKES unit quads, none showing until a strike adds one.
func _build_legs() -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multi.mesh = quad
	multi.instance_count = ChainBoltSkill.STRIKES
	multi.visible_instance_count = 0
	multi.custom_aabb = AABB(Vector3(-300.0, -20.0, -300.0), Vector3(600.0, 60.0, 600.0))
	_legs_node = MultiMeshInstance3D.new()
	_legs_node.name = "Legs"
	_legs_node.multimesh = multi
	_legs_node.material_override = bolt_material
	_legs_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_legs_node.top_level = true
	add_child(_legs_node)
	_legs_node.global_transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if not _over and (_skill == null or not is_instance_valid(_skill)):
		_over = true
	_update_legs()
	if _over and not _sprites.busy() and _legs_gone():
		queue_free()


## True once every leg has faded out.
func _legs_gone() -> bool:
	for leg in _legs:
		if _time - float(leg.at) < _fade_life:
			return false
	return true


## A strike fell: adds its leg and flash.
func _on_struck(index: int, from_point: Vector3, to_point: Vector3, _damage_value: float, kind: ChainBoltSkill.Kind) -> void:
	if _legs.size() >= ChainBoltSkill.STRIKES:
		return
	var to := to_point + Vector3.UP * (chest_height if kind != ChainBoltSkill.Kind.GROUND else 0.05)
	var from := _leg_start(from_point, to, index, kind)
	_legs.append({"from": from, "to": to, "at": _time, "index": index})
	var share := float(index) / float(maxi(ChainBoltSkill.STRIKES - 1, 1))
	var size := lerpf(flash_first_size, flash_last_size, share)
	_sprites.spawn(SkillSprites.KIND_BURST, to, Vector3.ZERO, size, flash_life, _core)
	_update_legs()


## Where a leg starts: the left paw for the first one, the enemy struck before for a jump, above the target for the
## bolts that come down.
func _leg_start(from_point: Vector3, to: Vector3, index: int, kind: ChainBoltSkill.Kind) -> Vector3:
	if index == 0:
		return _paw_point(from_point)
	if kind == ChainBoltSkill.Kind.JUMP:
		return from_point + Vector3.UP * chest_height
	var lean := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)).normalized() * drop_lean
	return to + Vector3.UP * drop_height + lean


## The commander's left paw at point (the commander's feet): to its left and a little ahead of where it aims.
func _paw_point(point: Vector3) -> Vector3:
	var aim: Variant = _skill.caster.get(&"aim_dir") if _skill != null and is_instance_valid(_skill.caster) else null
	var ahead := Vector3(aim.x, 0.0, aim.z) if aim is Vector3 else Vector3.FORWARD
	ahead = ahead.normalized() if not ahead.is_zero_approx() else Vector3.FORWARD
	var left := Vector3.UP.cross(ahead)
	return point + Vector3.UP * paw_height + left * paw_side + ahead * paw_ahead


## The chain is over: the main beat when it struck an enemy, then the small arcs on the last one.
func _on_finished(point: Vector3, strikes: int) -> void:
	_over = true
	if strikes <= 0:
		return
	var at := point + Vector3.UP * chest_height
	_crawl_arcs(at)
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, at, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## A few small arcs circling the last enemy and rising along it, each for arc_life seconds.
func _crawl_arcs(at: Vector3) -> void:
	var count := arc_count if _flicker > 0.0 else int(arc_count * 0.5)
	for i in count:
		var angle := TAU * (float(i) + _rng.randf()) / float(maxi(count, 1))
		var turn := arc_turn * _rng.randf_range(0.7, 1.2) * (1.0 if i % 2 == 0 else -1.0)
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, at, null, arc_radius, angle, turn, 0.0, 0.0,
				_rng.randf_range(-0.4, 0.4), arc_rise * _rng.randf_range(-0.6, 0.6), arc_size * _rng.randf_range(0.8, 1.3),
				arc_life, _light if i % 2 == 0 else _core)


## Writes every leg to the multimesh: where it lies, how wide and bright it is, and how old.
func _update_legs() -> void:
	var multi := _legs_node.multimesh
	multi.visible_instance_count = _legs.size()
	for i in _legs.size():
		var leg := _legs[i]
		var from: Vector3 = leg.from
		var to: Vector3 = leg.to
		var share := float(leg.index) / float(maxi(ChainBoltSkill.STRIKES - 1, 1))
		var width := lerpf(first_width, last_width, share)
		var axis := to - from
		var across := axis.cross(Vector3.UP)
		across = across.normalized() if across.length() > 0.001 else Vector3.RIGHT
		var basis := Basis(axis, across * width, axis.cross(across).normalized())
		multi.set_instance_transform(i, Transform3D(basis, (from + to) * 0.5))
		multi.set_instance_custom_data(i, Color(_time - float(leg.at), lerpf(first_gain, last_gain, share), float(leg.index) * 7.13, 0.0))
