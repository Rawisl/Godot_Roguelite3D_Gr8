class_name CoopAllyFx
extends Node3D
## What the other player's fox does, as this machine shows it: its skills, the trail and the sparks of its sword,
## the lines behind a dash and the dust of its steps. The skills are the real ones with the fox as their caster
## (SkillRunner.show_cast), played under SkillActor so that they hurt nobody here; the server says what they did
## (CoopClient._show_hits). Child of the CoopAlly.

const TRAIL := preload("res://art/vfx/fox_commander/combo7_trail.gd")
const CONTACT := preload("res://art/vfx/fox_commander/combo7_hit_fx.gd")
const COMMANDER := preload("res://entities/commander/commander.gd")
const HIT_HEIGHT := 0.9
const SWORD_REACH := 2.2
## Metres from this player's own commander within which the sounds of the other one's skills are heard.
const EARSHOT := 22.0

var ally: CoopAlly
var runner := SkillRunner.new()
var _fx := SkillFxManager.new()
var _trail := TRAIL.new()
var _contact := CONTACT.new()
var _dash := DodgeTrail.new()
var _dust := FootDust.new()
var _weapon_id := &""
var _weapon_model: Node = null
var _swing_clip := &""


func setup(p_ally: CoopAlly, player: AnimationPlayer) -> void:
	ally = p_ally
	name = "CoopAllyFx"
	# Never in the tree: it only starts skills, and must not hear this player's cards.
	runner.caster = ally
	_fx.hero = ally
	_trail.player = player
	_trail.fox = player.get_parent()
	for node: Node in [_fx, _trail, _contact, _dash, _dust]:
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


## A cast of the other player: the skill starts where its fox stands, toward where that player aims.
func cast(skill_id: StringName, level: int, high: bool) -> void:
	runner.show_cast(skill_id, level, high)


## SkillRunner tells of the cast it has just started.
func show_cast_fx(skill_id: StringName, level: int, origin: Vector3, radius: float) -> void:
	_fx.play_cast(skill_id, level, origin, radius)
	var me := get_tree().get_first_node_in_group(&"commander") as Node3D
	# Blade Rain's own sound follows the local commander's swords.
	if skill_id != &"blade_rain" and me != null and me.global_position.distance_to(ally.global_position) < EARSHOT:
		get_tree().call_group(&"skill_sfx", &"_on_skill_cast", skill_id, -1, level, origin, radius)


## The other player's cast was cut, or cut short by a click.
func cut(skill_id: StringName, is_release: bool) -> void:
	SkillActor.play(ally, func() -> void:
		if not is_release:
			for skill in _skills():
				if skill.stops_with_cast():
					skill._on_skill_cast_interrupted(skill_id)
		_fx.cut_cast(skill_id, is_release))


## The fox went down or into the quarter: what it carries on itself goes with it, and its death ends every skill.
func drop_carried(is_dead: bool) -> void:
	for skill in _skills():
		if is_dead or skill.ends_with_commander():
			skill.queue_free()


## Its sword hit a unit.
func strike(unit: Enemy) -> void:
	if _contact.visible:
		var step := maxi(PhantomEchoSkill.CLIPS.find(_swing_clip), 0)
		_contact.spawn_hit(unit.global_position + Vector3.UP * HIT_HEIGHT, Basis(Vector3.UP, ally.yaw) * COMMANDER.CUT_AXIS[step])
	SkillActor.play(ally, func() -> void:
		for skill in _skills():
			if skill is SpiritTalismanSkill:
				(skill as SpiritTalismanSkill)._on_sword_hit(1, ally.model_facing(), [unit]))


func _skills() -> Array[TimedSkill]:
	var found: Array[TimedSkill] = []
	for node in ally.get_parent().get_children():
		if node is TimedSkill and (node as TimedSkill).caster == ally and not node.is_queued_for_deletion():
			found.append(node)
	return found


## Each frame after the pose is in place.
func follow(clip: StringName, is_dashing: bool, weapon_id: StringName) -> void:
	_dash.set_active(is_dashing)
	_dust.set_moving(not ally.is_dead and not is_dashing and ally.velocity.length_squared() > 0.25)
	if weapon_id != _weapon_id:
		_hold(weapon_id)
	if clip == _swing_clip:
		return
	_swing_clip = clip
	var step := PhantomEchoSkill.CLIPS.find(clip)
	if step >= 0:
		_swing(step)


## A swing begins: only the phantom of Phantom Echo needs to know of it.
func _swing(step: int) -> void:
	SkillActor.play(ally, func() -> void:
		for skill in _skills():
			if skill is PhantomEchoSkill:
				(skill as PhantomEchoSkill)._on_swing_started({"combo_step": step + 1, "direction": ally.model_facing(),
					"reach": SWORD_REACH, "arc_deg": 120.0, "speed": 1.0, "strike_in": 0.12, "length": 0.4}))


## The weapon in its hand, as the commander holds it (Commander._swap_weapon_model).
func _hold(weapon_id: StringName) -> void:
	_weapon_id = weapon_id
	if is_instance_valid(_weapon_model):
		_weapon_model.free()
	_weapon_model = null
	var palette: SkillPalette = COMMANDER.PALETTES.get(weapon_id, COMMANDER.PALETTES[&"sword_base"])
	_trail.support_color = palette.band
	_contact.sword_color = palette.band
	var sword := _part(&"weapon_default_model")
	var mount := _part(&"weapon_mount")
	if sword == null or mount == null:
		return
	sword.show()
	var path := COMMANDER.WEAPON_DATA_PATH % weapon_id
	var weapon := load(path) as WeaponData if ResourceLoader.exists(path) else null
	if weapon != null and weapon.model != null:
		_weapon_model = weapon.model.instantiate()
		mount.add_child(_weapon_model)
		sword.hide()


func _part(group: StringName) -> Node3D:
	for node in get_tree().get_nodes_in_group(group):
		if node is Node3D and ally.is_ancestor_of(node):
			return node
	return null
