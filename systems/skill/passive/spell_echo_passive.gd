class_name SpellEchoPassive
extends PassiveEffect
## Spell Snatcher, the answer to casters and aimed shots: up to `bolts` magic blades, a small, a middle and a big one,
## hang behind the commander. One grows back every `regrow` seconds, the smallest missing first, and a skill cast
## brings them all back. Each plain swing that hits sends one, the smallest first, at the nearest enemy within `range`;
## they deal `damage_small`, `damage_middle` and `damage_big` percent of the skill base damage. An enemy within `range`
## that casts or draws a long shot is hunted by every blade there is, with no swing: the first to hit cuts the cast
## short, the others only hurt. With more casters than one they get a blade each first.

const TRAIL := preload("res://art/materials/passive_trail_spell.tres")
const DAMAGE_KEYS: Array[StringName] = [&"damage_small", &"damage_middle", &"damage_big"]
## Flying speed and size (a share of `width`) of the small, the middle and the big blade.
const SPEEDS: Array[float] = [24.0, 21.0, 17.0]
const SIZES: Array[float] = [0.7, 1.0, 1.6]
## Metres of the swords in flight, and the width and the seconds of the trail behind them.
const LENGTHS: Array[float] = [1.0, 1.35, 1.95]
const TRAIL_WIDTHS: Array[float] = [0.3, 0.42, 0.7]
const TRAIL_LIFE := 0.22
const LOOK_INTERVAL := 0.1

## The flying swords made so far, by length.
static var _swords: Dictionary[float, Mesh] = {}

## Which blades are there: small, middle, big.
var blades: Array[bool] = [false, false, false]
var _grow_left := 0.0
var _look_left := 0.0


func blade_count() -> int:
	return blades.count(true)


func on_level_changed() -> void:
	_fill()


func on_skill_cast(_skill_id: StringName, _origin: Vector3) -> void:
	_fill()
	if fx() != null:
		fx().spell_charged()


func on_sword_hit(_combo_step: int, direction: Vector3, _targets: Array) -> void:
	var size := blades.find(true)
	if size == -1:
		return
	fire(size, direction, nearest_enemy())


## The live enemy nearest to the commander within range that is not hidden in the dark, null when there is none.
func nearest_enemy() -> Node3D:
	var who := caster()
	if who == null:
		return null
	var near := Enemy.seen_only(PassiveFx.enemies_round(who, who.global_position, value(&"range")))
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return flat_gap(a) < flat_gap(b))
	return near[0] if not near.is_empty() else null


func on_removed() -> void:
	blades = [false, false, false]
	if fx() != null:
		fx().props.clear(data.id)
		fx().tell_steps(data.id, 0, 0, -1.0, fx().spell_color)


func _fill() -> void:
	for i in blades.size():
		blades[i] = i < int(value(&"bolts"))
	_grow_left = value(&"regrow")
	_show()


func _physics_process(delta: float) -> void:
	if caster() == null or data == null:
		return
	if blade_count() < int(value(&"bolts")):
		_grow_left -= delta
		if _grow_left <= 0.0:
			blades[blades.find(false)] = true
			_grow_left = value(&"regrow")
			_show()
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = LOOK_INTERVAL
		snatch()


## Sends every blade there is at the enemies that cast.
func snatch() -> void:
	if blade_count() == 0:
		return
	var casters := seen_foes(value(&"range")).filter(func(enemy: Enemy) -> bool: return enemy.is_channeling())
	if casters.is_empty():
		return
	var next := 0
	for size in blades.size():
		if blades[size]:
			fire(size, Vector3.FORWARD, casters[next % casters.size()], true)
			next += 1


## Sends the blade of that size after target, or straight along dir without one. only_target: it flies past everybody
## else. Null when the commander is gone.
func fire(size: int, dir: Vector3, target: Node3D, only_target := false) -> PassiveBolt:
	var who := caster()
	if who == null:
		return null
	if blade_count() >= int(value(&"bolts")):
		_grow_left = value(&"regrow")
	blades[size] = false
	_show()
	if target != null:
		var to := target.global_position - who.global_position
		to.y = 0.0
		if not to.is_zero_approx():
			dir = to.normalized()
	var width: float = value(&"width") * SIZES[size]
	var bolt := PassiveBolt.send(who, skill_hit_info(value(DAMAGE_KEYS[size]), Enums.DamageType.MAGIC, dir),
			who.global_position, dir, _flying(LENGTHS[size]), PassiveProps.MAGIC)
	if bolt == null:
		return null
	PassiveRibbon.follow(who.get_parent(), bolt, TRAIL, TRAIL_WIDTHS[size], TRAIL_LIFE)
	EventBus.sfx_requested.emit(&"scythe_throw", who.global_position, -1)
	bolt.target = target
	bolt.only_target = only_target
	bolt.speed = SPEEDS[size]
	bolt.distance = value(&"range") + 4.0
	bolt.radius = width * 0.5
	bolt.hits = 1
	bolt.struck.connect(_on_struck.bind(bolt, size))
	return bolt


func _on_struck(node: Node3D, point: Vector3, bolt: PassiveBolt, size: int) -> void:
	var look := fx()
	if look != null:
		look.spell_hit(point, bolt.dir, size)
	var enemy := node as Enemy
	if enemy == null or enemy.is_dead or not enemy.is_channeling():
		return
	enemy.interrupt_channel()
	if look != null:
		look.cast_shatter(enemy)
		look.counter(enemy)


func _show() -> void:
	var look := fx()
	if look == null:
		return
	look.props.fan(blades)
	look.tell_steps(data.id, blade_count(), int(value(&"bolts")), -1.0, look.spell_color)


## The sword of that size lying along its flight, point ahead, its middle at the bolt.
static func _flying(length: float) -> Mesh:
	if not _swords.has(length):
		var tool := SurfaceTool.new()
		var pose := Basis(Vector3.RIGHT, -PI * 0.5).scaled_local(Vector3.ONE * length)
		tool.append_from(PassiveShapes.sword(), 0, Transform3D(pose, Vector3.BACK * length * 0.5))
		_swords[length] = tool.commit()
	return _swords[length]
