class_name UndyingLightSkill
extends TimedSkill
## The Healer's undying light: for duration seconds a circle follows it, and no blow takes the last HP of the commander or
## an ally standing in it (HealthComponent.undying). What the blows on them amount to is gathered, and the inner ring grows
## with it. Then the light bursts: everyone in it gets back heal_share of their own full HP, and every enemy in it takes
## damage and the gathered amount on top, at most bonus_cap percent of the Healer's attack.

const GROW_TIME := 0.35
const FADE_TIME := 0.6
const RING_LIFT := 0.05
const RING_MARGIN := 1.0
## Lights a second that rise in the circle, empty and with all it can gather.
const LIGHTS := 25.0
const LIGHTS_FULL := 80.0
const BURST_LIGHTS := 40
const RING_MATERIAL := preload("res://art/materials/ally_undying_ring.tres")
const GOLD := Color("#FFE27A")
const WHITE := Color("#FFF8DC")

## Damage of the blows on those in the circle so far.
var gathered := 0
## Who it keeps alive now. Left without a type on purpose: one may be freed on the way.
var _kept: Array = []
var _done := false
var _ring: MeshInstance3D
var _charge: MeshInstance3D
var _sprites: SkillSprites
var _lights_due := 0.0


## True when someone within radius of centre is below this share of their HP and an enemy stands there too.
static func is_needed(tree: SceneTree, centre: Vector3, radius: float, below: float) -> bool:
	return HealFieldSkill.friends_in(tree, centre, radius).any(func(friend: Node3D) -> bool:
		return (friend.get(&"health") as HealthComponent).get_health_ratio() < below) \
			and tree.get_nodes_in_group(&"enemy").any(func(unit: Node3D) -> bool:
				return AllyAutoFighter.is_fair_game(unit) and AllyAutoFighter._flat(unit.global_position, centre) <= radius)


func effect_length() -> float:
	return value(&"duration")


func _ready() -> void:
	super._ready()
	_ring = _make_ring()
	_charge = _make_ring()
	_sprites = SkillSprites.new()
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	add_child(_sprites)
	_draw(0.0)


func _exit_tree() -> void:
	_let_go()


## Lets go before the new one takes hold of them.
func _on_cast_again() -> void:
	_let_go()
	queue_free()


func _process(delta: float) -> void:
	_sprites.advance(delta)
	if _done:
		return
	_lights_due += lerpf(LIGHTS, LIGHTS_FULL, charge()) * delta
	while _lights_due >= 1.0:
		_lights_due -= 1.0
		var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * value(&"radius") * sqrt(randf())
		_sprites.spawn(SkillSprites.KIND_GLOW, global_position + out + Vector3.UP * 0.1, Vector3.UP * randf_range(1.5, 3.0),
				randf_range(0.2, 0.42), randf_range(0.6, 1.0), GOLD if randf() < 0.6 else WHITE)


func _advance(_from: float, to: float) -> bool:
	_draw(to)
	if _done:
		return to < value(&"duration") + FADE_TIME
	if not (caster as AllyHero).can_be_fought():
		return false
	global_position = caster.global_position
	_keep()
	if to >= value(&"duration"):
		_burst()
	return true


## Share of bonus_cap it has gathered, 0 to 1.
func charge() -> float:
	return bonus() / value(&"bonus_cap")


## What the gathered damage adds to the burst, in percent of the caster's attack.
func bonus() -> float:
	return minf(gathered / (caster as AllyHero).get_attack() * 100.0, value(&"bonus_cap")) if is_instance_valid(caster) else 0.0


## Takes hold of those who came in and lets go of those who left.
func _keep() -> void:
	var inside := HealFieldSkill.friends_in(get_tree(), global_position, value(&"radius"))
	for friend: Variant in _kept.duplicate():
		if not is_instance_valid(friend) or not inside.has(friend):
			_release(friend)
	for friend in inside:
		if not _kept.has(friend):
			var hp := friend.get(&"health") as HealthComponent
			hp.undying = true
			hp.damaged.connect(_on_damaged)
			_kept.append(friend)


func _release(friend: Variant) -> void:
	_kept.erase(friend)
	if is_instance_valid(friend):
		var hp := friend.get(&"health") as HealthComponent
		hp.undying = false
		hp.damaged.disconnect(_on_damaged)


func _let_go() -> void:
	for friend: Variant in _kept.duplicate():
		_release(friend)
	_kept.clear()


## Counts the whole blow, with what the last HP held back.
func _on_damaged(_amount: int, info: DamageInfo) -> void:
	gathered += info.amount


func _burst() -> void:
	_done = true
	for friend: Variant in _kept:
		if is_instance_valid(friend):
			var hp := friend.get(&"health") as HealthComponent
			if hp.heal_fractional(hp.max_hp * value(&"heal_share")) > 0.0:
				HealFieldSkill.show_plus(friend)
	var total := value(&"damage") + bonus()
	_let_go()
	EventBus.skill_moment.emit(data.id, &"burst", global_position)
	for enemy in targets_in_circle(global_position, value(&"radius")):
		hit(enemy, total, TimedSkill.flat_dir(global_position, enemy), true)
	var floor_at := global_position + Vector3.UP * 0.1
	_sprites.spawn(SkillSprites.KIND_RING, floor_at, Vector3.ZERO, value(&"radius") * 2.3, 0.55, GOLD)
	_sprites.spawn(SkillSprites.KIND_GLOW, floor_at + Vector3.UP * 1.7, Vector3.ZERO, 3.2, 0.35, WHITE)
	for i in BURST_LIGHTS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / BURST_LIGHTS)
		_sprites.spawn(SkillSprites.KIND_SPARK if i % 2 == 0 else SkillSprites.KIND_GLOW, floor_at + way, way * randf_range(7.0, 12.0) + Vector3.UP * randf_range(0.5, 3.0),
				randf_range(0.25, 0.5), randf_range(0.4, 0.65), GOLD if i % 3 != 0 else WHITE)


func _make_ring() -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (value(&"radius") + RING_MARGIN)
	var ring := MeshInstance3D.new()
	ring.mesh = plane
	ring.material_override = RING_MATERIAL
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = RING_LIFT
	add_child(ring)
	return ring


func _draw(at: float) -> void:
	var fade := clampf(1.0 - (at - value(&"duration")) / FADE_TIME, 0.0, 1.0)
	ShaderParams.set_param(_ring, &"radius", value(&"radius") * lerpf(0.2, 1.0, ease(clampf(at / GROW_TIME, 0.0, 1.0), 0.4)))
	ShaderParams.set_param(_ring, &"fade", fade)
	_charge.visible = gathered > 0
	ShaderParams.set_param(_charge, &"radius", value(&"radius") * lerpf(0.15, 1.0, sqrt(charge())))
	ShaderParams.set_param(_charge, &"fade", fade)
