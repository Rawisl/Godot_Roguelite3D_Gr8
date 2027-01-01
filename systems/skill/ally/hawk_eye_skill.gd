class_name HawkEyeSkill
extends TimedSkill
## The Archer's hawk eye: for duration seconds it deals damage_bonus more damage, gets back lifesteal of the damage it deals
## as HP, and its other two skills are ready sooner by cooldown_speed (AllyHero.power, lifesteal and recharge). It ends early
## when the hero falls or goes to rest.

const FADE_TIME := 0.3
const RING_LIFT := 0.05
const RING_RADIUS := 1.3
const RING_MARGIN := 1.0
const EMBERS := 34.0
const RING_MATERIAL := preload("res://art/materials/ally_hawk_eye_ring.tres")
const TEAL := Color("#2FE0C4")
const PALE := Color("#E2FFF8")

## Cast again while it runs: what it gave now belongs to the new one.
var _replaced := false
var _ring: MeshInstance3D
var _sprites: SkillSprites
var _embers_due := 0.0


func _ready() -> void:
	super._ready()
	var hero := caster as AllyHero
	hero.power = 1.0 + value(&"damage_bonus")
	hero.lifesteal = value(&"lifesteal")
	hero.recharge = 1.0 + value(&"cooldown_speed")
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (RING_RADIUS + RING_MARGIN)
	_ring = MeshInstance3D.new()
	_ring.mesh = plane
	_ring.material_override = RING_MATERIAL
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = RING_LIFT
	add_child(_ring)
	ShaderParams.set_param(_ring, &"radius", RING_RADIUS)
	_sprites = SkillSprites.new()
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	add_child(_sprites)


func _exit_tree() -> void:
	_calm()


func _on_cast_again() -> void:
	_replaced = true
	queue_free()


func _process(delta: float) -> void:
	_sprites.advance(delta)
	if elapsed >= value(&"duration"):
		return
	_embers_due += EMBERS * delta
	while _embers_due >= 1.0:
		_embers_due -= 1.0
		var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.3, 0.8)
		_sprites.spawn(SkillSprites.KIND_GLOW, global_position + out + Vector3.UP * randf_range(0.1, 1.3), Vector3.UP * randf_range(1.2, 2.6),
				randf_range(0.25, 0.55), randf_range(0.35, 0.6), TEAL if randf() < 0.7 else PALE)


func _advance(_from: float, to: float) -> bool:
	if not (caster as AllyHero).can_be_fought():
		return false
	global_position = caster.global_position
	var left := value(&"duration") - to
	if left <= 0.0:
		_calm()
	ShaderParams.set_param(_ring, &"fade", clampf(1.0 + left / FADE_TIME, 0.0, 1.0))
	return left > -FADE_TIME


func _calm() -> void:
	if is_instance_valid(caster) and not _replaced:
		var hero := caster as AllyHero
		hero.power = 1.0
		hero.lifesteal = 0.0
		hero.recharge = 1.0
