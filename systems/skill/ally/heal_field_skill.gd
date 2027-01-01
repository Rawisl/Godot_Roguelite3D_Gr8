class_name HealFieldSkill
extends TimedSkill
## The Healer's green circle: for duration seconds it follows the caster, and once every PULSE the commander and every
## ally standing in it get back heal_share of the HP the commander has left at that moment, the same amount for each.

## Game seconds between two pulses; the first comes with the cast.
const PULSE := 1.0
## Only someone below this share of their HP is worth a cast.
const WOUNDED := 0.9
const GROW_TIME := 0.3
const FADE_TIME := 0.35
const RING_LIFT := 0.05
## Room outside the radius for the glow, in metres.
const RING_MARGIN := 1.0
const RING_MATERIAL := preload("res://art/materials/ally_heal_ring.tres")
const PLUS_MATERIAL := preload("res://art/materials/heal_plus.tres")
const PLUS_SIZE := 0.42
const PLUS_TIME := 0.7

var _ring: MeshInstance3D
var _pulses := 0


## Everyone on the commander's side within radius of centre who can get HP back.
static func friends_in(tree: SceneTree, centre: Vector3, radius: float) -> Array[Node3D]:
	return BattleSide.foes(tree, false).filter(func(friend: Node3D) -> bool:
		var hp := friend.get(&"health") as HealthComponent
		var offset := friend.global_position - centre
		return hp != null and hp.is_alive() and Vector2(offset.x, offset.z).length() <= radius)


## HP one pulse gives to each: a share of what the commander has left, 0 when it is down.
static func pulse_amount(tree: SceneTree, share: float) -> float:
	var hero := tree.get_first_node_in_group(&"commander")
	var hp := hero.get(&"health") as HealthComponent if hero != null else null
	return hp.get_precise_hp() * share if hp != null else 0.0


## True when someone within radius of centre is hurt and the commander is there to draw from.
static func is_needed(tree: SceneTree, centre: Vector3, radius: float) -> bool:
	return pulse_amount(tree, 1.0) > 0.0 and friends_in(tree, centre, radius).any(func(friend: Node3D) -> bool:
		return (friend.get(&"health") as HealthComponent).get_health_ratio() < WOUNDED)


func effect_length() -> float:
	return value(&"duration")


func _ready() -> void:
	super._ready()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (value(&"radius") + RING_MARGIN)
	_ring = MeshInstance3D.new()
	_ring.mesh = plane
	_ring.material_override = RING_MATERIAL
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = RING_LIFT
	add_child(_ring)
	_draw_ring(0.0)


func _advance(_from: float, to: float) -> bool:
	if caster.has_method(&"can_be_fought") and not caster.call(&"can_be_fought"):
		return false
	global_position = caster.global_position
	_draw_ring(to)
	# The small margin keeps the pulse that falls on the very end out.
	while _pulses * PULSE <= to and _pulses * PULSE < effect_length() - 0.01:
		_pulses += 1
		_pulse()
	return to < effect_length() + FADE_TIME


func _pulse() -> void:
	var amount := pulse_amount(get_tree(), value(&"heal_share"))
	for friend in friends_in(get_tree(), global_position, value(&"radius")):
		if (friend.get(&"health") as HealthComponent).heal_fractional(amount) > 0.0:
			_show_plus(friend)


func _draw_ring(at: float) -> void:
	var grown := 1.0 - pow(1.0 - clampf(at / GROW_TIME, 0.0, 1.0), 2.0)
	ShaderParams.set_param(_ring, &"radius", value(&"radius") * lerpf(0.2, 1.0, grown))
	ShaderParams.set_param(_ring, &"fade", clampf(1.0 - (at - effect_length()) / FADE_TIME, 0.0, 1.0))


## A green plus rises over someone who got HP back.
func _show_plus(friend: Node3D) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * PLUS_SIZE
	var plus := MeshInstance3D.new()
	plus.mesh = quad
	plus.material_override = PLUS_MATERIAL
	plus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plus.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	friend.add_child(plus)
	plus.position = Vector3(randf_range(-0.35, 0.35), 1.2, randf_range(-0.35, 0.35))
	var tween := plus.create_tween()
	tween.tween_property(plus, ^"position:y", 2.3, PLUS_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(func(fade: float) -> void: ShaderParams.set_param(plus, &"fade", fade),
			1.0, 0.0, PLUS_TIME * 0.5).set_delay(PLUS_TIME * 0.5)
	tween.tween_callback(plus.queue_free)
