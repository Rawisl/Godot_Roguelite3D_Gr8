class_name MaelstromSkill
extends TimedSkill
## The Tanker's maelstrom: it stands braced for duration seconds and drags every enemy on the ground within radius to its
## feet, dealing damage to each in HITS even parts. Then it stamps and stuns those round it for stun seconds. Braced it
## takes only the share guard of a blow and cannot be pushed or stunned (AllyHero.braced). Bosses and units nothing can push
## take the damage but stay put, and bosses are not stunned.

const HITS := 5
## The pull moves enemies in steps of this many game seconds, and stops this many metres from it.
const PULL_STEP := 0.05
const PULL_STOP := 1.5
## Metres round it the stamp stuns.
const STAMP_RADIUS := 3.5
const FADE_TIME := 0.5
const LIFT := 0.07
const LIGHTS := 50.0
const FIELD_MATERIAL := preload("res://art/materials/ally_maelstrom_field.tres")
const AMBER := Color("#FF9A3C")
const PALE := Color("#FFE9C4")

var _field: MeshInstance3D
var _sprites: SkillSprites
var _next_pull := 0.0
var _hits_done := 0
var _stamped := false
## Cast again while it runs: what it gave now belongs to the new one.
var _replaced := false
var _lights_due := 0.0


func _ready() -> void:
	super._ready()
	(caster as AllyHero).braced = value(&"guard")
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * value(&"radius") * 2.0
	_field = MeshInstance3D.new()
	_field.mesh = plane
	_field.material_override = FIELD_MATERIAL
	_field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_field.position.y = LIFT
	add_child(_field)
	ShaderParams.set_param(_field, &"radius", value(&"radius"))
	_draw(0.0)
	_sprites = SkillSprites.new()
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	add_child(_sprites)


func _exit_tree() -> void:
	_let_go()


func _on_cast_again() -> void:
	_replaced = true
	queue_free()


func _process(delta: float) -> void:
	_sprites.advance(delta)
	if _stamped:
		return
	_lights_due += LIGHTS * delta
	while _lights_due >= 1.0:
		_lights_due -= 1.0
		# They run inward with the enemies.
		var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * value(&"radius") * randf_range(0.5, 1.0)
		_sprites.spawn(SkillSprites.KIND_GLOW, global_position + out + Vector3.UP * randf_range(0.1, 0.9), -out / 0.7,
				randf_range(0.2, 0.4), 0.6, AMBER if randf() < 0.6 else PALE)


func _advance(_from: float, to: float) -> bool:
	_draw(to)
	var time := value(&"duration")
	if _stamped:
		return to < time + FADE_TIME
	if not (caster as AllyHero).can_be_fought():
		return false
	global_position = caster.global_position
	# Every step that came due, as one slide: a second slide in the same tick would replace the first.
	var steps := 0
	while _next_pull <= to and _next_pull < time:
		_next_pull += PULL_STEP
		steps += 1
	if steps > 0:
		TimedSkill.pull_towards(targets_in_circle(global_position, value(&"radius")), global_position,
				value(&"pull_speed") * PULL_STEP * steps, PULL_STEP * steps, PULL_STOP)
	# One part at the end of each equal slice of the time.
	while _hits_done < mini(floori(to / time * HITS + 0.001), HITS):
		_hits_done += 1
		for enemy in targets_in_circle(global_position, value(&"radius")):
			hit(enemy, value(&"damage") / HITS, TimedSkill.flat_dir(enemy.global_position, self))
	if to >= time:
		_stamp()
	return true


func _stamp() -> void:
	_stamped = true
	_let_go()
	EventBus.skill_moment.emit(data.id, &"stamp", global_position)
	for enemy in targets_in_circle(global_position, STAMP_RADIUS):
		if enemy.has_method(&"apply_stun"):
			enemy.call(&"apply_stun", value(&"stun"))
	var floor_at := global_position + Vector3.UP * 0.1
	_sprites.spawn(SkillSprites.KIND_RING, floor_at, Vector3.ZERO, STAMP_RADIUS * 2.3, 0.45, AMBER)
	_sprites.spawn(SkillSprites.KIND_GLOW, floor_at + Vector3.UP, Vector3.ZERO, STAMP_RADIUS, 0.3, PALE)
	for i in 26:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 26.0)
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, floor_at + way * 1.2, way * randf_range(3.0, 7.0) + Vector3.UP * randf_range(2.0, 5.0),
				randf_range(0.2, 0.45), randf_range(0.4, 0.7), AMBER if i % 2 == 0 else PALE, 1.5, 9.0)


func _let_go() -> void:
	if is_instance_valid(caster) and not _replaced:
		(caster as AllyHero).braced = 1.0


func _draw(at: float) -> void:
	var time := value(&"duration")
	ShaderParams.set_param(_field, &"game_time", at)
	ShaderParams.set_param(_field, &"fade", smoothstep(0.0, 0.3, at) * (1.0 - smoothstep(time - 0.1, time + 0.25, at)))
