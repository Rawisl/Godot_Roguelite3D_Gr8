class_name RevivalLight
extends TimedSkill
## The light on an ally hero that gets a life from the Healer, or rises with it.

const DATA: SkillData = preload("res://data/allies/skills/revival.tres")
const TIME := 1.0
const LIGHTS := 22

var _sprites: SkillSprites


static func shine_on(hero: Node3D) -> void:
	TimedSkill.spawn(RevivalLight.new(), hero, DATA, 1, 1.0, hero.global_position)


func _ready() -> void:
	super._ready()
	_sprites = SkillSprites.new()
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	add_child(_sprites)


func _process(delta: float) -> void:
	_sprites.advance(delta)


func _advance(from: float, to: float) -> bool:
	if from == 0.0:
		EventBus.skill_moment.emit(data.id, &"rise", global_position)
		_sprites.spawn(SkillSprites.KIND_RING, global_position + Vector3.UP * 0.08, Vector3.ZERO, 3.6, 0.5, RevivalSkill.GOLD)
		_sprites.spawn(SkillSprites.KIND_GLOW, global_position + Vector3.UP * 1.3, Vector3.ZERO, 2.2, 0.5, RevivalSkill.GOLD)
		for i in LIGHTS:
			_sprites.spawn_spiral(SkillSprites.KIND_GLOW, global_position, null, randf_range(0.5, 1.1), TAU * i / LIGHTS, 4.0, -0.4, 0.0,
					0.1, randf_range(1.8, 3.4), randf_range(0.2, 0.4), randf_range(0.6, 0.95), RevivalSkill.GOLD if i % 2 == 0 else RevivalSkill.GREEN)
	return to < TIME
