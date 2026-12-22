class_name SpellEchoPassive
extends PassiveEffect
## Spell Echo: after an active skill is cast, the next `bolts` plain swings each fire a flat magic blade,
## `width` metres across, at the nearest enemy within `range` (straight ahead when there is none) when the
## blade lands. It deals `bolt_damage` percent of the skill base damage, raised like a skill's hit, to the
## first enemy it touches. A new cast fills the bolts again.

const MATERIAL := preload("res://art/materials/passive_spell.tres")
const SPEED := 22.0
## Thickness and depth of the blade's look; its width comes from the card.
const LOOK_THICK := 0.06
const LOOK_DEPTH := 0.4

## Bolts the next swings still fire.
var charges := 0
var _pending: Array[Dictionary] = []


func on_skill_cast(_skill_id: StringName, _origin: Vector3) -> void:
	charges = int(value(&"bolts"))


func on_swing_started(swing: Dictionary) -> void:
	if charges <= 0:
		return
	charges -= 1
	_pending.append({"left": float(swing.get("strike_in", 0.0)), "dir": swing.get("direction", Vector3.FORWARD)})


func on_removed() -> void:
	charges = 0
	_pending.clear()


func _physics_process(delta: float) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i].left -= delta
		if _pending[i].left <= 0.0:
			var dir: Vector3 = _pending[i].dir
			_pending.remove_at(i)
			fire(dir)


## Fires one bolt from the commander. Null when the commander is gone.
func fire(dir: Vector3) -> PassiveBolt:
	var who := caster()
	if who == null:
		return null
	var target := nearest_enemy()
	if target != null:
		var to := target.global_position - who.global_position
		to.y = 0.0
		if not to.is_zero_approx():
			dir = to.normalized()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(value(&"width"), LOOK_THICK, LOOK_DEPTH)
	var bolt := PassiveBolt.send(who, skill_hit_info(value(&"bolt_damage"), Enums.DamageType.MAGIC, dir),
			who.global_position, dir, mesh, MATERIAL)
	if bolt == null:
		return null
	bolt.target = target
	bolt.speed = SPEED
	bolt.distance = value(&"range") + 2.0
	bolt.radius = value(&"width") * 0.5
	bolt.hits = 1
	return bolt


## The live enemy nearest to the commander within range, null when there is none.
func nearest_enemy() -> Node3D:
	var who := caster()
	if who == null:
		return null
	var best: Node3D = null
	var best_gap := INF
	for enemy in PassiveFx.enemies_round(who, who.global_position, value(&"range")):
		var gap := who.global_position.distance_squared_to(enemy.global_position)
		if gap < best_gap:
			best_gap = gap
			best = enemy
	return best
