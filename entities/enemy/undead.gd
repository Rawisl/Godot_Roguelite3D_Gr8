extends SkillEnemy
## Undead. An elite throws its scythe straight out past the commander, spinning, and it comes straight
## back. The red strip on the ground shows how far it goes.

const Boomerang := preload("res://entities/enemy/skills/scythe_boomerang.gd")

const SKILL := &"scythe"
const WARNING := &"undead_scythe"
const THROW_CLIP := &"general/Throw"
## Seconds into the throw clip at which the hand lets go.
const THROW_AT := 0.6
const WAIT_CLIP := &"general/Idle_B"
## Reaching out for the blade as it comes back: the second of the clip where the arm is out, and how many
## seconds before the catch it starts.
const CATCH_CLIP := &"general/Interact"
const CATCH_AT := 0.5
const CATCH_LEAD := 0.35

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _blade: Node3D
var _thrown := false
var _reaching := false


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
	_reaching = false
	_from = global_position
	var reach := flat_distance(hero.global_position) + numbers.overshoot
	_to = _from + _facing() * reach
	warn_line(WARNING, _facing(), reach, numbers.blade_radius * 2.0, numbers.windup)
	act(THROW_CLIP, THROW_AT, numbers.windup)


func _tick_skill(_delta: float) -> void:
	var numbers := data.skill as UndeadSkillData
	if not _thrown:
		if skill_time >= numbers.windup:
			_throw(numbers)
		return
	if is_instance_valid(_blade) and not _blade.done:
		_wait_for_blade()
		return
	if _blade != null or not _scythe_shown():
		_blade = null
		_show_scythe(true)
		_sound_attack(&"scythe_catch")
		follow_through()
	if is_clip_done():
		end_skill(numbers.cooldown)


## Stands ready once the throw has played out, and reaches for the blade as it comes near.
func _wait_for_blade() -> void:
	if not _reaching and _blade.seconds_left() <= CATCH_LEAD:
		_reaching = true
		act(CATCH_CLIP, CATCH_AT, CATCH_LEAD)
	elif not _reaching and is_clip_done():
		keep_clip(WAIT_CLIP)


func _scythe_shown() -> bool:
	var scythe := _scythe()
	return scythe == null or scythe.visible


func _throw(numbers: UndeadSkillData) -> void:
	_thrown = true
	_warnings.clear()
	follow_through()
	_blade = Boomerang.new()
	get_parent().add_child(_blade)
	_blade.damage = roundi(hit_damage() * numbers.damage)
	_blade.damage_type = data.damage_type
	_blade.speed = numbers.speed
	_blade.hit_radius = numbers.blade_radius
	_blade.launch(self, _from, _to, _scythe())
	_show_scythe(false)
	_sound_attack(&"scythe_throw")
	_sound_attack(&"scythe_fly")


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
	_show_scythe(true)
	_thrown = false


func _start_revive() -> void:
	# Before the death pose: ending a skill puts the walk clip back.
	cancel_skill()
	super()


func _exit_tree() -> void:
	cancel_skill()
