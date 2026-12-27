extends "res://entities/enemy/boss_enemy.gd"
## Viêm Long, the Inferno's last boss: what the sword, the skills and the stone throwers hit, and its
## health. Phase 1 is the armour, phase 3 the core; between them it flies and only stones count. Its mind
## is dragon_fight_moves.gd, which moves it and picks its attacks.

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
## Loaded as it is made: the mind names this script in turn.
const MIND := "res://levels/inferno/bosses/dragon_fight_moves.gd"

## Its mind: MIND, or one given before it enters the tree (tools/inferno/dragon_fight.gd).
var mind: Node3D
## Off the ground: the sword and the skills do nothing to it.
var flying := false
## Nothing at all hurts it: the change of phase, and the fire round its dive.
var untouchable := false
var look: Node3D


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


## The white flash and the stop of a hit keep the body they first saw: hand them the new one.
func _renew_hit_reaction() -> void:
	for reactions in get_tree().root.find_children("*", "HitReactionManager", true, false):
		var hit: Dictionary = reactions._hits.get(self, {})
		if not hit.is_empty():
			hit.merge({"meshes": reactions._flash_meshes(self), "player": anim_player, "speed": 1.0,
					"before": {}, "flash_on": false, "flash_until": 0.0, "freeze_until": 0.0}, true)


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
	EventBus.boss_phase_changed.emit(&"TRANSITION")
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
	EventBus.boss_phase_changed.emit(_get_phase_name())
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
