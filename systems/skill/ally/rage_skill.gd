class_name RageSkill
extends TimedSkill
## The Tanker's rage: for duration seconds it strikes faster by attack_speed and gets back lifesteal of the damage it
## deals (AllyHero.haste and AllyHero.lifesteal). It ends early when the hero falls or goes to rest.

const FADE_TIME := 0.3
const RING_LIFT := 0.05
const RING_RADIUS := 1.3
const RING_MARGIN := 1.0
const EMBERS := 34.0
const RING_MATERIAL := preload("res://art/materials/ally_rage_ring.tres")
const RED := Color("#FF3B2A")
const HOT := Color("#FF9A4A")

var _ring: MeshInstance3D
var _sprites: SkillSprites
var _embers_due := 0.0


func _ready() -> void:
	super._ready()
	var hero := caster as AllyHero
	hero.haste = 1.0 + value(&"attack_speed")
	hero.lifesteal = value(&"lifesteal")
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


func _process(delta: float) -> void:
	_sprites.advance(delta)
	if elapsed >= value(&"duration"):
		return
	_embers_due += EMBERS * delta
	while _embers_due >= 1.0:
		_embers_due -= 1.0
		var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.3, 0.8)
		_sprites.spawn(SkillSprites.KIND_GLOW, global_position + out + Vector3.UP * randf_range(0.1, 1.3), Vector3.UP * randf_range(1.2, 2.6),
				randf_range(0.25, 0.55), randf_range(0.35, 0.6), RED if randf() < 0.7 else HOT)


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
	if is_instance_valid(caster):
		(caster as AllyHero).haste = 1.0
		(caster as AllyHero).lifesteal = 0.0
