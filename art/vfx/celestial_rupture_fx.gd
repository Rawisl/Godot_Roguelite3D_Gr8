class_name CelestialRuptureFx
extends Node
## Celestial Rupture's strike. When the skill is cast (play) a magic matrix is raised over the point: a big circle
## lies on the ground (the skill's radius) and more circles, each of its own size, float over it at different
## heights, all flat, all on one centre, appearing one after the other from the ground up. Each layer has its own
## runes and turns its own way; a thin line of energy runs up their common axis and the whole matrix swells
## in strength and flicker toward the strike. A wide column drops from the sky and bursts three times, each burst heavier
## than the one before (the first two are the weaker hits of CelestialRuptureSkill: a smaller shockwave, flash and camera
## shake in proportion to their share of the damage): the last is the strike. At it
## (EventBus.skill_moment, "strike") the matrix flashes, the column burns white for a few frames, a shockwave runs
## out over the ground, the camera takes a heavy impact shake once and the game holds still for a moment (the
## tier's hit stop); then the column and the matrix fade and the cracks it leaves spread out and cool for
## crack_time seconds. Time is game time, so it holds on Pause and runs faster at x2 and x3. Every cast has its own
## effects.

const SKILL_ID := &"celestial_rupture"

@export var circle_material: ShaderMaterial = preload("res://art/materials/skill_rupture_circle.tres")
@export var column_material: ShaderMaterial = preload("res://art/materials/skill_rupture_column.tres")
@export var wave_material: ShaderMaterial = preload("res://art/materials/skill_rupture_wave.tres")
@export var cracks_material: ShaderMaterial = preload("res://art/materials/skill_rupture_cracks.tres")
## The layers of the matrix, bottom first (the first lies on the ground and is the skill's radius): height above the
## ground in metres, diameter as a share of the skill's, turns a second (the sign is the direction), runes round
## the ring and 1 for a layer with the star (0 for none). The sizes need not shrink with height.
@export var layer_heights := PackedFloat32Array([0.05, 1.3, 2.5, 3.6, 4.6])
@export var layer_sizes := PackedFloat32Array([1.0, 0.7, 0.48, 0.82, 0.32])
@export var layer_spins := PackedFloat32Array([0.06, -0.12, 0.2, -0.08, 0.3])
@export var layer_runes := PackedFloat32Array([36.0, 28.0, 20.0, 44.0, 14.0])
@export var layer_stars := PackedFloat32Array([1.0, 0.0, 1.0, 0.0, 1.0])
## Seconds between one layer starting to appear and the next, and the seconds a layer takes to come in.
@export var layer_stagger := 0.07
@export var layer_appear := 0.12
## The energy line on the axis: its radius as a share of the skill's, its height, and its strength at the start and
## at the end of the warning.
@export_range(0.01, 0.5) var axis_ratio := 0.04
@export var column_height := 30.0
@export var axis_start := 0.2
@export var axis_end := 1.0
## The column that falls: its radius as a share of the skill's, the seconds it takes to drop (ending at the first burst),
## and its strength while falling, in the burning frames after the strike, and after them.
@export_range(0.1, 1.0) var column_ratio := 0.55
@export var column_fall := 0.1
@export var fall_strength := 0.9
@export var burn_strength := 3.0
@export var column_strength := 1.3
## Seconds the column stays burning white, then at strength, and the time it takes to fade after that.
@export var burn_time := 0.05
@export var column_hold := 0.15
@export var column_fade := 0.5
## Strength of the matrix in the flash at the strike, how long it lasts, and the seconds the matrix takes to fade after.
@export var flash_strength := 2.5
@export var flash_time := 0.08
@export var matrix_fade := 0.4
## The shockwave over the ground: how far it runs out (a share of the skill's radius) and for how long.
@export var wave_reach := 1.25
@export var wave_time := 0.7
## The cracks: seconds they take to spread, to last in all, and how long they fade out at the end.
@export var crack_spread := 0.35
@export var crack_time := 3.0
@export var crack_fade := 1.0
## Share of the tier's camera shake of the impact: a heavy impact shake, larger and slower than the ordinary one.
@export var impact_shake := 1.5
## Share of the plane's half size that is the skill's radius (the shaders draw it at 0.95).
@export_range(0.5, 1.0) var edge_reach := 0.95

var _feel: SkillFeelFx
var _tier := 3
var _time := 0.0
var _rng := RandomNumberGenerator.new()
## Casts whose strike has not landed or is still fading: {layers (meshes), beam, point, radius, delay, age, struck, struck_age}.
var _casts: Array[Dictionary] = []
## Ground effects after the strike: {mesh, age, life, kind}.
var _effects: Array[Dictionary] = []


func setup(feel: SkillFeelFx) -> void:
	_feel = feel
	_tier = SkillRunner.REWARD_CONFIG.tier_of(SKILL_ID)
	EventBus.skill_moment.connect(_on_skill_moment)


## Raises the matrix at origin for delay seconds before the strike.
func play(origin: Vector3, radius: float, delay: float, tier: int) -> void:
	_tier = tier
	var layers: Array[MeshInstance3D] = []
	for i in layer_heights.size():
		var mesh := _mesh(_flat(radius * layer_sizes[i]), circle_material, origin + Vector3.UP * layer_heights[i])
		ShaderParams.set_param(mesh, &"spin_speed", absf(layer_spins[i]))
		ShaderParams.set_param(mesh, &"spin_dir", signf(layer_spins[i]) if layer_spins[i] != 0.0 else 1.0)
		ShaderParams.set_param(mesh, &"rune_count", layer_runes[i])
		ShaderParams.set_param(mesh, &"star_amount", layer_stars[i])
		ShaderParams.set_param(mesh, &"progress", 0.0)
		ShaderParams.set_param(mesh, &"fade", 0.0)
		layers.append(mesh)
	var tube := CylinderMesh.new()
	tube.top_radius = radius * column_ratio
	tube.bottom_radius = radius * column_ratio
	tube.height = column_height
	tube.radial_segments = 24
	tube.rings = 16
	tube.cap_top = false
	tube.cap_bottom = false
	var beam := _mesh(tube, column_material, origin + Vector3.UP * column_height * 0.5)
	ShaderParams.set_param(beam, &"height", column_height)
	_casts.append({"layers": layers, "beam": beam, "point": origin, "radius": radius, "delay": delay, "age": 0.0, "pulses": 0, "pulse_age": 0.0, "pulse_strength": 0.0, "struck": false, "struck_age": 0.0})
	_update_cast(_casts[-1], 0.0)


func _on_skill_moment(skill_id: StringName, moment: StringName, point: Vector3) -> void:
	if _feel != null and not _feel.is_ours():
		return
	if skill_id != SKILL_ID or (moment != &"strike" and moment != &"pulse"):
		return
	var cast := _waiting_cast(point)
	if cast.is_empty():
		return
	if moment == &"pulse":
		_pulse(cast, point)
		return
	cast.struck = true
	cast.struck_age = 0.0
	_add_wave(point, cast.radius)
	_add_cracks(point, cast.radius)
	if _feel != null:
		_feel.play_flash(SKILL_ID, point, _tier, 1.0)
		_feel.play_impact_shake(_tier, impact_shake)
		_feel.play_hit_stop(_tier)


## The cast whose matrix is nearest point and has not struck (empty when none).
func _waiting_cast(point: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_gap := INF
	for cast in _casts:
		if cast.struck:
			continue
		var gap := (cast.point as Vector3).distance_squared_to(point)
		if gap < best_gap:
			best_gap = gap
			best = cast
	return best


## One of the weaker bursts before the strike: the column flares, a smaller shockwave runs out and a lighter flash and
## shake go off, in proportion to the strength of that burst.
func _pulse(cast: Dictionary, point: Vector3) -> void:
	var index := mini(int(cast.pulses), CelestialRuptureSkill.HIT_SHARES.size() - 2)
	var strength: float = CelestialRuptureSkill.HIT_SHARES[index] / CelestialRuptureSkill.HIT_SHARES[-1]
	cast.pulses += 1
	cast.pulse_age = 0.0
	cast.pulse_strength = strength
	_add_wave(point, cast.radius, strength)
	if _feel != null:
		_feel.play_flash(SKILL_ID, point, _tier, strength)
		_feel.play_impact_shake(_tier, impact_shake * strength)


func _add_wave(point: Vector3, radius: float, strength := 1.0) -> void:
	var mesh := _mesh(_flat(radius * wave_reach * lerpf(0.4, 1.0, strength)), wave_material, point + Vector3.UP * 0.07)
	ShaderParams.set_param(mesh, &"ring_amount", strength)
	ShaderParams.set_param(mesh, &"shard_amount", 0.5 * strength)
	ShaderParams.set_param(mesh, &"ring_width", 0.1)
	ShaderParams.set_param(mesh, &"seed", _rng.randf_range(0.0, 10.0))
	ShaderParams.set_param(mesh, &"progress", 0.0)
	_effects.append({"mesh": mesh, "age": 0.0, "life": wave_time * lerpf(0.6, 1.0, strength), "kind": &"wave"})


func _add_cracks(point: Vector3, radius: float) -> void:
	var mesh := _mesh(_flat(radius), cracks_material, point + Vector3.UP * 0.06)
	ShaderParams.set_param(mesh, &"seed", _rng.randf_range(0.0, 10.0))
	ShaderParams.set_param(mesh, &"progress", 0.0)
	_effects.append({"mesh": mesh, "age": 0.0, "life": crack_time, "kind": &"cracks"})


## A flat square whose inscribed circle of 0.95 of the half size is radius metres.
func _flat(radius: float) -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * radius / edge_reach
	return plane


func _mesh(shape: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = material
	add_child(mesh)
	mesh.global_position = at
	return mesh


func _process(delta: float) -> void:
	_time += delta
	for i in range(_casts.size() - 1, -1, -1):
		if not _update_cast(_casts[i], delta):
			_free_cast(_casts[i])
			_casts.remove_at(i)
	for i in range(_effects.size() - 1, -1, -1):
		if not _update_effect(_effects[i], delta):
			(_effects[i].mesh as Node).queue_free()
			_effects.remove_at(i)


## Advances one cast; false when nothing of it is left.
func _update_cast(cast: Dictionary, delta: float) -> bool:
	cast.age += delta
	var beam: MeshInstance3D = cast.beam
	ShaderParams.set_param(beam, &"game_time", _time)
	if not cast.struck:
		var run := clampf(float(cast.age) / CelestialRuptureSkill.FIRST_HIT, 0.0, 1.0)
		_set_layers(cast, run, 1.0, 1.0)
		_set_axis_or_fall(cast, run, delta)
		# A strike that never comes (the run ends) lets go of the matrix.
		return float(cast.age) < float(cast.delay) + 1.0
	cast.struck_age += delta
	var since: float = cast.struck_age
	var flash := flash_strength if since < flash_time else 1.0
	var matrix_left := 1.0 - clampf((since - flash_time) / maxf(matrix_fade, 0.001), 0.0, 1.0)
	_set_layers(cast, 1.0, matrix_left, flash)
	beam.scale = Vector3.ONE
	beam.global_position = (cast.point as Vector3) + Vector3.UP * column_height * 0.5
	var strength := column_strength
	var fade := 1.0
	if since < burn_time:
		strength = burn_strength
	elif since > burn_time + column_hold:
		fade = 1.0 - clampf((since - burn_time - column_hold) / maxf(column_fade, 0.001), 0.0, 1.0)
	ShaderParams.set_param(beam, &"intensity", strength)
	ShaderParams.set_param(beam, &"fade", fade)
	return fade > 0.0 or matrix_left > 0.0


## Sets every layer: its own appearing (the layers come in one after the other), the warning progress, the share of
## the matrix left and the strength of its flash.
func _set_layers(cast: Dictionary, run: float, left: float, flash: float) -> void:
	var age: float = cast.age if not cast.struck else float(cast.delay)
	for i in cast.layers.size():
		var mesh: MeshInstance3D = cast.layers[i]
		var appear := clampf((age - i * layer_stagger) / maxf(layer_appear, 0.001), 0.0, 1.0)
		ShaderParams.set_param(mesh, &"progress", run)
		ShaderParams.set_param(mesh, &"fade", appear * left)
		ShaderParams.set_param(mesh, &"intensity", flash)
		ShaderParams.set_param(mesh, &"game_time", _time + i * 3.7)


## Before the first burst the thin line of energy on the axis, then the wide column dropping from the sky for the last
## column_fall seconds before that burst, and, between the bursts, standing there at the strength of the last one.
func _set_axis_or_fall(cast: Dictionary, run: float, delta: float) -> void:
	var beam: MeshInstance3D = cast.beam
	var landing := CelestialRuptureSkill.FIRST_HIT
	var ground := (cast.point as Vector3) + Vector3.UP * column_height * 0.5
	if int(cast.pulses) > 0:
		cast.pulse_age += delta
		var strength: float = cast.pulse_strength
		var boost := burn_strength * strength if float(cast.pulse_age) < burn_time else column_strength * strength
		beam.scale = Vector3.ONE
		beam.global_position = ground
		ShaderParams.set_param(beam, &"intensity", maxf(boost, fall_strength * 0.4))
		ShaderParams.set_param(beam, &"fade", 1.0)
		return
	if float(cast.age) < landing - column_fall:
		var thin := axis_ratio / column_ratio
		beam.scale = Vector3(thin, 1.0, thin)
		beam.global_position = ground
		ShaderParams.set_param(beam, &"intensity", lerpf(axis_start, axis_end, run))
		ShaderParams.set_param(beam, &"fade", 1.0)
		return
	var drop := clampf((float(cast.age) - (landing - column_fall)) / maxf(column_fall, 0.001), 0.0, 1.0)
	beam.scale = Vector3.ONE
	beam.global_position = (cast.point as Vector3) + Vector3.UP * lerpf(column_height * 1.5, column_height * 0.5, drop * drop)
	ShaderParams.set_param(beam, &"intensity", fall_strength)
	ShaderParams.set_param(beam, &"fade", 1.0)


## Advances one ground effect; false when it is over.
func _update_effect(effect: Dictionary, delta: float) -> bool:
	effect.age += delta
	var age: float = effect.age
	var life: float = effect.life
	if age >= life:
		return false
	var mesh: MeshInstance3D = effect.mesh
	if effect.kind == &"wave":
		ShaderParams.set_param(mesh, &"progress", age / life)
		return true
	ShaderParams.set_param(mesh, &"progress", clampf(age / maxf(crack_spread, 0.001), 0.0, 1.0))
	ShaderParams.set_param(mesh, &"heat", 1.0 - age / life)
	ShaderParams.set_param(mesh, &"fade", clampf((life - age) / maxf(crack_fade, 0.001), 0.0, 1.0))
	ShaderParams.set_param(mesh, &"game_time", _time)
	return true


func _free_cast(cast: Dictionary) -> void:
	for mesh in cast.layers:
		if is_instance_valid(mesh):
			(mesh as Node).queue_free()
	if is_instance_valid(cast.beam):
		(cast.beam as Node).queue_free()


## Removes every effect, at the start of a run.
func clear() -> void:
	for cast in _casts:
		_free_cast(cast)
	_casts.clear()
	for effect in _effects:
		(effect.mesh as Node).queue_free()
	_effects.clear()
