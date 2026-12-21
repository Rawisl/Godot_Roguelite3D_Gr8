extends "res://levels/cave/enemies/cave_enemy.gd"
## Fallen barbarian. Up close it rears back (red circle), whirls the axe all round it and ends the
## whirl with a chop that splits the floor. The whirl is turned here, not played from the spin clip,
## whose turned hips stayed turned and left it walking backwards.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")

const SPIN_RANGE := 2.7
const SPIN_RADIUS := 3.2
const WINDUP := 0.8
const SPIN_SECONDS := 0.9
const SPIN_TURNS := 3.0
const SPIN_HITS := 2
const SPIN_DAMAGE := 0.65
## From the end of the whirl to the chop landing.
const CHOP_WAIT := 0.28
const CHOP_DAMAGE := 1.1
const CHOP_KNOCKBACK := 4.0
const RECOVER := 0.65
const SPIN_COOLDOWN := 5.0
const CHOP_CLIP := &"melee/Melee_2H_Attack_Chop"
## Held still through the whirl: the axe stretched out.
const REACH_CLIP := &"melee/Melee_2H_Attack_Slice"
const REACH_AT := 0.42
const EMBER := Color(1.0, 0.68, 0.3)

var _hits := 0
var _stage := 0
var _chopped := false


func _try_skill() -> void:
	var hero := hero_within(SPIN_RANGE)
	if hero == null:
		return
	start_skill(&"spin")
	face(hero.global_position)
	_hits = 0
	_stage = 0
	_chopped = false
	warn_circle(&"barbarian_spin", global_position, SPIN_RADIUS, WINDUP)
	# The clip's first half raises the axe.
	play_anim(CHOP_CLIP, 0.45 / WINDUP)


func _tick_skill(_delta: float) -> void:
	var model := get_node(^"Model") as Node3D
	var look := model.get_node(^"Look") as Node3D
	var holder := get_parent()
	if skill_time < WINDUP:
		model.rotation.x = -0.3 * smoothstep(0.0, 1.0, skill_time / WINDUP)
		return
	var spun := (skill_time - WINDUP) / SPIN_SECONDS
	if spun < 1.0:
		if _stage == 0:
			_stage = 1
			play_anim(REACH_CLIP)
			if anim_player != null:
				anim_player.seek(REACH_AT, true)
				anim_player.pause()
		look.rotation.y = TAU * SPIN_TURNS * spun
		model.rotation.x = 0.12
		if _hits < SPIN_HITS and spun >= (_hits + 0.15) / SPIN_HITS:
			_hits += 1
			Fx.arc(holder, global_position + Vector3.UP * 1.1, rotation.y, SPIN_RADIUS, EMBER, 320.0, 0.12, 0.4, 0.35)
			Fx.cloud(holder, global_position + Vector3.UP * 0.2, SPIN_RADIUS * 0.6, 12, 0.7, Color(0.75, 0.8, 0.9))
			strike_hero(global_position, SPIN_RADIUS, SPIN_DAMAGE, 0.0)
		return
	if _stage == 1:
		_stage = 2
		look.rotation.y = 0.0
		play_anim(CHOP_CLIP, 1.2)
		if anim_player != null:
			anim_player.seek(0.5, true)
	var after := skill_time - WINDUP - SPIN_SECONDS
	model.rotation.x = -0.2 if after < CHOP_WAIT * 0.6 else 0.3
	if not _chopped and after >= CHOP_WAIT:
		_chopped = true
		var ahead := global_position + _facing() * 1.4
		Fx.arc(holder, global_position + Vector3.UP * 1.3, rotation.y, 2.2, EMBER, 120.0, PI / 2.2)
		Fx.cracks(holder, ahead, 2.4)
		Fx.ring(holder, ahead, SPIN_RADIUS, EMBER)
		Fx.shards(holder, ahead + Vector3.UP * 0.3, 10, 2.0, 0.3)
		EventBus.screen_shake_requested.emit(0.2, &"cave_enemy")
		strike_hero(global_position, SPIN_RADIUS, CHOP_DAMAGE, CHOP_KNOCKBACK)
	if after >= RECOVER:
		_stand_straight()
		end_skill(SPIN_COOLDOWN)


func _stand_straight() -> void:
	(get_node(^"Model") as Node3D).rotation.x = 0.0
	(get_node(^"Model/Look") as Node3D).rotation.y = 0.0


## Braced for the whirl: the fox's blows neither shove it out of reach nor break it off.
func is_steady() -> bool:
	return skill == &"spin"


func _on_skill_cancelled() -> void:
	_stand_straight()
