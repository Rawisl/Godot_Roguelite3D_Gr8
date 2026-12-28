extends Node3D
## Test for CrowdAnimator and ParticleSleeper: how often a unit's pose moves on by where it is and what it does,
## that no clip loses time over it, and that steady particles stop only while nobody sees them.
## Not shipped. Run with F6 or headless, prints OK/FAIL per case then quits.

const GRUNT := preload("res://entities/enemy/grunt.tscn")
const RIDER := preload("res://entities/enemy/rider.tscn")
const BULWARK := preload("res://entities/enemy/bulwark.tscn")
const WALK := &"move/Running_A"
const SWING := &"melee/Melee_1H_Attack_Slice_Diagonal"

var _pass := 0
var _fail := 0
var _camera: Camera3D
var _hero: CharacterBody3D
var _animator: CrowdAnimator
var _sleeper: ParticleSleeper


func _ready() -> void:
	_camera = Camera3D.new()
	_camera.position = Vector3(0.0, 20.0, 20.0)
	add_child(_camera)
	_camera.look_at(Vector3.ZERO)
	_camera.make_current()
	_hero = CharacterBody3D.new()
	_hero.position = Vector3(-10.0, 0.0, 0.0)
	_hero.add_to_group(&"commander")
	add_child(_hero)
	var applier := QualityApplier.new()
	add_child(applier)
	_animator = applier.get_node_or_null(^"CrowdAnimator") as CrowdAnimator
	_sleeper = applier.get_node_or_null(^"ParticleSleeper") as ParticleSleeper
	_check("every level with a QualityApplier has both", _animator != null and _sleeper != null)
	await _test_pace()
	await _test_time_kept()
	await _test_out_of_view()
	await _test_frozen_and_stopped()
	await _test_scripts_moving_a_clip()
	await _test_who_is_left_alone()
	await _test_many()
	await _test_particles()
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _check(what: String, ok: bool) -> void:
	_pass += int(ok)
	_fail += int(not ok)
	print("%s %s" % ["OK  " if ok else "FAIL", what])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## A unit that stands where it is put, playing clip.
func _spawn(scene: PackedScene, at: Vector3, clip := WALK) -> Enemy:
	var unit := scene.instantiate() as Enemy
	unit.position = at
	add_child(unit)
	unit.set_physics_process(false)
	if unit.anim_player.has_animation(clip):
		unit.play_anim(clip)
	await _frames(2)
	return unit


func _clip_of(unit: Enemy) -> CrowdAnimator.Clip:
	for clip in _animator._clips:
		if clip.unit == unit:
			return clip
	return null


## Poses of unit over count frames.
func _poses_of(unit: Enemy, count: int) -> int:
	var clip := _clip_of(unit)
	var seen := 0
	for i in count:
		await get_tree().process_frame
		# This runs before the animator's own turn in the frame: waited is 0 when the frame before had a pose.
		seen += int(clip.waited == 0)
	return seen


func _test_pace() -> void:
	var middle := await _spawn(GRUNT, Vector3(3.0, 0.0, 0.0))
	_check("a unit in view moves on every 3rd frame", await _poses_of(middle, 60) == 20)
	middle.global_position = _hero.global_position + Vector3(2.0, 0.0, 0.0)
	await _frames(4)
	_check("next to the commander every 2nd", await _poses_of(middle, 60) == 30)
	_check("a swing there every frame", await _swing_poses(middle) == 20)
	middle.global_position = Vector3(3.0, 0.0, 0.0)
	_check("a swing elsewhere every 2nd", await _swing_poses(middle) == 10)
	middle.global_position = Vector3(0.0, 0.0, -30.0)
	middle.play_anim(WALK)
	await _frames(4)
	_check("a far one every 4th", await _poses_of(middle, 60) == 15)
	middle.queue_free()
	await _frames(1)


## Poses over 20 frames inside a swing. Its clip is slowed so that it does not end meanwhile.
func _swing_poses(unit: Enemy) -> int:
	unit.play_anim(WALK)
	await _frames(2)
	unit.play_anim(SWING, 0.1)
	await _frames(4)
	return await _poses_of(unit, 20)


func _test_time_kept() -> void:
	var unit := await _spawn(GRUNT, Vector3(3.0, 0.0, 0.0), SWING)
	# Below 0: walking backwards.
	for speed: float in [0.5, -0.5]:
		unit.play_anim(SWING)
		unit.play_anim(WALK, speed)
		await _frames(1)
		var clip := _clip_of(unit)
		var before := unit.anim_player.current_animation_position + clip.owed
		var gone := 0.0
		for i in 31:
			await get_tree().process_frame
			gone += get_process_delta_time() * speed if i > 0 else 0.0
		var now := unit.anim_player.current_animation_position + clip.owed
		var length := unit.anim_player.current_animation_length
		var off := absf(fposmod(now - before - gone, length))
		_check("at %.1f the clip runs at its own speed between poses (off by %.3f s)" % [speed, minf(off, length - off)],
			minf(off, length - off) < 0.02)
		_check("and its pose does move", await _poses_of(unit, 30) > 0)
	unit.queue_free()
	await _frames(1)


func _test_out_of_view() -> void:
	var unit := await _spawn(GRUNT, Vector3(0.0, 0.0, 200.0))
	await _frames(3)
	_check("out of view it does not move at all", await _poses_of(unit, 30) == 0)
	unit.global_position = Vector3(3.0, 0.0, 0.0)
	await _frames(2)
	_check("back in view it moves on at once", _clip_of(unit).owed < 0.1)
	unit.visible = false
	await _frames(3)
	_check("nor does a hidden one", await _poses_of(unit, 30) == 0)
	unit.visible = true
	unit.global_position = Vector3(0.0, 0.0, 200.0)
	var ended := [false]
	unit.anim_player.animation_finished.connect(func(_clip: StringName) -> void: ended[0] = true)
	unit.play_anim(SWING, 4.0)
	var length := unit.anim_player.get_animation(SWING).length / 4.0
	var left := length * 0.8
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
	_check("a swing out of view is not over before its time", not ended[0] and unit.anim_player.is_playing())
	left = length * 0.4
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
	_check("and is over once its time has passed", ended[0] and not unit.anim_player.is_playing())
	unit.queue_free()
	await _frames(1)


func _test_frozen_and_stopped() -> void:
	var unit := await _spawn(GRUNT, _hero.global_position + Vector3(2.0, 0.0, 0.0))
	unit.frozen_timer = 5.0
	unit._update_anim_speed()
	await _frames(2)
	_check("a frozen unit is not posed", await _poses_of(unit, 20) == 0)
	unit.frozen_timer = 0.0
	unit._update_anim_speed()
	await _frames(4)
	_check("it goes on once thawed", await _poses_of(unit, 20) == 10)
	unit.process_mode = PROCESS_MODE_DISABLED
	await _frames(2)
	var at := unit.anim_player.current_animation_position
	await _frames(20)
	_check("a unit that is switched off stands still", unit.anim_player.current_animation_position == at)
	unit.queue_free()
	await _frames(1)


func _test_scripts_moving_a_clip() -> void:
	var unit := await _spawn(GRUNT, Vector3(3.0, 0.0, 0.0), SWING)
	unit.play_anim(SWING, 1.0)
	await _frames(12)
	unit.anim_player.seek(0.0, true)
	await _frames(2)
	_check("a swing started again starts from its top (%.3f s)" % unit.anim_player.current_animation_position,
		unit.anim_player.current_animation_position <= get_process_delta_time() * 2.5)
	unit.play_anim(WALK)
	await _frames(2)
	_check("a new clip shows at once", _clip_of(unit).playing == WALK and unit.anim_player.current_animation_position > 0.0)
	unit.queue_free()
	await _frames(1)


func _test_who_is_left_alone() -> void:
	var idle := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var boss := await _spawn(BULWARK, Vector3(3.0, 0.0, 0.0))
	_check("a boss keeps the engine's pace", _clip_of(boss) == null and boss.anim_player.callback_mode_process == idle)
	boss.queue_free()
	var rider := await _spawn(RIDER, Vector3(3.0, 0.0, 0.0))
	_check("a rider and its horse are both taken", _animator._clips.filter(func(clip: CrowdAnimator.Clip) -> bool: return clip.unit == rider).size() == 2)
	remove_child(rider)
	_check("a unit out of the tree is let go", _clip_of(rider) == null and rider.anim_player.callback_mode_process == idle)
	add_child(rider)
	await _frames(2)
	_check("and taken again when it comes back", _clip_of(rider) != null)
	rider.queue_free()
	await _frames(1)
	_check("a freed unit is forgotten", _animator._clips.is_empty())


func _test_many() -> void:
	var units: Array[Enemy] = []
	for i in 100:
		var unit := GRUNT.instantiate() as Enemy
		unit.position = Vector3(i % 10 - 2.0, 0.0, i / 10 - 5.0)
		add_child(unit)
		unit.set_physics_process(false)
		unit.play_anim(WALK)
		units.append(unit)
	await _frames(12)
	var most := 0
	var longest := 0
	for i in 40:
		await get_tree().process_frame
		most = maxi(most, _animator.poses)
		for clip in _animator._clips:
			longest = maxi(longest, clip.waited)
	_check("100 units never take more than %d poses in a frame (%d)" % [_animator.poses_max, most], most <= _animator.poses_max and most > 0)
	_check("and none of them waits long (%d frames)" % longest, longest <= 6)
	var cursed := units[0]
	cursed.global_position = _hero.global_position
	cursed.play_anim(SWING, 0.1)
	await _frames(3)
	_check("a swing at the commander is not put off for the crowd", await _poses_of(cursed, 20) == 20)
	for unit in units:
		unit.queue_free()
	await _frames(1)


func _emitter(at: Vector3, one_shot := false) -> CPUParticles3D:
	var emitter := CPUParticles3D.new()
	emitter.position = at
	emitter.one_shot = one_shot
	emitter.mesh = QuadMesh.new()
	add_child(emitter)
	emitter.emitting = true
	return emitter


func _test_particles() -> void:
	var seen := _emitter(Vector3(3.0, 0.0, 0.0))
	var unseen := _emitter(Vector3(0.0, 0.0, 200.0))
	var burst := _emitter(Vector3(0.0, 0.0, 200.0), true)
	await _frames(8)
	_check("a fire in view burns", not _sleeper.is_asleep(seen) and seen.can_process())
	_check("one out of view stops", _sleeper.is_asleep(unseen) and not unseen.can_process())
	_check("a burst plays out wherever it is", not _sleeper.is_asleep(burst) and burst.can_process())
	unseen.global_position = Vector3(3.0, 0.0, 0.0)
	await _frames(8)
	_check("it burns again when it comes into view", unseen.can_process())
	unseen.global_position = Vector3(0.0, 0.0, 200.0)
	await _frames(8)
	unseen.emitting = false
	await _frames(8)
	_check("one put out while stopped is let go", not _sleeper.is_asleep(unseen) and unseen.can_process())
	unseen.process_mode = PROCESS_MODE_ALWAYS
	unseen.emitting = true
	await _frames(8)
	_check("one with a mode of its own is left alone", unseen.process_mode == PROCESS_MODE_ALWAYS)
	for emitter: CPUParticles3D in [seen, unseen, burst]:
		emitter.queue_free()
	await _frames(8)
	_check("freed ones are forgotten", _sleeper._emitters.filter(func(e: CPUParticles3D) -> bool: return e in [seen, unseen, burst]).is_empty())
