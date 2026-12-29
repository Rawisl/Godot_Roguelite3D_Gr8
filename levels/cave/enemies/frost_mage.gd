extends "res://levels/cave/enemies/cave_enemy.gd"
## Frost mage. Near the commander it stands off and calls ice up in a chain (red circles first): where they stand,
## then ahead of the way they run, which slows. Between two chains it flicks shards of ice at them (frost_shard.gd),
## and it blinks away when rushed. On structures it throws its shards.
## An elite also calls a blizzard (blizzard.gd): on the commander from afar, and, wider and harder, on its own
## head when the commander is close.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const Blizzard := preload("res://levels/cave/enemies/blizzard.gd")
const CaveEnemy := preload("res://levels/cave/enemies/cave_enemy.gd")
const Shard := preload("res://levels/cave/enemies/frost_shard.gd")
const SPELL := &"spell"
const SPELL_MARK := &"frost_spell"
## Seconds it stands after the last circle of a spell has burst, and after a shard before it breathes again.
const SPELL_RECOVER := 0.4
const SHARD_SHOW := 0.45
const STORM := &"storm"
const STORM_CLIP := &"ranged/Ranged_Magic_Summon"
const STORM_RECOVER := 0.6

var _blink_left := 0.0
var _shard_left := 0.0
## Where the circles of the spell under way lie, and how many of them have burst.
var _marks: Array[Vector3] = []
var _burst := 0
## Where the blizzard comes down.
var _mark := Vector3.ZERO
var _struck := false
var _charge: MeshInstance3D
var _storm_left := -1.0
## The blizzard being called comes down on the mage itself.
var _storm_near := false

static var _mage_data_defaults: FrostMageData

## This enemy's numbers, from its data (FrostMageData). The defaults when the data is of another kind,
## as in a preview or a test.
func _mage_data() -> FrostMageData:
	if data is FrostMageData:
		return data as FrostMageData
	if _mage_data_defaults == null:
		_mage_data_defaults = FrostMageData.new()
	return _mage_data_defaults


func _physics_process(delta: float) -> void:
	var scaled := delta * TimeManager.arena_scale_for(self)
	_blink_left = maxf(0.0, _blink_left - scaled)
	_shard_left = maxf(0.0, _shard_left - scaled)
	if is_elite:
		_storm_left = maxf(0.0, (_storm_left if _storm_left >= 0.0 else _mage_data().storm_first) - scaled)
	super(delta)


func _hold_ground(_delta: float) -> bool:
	var hero := hero_within(_mage_data().cast_range)
	if hero == null or not is_after_hero():
		return false
	change_state(Enums.EnemyState.ADVANCE)
	var distance := flat_distance(hero.global_position)
	if is_elite and _storm_left <= 0.0 and may_use_elite_skill(STORM, _mage_data().storm_gap):
		_start_storm(hero, distance)
		return true
	if distance < _mage_data().blink_within and _blink_left <= 0.0:
		_blink(hero)
		return true
	face(hero.global_position)
	if distance > _mage_data().stand + 1.0:
		walk_to(hero.global_position)
		keep_clip(data.anim_walk)
		return true
	velocity.x = 0.0
	velocity.z = 0.0
	if skill_cooldown > 0.0 or not CaveEnemy.is_turn_free(SPELL, _mage_data().spell_gap):
		_harry(hero)
		return true
	_start_spell()
	return true


## Waiting on its spell, it keeps flicking shards.
func _harry(hero: Node3D) -> void:
	var numbers := _mage_data()
	if _shard_left > 0.0:
		if _shard_left < numbers.shard_interval - SHARD_SHOW:
			keep_clip(&"general/Idle_A")
		return
	_shard_left = numbers.shard_interval
	play_anim(&"ranged/Ranged_Magic_Shoot", 1.4)
	var shard := Shard.new()
	var way := hero.global_position - global_position
	shard.setup(self, numbers, global_position, way, maxi(1, roundi(hit_damage() * numbers.shard_damage)))
	get_parent().add_child(shard)
	_sound_attack(&"enemy_bow")


func _start_spell() -> void:
	var numbers := _mage_data()
	CaveEnemy.take_turn(SPELL)
	start_skill(SPELL)
	_marks.clear()
	_burst = 0
	play_anim(&"ranged/Ranged_Magic_Spellcasting", 1.3)
	_start_charge(numbers.spell_warning)


## One more circle: the first where the commander stands, the next ahead of the way they are running.
func _lay_mark() -> void:
	var numbers := _mage_data()
	var hero := _get_valid_commander() as CharacterBody3D
	var at := global_position
	if hero != null:
		var run := Vector3(hero.velocity.x, 0.0, hero.velocity.z)
		at = hero.global_position + run * (numbers.spell_lead if not _marks.is_empty() else 0.0)
		face(hero.global_position)
	elif not _marks.is_empty():
		at = _marks[-1]
	_marks.append(at)
	warn_circle(SPELL_MARK, at, sized(numbers.spell_radius), numbers.spell_warning)


func _burst_mark(at: Vector3) -> void:
	var numbers := _mage_data()
	var radius := sized(numbers.spell_radius)
	var holder := get_parent()
	Fx.spikes(holder, at, 0.35, 3, 2.2)
	Fx.spikes(holder, at, radius * 0.8, 9, 1.2, 0.05)
	Fx.ring(holder, at, radius * 1.2, Fx.FROST)
	Fx.cracks(holder, at, radius)
	Fx.flash(holder, at + Vector3.UP, Fx.FROST, 3.0)
	if strike_hero(at, radius, numbers.spell_damage, 0.0):
		slow_hero(numbers.spell_slow, numbers.spell_slow_seconds)


func _tick_spell() -> void:
	var numbers := _mage_data()
	if _marks.size() < numbers.spell_marks and skill_time >= _marks.size() * numbers.spell_mark_gap:
		_lay_mark()
	if _burst < _marks.size() and skill_time >= _burst * numbers.spell_mark_gap + numbers.spell_warning:
		if _burst == 0:
			_end_charge()
			play_anim(&"ranged/Ranged_Magic_Shoot")
		_burst_mark(_marks[_burst])
		# Its warning was the oldest still lying.
		_warnings.pop_front()
		_burst += 1
	if _burst >= numbers.spell_marks \
			and skill_time >= (numbers.spell_marks - 1) * numbers.spell_mark_gap + numbers.spell_warning + SPELL_RECOVER:
		end_skill(numbers.spell_cooldown)


func _start_storm(hero: Node3D, distance: float) -> void:
	start_elite_skill(STORM)
	face(hero.global_position)
	velocity = Vector3(0.0, velocity.y, 0.0)
	_storm_near = distance <= _mage_data().storm_near_within
	_mark = global_position if _storm_near else hero.global_position
	_struck = false
	warn_circle(&"frost_storm", _mark, _storm_radius(), _mage_data().storm_warning)
	play_anim(STORM_CLIP, _length_of(STORM_CLIP) / (_mage_data().storm_warning + STORM_RECOVER))
	_start_charge(_mage_data().storm_warning)


func _storm_radius() -> float:
	return sized(_mage_data().storm_near_radius if _storm_near else _mage_data().storm_far_radius)


func _tick_storm() -> void:
	if not _struck and skill_time >= _mage_data().storm_warning:
		_struck = true
		_warnings.clear()
		_end_charge()
		var share := _mage_data().storm_near_damage if _storm_near else _mage_data().storm_far_damage
		var storm := Blizzard.new()
		storm.setup(self, _mage_data(), _storm_radius(), maxi(1, roundi(hit_damage() * share)))
		storm.position = (get_parent() as Node3D).to_local(_mark) if get_parent() is Node3D else _mark
		get_parent().add_child(storm)
		Fx.flash(get_parent(), _mark + Vector3.UP * 1.5, Fx.FROST, _storm_radius() * 1.6, 0.35)
		Fx.ring(get_parent(), _mark, _storm_radius(), Fx.FROST)
	if skill_time >= _mage_data().storm_warning + STORM_RECOVER:
		_storm_left = _mage_data().storm_cooldown
		end_skill(_mage_data().spell_cooldown)


## The commander at its feet does not knock the blizzard out of it; a stun does.
func is_steady() -> bool:
	return skill == STORM


## Away from the commander, to the first spot it can really stand and walk from: on the floor's
## mesh, with no wall between (a ray), and with a walkable way back. None of them: no blink.
func _blink(hero: Node3D) -> void:
	var away := global_position - hero.global_position
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.001 else -_facing()
	var spot := _blink_spot(away)
	if not spot.is_finite():
		_blink_left = 1.0
		return
	_blink_left = _mage_data().blink_cooldown
	_vanish_burst(global_position)
	global_position = spot
	velocity = Vector3.ZERO
	_vanish_burst(spot)


## Straight back first, then further round to either side, then shorter.
func _blink_spot(away: Vector3) -> Vector3:
	for length: float in [_mage_data().blink_distance, _mage_data().blink_distance * 0.6]:
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
			var spot := _reachable(global_position + away.rotated(Vector3.UP, turn) * length)
			if spot.is_finite():
				return spot
	return Vector3.INF


## want if the mage can stand there and walk back, held to the floor's mesh; INF if not.
func _reachable(want: Vector3) -> Vector3:
	var spot := want
	if _has_navmesh():
		var map := nav.get_navigation_map()
		spot = NavigationServer3D.map_get_closest_point(map, want)
		# Held far off the wanted spot: it lies off the floor, over a pit or inside rock.
		if Vector2(spot.x - want.x, spot.z - want.z).length() > 1.2:
			return Vector3.INF
		var path := NavigationServer3D.map_get_path(map, global_position, spot, true)
		if path.is_empty() or path[path.size() - 1].distance_to(spot) > 0.6:
			return Vector3.INF
		var walk := 0.0
		for i in range(1, path.size()):
			walk += path[i - 1].distance_to(path[i])
		# A short hop on the map but a long way round: across a wall or a chasm.
		if walk > global_position.distance_to(spot) * 1.8 + 1.0:
			return Vector3.INF
	# The world and the structures (layers 1 and 4), not the units it would only fly past.
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, spot + Vector3.UP, 1 | 8, [get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return Vector3.INF
	return spot


func _vanish_burst(at: Vector3) -> void:
	var holder := get_parent()
	Fx.flash(holder, at + Vector3.UP, Fx.FROST, 2.6, 0.3)
	Fx.ring(holder, at, 1.4, Fx.FROST, 0.35)
	Fx.shards(holder, at + Vector3.UP, 8, 1.4, 0.3, 0.45)


## A ball of light swelling over the staff for the seconds the spell is called.
func _start_charge(seconds: float) -> void:
	_charge = MeshInstance3D.new()
	_charge.mesh = Fx.orb_mesh(0.5)
	_charge.material_override = Fx.glow_material(Color(0.3, 0.75, 1.0, 0.75))
	_charge.position = Vector3(-0.45, 2.3, 0.25)
	_charge.scale = Vector3.ONE * 0.1
	add_child(_charge)
	_charge.create_tween().tween_property(_charge, "scale", Vector3.ONE * 0.75, seconds)


func _end_charge() -> void:
	if _charge != null:
		_charge.queue_free()
		_charge = null


func _tick_skill(_delta: float) -> void:
	if skill == STORM:
		_tick_storm()
	else:
		_tick_spell()


func _on_skill_cancelled() -> void:
	_end_charge()
	if skill == STORM:
		_storm_left = _mage_data().storm_cooldown * (1.0 if _struck else 0.5)


## A shard of ice that hits its structure when it gets there.
func _execute_attack_action() -> void:
	var target := current_target
	if target == null or not is_instance_valid(target) or not _is_target_valid(target):
		return
	play_anim(&"ranged/Ranged_Magic_Shoot")
	var from := global_position + Vector3.UP * 1.6
	var to := _get_attack_point(target) + Vector3.UP
	var bolt := MeshInstance3D.new()
	bolt.mesh = Fx.spike_mesh()
	bolt.material_override = Fx.ice_material()
	get_parent().add_child(bolt)
	bolt.global_position = from
	# The crystal stands along Y: tipped to point where it flies.
	bolt.global_basis = Basis(Quaternion(Vector3.UP, (to - from).normalized())).scaled_local(Vector3(0.3, 0.9, 0.3))
	var info := DamageInfo.new(hit_damage(), data.damage_type, self, 0.0, _facing())
	var holder := get_parent()
	var tween := bolt.create_tween()
	tween.tween_property(bolt, "global_position", to, _mage_data().bolt_seconds)
	tween.tween_callback(func() -> void:
		Fx.shards(holder, to, 6, 0.9, 0.22, 0.4)
		if is_instance_valid(target) and target.has_method(&"take_damage"):
			target.take_damage(info)
		bolt.queue_free())

func is_channeling() -> bool:
	return (skill == SPELL and _burst < _mage_data().spell_marks) or (skill == STORM and not _struck)


func skill_rest() -> float:
	return _mage_data().spell_cooldown
