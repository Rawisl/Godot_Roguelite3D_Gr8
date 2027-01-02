class_name CoopAllyFx
extends Node3D
## What the other player's fox does, as this machine shows it: its skills, the trail and the sparks of its sword,
## the lines behind a dash and the dust of its steps. The skills are the real ones with the fox as their caster
## (SkillRunner.show_cast), played under SkillActor so that they hurt nobody here; the server says what they did
## (CoopClient._show_hits). Its passive cards are copies of the same kind (PassiveRunner). Child of the CoopAlly.

const TRAIL := preload("res://art/vfx/fox_commander/combo7_trail.gd")
const CONTACT := preload("res://art/vfx/fox_commander/combo7_hit_fx.gd")
const COMMANDER := preload("res://entities/commander/commander.gd")
const SWORD_PALETTES := preload("res://art/vfx/sword_palettes.gd")
const HIT_HEIGHT := 0.9
const SWORD_REACH := 2.2

var ally: CoopAlly
var runner := SkillRunner.new()
var _fx := SkillFxManager.new()
var _trail := TRAIL.new()
var _contact := CONTACT.new()
var _dash := DodgeTrail.new()
var _dust := FootDust.new()
var _weapon_id := &""
var _weapon: WeaponData
var _weapon_model: Node3D
var _off_hand_model: Node3D
## The effects of a sword of an element, null for a plain one.
var _sword_fx: SwordFx
## Seconds into the clip of the swing being made at which its blade meets the ground; INF for one that does not, and
## once it has.
var _lands_at := INF
var _swing_clip := &""
## The clips of a combo with the weapon in its hand, in the order of the hits, and the hit of the swing it made last.
var _combo: Array[StringName] = PhantomEchoSkill.CLIPS
var _step := -1
## The colour of its weapon's trail and sparks, and the units its swing has hit (instance id).
var _band := Color.WHITE
var _struck: Dictionary[int, bool] = {}
## The passive cards of this player as last told, rows of [card, level, state].
var _cards: Array = []
## Their copies, only while it has any and is on the field.
var _passives: PassiveRunner
## What its sword does beyond the swings, and the seconds into the clip of the swing being made at which it strikes.
var _sword := CoopAllySword.new()
var _strikes_at := INF


func setup(p_ally: CoopAlly, player: AnimationPlayer) -> void:
	ally = p_ally
	name = "CoopAllyFx"
	# Never in the tree: it only starts skills, and must not hear this player's cards.
	runner.caster = ally
	_fx.hero = ally
	_trail.player = player
	_trail.fox = player.get_parent()
	_trail.holder = ally
	_dash.model = ally.get_node(^"CommanderModel") as Node3D
	_sword.setup(ally, player)
	for node: Node in [_fx, _trail, _contact, _dash, _dust, _sword]:
		add_child(node)
	_show_flashes()
	EventBus.settings_changed.connect(_show_flashes.unbind(3))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(runner):
		runner.free()


func _show_flashes() -> void:
	var reduced: bool = GameState.get_setting(&"reduce_flash", false) == true
	_trail.visible = not reduced
	_contact.visible = not reduced
	if _sword_fx != null:
		_sword_fx.visible = not reduced


## A cast of the other player: the skill starts where its fox stands, toward where that player aims.
func cast(skill_id: StringName, level: int, high: bool) -> void:
	runner.show_cast(skill_id, level, high)


## SkillRunner tells of the cast it has just started.
func show_cast_fx(skill_id: StringName, level: int, origin: Vector3, radius: float) -> void:
	_fx.play_cast(skill_id, level, origin, radius)
	# Blade Rain's own sound follows the local commander's swords.
	if skill_id != &"blade_rain" and SkillActor.is_heard(ally):
		get_tree().call_group(&"skill_sfx", &"_on_skill_cast", skill_id, -1, level, origin, radius)


## The other player's cast was cut, or cut short by a click.
func cut(skill_id: StringName, is_release: bool) -> void:
	SkillActor.play(ally, func() -> void:
		if not is_release:
			for skill in _skills():
				if skill.stops_with_cast():
					skill._on_skill_cast_interrupted(skill_id)
		_fx.cut_cast(skill_id, is_release))


## What passive cards this player holds now.
func set_cards(rows: Array) -> void:
	_sword.follow_state(rows)
	# A sword's row is not a card's: it is drawn with the sword.
	var cards := rows.filter(func(row: Array) -> bool: return not CoopCards.SWORDS.has(row[0]))
	if cards == _cards:
		return
	_cards = cards.duplicate(true)
	_show_cards()


## Their sword left something on the field so many seconds ago.
func sword_move(sword: StringName, move: StringName, args: Array, age: float, number: int) -> void:
	_sword.lay(sword, move, args, age, number)


## One of those cards does something.
func card_move(card: StringName, move: StringName, args: Array) -> void:
	if _passives != null:
		_passives.show_move(card, move, args)


## This player has killed an enemy.
func on_kill() -> void:
	if _passives != null:
		_passives.show_kill()


func _show_cards() -> void:
	if _cards.is_empty() or ally.is_away:
		_drop_cards()
		return
	if _passives == null:
		_passives = PassiveRunner.new()
		_passives.name = "Passives"
		_passives.caster = ally
		add_child(_passives)
		_passives.fx.skill_fx = _fx
	SkillActor.play(ally, func() -> void:
		var held := {}
		for row: Array in _cards:
			held[row[0]] = true
			var effect := _passives.get_effect(row[0])
			if effect == null or effect.level != row[1]:
				_passives.set_card_level(row[0], row[1])
				effect = _passives.get_effect(row[0])
			if effect != null:
				effect.follow_state(row[2])
		for card: StringName in CoopCards.CARDS:
			if not held.has(card):
				_passives.remove_card(card))


func _drop_cards() -> void:
	if _passives == null:
		return
	_passives.queue_free()
	_passives = null
	_drop_shots()


## The shots of its cards fly beside the fox, not under it.
func _drop_shots() -> void:
	for node in ally.get_parent().get_children():
		if node is PassiveBolt and (node as PassiveBolt).caster == ally:
			node.queue_free()


## The fox went down or into the quarter: what it carries on itself goes with it, and its death ends every skill.
func drop_carried(is_dead: bool) -> void:
	for skill in _skills():
		if is_dead or skill.ends_with_commander():
			skill.queue_free()
	if is_dead and _passives != null:
		SkillActor.play(ally, _passives._on_commander_died)
		_drop_shots()


## Its sword hit a unit.
func strike(unit: Enemy) -> void:
	var at := unit.global_position + Vector3.UP * HIT_HEIGHT
	var across: Vector3 = Basis(Vector3.UP, ally.yaw) * COMMANDER.CUT_AXIS[maxi(_step, 0)]
	if _contact.visible:
		_contact.spawn_hit(at, across)
	if sword_effects() != null:
		_sword_fx.struck(at, across)
	SkillActor.play(ally, func() -> void:
		for skill in _skills():
			if skill is SpiritTalismanSkill:
				(skill as SpiritTalismanSkill)._on_sword_hit(1, ally.model_facing(), [unit]))
	# A sword that strikes with two damage types is told of twice; its cards hear of the unit once.
	if _passives != null and not _struck.has(unit.get_instance_id()):
		_struck[unit.get_instance_id()] = true
		_passives.show_hit(unit)


func tint_swing(color: Color) -> void:
	_trail.support_color = color
	_contact.sword_color = color
	if _sword_fx != null:
		_sword_fx.tint_swing(color)


## Back to the colours of the sword, after a card coloured a swing.
func _own_colors() -> void:
	_trail.support_color = _band
	_contact.sword_color = _band
	if _sword_fx != null:
		_sword_fx.tint_swing(Color(1, 1, 1, 0))


func sword_effects() -> SwordFx:
	return _sword_fx if is_instance_valid(_sword_fx) and not _sword_fx.is_queued_for_deletion() else null


## The clip it plays was started over: it is a new swing.
func swing_again() -> void:
	_swing_clip = &""


func _skills() -> Array[TimedSkill]:
	var found: Array[TimedSkill] = []
	for node in ally.get_parent().get_children():
		if node is TimedSkill and (node as TimedSkill).caster == ally and not node.is_queued_for_deletion():
			found.append(node)
	return found


## Each frame after the pose is in place.
func follow(clip: StringName, is_dashing: bool, weapon_id: StringName) -> void:
	# What the cards keep hangs under plain nodes and would not hide with the fox.
	if ally.is_away:
		_drop_cards()
	elif _passives == null and not _cards.is_empty():
		_show_cards()
	# As on the commander: after the dodge, while it recharges.
	_dash.set_active(ally.is_recovering and not ally.is_dead and not ally.is_away)
	_dust.set_moving(not ally.is_dead and not is_dashing and ally.velocity.length_squared() > 0.25)
	if weapon_id != _weapon_id:
		_hold(weapon_id)
	_sword.keep_up()
	if clip != _swing_clip:
		_swing_clip = clip
		_lands_at = INF
		_strikes_at = INF
		var step := step_of(_combo, clip, _step)
		if step >= 0:
			_step = step
			_swing(step)
	_land_blow(clip)
	_strike_blow(clip)


## The hit of combo that clip is, -1 for a clip that is no swing. Looked for after the hit made last first: a weapon
## may make one move at two hits.
static func step_of(combo: Array[StringName], clip: StringName, after: int) -> int:
	var step := combo.find(clip, after + 1)
	return step if step >= 0 else combo.find(clip)


## The clips of a combo with a sword, as the commander picks them (Commander._swing_clip): one with an element may
## swing its own way, every hit or the last one.
static func combo_of(effects: SwordFx) -> Array[StringName]:
	var combo: Array[StringName] = PhantomEchoSkill.CLIPS.duplicate()
	if effects == null:
		return combo
	for hit in combo.size():
		var own := effects.last_clip if hit == combo.size() - 1 else effects.clip_of(hit + 1)
		if own != &"":
			combo[hit] = own
	return combo


## A swing begins: the phantom of Phantom Echo and the passive cards need to know of it.
func _swing(step: int) -> void:
	_struck.clear()
	# A card coloured the last one.
	_own_colors()
	_lands_at = _ground_time(step)
	_strikes_at = _strike_time(step)
	_sword.hit = step + 1
	var swing := {"combo_step": step + 1, "direction": ally.model_facing(), "reach": SWORD_REACH, "arc_deg": 120.0,
			"speed": 1.0, "strike_in": 0.12, "length": 0.4}
	SkillActor.play(ally, func() -> void:
		for skill in _skills():
			if skill is PhantomEchoSkill:
				(skill as PhantomEchoSkill)._on_swing_started(swing))
	if _passives != null:
		_passives.show_swing(swing)


## When the blade of that hit meets the ground, in seconds into its clip; INF for a hit that does not, and for a sword
## with no effect of its own there.
func _ground_time(step: int) -> float:
	if _sword_fx == null:
		return INF
	var animation := _trail.player.get_animation(_combo[step])
	if step < _combo.size() - 1 and not animation.has_meta(&"floor_point"):
		return INF
	return animation.get_meta(&"floor_time", animation.get_meta(&"contact", SwordFx.DATA.get_meta(&"floor_time")))


## Seconds into the clip of that hit at which its blow strikes, as the commander times it (Commander._start_attack).
func _strike_time(step: int) -> float:
	if step == _combo.size() - 1:
		var lands := _ground_time(step)
		if lands != INF:
			return lands
	var clip := _combo[step]
	return _trail.player.get_animation(clip).get_meta(&"contact",
			COMMANDER.CONTACT[maxi(COMMANDER.COMBO_ANIM_CLIPS.find(clip), 0)])


## Whether the clip has come that far.
func _reached(clip: StringName, seconds: float) -> bool:
	var player := _trail.player
	return (player.current_animation_position if player.is_playing() else player.get_animation(clip).length) >= seconds


func _strike_blow(clip: StringName) -> void:
	if _strikes_at == INF or ally.is_dead or ally.is_away or not _reached(clip, _strikes_at):
		return
	_strikes_at = INF
	_sword.strike()


## The sword's own effect starts where the blade meets the ground, as on the commander (Commander._slam_ground). Only
## its look: what the blow does there is the server's.
func _land_blow(clip: StringName) -> void:
	if _lands_at == INF or ally.is_dead or ally.is_away or sword_effects() == null:
		return
	if not _reached(clip, _lands_at):
		return
	_lands_at = INF
	var player := _trail.player
	var animation := player.get_animation(clip)
	var speed := absf(player.get_playing_speed()) / (1.0 if animation.has_meta(&"take_off") else TRAIL.FINISHER_SWING_SPEED)
	var rate := 1.0 if is_zero_approx(speed) else clampf(speed, 0.5, 2.5)
	var way := ally.model_facing()
	var shape := COMMANDER.slam_shape(_weapon)
	if _sword_fx is FireSwordFx:
		(_sword_fx as FireSwordFx).set_turns(BurningGround.arms_of(_weapon))
	_sword_fx.slam(COMMANDER.slam_spot(ally.global_position, way), way, rate, shape.x, shape.y)
	_sword.freeze(_weapon, rate)


## The weapon in its hands, held, carried and coloured as the commander does it (Commander._take_in_hand).
func _hold(weapon_id: StringName) -> void:
	_weapon_id = weapon_id
	for model: Node3D in [_weapon_model, _off_hand_model]:
		if is_instance_valid(model):
			model.free()
	_weapon_model = null
	_off_hand_model = null
	var before := _weapon
	var path := COMMANDER.WEAPON_DATA_PATH % weapon_id
	_weapon = load(path) as WeaponData if ResourceLoader.exists(path) else null
	_band = SWORD_PALETTES.of(weapon_id).band
	_step = -1
	_lands_at = INF
	_strikes_at = INF
	var sword := _part(&"weapon_default_model")
	var mount := _part(&"weapon_mount")
	if sword != null and mount != null:
		sword.show()
		if _weapon != null and _weapon.model != null:
			var models := COMMANDER.put_in_hands(_weapon, mount, _part(&"weapon_mount_left"))
			_weapon_model = models[0]
			_off_hand_model = models[1] if models.size() > 1 else null
			sword.hide()
	var body := ally.get_node(^"CommanderModel")
	COMMANDER.carry_sword(_weapon_model, body.find_child("FoxBodySway", true, false) as FoxBodySway,
			body.find_child("FoxSwordCarry", true, false) as FoxSwordCarry)
	# The same sword in its other form: what still shows of the last one plays out.
	var is_turned := before != null and _weapon != null and (before.form == _weapon or _weapon.form == before)
	_bring_up_sword_fx(is_turned)
	if is_turned and before.form == _weapon and _sword_fx != null:
		_sword_fx.turn_up()
	_sword.hold(_weapon, before, _sword_fx)
	_combo = combo_of(_sword_fx)
	_own_colors()


## A sword with an element cuts and sounds its own way instead of with the plain trail, as on the commander
## (Commander._bring_up_sword_fx). turns: it is the sword in hand in another form.
func _bring_up_sword_fx(turns: bool) -> void:
	var blade := _blade_of(_weapon_model)
	var effects := blade.effects if blade != null else null
	_trail.plain_cuts = effects == null
	_trail.last_blow(PhantomEchoSkill.CLIPS[-1])
	if _sword_fx != null and (effects == null or _sword_fx.scene_file_path != effects.resource_path):
		if turns:
			_sword_fx.retire()
		else:
			_sword_fx.queue_free()
		_sword_fx = null
	if effects == null:
		return
	if _sword_fx == null:
		_sword_fx = effects.instantiate() as SwordFx
		_sword_fx.player = _trail.player
		_sword_fx.fox = _trail.fox
		_sword_fx.carry = ally.get_node(^"CommanderModel").find_child("FoxSwordCarry", true, false) as FoxSwordCarry
		_sword_fx.holder = ally
		_sword_fx.visible = _trail.visible
		add_child(_sword_fx)
	_sword_fx.take_up(blade, _blade_of(_off_hand_model))
	_trail.last_blow(_sword_fx.last_clip)


static func _blade_of(model: Node3D) -> SwordBlade:
	return model.get_node_or_null(^"SwordBlade") as SwordBlade if is_instance_valid(model) else null


func _part(group: StringName) -> Node3D:
	var body := ally.get_node(^"CommanderModel")
	for node in get_tree().get_nodes_in_group(group):
		if node is Node3D and body.is_ancestor_of(node):
			return node
	return null
