class_name ThrownBombSkill
extends TimedSkill
## A ball an ally throws at a spot, where it goes off once: the ball and the meteor of the Mage and the grenade of the
## Archer. Every enemy within radius is hit with damage, and with push it slides away. Those of the Mage are of fire or of ice
## (icy), which the caster draws: fire sets on fire for burn_damage, ice freezes for freeze seconds. Bosses are only hit, and burn.
## The meteor comes down from the sky, with a ring on the floor while it falls.
## It sits on the spot from the start. VortexGrenadeSkill does something else once the ball is down.

## Game seconds of the cast before the ball leaves the hand, and how high it does.
const RELEASE := 0.22
const HAND := 1.25
const PUSH_TIME := 0.25
const SPARKS := 28
## How far to the side of the spot a meteor starts, as a share of its drop.
const SLANT := 0.35
const RING_LIFT := 0.05
const RING_MARGIN := 1.0
const BLAST := preload("res://art/vfx/cannon_blast.tscn")
## For each skill: metres a second and metres of the arc, or how high it drops from and for how long; the ball and its size, and the colours of its trail and burst.
const LOOKS: Dictionary[StringName, Dictionary] = {
	&"ally_element_ball": {"speed": 14.0, "arc": 0.8, "size": 1.7, "flat": true, "ball": preload("res://art/materials/ally_fire_ball.tres"),
		"hot": Color("#FFE58C"), "main": Color("#FF6A1A")},
	&"ally_element_meteor": {"drop": 15.0, "time": 1.0, "size": 4.2, "flat": true, "ball": preload("res://art/materials/ally_fire_ball.tres"),
		"ring": preload("res://art/materials/ally_meteor_ring.tres"), "hot": Color("#FFE58C"), "main": Color("#FF6A1A")},
	&"ally_grenade": {"speed": 12.0, "arc": 3.0, "size": 0.2, "flat": false, "ball": preload("res://art/materials/ally_grenade.tres"),
		"hot": Color("#FFF0C0"), "main": Color("#FFA53A")},
	&"ally_vortex_grenade": {"speed": 12.0, "arc": 3.5, "size": 0.32, "flat": false, "ball": preload("res://art/materials/tower_gravity_ball.tres"),
		"hot": Color("#E6D2FF"), "main": Color("#9A5CFF")},
}
## What is other in a ball of ice.
const ICE := {"ball": preload("res://art/materials/ally_frost_ball.tres"), "ring": preload("res://art/materials/ally_blizzard_ring.tres"),
		"hot": Color("#EAFBFF"), "main": Color("#6CCBFF")}

var icy := false
var landed := false

var _look: Dictionary
var _from := Vector3.INF
var _flight := 0.1
var _ball: MeshInstance3D
var _ring: MeshInstance3D
var _sprites: SkillSprites
var _blast: CannonBlast


func _init(p_icy := false) -> void:
	icy = p_icy


## Game seconds from the cast until the ball of a skill is down on a spot so many metres away, for whoever aims it.
static func time_to(id: StringName, distance: float) -> float:
	var look := LOOKS[id]
	return RELEASE + (float(look.time) if look.has("drop") else maxf(0.15, distance / float(look.speed)))


func _ready() -> void:
	super._ready()
	_look = LOOKS[data.id].duplicate()
	if icy:
		_look.merge(ICE, true)
	_ball = MeshInstance3D.new()
	if _look.flat:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * float(_look.size) * 2.0
		_ball.mesh = quad
	else:
		var sphere := SphereMesh.new()
		sphere.radius = _look.size
		sphere.height = float(_look.size) * 2.0
		sphere.radial_segments = 16
		sphere.rings = 8
		_ball.mesh = sphere
	_ball.material_override = _look.ball
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.visible = false
	add_child(_ball)
	_sprites = SkillSprites.new()
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	add_child(_sprites)


func _process(delta: float) -> void:
	_sprites.advance(delta)


func _advance(from: float, to: float) -> bool:
	if landed:
		return _after(to - from)
	if to < RELEASE:
		return not caster.has_method(&"can_be_fought") or caster.call(&"can_be_fought")
	if not _from.is_finite():
		if _look.has("drop"):
			_from = global_position + Vector3(-SLANT, 1.0, 0.0) * float(_look.drop)
			_show_ring()
		else:
			_from = caster.global_position + Vector3.UP * maxf(HAND, float(_look.size) * 0.8)
		_flight = time_to(data.id, Vector2(global_position.x - _from.x, global_position.z - _from.z).length()) - RELEASE
		_ball.visible = true
	var k := (to - RELEASE) / _flight
	if k < 1.0:
		# A big ball stops before it sinks into the floor.
		var to_point := global_position + Vector3.UP * (float(_look.size) * 0.4 if _look.flat else 0.0)
		# A meteor falls faster and faster.
		_ball.global_position = _from.lerp(to_point, k * k) if _look.has("drop") \
				else _from.lerp(to_point, k) + Vector3.UP * 4.0 * float(_look.arc) * k * (1.0 - k)
		if _ring != null:
			ShaderParams.set_param(_ring, &"radius", value(&"radius") * lerpf(0.3, 1.0, ease(k, 0.4)))
		if _look.flat:
			ShaderParams.set_param(_ball, &"game_time", to)
		_sprites.spawn(SkillSprites.KIND_GLOW, _ball.global_position, Vector3.ZERO, float(_look.size) * 0.9, 0.25, _look.main)
		return true
	landed = true
	_land()
	return true


## The ball is down on the spot.
func _land() -> void:
	_ball.visible = false
	if _ring != null:
		_ring.visible = false
	EventBus.skill_moment.emit(data.id, &"burst_ice" if icy else &"burst", global_position)
	_show_burst()
	for enemy in targets_in_circle(global_position, value(&"radius")):
		var away := TimedSkill.flat_dir(global_position, enemy)
		hit(enemy, value(&"damage"), away, true)
		if not is_instance_valid(enemy):
			continue
		if not icy and data.values.has(&"burn_damage") and enemy.has_method(&"apply_burn"):
			var fire := DamageInfo.skill_hit(value(&"burn_damage"), damage_mult, data.damage_type, caster, away, true, data.id)
			enemy.call(&"apply_burn", fire.raw, value(&"burn_time"), data.damage_type, caster, fire.dealt_mult, true, false, data.id)
		if icy and data.values.has(&"freeze") and enemy.has_method(&"apply_freeze"):
			enemy.call(&"apply_freeze", value(&"freeze"))
		if data.values.has(&"push"):
			TimedSkill.push_out([enemy] as Array[Node3D], global_position, value(&"push"), PUSH_TIME)


## Once it is down, with the game seconds of this step. False when there is nothing left to show.
func _after(_delta: float) -> bool:
	return _sprites.busy() or _blast.is_playing()


## Where the meteor will strike.
func _show_ring() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (value(&"radius") + RING_MARGIN)
	_ring = MeshInstance3D.new()
	_ring.mesh = plane
	_ring.material_override = _look.ring
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = RING_LIFT
	add_child(_ring)
	ShaderParams.set_param(_ring, &"fade", 1.0)


func _show_burst() -> void:
	var radius := value(&"radius")
	_blast = BLAST.instantiate()
	_blast.core_color_hot = _look.hot
	_blast.core_color_fire = _look.main
	add_child(_blast)
	_blast.play(global_position + Vector3.UP * 0.4, Vector3.DOWN, radius)
	var floor_at := global_position + Vector3.UP * 0.08
	_sprites.spawn(SkillSprites.KIND_RING, floor_at, Vector3.ZERO, radius * 2.3, 0.45, _look.main)
	_sprites.spawn(SkillSprites.KIND_GLOW, floor_at + Vector3.UP * radius * 0.6, Vector3.ZERO, radius * 1.1, 0.35, _look.hot)
	var bit := SkillSprites.KIND_FRAGMENT if icy else SkillSprites.KIND_SPARK
	var count := SPARKS * (2 if _look.has("drop") else 1)
	for i in count:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / count + randf_range(-0.15, 0.15))
		_sprites.spawn(bit, floor_at + Vector3.UP * 0.3, way * radius * randf_range(1.6, 3.0) + Vector3.UP * randf_range(2.0, 5.5),
				randf_range(0.25, 0.5), randf_range(0.45, 0.8), _look.main if i % 2 == 0 else _look.hot, 1.5, 9.0)
