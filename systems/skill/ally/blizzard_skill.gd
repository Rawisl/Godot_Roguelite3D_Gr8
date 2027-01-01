class_name BlizzardSkill
extends StrikeZoneSkill
## The Mage's blizzard: snow whirls over the spot and each hit slows by slow for slow_time seconds (bosses are not slowed).

const RING_MATERIAL := preload("res://art/materials/ally_blizzard_ring.tres")
const SNOW := Color("#F2FBFF")
const ICE := Color("#8AD4FF")
## Flakes and shards a second.
const FLAKES := 170.0
const SHARDS := 30.0
const HEIGHT := 4.5

var _sprites: SkillSprites
var _flakes_due := 0.0
var _shards_due := 0.0


func _ready() -> void:
	super._ready()
	_sprites = SkillSprites.new()
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	add_child(_sprites)


func _ring_material() -> Material:
	return RING_MATERIAL


func _struck(enemy: Node3D) -> void:
	if enemy.has_method(&"apply_slow"):
		enemy.call(&"apply_slow", value(&"slow"), value(&"slow_time"), data.damage_type, data.id)


func _process(delta: float) -> void:
	_sprites.advance(delta)
	if elapsed >= end_time() - 0.3:
		return
	var radius := value(&"radius")
	_flakes_due += FLAKES * delta
	while _flakes_due >= 1.0:
		_flakes_due -= 1.0
		_sprites.spawn_spiral(SkillSprites.KIND_GLOW, global_position, null, radius * sqrt(randf()), randf() * TAU,
				randf_range(2.2, 4.2), -0.4, 0.0, randf_range(1.0, HEIGHT), -randf_range(1.5, 3.5), randf_range(0.28, 0.6),
				randf_range(0.5, 0.9), SNOW if randf() < 0.6 else ICE)
	_shards_due += SHARDS * delta
	while _shards_due >= 1.0:
		_shards_due -= 1.0
		var away := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * radius * sqrt(randf())
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, global_position + away + Vector3.UP * HEIGHT, Vector3.DOWN * 12.0,
				randf_range(0.6, 1.0), HEIGHT / 12.0, ICE)
