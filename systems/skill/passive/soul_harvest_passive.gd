class_name SoulHarvestPassive
extends PassiveEffect
## Soul Snatcher, the answer to units that heal or feed others. Each kill of the commander gives a soul, and so do
## `big_hits` sword hits on elites and bosses. A soul takes `cooldown_cut` seconds off every active skill with more than
## `min_cooldown` seconds left, never below that. With `souls` of them, all fly at the nearest enemies within `range`
## for `soul_damage` percent of the skill base damage each. Within `seal_radius` of the commander no enemy can be
## healed; a heal kept off gives a soul too, once every `seal_gap` seconds. A unit that would hand its life on as it
## dies in there gives it to nobody. Nothing here heals the commander.
## Looks: soul lights with fox ears turn round the commander and burst out of a ring of light when they are sent.

## Seconds between two looks for enemies to seal, and how long a seal holds.
const SEAL_INTERVAL := 0.2
const SEAL_HOLD := 0.4
const SOUL_SPEED := 16.0
const SOUL_RADIUS := 0.5
const SOUL_MATERIAL := preload("res://art/materials/passive_soul_body.tres")
const RING := preload("res://art/materials/passive_soul_ring.tres")
const TRAIL := preload("res://art/materials/passive_trail_soul.tres")
const TRAIL_WIDTH := 0.85
const TRAIL_LIFE := 0.45
## Size of a soul in flight.
const SOUL_SIZE := 1.7

var souls := 0
var _hits := 0
var _seal_left := 0.0
var _gap_left := 0.0
## Instance ids of the enemies whose blocked heals are listened to.
var _watched: Dictionary[int, bool] = {}


func on_level_changed() -> void:
	if fx() != null:
		fx().props.floor_ring(data.id, value(&"seal_radius"), RING)
	_show()


func on_enemy_killed(world_pos: Vector3) -> void:
	gain(world_pos)


func on_sword_hit(_combo_step: int, _direction: Vector3, targets: Array) -> void:
	for target in targets:
		var enemy := target as Enemy if is_instance_valid(target) else null
		if enemy == null or not (enemy.is_elite or enemy.is_boss()):
			continue
		_hits += 1
		if _hits >= int(value(&"big_hits")):
			_hits = 0
			gain(enemy.global_position)
		return


## A soul flies in from point.
func gain(point: Vector3) -> void:
	var who := caster()
	if who == null:
		return
	souls = mini(souls + 1, int(value(&"souls")))
	var skills := who.get("skill_runner") as SkillRunner
	if skills != null:
		skills.cut_cooldowns(value(&"cooldown_cut"), value(&"min_cooldown"))
	if fx() != null:
		fx().soul_fly(point + Vector3.UP)
	EventBus.sfx_requested.emit(&"kill_gold", who.global_position, -1)
	_show()


## Sends every soul at the nearest enemies, one each while there are enough. False with nobody to send them at.
func release() -> bool:
	var who := caster()
	var near := seen_foes(value(&"range"))
	if near.is_empty():
		return false
	var mesh := PassiveShapes.soul()
	for i in souls:
		var target := near[i % near.size()]
		var way := (target.global_position - who.global_position).normalized()
		var bolt := PassiveBolt.send(who, skill_hit_info(value(&"soul_damage"), Enums.DamageType.MAGIC, way),
				who.global_position + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / souls) * 0.8, way, mesh, SOUL_MATERIAL)
		if bolt == null:
			continue
		bolt.target = target
		bolt.only_target = true
		bolt.speed = SOUL_SPEED + 2.0 * i
		bolt.distance = value(&"range") * 2.0
		bolt.radius = SOUL_RADIUS
		bolt.look.scale = Vector3.ONE * SOUL_SIZE
		bolt.struck.connect(_on_struck)
		PassiveRibbon.follow(who.get_parent(), bolt, TRAIL, TRAIL_WIDTH, TRAIL_LIFE)
	if fx() != null:
		fx().soul_release(who.global_position)
	souls = 0
	_show()
	return true


func _on_struck(_enemy: Node3D, point: Vector3) -> void:
	if fx() != null:
		fx().soul_hit(point)


## Keeps every heal off the enemies round the commander for a moment.
func seal() -> void:
	for enemy in foes_near(value(&"seal_radius")):
		if not enemy.apply_heal_cut(1.0, SEAL_HOLD, data.id):
			continue
		if not _watched.has(enemy.get_instance_id()):
			_watched[enemy.get_instance_id()] = true
			enemy.health.heal_blocked.connect(_on_heal_blocked.bind(enemy))


func _on_heal_blocked(enemy: Enemy) -> void:
	if _gap_left > 0.0 or not is_instance_valid(enemy) or not enemy.is_heal_sealed():
		return
	_gap_left = value(&"seal_gap")
	if fx() != null:
		fx().counter(enemy)
	gain(enemy.global_position)


func on_removed() -> void:
	super()
	souls = 0


func _show() -> void:
	var look := fx()
	if look == null:
		return
	look.props.orbit(data.id, PassiveProps.Shape.SOUL, int(value(&"souls")), souls)
	look.tell_steps(data.id, souls, int(value(&"souls")), -1.0, look.soul_color)


func _physics_process(delta: float) -> void:
	if caster() == null or data == null:
		return
	_gap_left = maxf(0.0, _gap_left - delta)
	_seal_left -= delta
	if _seal_left > 0.0:
		return
	_seal_left = SEAL_INTERVAL
	seal()
	if souls >= int(value(&"souls")):
		release()
