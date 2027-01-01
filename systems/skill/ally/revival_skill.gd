class_name RevivalSkill
extends TimedSkill
## The Healer's circle of revival: it opens before the caster and, once CHANNEL is over, an ally that has no life left
## rises in it with full HP and one life for the rest of the run (AllyHero.revive). It counts as used only then; a Healer
## struck down before that may try again. An ally that comes back by itself is no reason to cast.

## Game seconds the caster stands in the cast.
const CHANNEL := 2.0
const FADE_TIME := 0.6
const RING_LIFT := 0.05
const RING_MARGIN := 1.0
## Lights a second that rise in the circle.
const LIGHTS := 45.0
const RING_MATERIAL := preload("res://art/materials/ally_revival_ring.tres")
const GOLD := Color("#FFE27A")
const GREEN := Color("#8DFFB0")

var _fallen: AllyHero
var _done := false
var _ring: MeshInstance3D
var _sprites: SkillSprites
var _lights_due := 0.0


## An ally of the run that is gone for good, null for none.
static func lost_ally(tree: SceneTree) -> AllyHero:
	var squad := AllySquad.find(tree)
	if squad == null:
		return null
	for ally in squad.allies:
		if ally.is_dead and ally.lives <= 0:
			return ally
	return null


func _ready() -> void:
	super._ready()
	_fallen = lost_ally(get_tree())
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (value(&"radius") + RING_MARGIN)
	_ring = MeshInstance3D.new()
	_ring.mesh = plane
	_ring.material_override = RING_MATERIAL
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = RING_LIFT
	add_child(_ring)
	_sprites = SkillSprites.new()
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	add_child(_sprites)
	_draw_ring(0.0)


func _process(delta: float) -> void:
	_sprites.advance(delta)
	if _done:
		return
	_lights_due += LIGHTS * delta
	while _lights_due >= 1.0:
		_lights_due -= 1.0
		_sprites.spawn_spiral(SkillSprites.KIND_GLOW, global_position, null, value(&"radius") * sqrt(randf()), randf() * TAU, 2.5,
				-0.6, 0.0, 0.1, randf_range(1.5, 3.5), randf_range(0.2, 0.45), randf_range(0.6, 1.0), GOLD if randf() < 0.6 else GREEN)


func _advance(_from: float, to: float) -> bool:
	_draw_ring(to)
	if _done:
		return to < CHANNEL + FADE_TIME
	var hero := caster as AllyHero
	if hero == null or not hero.can_be_fought() or not is_instance_valid(_fallen) or not _fallen.is_dead:
		return false
	if to < CHANNEL:
		return true
	_done = true
	hero.use_up(data.id)
	_fallen.revive(global_position)
	EventBus.skill_moment.emit(data.id, &"rise", global_position)
	_sprites.spawn(SkillSprites.KIND_RING, global_position + Vector3.UP * 0.08, Vector3.ZERO, value(&"radius") * 2.6, 0.5, GOLD)
	_sprites.spawn(SkillSprites.KIND_GLOW, global_position + Vector3.UP * 1.4, Vector3.ZERO, 2.6, 0.5, GOLD)
	return true


func _draw_ring(at: float) -> void:
	ShaderParams.set_param(_ring, &"radius", value(&"radius") * lerpf(0.2, 1.0, ease(clampf(at / 0.5, 0.0, 1.0), 0.4)))
	ShaderParams.set_param(_ring, &"fade", clampf(1.0 - (at - CHANNEL) / FADE_TIME, 0.0, 1.0))
