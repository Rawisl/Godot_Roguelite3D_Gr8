extends "res://entities/enemy/staged_boss.gd"
## Viêm Long, the Inferno's last boss: what the sword, the skills and the stone throwers hit, and its
## health. Phase 1 is the armour, phase 3 the core; between them it flies and only stones count. Its mind
## is dragon_fight_moves.gd, which moves it and picks its attacks. Its two changes of shape are filmed by
## the break stage as scenes of their own (breaks/dragon_film.gd).

signal phase1_over
signal stone_hit
signal fallen

const LOOKS: Array[PackedScene] = [
	preload("res://contents/assets/characters/inferno_monsters/rock_dragon.glb"),
	preload("res://contents/assets/characters/inferno_bosses/viem_long_p2.glb"),
	preload("res://contents/assets/characters/inferno_bosses/viem_long.glb"),
]
## The first form's moves are the second's clips: their bones are the same.
const LENT: Array[StringName] = [&"claw", &"roar_rise", &"sky_roar", &"fire_breath"]

## Its own names for the clips every unit plays as it dies or is stunned.
const ALIASES := {&"Idle_A": &"idle", &"Hit_B": &"hit", &"Death_A": &"death"}
const ENTRANCE := preload("res://levels/inferno/bosses/entrances/viem_long.gd")
## Its changes of shape as scenes; a co-op server names one to the players by its place here.
const SCENES: Array[GDScript] = [preload("res://levels/inferno/bosses/breaks/dragon_rise.gd"),
		preload("res://levels/inferno/bosses/breaks/dragon_fall.gd")]
## Loaded as it is made: the mind names this script in turn.
const MIND := "res://levels/inferno/bosses/dragon_fight_moves.gd"

## Its mind: MIND, or one given before it enters the tree (tools/inferno/dragon_fight.gd).
var mind: Node3D
## Off the ground: the sword and the skills do nothing to it.
var flying := false
## Nothing at all hurts it: the change of phase, and the fire round its dive.
var untouchable := false
## Which of LOOKS it wears.
var shape := 0
var look: Node3D
## The change of shape playing as a scene, and whether a stage has taken it.
var _scene: GDScript
## Co-op: what the server settled of the scene (break_plan).
var _plan := {}
var _filmed := false


func _ready() -> void:
	super()
	wear(0)
	if mind == null:
		mind = load(MIND).new()
	mind.body = self
	mind.top_level = true
	add_child(mind)


## Puts on the shape of a phase, 0 to 2.
func wear(phase: int) -> void:
	shape = phase
	if look != null:
		look.get_parent().remove_child(look)
		look.queue_free()
	look = LOOKS[phase].instantiate() as Node3D
	$Model.add_child(look)
	anim_player = look.find_children("*", "AnimationPlayer", true, false)[0]
	if phase == 0:
		var lender := LOOKS[1].instantiate()
		var from: AnimationPlayer = lender.find_children("*", "AnimationPlayer", true, false)[0]
		for clip in LENT:
			if not anim_player.has_animation(clip):
				anim_player.get_animation_library(&"").add_animation(clip, from.get_animation(clip))
		lender.free()
	var general := AnimationLibrary.new()
	for alias: StringName in ALIASES:
		general.add_animation(alias, anim_player.get_animation(ALIASES[alias]))
	if anim_player.has_animation_library(&"general"):
		anim_player.remove_animation_library(&"general")
	anim_player.add_animation_library(&"general", general)
	# The hurt boxes follow the new skeleton.
	_size_hurt_box()
	_renew_hit_reaction()


## No core, plates or vents borrowed from the Bulwark: the fight shows its own changes of shape.
func wants_core_fx() -> bool:
	return false


# --- Its changes of shape, as scenes ---------------------------------------------------------------

## Gives a change of shape to the break stage, as a scene of its own. False when nobody takes it: the
## fight then plays the change itself.
func film(scene: GDScript) -> bool:
	_scene = scene
	_crack_due = true
	_burst_due = true
	get_tree().call_group(BREAK_STAGE, &"play", self)
	if not _filmed:
		_scene = null
		_crack_due = false
		_burst_due = false
	return _filmed


func entrance() -> GDScript:
	return ENTRANCE


func is_filmed() -> bool:
	return _filmed


func break_style() -> StringName:
	return _scene.STYLE if _scene != null else &""


func break_burst_at() -> float:
	return _scene.BURST if _scene != null else 0.0


func break_shot() -> Dictionary:
	return _scene.SHOT if _scene != null else {}


func can_film_break() -> bool:
	return _scene != null


func break_position() -> float:
	return 0.0


## The scene keeps the time, and moves and turns the body itself.
func pace_break(_speed: float) -> void:
	pass


func snap_pose(_yaw: float) -> void:
	pass


func break_progress() -> float:
	return 0.0


func run_break(seconds: float) -> void:
	if break_effect() != null:
		_break_fx.call(&"run", seconds)


func break_view() -> Dictionary:
	return _break_fx.call(&"view")


func be_filmed(on: bool) -> void:
	# A player's copy has put the new shape on itself, so the server's word of it will not make it take the new bones.
	if CoopMode.is_client() and _filmed and not on:
		mind.call(&"_take_bones")
	_filmed = on
	if not on:
		_scene = null


## Co-op server: which scene and what is settled of it, so that every machine films and ends it alike.
func break_plan() -> Dictionary:
	_plan = _scene.plan(self, mind.get(&"_hero"))
	_plan["scene"] = SCENES.find(_scene)
	return _plan


## Co-op: a player's copy takes up the scene the server's stands for.
func ready_break(plan := {}) -> void:
	_plan = plan
	_scene = SCENES[clampi(int(plan.get("scene", 0)), 0, SCENES.size() - 1)]
	_crack_due = true
	_burst_due = true


## Co-op server: the fight waits for the scene as it does in a game of one.
func stand_for_break(on: bool) -> void:
	be_filmed(on)


## Co-op server: the scene's ending, without the scene.
func finish_unseen(_clip: float) -> void:
	_crack_due = false
	_burst_due = false
	_scene.leave(self, _plan)


## What was settled of the scene under way before it began; empty in a game of one.
func shot_plan() -> Dictionary:
	return _plan


## The stage is done with it, at its end or skipped: the scene leaves the dragon as the fight takes it on.
func end_break_within(_seconds: float) -> void:
	if break_effect() != null:
		_break_fx.call(&"finish")


func _new_break_fx() -> BreakFx:
	return _scene.new() as BreakFx


## It has no Enrage of the armourless to show.
func _shows_enrage() -> bool:
	return false


# ---------------------------------------------------------------------------------------------------

## The white flash and the stop of a hit keep the body they first saw: hand them the new one.
func _renew_hit_reaction() -> void:
	for reactions: HitReactionManager in get_tree().root.find_children("*", "HitReactionManager", true, false):
		reactions.rebind(self, anim_player)


func _physics_process(delta: float) -> void:
	if is_dead:
		if mind.ends_wave():
			super(delta)
		return
	_update_hurt_parts()
	_tick_status(delta)


func get_resist(dmg_type: Enums.DamageType) -> float:
	return 0.0 if flying or untouchable else super(dmg_type)


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	if not flying and not untouchable:
		return super(damage_input, p_damage_type)
	var info := damage_input as DamageInfo
	if is_dead or info == null:
		return 0
	if flying and not untouchable and is_instance_valid(info.source) and info.source.is_in_group(&"siege_catapult"):
		stone_hit.emit()
	elif info.is_from_commander() and not info.is_dot:
		EventBus.damage_immune.emit(self, info)
	return 0


## Out of reach, nothing of it can be taken either.
func lose_current_hp_share(share: float) -> int:
	return 0 if flying or untouchable else super(share)


func model_number() -> int:
	return shape


## Co-op: what a player's machine cannot see of the fight, and there, as the server has it.
func pack() -> Array:
	return mind.call(&"pack")


func follow(state: Array) -> void:
	mind.call(&"follow", state)


## Co-op: the end of a player's copy. Its clip comes with the unit's death.
func fall_here() -> void:
	mind.call(&"show_end")


## It cannot be called back to fight for the commander.
func can_change_sides() -> bool:
	return false


## The end of phase 1. How long it lasts is the fight's to say, so the base's clock is left alone.
func _start_armor_break_transition() -> void:
	if phase_broken:
		return
	phase_broken = true
	untouchable = true
	current_phase = Enums.BossPhase.TRANSITION
	_tell_phase(&"TRANSITION")
	EventBus.boss_hp_changed.emit(0, current_core_hp, &"TRANSITION")
	phase1_over.emit()


func _walk_on() -> void:
	pass


## Sets it at the start of a phase, 1 to 3, with the health that goes with it.
func begin_phase(phase: int) -> void:
	phase_broken = phase > 1
	flying = phase == 2
	untouchable = phase == 2
	current_armor_hp = max_armor_hp if phase == 1 else 0
	current_core_hp = max_core_hp
	current_phase = [Enums.BossPhase.ARMORED, Enums.BossPhase.TRANSITION, Enums.BossPhase.EXPOSED][phase - 1]
	health.hp = current_armor_hp + current_core_hp
	_tell_phase(_get_phase_name())
	EventBus.boss_hp_changed.emit(current_armor_hp, current_core_hp, _get_phase_name())


func _on_died() -> void:
	if is_dead:
		return
	if mind.ends_wave():
		super()
	else:
		_lie_down()
	fallen.emit()


## The end of a playtest: it pays nothing and ends no wave, for there is none.
func _lie_down() -> void:
	is_dead = true
	_markers.refresh()
	remove_from_group(&"enemy")
	remove_from_group(&"boss")
	collision_layer = 0
	collision_mask = 0
	for hurt_shape in _hurt_shapes:
		hurt_shape.set_deferred("disabled", true)
	EventBus.boss_hp_changed.emit(0, 0, _get_phase_name())
