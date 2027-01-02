class_name SoulHarvestPassive
extends PassiveEffect
## Soul Snatcher, the answer to units that heal or feed others. Each kill of the commander gives a soul, and so do
## `big_hits` sword hits on elites and bosses. A soul takes `cooldown_cut` seconds off every active skill with more than
## `min_cooldown` seconds left, never below that. With `souls` of them, all fly at the nearest enemies within `range`
## for `soul_damage` percent of the skill base damage each. Within `seal_radius` of the commander no enemy can be
## healed; a heal kept off gives a soul too, once every `seal_gap` seconds. A unit that would hand its life on as it
## dies in there gives it to nobody. Nothing here heals the commander.
## Looks: souls with fox ears swim round the commander and hunt down who they are sent at (PassiveSouls).

## Seconds between two looks for enemies to seal, and how long a seal holds.
const SEAL_INTERVAL := 0.2
const SEAL_HOLD := 0.4
const SOUL_SPEED := 16.0
const SOUL_RADIUS := 0.5
const RING := preload("res://art/materials/passive_soul_ring.tres")

var souls := 0
var _hits := 0
var _seal_left := 0.0
var _gap_left := 0.0
## Instance ids of the enemies whose blocked heals are listened to.
var _watched: Dictionary[int, bool] = {}


func pack_state() -> Array[int]:
	return [souls]


func follow_state(state: Array) -> void:
	souls = state[0]
	_show()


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
	tell(&"gain", [point])
	var who := caster()
	if who == null:
		return
	souls = mini(souls + 1, int(value(&"souls")))
	var skills := who.get("skill_runner") as SkillRunner
	# The other player's fox has a runner too, which only shows its casts.
	if skills != null and not is_copy():
		skills.cut_cooldowns(value(&"cooldown_cut"), value(&"min_cooldown"))
	if fx() != null:
		fx().soul_fly(point + Vector3.UP)
	sound(&"kill_gold", who.global_position)
	_show()


## Sends every soul at the nearest enemies, one each while there are enough. False with nobody to send them at.
func release() -> bool:
	var near := seen_foes(value(&"range"))
	if near.is_empty():
		return false
	for i in souls:
		send_soul(i, souls, near[i % near.size()])
	open_out()
	souls = 0
	_show()
	return true


## The i-th of total souls leaves from its place round the commander for target.
func send_soul(i: int, total: int, target: Enemy) -> void:
	tell(&"send_soul", [i, total, target])
	var who := caster()
	if who == null or target == null or total <= 0:
		return
	var way := (target.global_position - who.global_position).normalized()
	var bolt := PassiveBolt.send(who, skill_hit_info(value(&"soul_damage"), Enums.DamageType.MAGIC, way),
			who.global_position + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / total) * 0.8, way, null, null)
	if bolt == null:
		return
	bolt.target = target
	bolt.only_target = true
	bolt.speed = SOUL_SPEED + 2.0 * i
	bolt.distance = value(&"range") * 2.0
	bolt.radius = SOUL_RADIUS
	bolt.struck.connect(_on_struck)
	if fx() != null:
		fx().props.souls.send(bolt, who.get_parent())


## The ring of light the souls burst out of.
func open_out() -> void:
	tell(&"open_out", [])
	if fx() != null and caster() != null:
		fx().soul_release(caster().global_position)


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
	counter_foe(enemy)
	gain(enemy.global_position)


func on_removed() -> void:
	super()
	souls = 0


func _show() -> void:
	var look := fx()
	if look == null:
		return
	look.props.souls.hold(souls)
	look.tell_steps(data.id, souls, int(value(&"souls")), -1.0, look.soul_color)


func _physics_process(delta: float) -> void:
	# A copy seals nobody and sends nothing by itself.
	if caster() == null or data == null or is_copy():
		return
	_gap_left = maxf(0.0, _gap_left - delta)
	_seal_left -= delta
	if _seal_left > 0.0:
		return
	_seal_left = SEAL_INTERVAL
	seal()
	if souls >= int(value(&"souls")):
		release()
