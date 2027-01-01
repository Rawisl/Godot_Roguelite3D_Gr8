class_name PierceArrowSkill
extends TimedSkill
## The Archer's piercing arrow: it draws the bow for DRAW_TIME, then one big arrow flies range metres straight ahead and hits
## every enemy on the ground within width of its line once with damage. An Archer struck down before it is off shoots nothing.

const DRAW_TIME := 0.7
## Metres a second, and metres between two looks at who it touches.
const SPEED := 32.0
const STEP := 0.6
const HEIGHT := 1.1
const SIZE := 2.4
const FADE_TIME := 0.5
const ARROW := preload("res://contents/assets/characters/commander/Assets/gltf/arrow_bow.gltf")
const GOLD := Color("#FFC73D")
const PALE := Color("#FFF3C4")

var _dir: Vector3
var _arrow: Node3D
var _sprites: SkillSprites
var _flown := 0.0
var _loosed := false
var _struck: Dictionary[int, bool] = {}
var _lights_due := 0.0


func _init(dir: Vector3) -> void:
	_dir = dir


func _ready() -> void:
	super._ready()
	_arrow = ARROW.instantiate() as Node3D
	# Its head is at the +Z end.
	_arrow.basis = Basis.looking_at(-_dir, Vector3.UP).scaled(Vector3.ONE * SIZE)
	_arrow.visible = false
	add_child(_arrow)
	_sprites = SkillSprites.new()
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	add_child(_sprites)


func _process(delta: float) -> void:
	_sprites.advance(delta)
	if _loosed:
		return
	# Light gathers at the head of the arrow while the bow is drawn.
	_lights_due += 40.0 * delta
	while _lights_due >= 1.0:
		_lights_due -= 1.0
		var away := Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)).normalized() * 0.9
		_sprites.spawn(SkillSprites.KIND_GLOW, _bow() + away, -away / 0.3, randf_range(0.15, 0.3), 0.3, GOLD if randf() < 0.6 else PALE)


func _advance(_from: float, to: float) -> bool:
	if to < DRAW_TIME:
		return not caster.has_method(&"can_be_fought") or caster.call(&"can_be_fought")
	if not _loosed:
		_loose()
	var reach := value(&"range")
	var goal := minf((to - DRAW_TIME) * SPEED, reach)
	while _flown < goal:
		_flown = minf(_flown + STEP, goal)
		_pierce(global_position + _dir * _flown)
		_sprites.spawn(SkillSprites.KIND_GLOW, _bow() + _dir * _flown, Vector3.ZERO, 0.75, 0.3, GOLD)
		_sprites.spawn(SkillSprites.KIND_SPARK, _bow() + _dir * _flown, _dir.rotated(Vector3.UP, randf_range(-0.9, 0.9)) * 4.0 + Vector3.UP * randf_range(0.0, 2.0),
				randf_range(0.2, 0.4), 0.35, PALE)
	_arrow.global_position = _bow() + _dir * _flown
	_arrow.visible = _flown < reach
	return to < DRAW_TIME + reach / SPEED + FADE_TIME


func _bow() -> Vector3:
	return global_position + Vector3.UP * HEIGHT


func _loose() -> void:
	_loosed = true
	# It may have been moved while it drew.
	global_position = caster.global_position
	EventBus.skill_moment.emit(data.id, &"loose", global_position)
	_sprites.spawn(SkillSprites.KIND_RING, global_position + Vector3.UP * 0.08, Vector3.ZERO, 2.6, 0.35, GOLD)
	_sprites.spawn(SkillSprites.KIND_GLOW, _bow() + _dir * 0.6, Vector3.ZERO, 1.6, 0.25, PALE)


func _pierce(at: Vector3) -> void:
	for enemy in targets_in_circle(at, value(&"width")):
		if _struck.has(enemy.get_instance_id()):
			continue
		_struck[enemy.get_instance_id()] = true
		_sprites.spawn(SkillSprites.KIND_BURST, enemy.global_position + Vector3.UP * HEIGHT, Vector3.ZERO, 1.5, 0.25, PALE)
		var lost := hit(enemy, value(&"damage"), _dir, true)
		if caster is AllyHero:
			(caster as AllyHero).drain(lost)
