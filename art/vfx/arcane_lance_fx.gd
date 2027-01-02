class_name ArcaneLanceFx
extends Node
## The Arcane Lance. When the skill is cast (play) magic gathers in front of the commander's palm, its motes
## slowing as they meet. At each launch moment (EventBus.skill_moment, "launch"; the first puts the gathering out)
## a lance flies along the cast's aim at ArcaneLanceSkill.SPEED, a long trail behind it, many lances at once. At each "hit" a small burst of magic
## goes off on the enemy, with a short light flash; the camera shakes once per cast, on the first hit. At the "end"
## of a lance's flight it breaks up into shards of light, and a burst goes off there. Time is game time, so it holds on Pause and runs faster
## at x2 and x3. Every cast has its own effects.

const SKILL_ID := &"arcane_lance"

@export var spear_material: ShaderMaterial = preload("res://art/materials/skill_lance_spear.tres")
@export var charge_material: ShaderMaterial = preload("res://art/materials/skill_lance_charge.tres")
@export var burst_material: ShaderMaterial = preload("res://art/materials/skill_lance_burst.tres")
## Where the magic gathers: metres ahead of the commander and above the ground.
@export var palm_distance := 0.64
@export var palm_height := 1.005
## Side of the gathering plane in metres, and seconds its glow takes to go out at the launch.
@export var charge_size := 5.135
@export var charge_out_time := 0.1
## The lance's drawn length and width (metres, the plane it is painted on) and its height above the ground.
@export var spear_length := 20.0
@export var spear_width := 5.0
@export var spear_height := 0.5
## Seconds the lance takes to fade after its flight.
@export var spear_fade_time := 0.15
## The burst on a hit: side of its plane, seconds it lasts, and its share of shard streaks.
@export var hit_size := 5.0
@export var hit_time := 0.3
@export_range(0.0, 1.0) var hit_shards := 0.078
## The shards the lance breaks into at the end: side of the plane and seconds.
@export var end_size := 10.0
@export var end_time := 0.55
@export var burst_height := 0.9
## Share of the tier's flash light each hit makes.
@export_range(0.0, 1.0) var flash_share := 0.863
## Share of the tier's hit stop the first hit of a cast makes (the other hits make none).
@export_range(0.0, 1.0) var first_hit_stop_share := 0.8

@export_group("Sprites")
## While the magic gathers: specks drawn in to the palm from charge_reach metres out.
@export var mote_count := 16
@export var charge_reach := 1.6
@export var mote_size := 0.14
## At each launch: sparks thrown back, the burst's size and the floor ring's width in metres.
@export var launch_sparks := 5
@export var launch_burst_size := 1.3
@export var launch_ring_size := 3.0
## A lance in flight sheds this many sparks a second, each living spark_life seconds.
@export var shed_rate := 26.0
@export var spark_life := 0.5
@export var spark_size := 0.16
## A hit throws hit_sparks sparks and a floor ring of hit_ring_size metres; the end of a flight scatters
## end_fragments glowing shards that drift up, and a floor ring of end_ring_size metres.
@export var hit_sparks := 8
@export var hit_ring_size := 3.2
@export var end_fragments := 14
@export var end_ring_size := 5.0

var _feel: SkillFeelFx
var _sprites: SkillSprites
var _glow := Color(0.55, 0.36, 1.0)
var _core := Color(0.95, 0.91, 1.0)
var _shed := 0.0
var _tier := 2
var _time := 0.0
var _rng := RandomNumberGenerator.new()
## One entry per cast: {dir, range, charge, launched (lances sent so far), shaken}.
var _casts: Array[Dictionary] = []
## The lances on show: {mesh, head, dir, range, flown, age, end_age, cast}.
var _spears: Array[Dictionary] = []
## Bursts on show: {mesh, age, life}.
var _bursts: Array[Dictionary] = []


func setup(feel: SkillFeelFx) -> void:
	_feel = feel
	_tier = SkillRunner.REWARD_CONFIG.tier_of(SKILL_ID)
	_glow = spear_material.get_shader_parameter(&"glow_color")
	_core = spear_material.get_shader_parameter(&"core_color")
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	add_child(_sprites)
	EventBus.skill_moment.connect(_on_skill_moment)


## Starts the gathering for a cast of the commander; max_range is the longest flight in metres.
func play(commander: Node3D, tier: int, max_range: float) -> void:
	if commander == null:
		return
	_tier = tier
	var aim: Variant = commander.get(&"aim_dir")
	var flat := Vector3(aim.x, 0.0, aim.z) if aim is Vector3 else Vector3.ZERO
	var dir := flat.normalized() if not flat.is_zero_approx() else Vector3.FORWARD
	var point: Variant = commander.get(&"aim_point")
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * charge_size
	var at := commander.global_position + dir * palm_distance + Vector3.UP * palm_height
	var mesh := _mesh(plane, charge_material, at)
	ShaderParams.set_param(mesh, &"progress", 0.0)
	_charge_sprites(at, dir)
	_casts.append({"dir": dir, "range": ArcaneLanceSkill.flight_length(commander.global_position, point if point is Vector3 else Vector3.INF, max_range), "charge": {"mesh": mesh, "age": 0.0, "out": -1.0}, "launched": 0, "shaken": false})


## The gathering: specks turn in to the palm across the aim, with a soft light.
func _charge_sprites(at: Vector3, dir: Vector3) -> void:
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	var side := dir.cross(Vector3.UP).normalized()
	var axis := Basis(side, dir, side.cross(dir))
	var span := ArcaneLanceSkill.CHARGE
	for i in mote_count:
		var a := randf() * TAU
		var reach := charge_reach * randf_range(0.6, 1.0)
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, at, null, reach, a, randf_range(2.0, 4.0), -reach / span * 1.3,
			-reach * 2.0, randf_range(-0.2, 0.2), 0.0, mote_size * randf_range(0.8, 1.5), span, _core if randf() < 0.5 else _glow, 0.05, axis)
	_sprites.spawn(SkillSprites.KIND_GLOW, at, Vector3.ZERO, charge_reach, span, _glow)


func _on_skill_moment(skill_id: StringName, moment: StringName, point: Vector3) -> void:
	if _feel != null and not _feel.is_ours():
		return
	if skill_id != SKILL_ID:
		return
	match moment:
		&"launch":
			_launch(point)
		&"hit":
			_hit(point)
		&"end":
			_end(point)


## A lance leaves along the aim of the oldest cast that has lances left to send; the first one puts the gathering out.
func _launch(point: Vector3) -> void:
	var cast := _casting()
	if cast.is_empty():
		return
	cast.launched += 1
	if not cast.charge.is_empty() and float(cast.charge.out) < 0.0:
		cast.charge.out = 0.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(spear_width, spear_length)
	var dir: Vector3 = cast.dir
	var mesh := _mesh(plane, spear_material, point)
	mesh.global_basis = Basis(Vector3.UP, atan2(dir.x, dir.z))
	_launch_sprites(point + Vector3.UP * spear_height, dir)
	var spear := {"mesh": mesh, "head": point + Vector3.UP * spear_height, "dir": dir, "range": cast.range, "flown": 0.0, "age": 0.0,
			"end_age": -1.0, "cast": cast}
	_spears.append(spear)
	_place_spear(spear)


## A lance leaving: a burst and a ring on the floor, sparks thrown back.
func _launch_sprites(at: Vector3, dir: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, launch_burst_size, 0.3, _glow)
	_sprites.spawn(SkillSprites.KIND_RING, Vector3(at.x, 0.06, at.z), Vector3.ZERO, launch_ring_size, 0.4, _glow)
	for i in launch_sparks:
		var kick := (-dir + _random_dir() * 0.6).normalized() * randf_range(2.0, 5.0)
		_sprites.spawn(SkillSprites.KIND_SPARK, at, kick, spark_size * randf_range(0.8, 1.5), spark_life * randf_range(0.5, 0.9),
			_core, 3.0)


func _random_dir() -> Vector3:
	return Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()


## The oldest cast that has not sent all its lances.
func _casting() -> Dictionary:
	for cast in _casts:
		if int(cast.launched) < ArcaneLanceSkill.LANCES:
			return cast
	return {}


func _hit(point: Vector3) -> void:
	_add_burst(point + Vector3.UP * burst_height, hit_size, hit_time, 1.0, hit_shards)
	var at := point + Vector3.UP * burst_height
	_sprites.spawn(SkillSprites.KIND_RING, Vector3(point.x, 0.06, point.z), Vector3.ZERO, hit_ring_size, 0.35, _glow)
	for i in hit_sparks:
		_sprites.spawn(SkillSprites.KIND_SPARK, at, _random_dir() * randf_range(2.5, 6.0), spark_size * randf_range(0.9, 1.7),
			spark_life * randf_range(0.5, 1.0), _core if randf() < 0.5 else _glow, 3.0, 4.0)
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, point + Vector3.UP * 0.3, _tier, flash_share)
	var spear := _nearest_spear(point)
	if not spear.is_empty() and not spear.cast.shaken:
		spear.cast.shaken = true
		_feel.play_shake(SKILL_ID, _tier)
		_feel.play_hit_stop(_tier, first_hit_stop_share)


func _end(point: Vector3) -> void:
	var spear := _nearest_spear(point)
	if not spear.is_empty():
		spear.end_age = spear.age
	_add_burst(point + Vector3.UP * burst_height, end_size, end_time, 0.3, 1.0)
	var at := point + Vector3.UP * burst_height
	_sprites.spawn(SkillSprites.KIND_RING, Vector3(point.x, 0.06, point.z), Vector3.ZERO, end_ring_size, 0.55, _glow)
	for i in end_fragments:
		var out := _random_dir() * randf_range(1.5, 4.5)
		out.y = absf(out.y) * 0.6 + 0.5
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, at, out, spark_size * randf_range(1.2, 2.2), randf_range(0.5, 0.9),
			_glow if randf() < 0.6 else _core, 2.2, -0.6)


## The flying lance whose head is nearest point (empty when none flies).
func _nearest_spear(point: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_gap := INF
	for spear in _spears:
		if float(spear.end_age) >= 0.0:
			continue
		var gap := (spear.head as Vector3).distance_squared_to(point)
		if gap < best_gap:
			best_gap = gap
			best = spear
	return best


func _add_burst(at: Vector3, size: float, life: float, ring: float, shards: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * size
	var mesh := _mesh(plane, burst_material, at)
	ShaderParams.set_param(mesh, &"ring_amount", ring)
	ShaderParams.set_param(mesh, &"shard_amount", shards)
	ShaderParams.set_param(mesh, &"seed", _rng.randf_range(0.0, 10.0))
	ShaderParams.set_param(mesh, &"progress", 0.0)
	_bursts.append({"mesh": mesh, "age": 0.0, "life": life})


func _mesh(shape: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = material
	add_child(mesh)
	mesh.global_position = at
	return mesh


## The lance's plane lies behind its head, its front at the head.
func _place_spear(spear: Dictionary) -> void:
	(spear.mesh as MeshInstance3D).global_position = (spear.head as Vector3) - (spear.dir as Vector3) * spear_length * 0.5


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	for i in range(_casts.size() - 1, -1, -1):
		if not _update_cast(_casts[i], delta):
			_free_cast(_casts[i])
			_casts.remove_at(i)
	for i in range(_spears.size() - 1, -1, -1):
		if not _update_spear(_spears[i], delta):
			(_spears[i].mesh as Node).queue_free()
			_spears.remove_at(i)
	for i in range(_bursts.size() - 1, -1, -1):
		var burst := _bursts[i]
		burst.age += delta
		var run := clampf(float(burst.age) / maxf(float(burst.life), 0.001), 0.0, 1.0)
		if run >= 1.0:
			(burst.mesh as Node).queue_free()
			_bursts.remove_at(i)
			continue
		ShaderParams.set_param(burst.mesh, &"progress", run)


## Advances one cast's gathering; false when it is over and all its lances have been sent.
func _update_cast(cast: Dictionary, delta: float) -> bool:
	var charge: Dictionary = cast.charge
	if not charge.is_empty():
		charge.age += delta
		var fade := 1.0
		if float(charge.out) >= 0.0:
			charge.out += delta
			fade = 1.0 - clampf(float(charge.out) / maxf(charge_out_time, 0.001), 0.0, 1.0)
		if fade <= 0.0 or float(charge.age) > ArcaneLanceSkill.CHARGE + 1.0:
			(charge.mesh as Node).queue_free()
			cast.charge = {}
		else:
			ShaderParams.set_param(charge.mesh, &"progress", clampf(float(charge.age) / ArcaneLanceSkill.CHARGE, 0.0, 1.0))
			ShaderParams.set_param(charge.mesh, &"fade", fade)
	# The cast stays while lances are still to be sent (the next launch needs its direction).
	return not cast.charge.is_empty() or int(cast.launched) < ArcaneLanceSkill.LANCES


## Advances one lance in flight; false when it is gone.
func _update_spear(spear: Dictionary, delta: float) -> bool:
	spear.age += delta
	var fade := 1.0
	if float(spear.end_age) >= 0.0:
		fade = 1.0 - clampf((float(spear.age) - float(spear.end_age)) / maxf(spear_fade_time, 0.001), 0.0, 1.0)
	elif float(spear.flown) < float(spear.range):
		var step := minf(ArcaneLanceSkill.SPEED * delta, float(spear.range) - float(spear.flown))
		spear.flown += step
		spear.head += (spear.dir as Vector3) * step
		_place_spear(spear)
		_shed_sparks(spear, delta)
	if fade <= 0.0 or float(spear.age) > float(spear.range) / ArcaneLanceSkill.SPEED + 2.0:
		return false
	ShaderParams.set_param(spear.mesh, &"fade", fade)
	ShaderParams.set_param(spear.mesh, &"game_time", _time)
	return true


## A lance in flight sheds a few slow sparks behind its head, so its path stays lit for a moment.
func _shed_sparks(spear: Dictionary, delta: float) -> void:
	_shed += shed_rate * delta
	while _shed >= 1.0:
		_shed -= 1.0
		var back := (spear.head as Vector3) - (spear.dir as Vector3) * randf_range(0.5, 3.0)
		_sprites.spawn(SkillSprites.KIND_SPARK, back + _random_dir() * 0.25, _random_dir() * 0.7 + Vector3.UP * 0.3,
			spark_size * randf_range(0.7, 1.3), spark_life * randf_range(0.7, 1.2), _glow if randf() < 0.6 else _core, 1.5)


func _free_cast(cast: Dictionary) -> void:
	var charge: Dictionary = cast.charge
	if charge.has("mesh") and is_instance_valid(charge.mesh):
		(charge.mesh as Node).queue_free()


## Removes every effect, at the start of a run.
func clear() -> void:
	for cast in _casts:
		_free_cast(cast)
	_casts.clear()
	for spear in _spears:
		(spear.mesh as Node).queue_free()
	_spears.clear()
	_sprites.clear()
	for burst in _bursts:
		(burst.mesh as Node).queue_free()
	_bursts.clear()
