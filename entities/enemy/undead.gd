extends SkillEnemy
## Undead. An elite throws its scythe: the blade goes out past the commander along one half of a
## circle and spins back along the other. The path is drawn on the ground before the throw.

const Boomerang := preload("res://entities/enemy/skills/scythe_boomerang.gd")

const SKILL := &"scythe"
const THROW_CLIP := &"general/Throw"
## Seconds into the throw clip at which the hand lets go.
const THROW_AT := 0.6

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _path: Node3D
var _blade: Node3D
var _thrown := false


func _try_skill() -> void:
	if not has_skill() or is_instance_valid(_blade):
		return
	var numbers := data.skill as UndeadSkillData
	var hero := hero_within(numbers.cast_range)
	if hero == null or flat_distance(hero.global_position) < numbers.min_range:
		return
	start_skill(SKILL)
	face(hero.global_position)
	_thrown = false
	_from = global_position
	var reach := flat_distance(hero.global_position) + numbers.overshoot
	_to = _from + _facing() * reach
	_path = Boomerang.make_path(get_parent(), _from, _to)
	if anim_player != null and anim_player.has_animation(THROW_CLIP):
		play_anim(THROW_CLIP, THROW_AT / maxf(numbers.windup, 0.05))


func _tick_skill(_delta: float) -> void:
	var numbers := data.skill as UndeadSkillData
	if not _thrown:
		if skill_time >= numbers.windup:
			_throw(numbers)
		return
	if is_instance_valid(_blade) and not _blade.done:
		return
	_show_scythe(true)
	_blade = null
	end_skill(numbers.cooldown)


func _throw(numbers: UndeadSkillData) -> void:
	_thrown = true
	_blade = Boomerang.new()
	get_parent().add_child(_blade)
	_blade.damage = roundi(hit_damage() * numbers.damage)
	_blade.damage_type = data.damage_type
	_blade.speed = numbers.speed
	_blade.hit_radius = numbers.blade_radius
	_blade.catch_blend = numbers.catch_blend
	_blade.launch(self, _from, _to, _scythe())
	# The line on the ground now lasts as long as the blade does.
	_blade.path_node = _path
	_path = null
	_show_scythe(false)
	_sound_attack(&"enemy_bow")


func _scythe() -> Node3D:
	return find_child("Scythe", true, false) as Node3D


func _show_scythe(shown: bool) -> void:
	var scythe := _scythe()
	if scythe != null:
		scythe.visible = shown


func cancel_skill(cooldown: float = OPENING_DELAY) -> void:
	# A blade already in the air costs the whole cooldown.
	if _thrown and data.skill != null:
		cooldown = data.skill.cooldown
	super(cooldown)


func _on_skill_cancelled() -> void:
	_drop_path()
	_show_scythe(true)
	_thrown = false


func _start_revive() -> void:
	# Before the death pose: ending a skill puts the walk clip back.
	cancel_skill()
	super()


func _drop_path() -> void:
	if is_instance_valid(_path):
		_path.queue_free()
	_path = null


func _exit_tree() -> void:
	_drop_path()
