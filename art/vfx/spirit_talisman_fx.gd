class_name SpiritTalismanFx
extends Node3D
## The talismans of Spirit Talisman, drawn from a live SpiritTalismanSkill so the picture can never drift from
## the logic. They appear one by one from the middle of the fan outwards (a streak of light, then the paper),
## the fan hops once and settles behind the commander. Each hangs on its own soft spring, so it trails behind a
## run, catches up after a turn one leaf at a time and sways once more on a stop. A called talisman curls, then
## flies with a thin trail and turns its face forward just before it lands. A blast draws a rune ring in and
## runs out to exactly the area it damages (skill_talisman_burst.gdshader); only the last blast of the cast
## shakes the camera, flashes light and stops the game for a moment. Talismans still in the fan when the time
## is up burn from their edges and rise as ash. Time is game time, so it holds on Pause; flicker 0 (Reduce
## flashing) keeps the runes still. Frees itself once the skill is gone and everything has faded.

const SKILL_ID := &"spirit_talisman"
## Most blasts on the floor at once.
const BURSTS := 16

@export var talisman_material: ShaderMaterial = preload("res://art/materials/skill_talisman.tres")
@export var burst_material: ShaderMaterial = preload("res://art/materials/skill_talisman_burst.tres")
## The paper's size in metres (width, length).
@export var talisman_size := Vector2(0.24, 0.56)
## The tint of a talisman of each colour (red, yellow, blue, white), laid over the paper.
@export var kind_tints: Array[Color] = [Color(1.0, 0.3, 0.22), Color(1.0, 0.82, 0.3), Color(0.3, 0.55, 1.0), Color(1.0, 0.97, 0.9)]
@export_group("Fan")
## Appearing: seconds between two talismans, and seconds one takes.
@export var appear_gap := 0.07
@export var appear_time := 0.22
## The hop of the whole fan once all have appeared: metres and seconds.
@export var hop_height := 0.12
@export var hop_time := 0.3
## Degrees the top of a hanging talisman leans outwards, so it reads from above.
@export_range(0.0, 60.0) var tilt_degrees := 30.0
## Floating: degrees it sways, metres it bobs, seconds a cycle takes.
@export_range(0.0, 45.0) var sway_degrees := 6.0
@export var bob_height := 0.035
@export var sway_time := 2.4
## The spring each talisman hangs on: its speed (the leaves differ by up to spring_spread), how much it
## damps (1 stops without swaying), and the most metres it lags behind its place.
@export var spring_speed := 13.0
@export var spring_spread := 4.0
@export_range(0.1, 1.0) var spring_damping := 0.5
@export var max_lag := 0.32
## How far the fan leans back at a run: degrees at the speed lean_speed (metres a second) and above.
@export_range(0.0, 60.0) var lean_degrees := 28.0
@export var lean_speed := 6.0
## Share of the fan's spread the talismans left have closed up by when all have gone.
@export_range(0.0, 0.5) var close_up := 0.18
@export_group("Flight")
## A talisman in flight turns about its flight line, radians a second.
@export var flight_spin := 9.0
## Metres before its target at which it starts turning its face forward.
@export var face_distance := 0.9
## The trail: seconds between two trail sprites, their size and life.
@export var trail_gap := 0.02
@export var trail_size := 0.17
@export var trail_life := 0.12
@export_group("Blast and end")
## Seconds a blast on the floor lasts, and the last one's.
@export var burst_life := 0.42
@export var last_burst_life := 0.65
## Height above the ground of the upward flash of a blast, and its width as a share of the area.
@export var blast_height := 0.9
@export_range(0.1, 1.0) var flash_share := 0.6
## Paper embers: how many a talisman (fewest, most), their size and the seconds they live.
@export var embers_min := 3
@export var embers_max := 5
@export var ember_size := 0.11
@export var ember_life := 0.55
## Seconds a talisman left in the fan takes to burn away.
@export var burn_time := 0.7
## The quiet hum and rustle while the fan is held.
@export var idle_sound: AudioStream = preload("res://audio/sfx/skills/talisman_idle.ogg")
@export var idle_volume_db := -24.0

var _skill: SpiritTalismanSkill
var _feel: SkillFeelFx
var _tier := 0
var _radius := 1.5
var _time := 0.0
var _trail_left := 0.0
var _sprites: SkillSprites
var _mm: MultiMesh
var _node: MultiMeshInstance3D
var _burst_mm: MultiMesh
## Blasts on the floor: {at, size, kind, last, seed, age, life}.
var _bursts: Array[Dictionary] = []
## The spring of each talisman, by the order it leaves in.
var _spring_at: Array[Vector3] = []
var _spring_velocity: Array[Vector3] = []
## Where a talisman in flight hung against the slot the skill sent it from: it closes in the first tenth.
var _lag_at_launch: Dictionary = {}
## The talismans not called yet, as last drawn, and the ones of them burning away: {index, kind, at, basis}.
## The skill goes the moment its time is up, so what burns is taken from here.
var _left: Array[Dictionary] = []
var _burning: Array[Dictionary] = []
var _burn_started := false
var _burn_age := 0.0
var _idle: AudioStreamPlayer
var _glow := Color.WHITE
var _paper := Color.WHITE
var _ember := Color.WHITE
var _rng := RandomNumberGenerator.new()


## skill is the live SpiritTalismanSkill; feel plays the main beat; radius is the red blast's radius; flicker
## is 1, or 0 to keep the runes still.
func setup(skill: SpiritTalismanSkill, feel: SkillFeelFx, tier: int, radius: float, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_radius = radius
	_rng.randomize()
	talisman_material = talisman_material.duplicate() as ShaderMaterial
	burst_material = burst_material.duplicate() as ShaderMaterial
	_glow = talisman_material.get_shader_parameter(&"core_color")
	_paper = talisman_material.get_shader_parameter(&"paper_color")
	_ember = talisman_material.get_shader_parameter(&"ember_color")
	talisman_material.set_shader_parameter(&"flicker", flicker)
	burst_material.set_shader_parameter(&"flicker", flicker)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	var paper := QuadMesh.new()
	paper.size = talisman_size
	paper.subdivide_depth = 8
	_node = _multimesh("Talismans", paper, talisman_material, SpiritTalismanSkill.TALISMAN_COUNT)
	_mm = _node.multimesh
	var floor_quad := PlaneMesh.new()
	floor_quad.size = Vector2.ONE
	_burst_mm = _multimesh("Bursts", floor_quad, burst_material, BURSTS).multimesh
	for index in SpiritTalismanSkill.TALISMAN_COUNT:
		_spring_at.append(_place_of(index))
		_spring_velocity.append(Vector3.ZERO)
	skill.blast.connect(_on_blast)
	_start_idle_sound()
	_update(0.0)


func _multimesh(node_name: String, mesh: Mesh, material: Material, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-300.0, -60.0, -300.0), Vector3(600.0, 120.0, 600.0))
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.top_level = true
	node.global_transform = Transform3D.IDENTITY
	return node


func _start_idle_sound() -> void:
	var stream := idle_sound.duplicate() as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = true
	_idle = AudioStreamPlayer.new()
	_idle.stream = stream
	_idle.bus = &"SFX"
	_idle.volume_db = idle_volume_db
	_idle.autoplay = true
	add_child(_idle)


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	_advance_bursts(delta)
	var alive := _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion()
	if alive and _skill.elapsed < _skill.effect_length():
		_update(delta)
		_shed_trail(delta)
		return
	_start_burning()
	_burn_age += delta
	_draw_ending(alive)
	if alive:
		_shed_trail(delta)
		return
	if _burn_age >= burn_time and _burning.is_empty() and _bursts.is_empty() and not _sprites.busy():
		queue_free()


## Where the talisman that leaves as number index belongs right now, its spring left out.
func _place_of(index: int) -> Vector3:
	var place: int = SpiritTalismanSkill.PLACES[index]
	var origin := _skill.caster.global_position
	var out := SpiritTalismanSkill.fan_slot(origin, _skill.fan_facing(), place) - origin
	var share := float(place) / float(SpiritTalismanSkill.TALISMAN_COUNT - 1) - 0.5
	var gone := float(_skill.launched_count()) / float(SpiritTalismanSkill.TALISMAN_COUNT)
	out = out.rotated(Vector3.UP, -deg_to_rad(SpiritTalismanSkill.FAN_ARC_DEG) * share * close_up * gone)
	var bob := sin(_time * TAU / maxf(sway_time, 0.001) + float(place) * 1.7) * bob_height
	var settle := (_time - appear_gap * SpiritTalismanSkill.TALISMAN_COUNT - appear_time) / maxf(hop_time, 0.001)
	var hop := sin(clampf(settle, 0.0, 1.0) * PI) * hop_height
	return origin + out + Vector3.UP * (bob + hop)


## How far the talisman of number index has appeared: the middle of the fan first.
func _reveal(index: int) -> float:
	var rank := SpiritTalismanSkill.TALISMAN_COUNT - 1 - index
	return clampf((_time - appear_gap * rank) / maxf(appear_time, 0.001), 0.0, 1.0)


## Moves a talisman's spring toward its place and gives where it hangs.
func _spring(index: int, goal: Vector3, delta: float) -> Vector3:
	var speed := spring_speed - spring_spread * fposmod(float(index) * 0.618, 1.0)
	var step := minf(delta, 1.0 / 30.0)
	var pull := (goal - _spring_at[index]) * speed * speed
	_spring_velocity[index] += (pull - _spring_velocity[index] * 2.0 * spring_damping * speed) * step
	_spring_at[index] += _spring_velocity[index] * step
	_spring_at[index] = goal + (_spring_at[index] - goal).limit_length(max_lag)
	return _spring_at[index]


## How a talisman hanging at `at` is turned.
func _hanging_basis(index: int, at: Vector3, lean: Vector3) -> Basis:
	var out := at - _skill.caster.global_position
	out.y = 0.0
	var basis := Basis.looking_at(out.normalized() if not out.is_zero_approx() else Vector3.BACK, Vector3.UP)
	basis = basis * Basis(Vector3.RIGHT, -deg_to_rad(tilt_degrees))
	var wave := sin(_time * TAU / maxf(sway_time, 0.001) + float(index) * 2.3)
	basis = basis.rotated(basis.z.normalized(), wave * deg_to_rad(sway_degrees))
	basis = basis.rotated(Vector3.UP, wave * deg_to_rad(sway_degrees) * 0.6)
	if not lean.is_zero_approx():
		basis = Basis(lean.normalized(), -deg_to_rad(lean_degrees) * minf(lean.length(), 1.0)) * basis
	return basis


## Lays out the talismans still in the fan, then the ones in flight, in the multimesh.
func _update(delta: float) -> void:
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	var lean := _lean_axis(caster)
	var curling := {}
	for state in _skill.winding_states():
		curling[state.index] = state.share
	var count := 0
	_left.clear()
	for index in range(_skill.launched_count(), SpiritTalismanSkill.TALISMAN_COUNT):
		var at := _spring(index, _place_of(index), delta)
		var curl := float(curling.get(index, 0.0))
		_place(count, at, _hanging_basis(index, at, lean), _skill.kind_of(index), index, curl * 0.35, curl, 0.0,
				_reveal(index))
		if not curling.has(index):
			_left.append({"index": index, "kind": _skill.kind_of(index), "at": at,
					"basis": _hanging_basis(index, at, Vector3.ZERO)})
		count += 1
	count = _place_flights(count)
	_mm.visible_instance_count = count
	ShaderParams.set_param(_node, &"game_time", _time)


func _place_flights(count: int) -> int:
	for state in _skill.flight_states():
		var index := int(state.index)
		var dir: Vector3 = (state.dir as Vector3).normalized()
		var side := dir.cross(Vector3.UP)
		side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
		# Long side along the flight, turning about it; near the target its face swings round to the front.
		var along := Basis(side, dir, side.cross(dir)).rotated(dir, _time * flight_spin + float(index))
		var face := Basis(side, side.cross(dir) * -1.0, dir).orthonormalized()
		var turn := 1.0 - clampf(float(state.left) / maxf(face_distance, 0.001), 0.0, 1.0)
		var basis := along.orthonormalized().slerp(face, turn)
		if not _lag_at_launch.has(index):
			var from := SpiritTalismanSkill.fan_slot(_skill.caster.global_position, _skill.fan_facing(),
					SpiritTalismanSkill.PLACES[index])
			_lag_at_launch[index] = {"offset": _spring_at[index] - from, "at": _time}
		var lag: Dictionary = _lag_at_launch[index]
		var closing := 1.0 - clampf((_time - float(lag.at)) / 0.1, 0.0, 1.0)
		var at: Vector3 = (state.pos as Vector3) + (lag.offset as Vector3) * closing
		var last := index == SpiritTalismanSkill.TALISMAN_COUNT - 1
		if last:
			basis = basis.scaled(Vector3.ONE * 1.15)
		_place(count, at, basis, _skill.kind_of(index), index, 1.4 if last else 1.0, closing, 0.0, 1.0)
		count += 1
	return count


func _place(slot: int, at: Vector3, basis: Basis, kind: int, index: int, glow: float, curl: float, burn: float,
		reveal: float) -> void:
	_mm.set_instance_transform(slot, Transform3D(basis, at))
	var tint := kind_tints[kind]
	_mm.set_instance_color(slot, Color(tint.r, tint.g, tint.b, curl))
	_mm.set_instance_custom_data(slot, Color(glow, float(index) / float(SpiritTalismanSkill.TALISMAN_COUNT), burn, reveal))


## The time is up (or the commander is gone): the talismans left in the fan stop where they are and catch fire.
func _start_burning() -> void:
	if _burn_started:
		return
	_burn_started = true
	if _idle != null:
		_idle.stop()
	_burning = _left
	_left = []
	if not _burning.is_empty():
		EventBus.skill_moment.emit(SKILL_ID, &"burn", _burning[0].at)


func _draw_ending(alive: bool) -> void:
	var share := _burn_age / maxf(burn_time, 0.001)
	var count := 0
	if share < 1.0:
		for leaf in _burning:
			var at: Vector3 = (leaf.at as Vector3) + Vector3.UP * share * share * 0.35
			_place(count, at, leaf.basis, int(leaf.kind), int(leaf.index), 0.0, share * 0.8, share, 1.0)
			if _rng.randf() < 0.12:
				_embers(at, -0.9, 1)
			count += 1
	else:
		for leaf in _burning:
			var at: Vector3 = (leaf.at as Vector3) + Vector3.UP * 0.35
			_embers(at, -0.9)
			_sprites.spawn(SkillSprites.KIND_SPARK, at, Vector3.UP * 0.7, ember_size, ember_life * 1.3, _ember, 1.0)
		_burning.clear()
	# A talisman called just before the time ran out still flies.
	if alive:
		count = _place_flights(count)
	_mm.visible_instance_count = count
	ShaderParams.set_param(_node, &"game_time", _time)


## The axis the fan tilts about when the commander runs, as long as the share of lean_speed it runs at.
func _lean_axis(caster: Node3D) -> Vector3:
	var velocity: Variant = caster.get(&"velocity")
	if not velocity is Vector3:
		return Vector3.ZERO
	var run := Vector3((velocity as Vector3).x, 0.0, (velocity as Vector3).z)
	if run.length() < 0.1:
		return Vector3.ZERO
	return Vector3.UP.cross(run.normalized()) * clampf(run.length() / maxf(lean_speed, 0.001), 0.0, 1.0)


## A thin trail behind each talisman in flight: a bright core and, now and then, a little dust.
func _shed_trail(delta: float) -> void:
	_trail_left -= delta
	if _trail_left > 0.0 or _skill == null or not is_instance_valid(_skill):
		return
	_trail_left = trail_gap
	for state in _skill.flight_states():
		var tint := kind_tints[_skill.kind_of(int(state.index))]
		_sprites.spawn(SkillSprites.KIND_SPARK, state.pos, Vector3.ZERO, trail_size, trail_life, tint.lerp(_glow, 0.5))
		if _rng.randf() < 0.35:
			var drift := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.2, 0.8), _rng.randf_range(-1.0, 1.0)) * 0.5
			_sprites.spawn(SkillSprites.KIND_SPARK, state.pos, drift, trail_size * 0.4, trail_life * 2.0, tint, 2.0)


## A blast: the floor burst as wide as the damaged area, a short upward flash and paper embers; the last one
## also gives the main beat.
func _on_blast(index: int, point: Vector3, is_last: bool) -> void:
	var kind := _skill.kind_of(index)
	var reach := _radius if kind == SpiritTalismanSkill.Kind.RED else SpiritTalismanSkill.TOUCH_RADIUS
	if _bursts.size() >= BURSTS:
		_bursts.pop_front()
	_bursts.append({"at": point + Vector3.UP * 0.08, "size": reach * 2.0, "kind": kind, "last": is_last,
			"seed": _rng.randf(), "age": 0.0, "life": last_burst_life if is_last else burst_life})
	var at := point + Vector3.UP * blast_height
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, reach * 2.0 * flash_share, burst_life * 0.6, kind_tints[kind])
	_embers(at, 2.5, embers_max * 2 if is_last else -1)
	_advance_bursts(0.0)
	if not is_last or _feel == null:
		return
	_feel.play_flash(SKILL_ID, at, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


func _advance_bursts(delta: float) -> void:
	for burst in _bursts:
		burst.age += delta
	_bursts = _bursts.filter(func(burst: Dictionary) -> bool: return burst.age < burst.life)
	for i in _bursts.size():
		var burst := _bursts[i]
		var size := float(burst.size)
		_burst_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size, 1.0, size)), burst.at))
		_burst_mm.set_instance_color(i, kind_tints[burst.kind])
		_burst_mm.set_instance_custom_data(i, Color(float(burst.age) / float(burst.life), float(burst.kind),
				1.0 if burst.last else 0.0, float(burst.seed)))
	_burst_mm.visible_instance_count = _bursts.size()


## Burnt paper: embers thrown out from at. fall is metres a second squared, negative to rise like ash.
func _embers(at: Vector3, fall: float, many := -1) -> void:
	for i in many if many >= 0 else _rng.randi_range(embers_min, embers_max):
		var kick := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.6, 1.6), _rng.randf_range(-1.0, 1.0))
		kick *= 1.4 if fall > 0.0 else 0.45
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, at, kick, ember_size * _rng.randf_range(0.8, 1.4),
				ember_life * _rng.randf_range(0.7, 1.0), _paper if _rng.randf() < 0.4 else _ember, fall, 1.5)
