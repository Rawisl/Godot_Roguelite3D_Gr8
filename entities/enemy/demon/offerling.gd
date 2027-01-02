class_name Offerling
extends DemonEnemy
## Cheap, in packs, and never fights: it walks to the nearest altar, kneels and dies
## there for a Dark Seal. Killed on the way it is worth nothing to its side.

const Mark := preload("res://entities/enemy/demon/demon_mark.gd")
const Husk := preload("res://entities/enemy/demon/demon_husk.gd")
const RITE := preload("res://art/materials/demon_offerling_rite.tres")
const TRAIL := preload("res://art/materials/demon_offerling_trail.tres")
const ANSWER := preload("res://art/materials/demon_altar_wake.tres")
const RITE_REACH := 1.1
## Width and length of the light under its feet, and metres it lies ahead of them.
const TRAIL_SIZE := Vector2(0.5, 2.6)
const TRAIL_AHEAD := 0.7
## Height of the slab of a fixed altar: what is drawn there lies on top of it.
const SLAB_TOP := 0.42
const GROUND := 0.06
## Where on the altar's rim the threads into its chest start, by angle off the way to it.
const THREAD_ANGLES: Array[float] = [-0.9, 0.9]
const THREAD_RIM := 0.8
const CHEST := Vector3(0.0, 0.35, 0.0)
## How far it bows while it gives itself, and how fast it gets there, in degrees and degrees a second.
const BOW_DEG := 16.0
const BOW_SPEED := 40.0
const HUSK_TIME := 0.8
const ANSWER_TIME := 0.7

## In the hands of an elite, or on its way through the air.
var is_held := false
var _altar: Node3D
var _trail: Mark
var _rite: Mark
var _threads: Array[DemonBeam] = []


func _physics_process(delta: float) -> void:
	super(delta)
	var model := get_node_or_null(^"Model") as Node3D
	if model == null or is_dead:
		return
	var bow := deg_to_rad(BOW_DEG) if is_casting() else 0.0
	model.rotation.x = move_toward(model.rotation.x, bow, deg_to_rad(BOW_SPEED) * delta * TimeManager.arena_scale_for(self))


func _run_errand(_delta: float) -> bool:
	var rules := DemonRules.find(get_tree())
	if rules == null:
		return false
	if not is_instance_valid(_altar) or _altar.is_queued_for_deletion():
		_altar = rules.nearest_altar(self)
	if _altar == null:
		return false
	if walk_to(_altar.global_position, _kneel_distance()):
		_drop_trail()
		start_cast()
	else:
		_light_way()
	return true


## Taken off its feet by an elite of its kind, or put back on them.
func hold_up(on: bool) -> void:
	is_held = on
	velocity = Vector3.ZERO
	_drop_trail()
	set_physics_process(not on)
	if not on:
		arrive()


func _end_errand() -> void:
	super()
	_drop_trail()


func _kneel_distance() -> float:
	var fixed := _altar as DemonAltar
	return fixed.reach if fixed != null else demon().altar_touch


func _on_cast_done() -> void:
	var rules := DemonRules.find(get_tree())
	if rules == null or not is_instance_valid(_altar):
		return
	if is_heal_sealed():
		health.heal_blocked.emit()
	else:
		rules.add_seal()
	if not cull(&"OFFERED"):
		return
	var word: Variant = CoopMode.word_of_unit(self)
	if word != null:
		CoopMode.tell(["given", word])
	_show_offered()


func _execute_attack_action() -> void:
	pass


## It never strikes, so it would be of no use to the commander.
func can_change_sides() -> bool:
	return false


#region Its look
## A thin light under its feet that points at the altar.
func _light_way() -> void:
	var way := _altar.global_position - global_position
	way.y = 0.0
	way = way.normalized()
	var at := global_position + way * TRAIL_AHEAD + Vector3.UP * GROUND
	if not is_instance_valid(_trail):
		_trail = Mark.lay_strip(self, at, TRAIL_SIZE, TRAIL, look_of_fx(), 0.0) as Mark
	_trail.global_position = at
	_trail.global_rotation = Vector3(0.0, atan2(way.x, way.z), 0.0)


func _drop_trail() -> void:
	if is_instance_valid(_trail):
		_trail.stop()
	_trail = null


## The circle opens under it, its runes light one by one, and the altar feeds light into its chest.
func start_cast() -> void:
	if is_casting():
		return
	_measure_head()
	super()
	if not is_casting():
		return
	_rite = Mark.lay(self, global_position + Vector3.UP * _floor_height(), RITE_REACH, RITE, look_of_fx(), cast_left) as Mark
	_rite.quicken = 2.4
	charge_on("Body", cast_left, 0.9, CHEST)
	var chest := part_of_model("Body")
	var giver := _light_giver()
	if chest == null or giver == null:
		return
	var toward := (global_position - giver.global_position) * Vector3(1.0, 0.0, 1.0)
	toward = toward.normalized() if toward.length_squared() > 0.001 else Vector3.FORWARD
	for angle in THREAD_ANGLES:
		var thread := DemonBeam.link(self, giver, chest, look_of_fx(), cast_left, 0.16)
		thread.set_lifts(toward.rotated(Vector3.UP, angle) * THREAD_RIM + Vector3.UP * _floor_height(), CHEST)
		_threads.append(thread)


## What feeds light into it while it gives itself: the altar. Null when it kneels somewhere else, and then no threads
## are drawn. Override.
func _light_giver() -> Node3D:
	return _altar if is_instance_valid(_altar) else null


## The stars of a stun hang over the highest mesh under the unit: take its height before the threads are there.
func _measure_head() -> void:
	if _head_height < 0.0:
		_head_height = _head_top()


func _floor_height() -> float:
	return SLAB_TOP if _light_giver() is DemonAltar else GROUND


func _close_cast() -> void:
	super()
	if is_instance_valid(_rite):
		_rite.stop()
	_rite = null
	for thread in _threads:
		if is_instance_valid(thread):
			thread.snap_off()
	_threads.clear()


## It breaks up into the altar, which lights once in answer.
func _show_offered() -> void:
	var middle := _altar.global_position
	# A server has nobody to see it break up: every player's machine does that by a word of its own.
	if not CoopMode.is_server():
		show_given()
	var answer := Mark.lay(get_parent(), middle + Vector3.UP * _floor_height(), _kneel_distance() + 0.5, ANSWER, look_of_fx(), ANSWER_TIME)
	var way := global_position - middle
	answer.rotation.y = atan2(-way.x, -way.z)


## What is left of it goes into its altar. The copy on a co-op client was never sent to one: the nearest is it.
func show_given() -> void:
	var altar := _altar
	if not is_instance_valid(altar):
		var rules := DemonRules.find(get_tree())
		altar = rules.nearest_altar(self) if rules != null else null
	var model := get_node_or_null(^"Model") as Node3D
	if altar == null or model == null:
		return
	if not in_dark:
		Husk.leave(get_parent(), model, look_of_fx(), altar.global_position + Vector3.UP * SLAB_TOP, HUSK_TIME)
	# The copy is not to be seen squashed as it dies as well.
	if CoopMode.is_client():
		model.visible = false
#endregion
