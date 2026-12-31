class_name CoopAllySword
extends Node
## What the sword of another player's fox does beyond its swings, as this machine shows it: the dragons, waves, storm
## and bolts of the lightning sword (DragonSwings), the burning ground, the whirlwinds and the ice round what it froze.
## These are the nodes the commander uses, with that fox as who holds them: they hurt nobody here and are heard only
## from near. How far the lightning sword is comes as its owner last told it, and is kept while the fox holds another or
## is off the field; what lies on the field comes with its age (CoopCards.SWORDS). Child of the CoopAllyFx.

const COMMANDER := preload("res://entities/commander/commander.gd")
## Seconds a sword's mark is old before it is one from before this player came: run through, and on a node of its own.
const LATE := 0.25
## Seconds after its wave has run out that a frozen unit is still looked for: the word of it comes with the snapshots.
const FREEZE_SLACK := 0.5

var ally: CoopAlly
## The hit of the combo the fox is swinging, from 1.
var hit := 0
## Null before the fox has held a sword with dragons, and while it is down or off the field.
var swings: DragonSwings
var _player: AnimationPlayer
var _weapon: WeaponData
var _effects: SwordFx
## The last word of the lightning sword, [charges, stage, second]; empty before the first.
var _state: Array = []
## The first word said it had turned already: they came in late, so no bolt turns it here.
var _turned_at_first := false
var _fire: BurningGround
var _tornadoes: SwordTornadoes
## Those called up before this player came, each on a node of its own until it is over.
var _late: Array[SwordTornadoes] = []
var _ice: IceBlocks
## The server's numbers of what was laid already: told again after a lost line, it is not laid again.
var _laid: Dictionary[int, bool] = {}
## Seconds the ice still closes round what stands frozen within so many metres of where the blow landed.
var _freezing := 0.0
var _freeze_at := Vector3.ZERO
var _freeze_radius := 0.0


func setup(p_ally: CoopAlly, player: AnimationPlayer) -> void:
	ally = p_ally
	name = "CoopAllySword"
	_player = player


## The sword now in its hands, the one before it, and the effects it cuts with (null for a plain sword).
func hold(weapon: WeaponData, before: WeaponData, effects: SwordFx) -> void:
	_weapon = weapon
	_watch(effects)
	if swings == null:
		keep_up()
		return
	if not _holds_dragons():
		swings.hide_on_body()
		return
	if before != null and before.form == weapon:
		swings.turn(weapon)
	elif before != null and weapon.form == before:
		swings.lose_form()
	_apply()


## Its row of the list of its player, when that has one of a sword.
func follow_state(rows: Array) -> void:
	for row: Array in rows:
		# The whole list comes again whenever any card of theirs changes.
		if not CoopCards.SWORDS.has(row[0]) or CoopCards.state_of(row[0]) == 0 or row[2] == _state:
			continue
		if row[2][1] < DragonSwings.Stage.TURNED:
			_turned_at_first = false
		elif _state.is_empty():
			_turned_at_first = true
		_state = (row[2] as Array).duplicate()
		_apply()


## Their sword left something on the field so many seconds ago.
func lay(sword: StringName, move: StringName, args: Array, age: float, number: int) -> void:
	if ally.is_dead or ally.is_away or _laid.has(number) or not CoopCards.SWORDS.has(sword):
		return
	var past := maxf(age, 0.0)
	if past >= CoopCards.lies_for(sword):
		return
	_laid[number] = true
	var weapon := load(CoopCards.WEAPON_PATH % sword) as WeaponData
	var way := Vector3.BACK.rotated(Vector3.UP, args[1])
	match move:
		&"lay":
			if _fire == null:
				_fire = BurningGround.new()
				_fire.name = "BurningGround"
				# A child of the fox itself: that is who it asks whether it may burn anybody.
				ally.add_child(_fire)
			_fire.lay(args[0], way, weapon, 0.0, 0.0, weapon.damage_type, args[2], past)
		&"call_up":
			_call_up(args[0], way, weapon, past)


## The blade of a sword that freezes has met the ground, at that attack speed against the plain one.
func freeze(weapon: WeaponData, rate: float) -> void:
	if weapon.get_param(&"freeze_duration") <= 0.0:
		return
	_freezing = FrostNova.SPREAD_TIME / maxf(rate, 0.1) + FREEZE_SLACK
	_freeze_at = ally.global_position
	_freeze_radius = weapon.get_param(&"freeze_radius")


## What the server froze of them wears the ice here; which units those are only comes with their status.
func _physics_process(delta: float) -> void:
	if _freezing <= 0.0:
		return
	_freezing -= delta
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy.is_dead or enemy.frozen_timer <= 0.0 \
				or enemy.flat_hit_distance_sq(_freeze_at) > _freeze_radius * _freeze_radius:
			continue
		if _ice == null:
			_ice = IceBlocks.new()
			_ice.name = "IceBlocks"
			_ice.holder = ally
			ally.add_child(_ice)
		_ice.wrap(enemy)


func _call_up(from: Vector3, way: Vector3, weapon: WeaponData, past: float) -> void:
	_late = _late.filter(func(node: SwordTornadoes) -> bool:
		if node.is_out():
			return true
		node.queue_free()
		return false)
	if past <= LATE:
		if _tornadoes == null:
			_tornadoes = _new_tornadoes()
		_tornadoes.call_up(from, way, weapon, ally)
		return
	var node := _new_tornadoes()
	_late.append(node)
	node.call_up(from, way, weapon, ally)
	node.skip(past)


func _new_tornadoes() -> SwordTornadoes:
	var node := COMMANDER.SWORD_TORNADOES.instantiate() as SwordTornadoes
	ally.add_child(node)
	return node


## Each frame: nothing of it is left on a fox that is down or off the field, and it is all back with them.
func keep_up() -> void:
	if ally.is_dead or ally.is_away:
		_drop()
		return
	# Built as the sword is taken: not in the frame the blow of the first one lands.
	if _tornadoes == null and _weapon != null and _weapon.get_param(&"tornado_count") >= 1.0:
		_tornadoes = _new_tornadoes()
	if swings != null or not _holds_dragons():
		return
	swings = DragonSwings.new()
	add_child(swings)
	swings.setup(ally, _player)
	_apply()


## Its blade has come through.
func strike() -> void:
	if swings != null and _holds_dragons():
		swings.strike()


func _drop() -> void:
	_freezing = 0.0
	if _fire != null:
		_fire.put_out()
	# Freed at once, so nothing of them strikes or sounds in the frames left.
	for node: Node in [swings, _tornadoes, _ice] + _late:
		if node != null:
			node.get_parent().remove_child(node)
			node.queue_free()
	swings = null
	_tornadoes = null
	_ice = null
	_late.clear()


func _holds_dragons() -> bool:
	return COMMANDER.has_dragons(_weapon)


func _is_form() -> bool:
	return _weapon != null and _weapon.get_param(&"slam_every") > 0.0


func _apply() -> void:
	if swings == null:
		return
	if not _state.is_empty():
		swings.follow_state(_state[0], _state[1], _state[2] > 0, _is_form(), _is_form() or _turned_at_first)
	if not _holds_dragons():
		swings.hide_on_body()
	elif swings.is_waiting():
		swings.show_full(_weapon)
	# One word of a change mostly comes before the pose of it: what shows stays until the sword itself is swapped.
	elif swings.is_on() == _is_form():
		swings.show_on_body()


func _watch(effects: SwordFx) -> void:
	_effects = effects
	if effects == null or effects.cut_begun.is_connected(_on_cut_begun):
		return
	effects.cut_begun.connect(_on_cut_begun.bind(effects))
	effects.blade_raised.connect(_on_blade_raised.bind(effects))
	effects.sky_called.connect(_on_sky_called.bind(effects))


## The effects of a sword laid aside play out and are not heard from.
func _is_in_hand(effects: SwordFx) -> bool:
	return swings != null and effects == _effects and _holds_dragons()


func _on_cut_begun(path: Dictionary, is_last: bool, effects: SwordFx) -> void:
	if _is_in_hand(effects):
		swings.begin_cut(path, effects.blade, is_last, _weapon, COMMANDER.slams(_weapon, hit))


func _on_blade_raised(effects: SwordFx) -> void:
	if _is_in_hand(effects):
		swings.gather_storm(_weapon)


func _on_sky_called(effects: SwordFx) -> void:
	if _is_in_hand(effects):
		swings.call_down(_weapon)
