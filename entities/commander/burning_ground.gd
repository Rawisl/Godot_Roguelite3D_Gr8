class_name BurningGround
extends Node3D
## The ground the fire sword's last blow sets on fire: strips that fan out ahead from where the blade landed and spread
## as the blow's waves run along them, then burn for the weapon's ground_duration seconds. Every enemy whose hurt box
## touches it takes a damage-over-time hit on each beat; it does not push, stagger or turn anyone.
## All of them burn on one beat, and an enemy takes one hit a beat however many it stands in, so neither the arms of a
## blow where they meet nor blows on the same spot add up; those keep the fire going.
## The numbers are WeaponData params: ground_total_pct (share of the sword's base damage a whole burn does),
## ground_duration, ground_length and ground_width of each strip, ground_arms of them, ground_arm_deg apart. The flames are FireGround (art/vfx/fire_sword).

const FLAMES := preload("res://art/vfx/fire_sword/fire_ground.tscn")
const BEAT := 0.5
## Slows the spreading toward its end, like the wave that lights it.
const SPREAD_POWER := 1.8

## Seconds the fire takes to reach the far end at the plain attack speed.
@export var spread_time := 0.7
## Metres above the ground an enemy may be touched.
@export var hit_height := 2.0

## One for each blow, with all its arms.
var _strips: Array[Strip] = []
var _spare: Array[FireGround] = []
var _clock := 0.0
var _box := BoxShape3D.new()
var _query: HitboxQuery


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_query = SkillGeometry.make_query(_box, &"burning_ground")
	set_physics_process(false)


## Sets fire to the ground from a point along way. raw is the sword's base damage, rate the attack speed
## against the plain one; age is for a fire shown here that was lit so many seconds ago.
func lay(from: Vector3, way: Vector3, weapon: WeaponData, raw: float, dealt_mult: float,
		damage_type: Enums.DamageType, rate := 1.0, age := 0.0) -> void:
	var flat := Vector3(way.x, 0.0, way.z).normalized()
	var strip := Strip.new()
	strip.life = weapon.get_param(&"ground_duration")
	strip.length = weapon.get_param(&"ground_length")
	strip.width = weapon.get_param(&"ground_width")
	if flat.is_zero_approx() or age >= strip.life or strip.length <= 0.0:
		return
	strip.age = age
	strip.stands = Transform3D(Basis(Vector3.UP.cross(flat), Vector3.UP, flat), from)
	strip.turns = arms_of(weapon)
	strip.spread_time = spread_time / maxf(rate, 0.1)
	strip.raw = raw * weapon.get_param(&"ground_total_pct") * BEAT / strip.life
	strip.dealt_mult = dealt_mult
	strip.damage_type = damage_type
	strip.flames = _take_flames()
	strip.flames.burn(strip.stands, strip.turns, strip.length, strip.width, strip.life, strip.spread_time, age)
	if _strips.is_empty():
		_clock = 0.0
	_strips.append(strip)
	set_physics_process(true)


## Every fire goes out now, over the flames' own fade.
func put_out() -> void:
	for strip in _strips:
		strip.flames.put_out()
		_spare.append(strip.flames)
	_strips.clear()
	set_physics_process(false)


## The ways the fire runs from the blow, in radians round the one straight ahead.
static func arms_of(weapon: WeaponData) -> PackedFloat32Array:
	var count := maxi(roundi(weapon.get_param(&"ground_arms", 1.0)), 1)
	var turns := PackedFloat32Array()
	for i in count:
		turns.append((i - (count - 1) * 0.5) * deg_to_rad(weapon.get_param(&"ground_arm_deg")))
	return turns


## Share of the way the fire has spread after this share of its time.
static func spread(share: float) -> float:
	return 1.0 - pow(1.0 - clampf(share, 0.0, 1.0), SPREAD_POWER)


## Blows whose fire burns now.
func count() -> int:
	return _strips.size()


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	for strip in _strips:
		strip.age += delta
	_clock += delta
	# The last beat and the end of the strip fall together; a hair's difference must not lose the beat.
	while _clock >= BEAT - 0.001:
		_clock -= BEAT
		_burn()
	for strip: Strip in _strips.filter(func(s: Strip) -> bool: return s.age >= s.life):
		_strips.erase(strip)
		_spare.append(strip.flames)
	if _strips.is_empty():
		set_physics_process(false)


func _burn() -> void:
	var world := get_world_3d()
	# Another player's fire, shown here, burns nobody.
	if world == null or SkillActor.is_shown_only(get_parent()):
		return
	var burnt: Dictionary[Node3D, bool] = {}
	# The latest strip first: its numbers are the sword's of now.
	for i in range(_strips.size() - 1, -1, -1):
		var strip := _strips[i]
		var reach := strip.length * spread(strip.age / strip.spread_time)
		_box.size = Vector3(strip.width, hit_height, maxf(reach, 0.01))
		for turn in strip.turns:
			var arm := strip.stands * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
			arm.origin = arm * Vector3(0.0, hit_height * 0.5, reach * 0.5)
			for enemy in SkillGeometry.damageable(_query.hit(world.direct_space_state, arm)):
				if burnt.has(enemy):
					continue
				burnt[enemy] = true
				var info := DamageInfo.outgoing(strip.raw, strip.dealt_mult, strip.damage_type, get_parent(), 0.0, Vector3.ZERO, true)
				info.is_weapon_effect = true
				enemy.call(&"take_damage", info)


## Flames that have burnt out, else new ones.
func _take_flames() -> FireGround:
	for i in _spare.size():
		if not _spare[i].is_playing():
			return _spare.pop_at(i)
	var flames := FLAMES.instantiate() as FireGround
	add_child(flames)
	return flames


class Strip:
	## Where the fire starts, its z along the middle one.
	var stands: Transform3D
	var turns := PackedFloat32Array()
	var length := 0.0
	var width := 0.0
	var life := 0.0
	var spread_time := 0.7
	var raw := 0.0
	var dealt_mult := 1.0
	var damage_type := Enums.DamageType.MAGIC
	var age := 0.0
	var flames: FireGround
