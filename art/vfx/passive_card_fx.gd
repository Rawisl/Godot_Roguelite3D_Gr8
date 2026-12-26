class_name PassiveCardFx
extends Node
## The looks of the passive cards, in three layers that share one colour per card:
## - Buff on the blade: a thin light along the commander's sword and the swing's trail tinted the same colour.
##   A card that keeps a glow while it is held or charged adds a source (set_aura_source); the blade shows the
##   source with the highest priority. A card's moment lights the blade for a short while instead (a swing
##   request, the strongest of the swing wins, or a pulse).
## - Activation: what a card does when it goes off (cracks and a shock ring, a gathering then a blast, the
##   Perfect Rhythm beat ring, frost crystals, soul balls flying in, a resonance compressing then bursting).
## - Impact: one short flash per enemy hit, with a few sparks.
## Counters (streak steps, spell charges, spirit steps) and the resonance marks on enemies are small marks
## that face the camera, all from one multimesh; a counter row floats over the head or round the hilt.
## Small lights are sprites from one SkillSprites pool (one draw call for every card); the blade light, the
## cracks and the beat ring are one mesh each; the frost crystals are one multimesh; the
## resonance links are one mesh rebuilt each frame. Time is game time: it holds on Pause and runs faster at x2
## and x3. PassiveRunner makes one and the cards call it.

const BLADE_MATERIAL := preload("res://art/materials/passive_blade_glow.tres")
const CRACK_MATERIAL := preload("res://art/materials/passive_crack.tres")
const CUE_MATERIAL := preload("res://art/materials/passive_cue_ring.tres")
const CRYSTAL_MATERIAL := preload("res://art/materials/passive_frost_crystal.tres")
const MARK_MATERIAL := preload("res://art/materials/passive_mark.tres")
const LINK_MATERIAL := preload("res://art/materials/passive_link.tres")
## Most counter and resonance marks shown at once.
const MAX_MARKS := 64
## Mark shapes (passive_mark.gdshader).
const SHAPE_DIAMOND := 0
const SHAPE_ROUND := 1
const SHAPE_BAR := 2
## Most frost crystals shown at once, over every enemy.
const MAX_CRYSTALS := 96
## Most enemies that get their own hit flash from one blast.
const MAX_HIT_FLASHES := 6

@export_group("Colours")
## Fourth Edge: the blade, the hit flash and its sparks.
@export var edge_color := Color(1.0, 0.93, 0.7)
@export var edge_rim_color := Color(1.0, 0.7, 0.35)
## Aftershock: the blade, the cracks and the shock ring, the dust and clods.
@export var quake_color := Color(0.85, 0.5, 0.22)
@export var quake_dust_color := Color(0.42, 0.3, 0.18)
## Perfect Rhythm: the blade, the beat ring and the perfect hit.
@export var rhythm_color := Color(1.0, 0.8, 0.25)
@export var rhythm_hot_color := Color(1.0, 0.97, 0.85)
## Frost Edge: the blade, the crystals and the freeze.
@export var frost_color := Color(0.55, 0.85, 1.0)
## Corpse Blast: the blade, the gathering and the blast.
@export var corpse_color := Color(0.75, 0.2, 0.1)
@export var corpse_hot_color := Color(1.0, 0.45, 0.2)
## Kill Streak: the blade, the step rings, the step marks and the timer bar.
@export var streak_color := Color(1.0, 0.62, 0.18)
## Soul Harvest: the soul balls, their trails and the flash when one is taken.
@export var soul_color := Color(0.3, 0.95, 0.82)
@export var soul_core_color := Color(0.85, 1.0, 0.98)
## Spell Echo: the blade, the charge marks and the magic blades (light core, deep rim).
@export var spell_color := Color(0.72, 0.5, 1.0)
@export var spell_deep_color := Color(0.42, 0.18, 0.85)
## Spirit Charge: the blade, the steps, the full ring and the release.
@export var charge_color := Color(0.45, 0.72, 1.0)
## Elemental Resonance: the physical mark, the magic mark and the burst core.
@export var resonance_physical_color := Color(1.0, 0.65, 0.25)
@export var resonance_magic_color := Color(0.95, 0.4, 0.85)
@export var resonance_core_color := Color(1.0, 0.88, 0.96)

@export_group("Blade")
## Metres of the blade from the hand mount to the tip, and the light's thickness.
@export var blade_length := 1.0
@export var blade_radius := 0.045
## Strength of a lasting glow, and seconds a swing light takes to fade after its hold.
@export var aura_strength := 0.35
@export var blade_fade := 0.25
## Seconds between two corpse sparks running up the blade while Corpse Blast is held.
@export var corpse_spark_gap := 0.4

@export_group("Marks")
## Size of a counter mark, the gap between two, the height of the head row over the commander and the radius of
## the ring of marks round the hilt.
@export var mark_size := 0.13
@export var mark_gap := 0.17
@export var head_row_height := 2.3
@export var hilt_ring_radius := 0.22
## Size of a resonance mark on an enemy and how high on its body the two sit.
@export var resonance_mark_size := 0.28
@export var resonance_mark_height := 1.2

@export_group("Feel")
## Perfect hit: the hit stop in seconds and the camera shake on a regular enemy.
@export var perfect_hit_stop := 0.05
@export var perfect_shake := 0.18
## Seconds the beat ring takes to fade after its window, and its size in metres.
@export var cue_fade := 0.12
@export var cue_size := 0.45
## Aftershock: seconds the cracks take to open and to fade.
@export var crack_open := 0.12
@export var crack_life := 0.7

var caster: Node3D
var _sprites: SkillSprites
var _blade: MeshInstance3D
var _blade_mat: ShaderMaterial
var _mount: Node3D
var _crystals: MultiMeshInstance3D
var _cue: MeshInstance3D
var _cue_mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _flicker := 1.0

## Lasting glows by source (card id): {color, strength, priority, flicker (0..1 how much it flickers), sparks
## (true: small sparks run up the blade), spark_color}.
var _auras: Dictionary[StringName, Dictionary] = {}
var _spark_wait := 0.0
## Counter rows by card id: {anchor (&"head" or &"hilt"), count, lit, color, shape, timer (fill 0..1 of a bar
## under the row, -1 none), flash (seconds left of a flash on the lit marks), fade (1 shown .. 0 gone)}.
var _rows: Dictionary[StringName, Dictionary] = {}
var _marks: MultiMeshInstance3D
## True while the camera from above shows the game: the HUD draws the head rows then (CommanderPlate).
var _from_above := true
## Resonance marks per enemy (instance id): {target, physical, magic (game time of the mark, -INF none),
## window, flash}.
var _resonance: Dictionary[int, Dictionary] = {}
var _links: MeshInstance3D
var _link_mesh := ImmediateMesh.new()
## The swing light: colour, strength, seconds to run the blade, seconds to stay, age; age < 0 = none.
var _swing := {"color": Color.WHITE, "strength": 0.0, "run": 0.0, "hold": 0.0, "age": -1.0}
## Requests for the swing just started: the one with the highest priority wins.
var _request := {}
## Cracks on the floor: {mesh, material, age}.
var _cracks: Array[Dictionary] = []
## Corpse gatherings waiting to blow: {at, left}.
var _gathers: Array[Dictionary] = []
## The beat ring: {start, beat, end} on this node's clock, and how it ended; empty when none.
var _cue_state := {}
## Frost crystals per enemy (instance id): {target, layers, need, flash (seconds left of the freeze flash)}.
var _frost: Dictionary[int, Dictionary] = {}


func _ready() -> void:
	_rng.randomize()
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.top_level = true
	add_child(_sprites)
	_blade_mat = BLADE_MATERIAL.duplicate() as ShaderMaterial
	_blade = _mesh_node(_capsule(), _blade_mat)
	_blade.visible = false
	_cue_mat = CUE_MATERIAL.duplicate() as ShaderMaterial
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	_cue = _mesh_node(quad, _cue_mat)
	_cue.visible = false
	_crystals = MultiMeshInstance3D.new()
	_crystals.top_level = true
	_crystals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crystals.material_override = CRYSTAL_MATERIAL
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _crystal_mesh()
	mm.instance_count = MAX_CRYSTALS
	mm.visible_instance_count = 0
	_crystals.multimesh = mm
	add_child(_crystals)
	_marks = MultiMeshInstance3D.new()
	_marks.top_level = true
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marks.material_override = MARK_MATERIAL
	var marks := MultiMesh.new()
	marks.transform_format = MultiMesh.TRANSFORM_3D
	marks.use_colors = true
	marks.use_custom_data = true
	var mark_quad := QuadMesh.new()
	mark_quad.size = Vector2.ONE * 2.0
	marks.mesh = mark_quad
	marks.instance_count = MAX_MARKS
	marks.visible_instance_count = 0
	_marks.multimesh = marks
	add_child(_marks)
	_links = _mesh_node(_link_mesh, LINK_MATERIAL)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.camera_view_changed.connect(_on_camera_view_changed)
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig != null:
		_on_camera_view_changed(rig.get_view())


func _on_camera_view_changed(view: StringName) -> void:
	_from_above = view != &"THIRD_PERSON"


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key != &"reduce_flash":
		return
	_flicker = 0.0 if value == true else 1.0
	_sprites.flicker = _flicker
	_blade_mat.set_shader_parameter(&"flicker", _flicker)


# --- Blade ---

## Starts the requests of a new swing; PassiveRunner calls it before the cards hear of the swing.
func begin_swing() -> void:
	_request = {}


## A card asks for its colour on this swing: light that runs the blade in run seconds (0: all at once) at
## strength and stays hold seconds, and the swing's trail in the same colour. The highest priority wins.
func request_swing(color: Color, strength: float, priority: int, run: float, hold: float) -> void:
	if not _request.is_empty() and int(_request.priority) >= priority:
		return
	_request = {"color": color, "strength": strength, "priority": priority, "run": run, "hold": hold}


## Shows the winning request of the swing; PassiveRunner calls it after every card heard of the swing.
func apply_swing() -> void:
	if _request.is_empty():
		return
	_swing = {"color": _request.color, "strength": _request.strength, "run": _request.run, "hold": _request.hold, "age": 0.0}
	if caster != null and caster.has_method(&"tint_swing"):
		caster.call(&"tint_swing", _request.color)


## A lasting glow on the blade from source (a card id) at strength; the blade shows the source with the highest
## priority. flicker (0..1) makes it waver; sparks sends small sparks of spark_color up the blade now and then.
func set_aura_source(source: StringName, color: Color, strength: float, priority: int, flicker := 0.0,
		sparks := false, spark_color := Color.WHITE) -> void:
	_auras[source] = {"color": color, "strength": strength, "priority": priority, "flicker": flicker,
			"sparks": sparks, "spark_color": spark_color}


func clear_aura_source(source: StringName) -> void:
	_auras.erase(source)


## A short light on the blade outside a swing: runs the blade in run seconds and stays hold seconds.
func blade_pulse(color: Color, strength: float, run: float, hold: float) -> void:
	_swing = {"color": color, "strength": strength, "run": run, "hold": hold, "age": 0.0}


## The lasting glow with the highest priority, empty when none.
func _top_aura() -> Dictionary:
	var best := {}
	for aura: Dictionary in _auras.values():
		if float(aura.strength) > 0.0 and (best.is_empty() or int(aura.priority) > int(best.priority)):
			best = aura
	return best


func _update_blade(delta: float) -> void:
	_mount = _find_mount()
	var aura := _top_aura()
	var aura_strength_now := 0.0
	if not aura.is_empty():
		var waver := float(aura.flicker)
		aura_strength_now = float(aura.strength) * (1.0 - waver * 0.5 * (1.0 + sin(_time * 30.0)))
	var strength := 0.0
	var color: Color = aura.get("color", Color.BLACK)
	var run := 1.0
	if float(_swing.age) >= 0.0:
		_swing.age = float(_swing.age) + delta
		var age: float = _swing.age
		var hold: float = _swing.hold
		var fade := 1.0 - clampf((age - hold) / maxf(blade_fade, 0.001), 0.0, 1.0)
		if fade <= 0.0:
			_swing.age = -1.0
		else:
			strength = float(_swing.strength) * fade
			color = _swing.color
			run = clampf(age / float(_swing.run), 0.0, 1.0) if float(_swing.run) > 0.0 else 1.0
	if aura_strength_now > strength:
		strength = aura_strength_now
		if float(_swing.age) < 0.0:
			color = aura.color
			run = 1.0
	if _mount == null or strength <= 0.0:
		_blade.visible = false
		return
	var axis := _mount.global_basis.y.normalized()
	_blade.global_transform = Transform3D(_basis_along(axis), _mount.global_position + axis * blade_length * 0.5)
	_blade_mat.set_shader_parameter(&"glow_color", color)
	_blade_mat.set_shader_parameter(&"strength", strength)
	_blade_mat.set_shader_parameter(&"run", run)
	_blade.visible = true
	if not aura.is_empty() and bool(aura.sparks):
		_spark_wait -= delta
		if _spark_wait <= 0.0:
			_spark_wait = corpse_spark_gap
			_sprites.spawn(SkillSprites.KIND_SPARK, _mount.global_position, axis * blade_length * 2.5, 0.07, 0.4,
					aura.spark_color, 1.5)


## The hand's sword mount of the commander, where the blade starts; its Y axis runs along the blade.
func _find_mount() -> Node3D:
	if is_instance_valid(_mount) and _mount.is_inside_tree():
		return _mount
	if caster == null or not caster.is_inside_tree():
		return null
	for node in get_tree().get_nodes_in_group(&"weapon_mount"):
		if node is Node3D and caster.is_ancestor_of(node):
			return node
	return null


# --- Impacts ---

## A small flash at point with a few sparks flying along dir, in spark_color (color when left clear).
func hit_flash(point: Vector3, color: Color, dir: Vector3, sparks := 3, size := 0.7, spark_color := Color(0, 0, 0, 0)) -> void:
	var tint := color if spark_color.a <= 0.0 else spark_color
	_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, size, 0.16, color)
	var flat := Vector3(dir.x, 0.0, dir.z).normalized() if not Vector3(dir.x, 0.0, dir.z).is_zero_approx() else Vector3.ZERO
	for i in sparks:
		var spread := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.2, 1.0), _rng.randf_range(-1.0, 1.0)) * 1.5
		_sprites.spawn(SkillSprites.KIND_SPARK, point, flat * _rng.randf_range(4.0, 7.0) + spread, 0.12, 0.2, tint, 4.0, 3.0)


# --- Fourth Edge ---

## The Fourth Edge wave struck an enemy at point, flying along dir.
func edge_hit(point: Vector3, dir: Vector3) -> void:
	hit_flash(point + Vector3.UP, edge_color, dir, 3, 0.8, edge_rim_color)


# --- Aftershock ---

## The ground breaks at centre: glowing cracks, one shock ring running out to radius, a low puff of dust and
## a few clods, and a short flash under each enemy hit (pushed away from centre).
func quake(centre: Vector3, radius: float, hit: Array[Node3D]) -> void:
	_add_crack(centre, radius)
	_sprites.spawn(SkillSprites.KIND_RING, centre + Vector3.UP * 0.05, Vector3.ZERO, radius, 0.4, quake_color)
	_sprites.spawn(SkillSprites.KIND_BURST, centre + Vector3.UP * 0.3, Vector3.ZERO, radius * 0.5, 0.2, quake_color)
	for i in 5:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 5.0 + _rng.randf() * 0.5)
		_sprites.spawn(SkillSprites.KIND_GLOW, centre + out * 0.4 + Vector3.UP * 0.2, out * 1.6 + Vector3.UP * 0.6,
				0.9, 0.5, quake_dust_color, 2.5)
	for i in 3:
		var out := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, centre + Vector3.UP * 0.2, out * 3.0 + Vector3.UP * 4.0, 0.18, 0.5,
				quake_color, 0.5, 12.0)
	_flash_feet(hit, quake_color)


func _add_crack(centre: Vector3, radius: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	var material := CRACK_MATERIAL.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"crack_color", quake_color)
	material.set_shader_parameter(&"seed", _rng.randf())
	material.set_shader_parameter(&"reveal", 0.0)
	var mesh := _mesh_node(plane, material)
	mesh.global_position = centre + Vector3.UP * 0.04
	_cracks.append({"mesh": mesh, "material": material, "age": 0.0})


func _update_cracks(delta: float) -> void:
	for i in range(_cracks.size() - 1, -1, -1):
		var crack: Dictionary = _cracks[i]
		crack.age = float(crack.age) + delta
		var age: float = crack.age
		var material: ShaderMaterial = crack.material
		material.set_shader_parameter(&"reveal", clampf(age / maxf(crack_open, 0.001), 0.0, 1.0))
		material.set_shader_parameter(&"fade", 1.0 - clampf((age - crack_open) / maxf(crack_life - crack_open, 0.001), 0.0, 1.0))
		if age >= crack_life:
			(crack.mesh as Node).queue_free()
			_cracks.remove_at(i)


func _flash_feet(hit: Array[Node3D], color: Color) -> void:
	for i in mini(hit.size(), MAX_HIT_FLASHES):
		if is_instance_valid(hit[i]):
			_sprites.spawn(SkillSprites.KIND_BURST, hit[i].global_position + Vector3.UP * 0.15, Vector3.ZERO, 0.8, 0.12, color)


# --- Perfect Rhythm ---

## Shows the beat ring near the hilt: it comes at start_in seconds from now, shrinks to the beat at beat_in
## (where it flashes once) and goes at end_in, unless a perfect swing takes it first.
func rhythm_cue(start_in: float, beat_in: float, end_in: float) -> void:
	_cue_state = {"start": _time + start_in, "beat": _time + beat_in, "end": _time + end_in, "taken": -1.0, "flashed": false}


## A perfect swing: the beat ring bursts gold, a thin ring runs round the chest.
func rhythm_perfect() -> void:
	if not _cue_state.is_empty():
		_cue_state.taken = _time
	if caster != null:
		_sprites.spawn(SkillSprites.KIND_RING, caster.global_position + Vector3.UP * 1.0, Vector3.ZERO, 1.6, 0.3, rhythm_color)


## A perfect swing landed at point: a strong flash, a thin shock ring, a very short hit stop and, on a
## regular enemy, a light camera shake.
func rhythm_impact(point: Vector3, boss: bool) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, 1.6, 0.18, rhythm_hot_color)
	_sprites.spawn(SkillSprites.KIND_RING, Vector3(point.x, point.y - 0.9, point.z), Vector3.ZERO, 2.2, 0.25, rhythm_color)
	for i in 4:
		var out := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
		_sprites.spawn(SkillSprites.KIND_SPARK, point, out * 6.0 + Vector3.UP * 2.0, 0.14, 0.2, rhythm_color, 5.0, 4.0)
	TimeManager.hit_stop(perfect_hit_stop)
	if not boss and perfect_shake > 0.0:
		EventBus.screen_shake_requested.emit(perfect_shake * maxf(_flicker, 0.4), &"passive_card")


func _update_cue() -> void:
	if _cue_state.is_empty() or _mount == null:
		_cue.visible = false
		return
	var start: float = _cue_state.start
	var beat: float = _cue_state.beat
	var end: float = _cue_state.end
	var taken: float = _cue_state.taken
	if _time < start:
		_cue.visible = false
		return
	var radius := 0.0
	var flash := 0.0
	var fade := 1.0
	if taken >= 0.0:
		var k := (_time - taken) / 0.15
		radius = 0.3 + k * 0.6
		flash = 1.0
		fade = 1.0 - k
	else:
		radius = lerpf(0.9, 0.25, clampf((_time - start) / maxf(beat - start, 0.001), 0.0, 1.0))
		if _time >= beat:
			flash = 1.0 - clampf((_time - beat) / 0.1, 0.0, 1.0)
		if _time > end:
			fade = 1.0 - (_time - end) / maxf(cue_fade, 0.001)
	if fade <= 0.0:
		_cue_state = {}
		_cue.visible = false
		return
	_cue.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * cue_size), _mount.global_position)
	_cue_mat.set_shader_parameter(&"ring_color", rhythm_color)
	_cue_mat.set_shader_parameter(&"radius", radius)
	_cue_mat.set_shader_parameter(&"flash", flash * _flicker)
	_cue_mat.set_shader_parameter(&"fade", fade)
	_cue.visible = true


# --- Frost Edge ---

## A cold layer landed on target: a small blue light where the blade cut, and its crystals (one per layer,
## out of need) brighten.
func frost_layer(target: Node3D, layers: int, need: int) -> void:
	if not is_instance_valid(target):
		return
	_sprites.spawn(SkillSprites.KIND_GLOW, target.global_position + Vector3.UP * 1.1, Vector3.ZERO, 0.7, 0.2, frost_color)
	var key := target.get_instance_id()
	var entry: Dictionary = _frost.get(key, {"target": target, "flash": 0.0})
	entry.layers = layers
	entry.need = need
	_frost[key] = entry


## target froze: its crystals flash together, then frost bursts off the body.
func frost_freeze(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	var key := target.get_instance_id()
	var entry: Dictionary = _frost.get(key, {"target": target, "need": 3})
	entry.layers = int(entry.get("need", 3))
	entry.flash = 0.2
	_frost[key] = entry
	var at := target.global_position + Vector3.UP * 1.0
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, 1.6, 0.22, frost_color)
	for i in 5:
		var out := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, at, out * 2.5 + Vector3.UP * 1.5, 0.16, 0.45, frost_color, 1.0, 6.0)


## target's layers ran out (or the card left): its crystals melt into small blue lights.
func frost_clear(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	var key := target.get_instance_id()
	var entry: Dictionary = _frost.get(key, {})
	if entry.is_empty():
		return
	_frost.erase(key)
	for i in int(entry.get("layers", 0)):
		_sprites.spawn(SkillSprites.KIND_SPARK, _crystal_point(target, i, int(entry.need)), Vector3.UP * 0.8, 0.1, 0.4, frost_color, 1.0)


func _update_crystals(delta: float) -> void:
	var mm := _crystals.multimesh
	var n := 0
	for key in _frost.keys():
		var entry: Dictionary = _frost[key]
		# Untyped: the enemy may have been freed since.
		var target = entry.target
		if not is_instance_valid(target) or target.get("is_dead") == true:
			_frost.erase(key)
			continue
		var flash := float(entry.get("flash", 0.0))
		if flash > 0.0:
			entry.flash = flash - delta
			if float(entry.flash) <= 0.0:
				_frost.erase(key)
				continue
		var need := maxi(int(entry.need), 1)
		var layers := int(entry.layers)
		var bright := 0.4 + 0.6 * float(layers) / float(need)
		if flash > 0.0:
			bright = 2.5
		for i in layers:
			if n >= MAX_CRYSTALS:
				break
			var spin := Basis(Vector3.UP, _time * 1.5 + TAU * float(i) / float(need))
			var size := 1.4 if flash > 0.0 else 1.0
			mm.set_instance_transform(n, Transform3D(spin.scaled(Vector3.ONE * size), _crystal_point(target, i, need)))
			mm.set_instance_color(n, Color(frost_color.r * bright, frost_color.g * bright, frost_color.b * bright, 1.0))
			n += 1
	mm.visible_instance_count = n


## Where the i-th of need crystals floats round target's upper body, turning slowly.
func _crystal_point(target: Node3D, i: int, need: int) -> Vector3:
	var angle := _time * 1.5 + TAU * float(i) / float(maxi(need, 1))
	return target.global_position + Vector3(cos(angle) * 0.55, 1.35 + 0.08 * sin(_time * 3.0 + float(i)), sin(angle) * 0.55)


# --- Corpse Blast ---

## The dead enemy at centre is about to blow: a mark lights on the body and red lights draw into it over time
## seconds. The blast itself is corpse_blast().
func corpse_gather(centre: Vector3, time: float) -> void:
	_sprites.spawn(SkillSprites.KIND_GLYPH, centre + Vector3.UP * 0.9, Vector3.ZERO, 1.2, time + 0.1, corpse_hot_color)
	_sprites.spawn(SkillSprites.KIND_GLOW, centre + Vector3.UP * 0.9, Vector3.ZERO, 1.0, time, corpse_color)
	for i in 5:
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, centre + Vector3.UP * 0.9, null, 1.2, TAU * float(i) / 5.0, 6.0,
				-1.2 / maxf(time, 0.05), 0.0, 0.0, 0.0, 0.12, time, corpse_hot_color, 0.05)


## The blast at centre: a red burst, one ring running along the floor out to radius, dark red puffs and a few
## shards flying out, and a short flash on each enemy hit.
func corpse_blast(centre: Vector3, radius: float, hit: Array[Node3D]) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, centre + Vector3.UP * 0.8, Vector3.ZERO, radius * 1.1, 0.25, corpse_hot_color)
	_sprites.spawn(SkillSprites.KIND_RING, centre + Vector3.UP * 0.05, Vector3.ZERO, radius, 0.35, corpse_color)
	for i in 3:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 3.0 + _rng.randf())
		_sprites.spawn(SkillSprites.KIND_GLOW, centre + Vector3.UP * 0.6, out * 1.2 + Vector3.UP * 0.8, 1.1, 0.6,
				corpse_color.darkened(0.5), 2.0)
	for i in 3:
		var out := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, centre + Vector3.UP * 0.8, out * 5.0 + Vector3.UP * 2.5, 0.16, 0.4,
				corpse_hot_color, 1.0, 8.0)
	for i in mini(hit.size(), MAX_HIT_FLASHES):
		if is_instance_valid(hit[i]):
			_sprites.spawn(SkillSprites.KIND_BURST, hit[i].global_position + Vector3.UP * 1.0, Vector3.ZERO, 0.7, 0.12, corpse_hot_color)


# --- Counter rows ---

## Shows a row of count marks for card (anchor &"head": over the commander's head, &"hilt": round the hilt; a head
## row shows on the HUD while the camera looks from above), lit of them lit; timer (0..1) fills a thin bar under a head row, -1 for none. The row stays until clear_row().
func set_row(card: StringName, anchor: StringName, count: int, lit: int, color: Color, shape := SHAPE_DIAMOND,
		timer := -1.0) -> void:
	var row: Dictionary = _rows.get(card, {"flash": 0.0})
	row.anchor = anchor
	row.count = count
	row.lit = lit
	row.color = color
	row.shape = shape
	row.timer = timer
	row.fade = 1.0
	_rows[card] = row
	if anchor == &"head":
		EventBus.card_steps_changed.emit(card, lit, count, timer, color)


## Says what a card that has no step yet could gather, so the HUD shows it empty.
func tell_no_steps(card: StringName, most: int, color: Color) -> void:
	EventBus.card_steps_changed.emit(card, 0, most, -1.0, color)


## Flashes the lit marks of card's row for seconds.
func flash_row(card: StringName, seconds := 0.2) -> void:
	if _rows.has(card):
		_rows[card].flash = seconds


## Takes card's row away; burst = true breaks its lit marks into small sparks.
func clear_row(card: StringName, burst := false) -> void:
	if not _rows.has(card):
		return
	var row: Dictionary = _rows[card]
	_rows.erase(card)
	if row.anchor == &"head":
		EventBus.card_steps_changed.emit(card, 0, int(row.count), -1.0, row.color)
	if not burst:
		return
	for i in int(row.lit):
		var at := _row_point(row, i, _row_index(row))
		if at.is_finite():
			_sprites.spawn(SkillSprites.KIND_SPARK, at, Vector3(_rng.randf_range(-1.0, 1.0), 1.2, _rng.randf_range(-1.0, 1.0)),
					0.09, 0.35, row.color, 2.0, 2.0)


## Where the i-th mark of row sits now; row_index stacks the head rows. INF when its anchor is gone.
func _row_point(row: Dictionary, i: int, row_index: int) -> Vector3:
	if caster == null or not caster.is_inside_tree():
		return Vector3.INF
	var count := maxi(int(row.count), 1)
	if row.anchor == &"hilt":
		if _mount == null:
			return Vector3.INF
		var angle := _time * 2.0 + TAU * float(i) / float(count)
		return _mount.global_position + Vector3(cos(angle), 0.35 * sin(angle * 2.0), sin(angle)) * hilt_ring_radius
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var right := camera.global_basis.x.normalized() if camera != null else Vector3.RIGHT
	var offset := (float(i) - float(count - 1) * 0.5) * mark_gap
	return caster.global_position + Vector3.UP * (head_row_height + 0.22 * float(row_index)) + right * offset


func _row_index(row: Dictionary) -> int:
	var index := 0
	for other: Dictionary in _rows.values():
		if other == row:
			return index
		if other.anchor == &"head":
			index += 1
	return index


# --- Kill Streak ---

## The streak went up to stacks (out of most): a ring opens at the feet, light runs up the body into the blade,
## the newest step mark flashes; at the top a short burst round the commander.
func streak_step(stacks: int, most: int) -> void:
	if caster == null:
		return
	var feet := caster.global_position + Vector3.UP * 0.05
	_sprites.spawn(SkillSprites.KIND_RING, feet, Vector3.ZERO, 1.2 + 0.15 * stacks, 0.3, streak_color)
	for i in 3:
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, Vector3.ZERO, caster, 0.45, TAU * float(i) / 3.0, 9.0, -0.3, 0.0,
				0.1, 4.0, 0.1, 0.3, streak_color)
	blade_pulse(streak_color, 0.6 + 0.12 * stacks, 0.1, 0.1)
	flash_row(&"kill_streak", 0.2)
	if stacks >= most:
		_sprites.spawn(SkillSprites.KIND_BURST, caster.global_position + Vector3.UP * 1.0, Vector3.ZERO, 2.4, 0.25, streak_color)
		_sprites.spawn(SkillSprites.KIND_RING, feet, Vector3.ZERO, 2.6, 0.35, streak_color)


## The streak ran out: the blade light goes at once and a ring at the feet draws in.
func streak_lost() -> void:
	clear_aura_source(&"kill_streak")
	clear_row(&"kill_streak", true)
	if caster == null:
		return
	for i in 8:
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, Vector3.UP * 0.05, caster, 1.3, TAU * float(i) / 8.0, 0.0, -4.0, 0.0,
				0.0, 0.0, 0.09, 0.3, streak_color, 0.1)


# --- Soul Harvest ---

## A soul ball reached the commander: a flash at the chest, light running from it down to the hand, and a small
## ring opening from the chest.
func soul_taken() -> void:
	if caster == null:
		return
	var chest := caster.global_position + Vector3.UP * 1.1
	_sprites.spawn(SkillSprites.KIND_BURST, chest, Vector3.ZERO, 0.9, 0.18, soul_core_color)
	_sprites.spawn(SkillSprites.KIND_RING, chest, Vector3.ZERO, 1.0, 0.3, soul_color)
	if _mount != null:
		var to := _mount.global_position - chest
		_sprites.spawn(SkillSprites.KIND_SPARK, chest, to / 0.15, 0.1, 0.15, soul_color)


## A short glowing trail behind a soul ball flying in at point.
func soul_trail(point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_SPARK, point, Vector3.UP * 0.2, 0.09, 0.25, soul_color)


# --- Spell Echo ---

## A skill was cast with Spell Echo held: violet light gathers from the arm into the hilt, the blade flashes and
## the charge marks appear round the hilt.
func spell_charged(charges: int) -> void:
	blade_pulse(spell_color, 1.0, 0.1, 0.15)
	set_row(&"spell_echo", &"hilt", charges, charges, spell_color, SHAPE_ROUND)
	flash_row(&"spell_echo", 0.25)
	if caster == null:
		return
	var at := caster.global_position + Vector3.UP * 1.3
	for i in 4:
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, at, null, 0.8, TAU * float(i) / 4.0, 8.0, -3.5, 0.0, 0.0, -1.0,
				0.1, 0.22, spell_color, 0.05)


## A magic blade hit at point flying along dir: a violet flash and a few short sparks.
func spell_hit(point: Vector3, dir: Vector3) -> void:
	hit_flash(point, spell_color, dir, 4, 0.9, spell_deep_color)


# --- Spirit Charge ---

## A sword hit at point filled a step: a light flies from the hit back to the hilt, which flashes.
func spirit_step(point: Vector3) -> void:
	if _mount == null:
		_mount = _find_mount()
	var to := (_mount.global_position if _mount != null else point) - point
	_sprites.spawn(SkillSprites.KIND_SPARK, point, to / 0.2, 0.11, 0.2, charge_color)
	if _mount != null:
		_sprites.spawn(SkillSprites.KIND_BURST, _mount.global_position, Vector3.ZERO, 0.35, 0.12, charge_color)


## The charge is full: a burst runs up the blade and out round the commander, with lines turning round the body.
func spirit_full() -> void:
	blade_pulse(charge_color, 1.3, 0.1, 0.25)
	flash_row(&"spirit_charge", 0.3)
	if caster == null:
		return
	_sprites.spawn(SkillSprites.KIND_RING, caster.global_position + Vector3.UP * 0.05, Vector3.ZERO, 2.2, 0.35, charge_color)
	for i in 4:
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, Vector3.ZERO, caster, 0.6, TAU * float(i) / 4.0, 7.0, 0.0, 0.0,
				0.2, 2.5, 0.1, 0.6, charge_color)


## A soft light on the body now and then while the charge is full.
func spirit_body_glow() -> void:
	if caster != null:
		_sprites.spawn(SkillSprites.KIND_GLOW, caster.global_position + Vector3.UP * 1.0, Vector3.UP * 0.4, 1.4, 0.4,
				charge_color.darkened(0.3))


## The charge goes into a skill cast towards origin: light gathers at the hand and bursts that way; the floor
## ring breaks into sparks.
func spirit_release(origin: Vector3) -> void:
	if caster == null:
		return
	var hand := _mount.global_position if _mount != null else caster.global_position + Vector3.UP
	var dir := origin - caster.global_position
	dir.y = 0.0
	dir = dir.normalized() if not dir.is_zero_approx() else -caster.global_basis.z
	_sprites.spawn(SkillSprites.KIND_BURST, hand, Vector3.ZERO, 1.6, 0.22, charge_color)
	for i in 5:
		var spread := Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.0, 0.4), _rng.randf_range(-0.4, 0.4))
		_sprites.spawn(SkillSprites.KIND_SPARK, hand, (dir + spread) * 10.0, 0.12, 0.25, charge_color, 3.0)
	for i in 6:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 6.0)
		_sprites.spawn(SkillSprites.KIND_SPARK, caster.global_position + out * 1.1 + Vector3.UP * 0.05, out * 2.5 + Vector3.UP,
				0.09, 0.3, charge_color, 2.0, 4.0)


# --- Elemental Resonance ---

## A skill hit of type damage_type marked target for `window` seconds: a physical mark (an orange diamond) or a
## magic mark (a pink round one) on its body; with both a thin line joins them.
func resonance_mark(target: Node3D, magic: bool, window: float) -> void:
	if not is_instance_valid(target):
		return
	var key := target.get_instance_id()
	var entry: Dictionary = _resonance.get(key, {"target": target, "physical": -INF, "magic": -INF, "flash": 0.0})
	entry["magic" if magic else "physical"] = _time
	entry.window = window
	_resonance[key] = entry


## target resonates: both marks flash, draw into its middle and a sphere forms there; the burst follows with
## resonance_burst().
func resonance_compress(target: Node3D, time: float) -> void:
	if not is_instance_valid(target):
		return
	var key := target.get_instance_id()
	if _resonance.has(key):
		_resonance[key].flash = time
	var middle := target.global_position + Vector3.UP * resonance_mark_height
	_sprites.spawn(SkillSprites.KIND_GLOW, middle, Vector3.ZERO, 1.2, time + 0.05, resonance_magic_color)
	for i in 2:
		var color := resonance_physical_color if i == 0 else resonance_magic_color
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, middle, null, 0.45, PI * float(i), 10.0, -0.45 / maxf(time, 0.05),
				0.0, 0.0, 0.0, 0.14, time, color, 0.03)


## The resonance bursts at centre: a pink-white core, one ring running along the floor out to radius, a few sharp
## shards, and a small flash on each enemy hit.
func resonance_burst(centre: Vector3, radius: float, hit: Array[Node3D]) -> void:
	var middle := centre + Vector3.UP * resonance_mark_height
	_sprites.spawn(SkillSprites.KIND_BURST, middle, Vector3.ZERO, radius * 1.0, 0.22, resonance_core_color)
	_sprites.spawn(SkillSprites.KIND_RING, centre + Vector3.UP * 0.05, Vector3.ZERO, radius, 0.3, resonance_magic_color)
	for i in 4:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 4.0 + _rng.randf() * 0.6)
		_sprites.spawn(SkillSprites.KIND_SPARK, middle, out * 9.0 + Vector3.UP * 1.5, 0.13, 0.18, resonance_magic_color, 6.0)
	for i in mini(hit.size(), MAX_HIT_FLASHES):
		if is_instance_valid(hit[i]):
			_sprites.spawn(SkillSprites.KIND_BURST, hit[i].global_position + Vector3.UP * 1.0, Vector3.ZERO, 0.7, 0.12, resonance_magic_color)


## A skill cast with Elemental Resonance held: a short line of that skill's damage type runs the blade.
func resonance_cast(magic: bool) -> void:
	blade_pulse(resonance_magic_color if magic else resonance_physical_color, 0.8, 0.08, 0.12)


## Drops every resonance mark (the card left).
func resonance_clear() -> void:
	_resonance.clear()


## Takes away what is playing on the field, at once; the lasting glows of the cards stay.
func clear_effects() -> void:
	_sprites.clear()
	resonance_clear()


# --- Marks and links ---

func _update_marks(delta: float) -> void:
	var mm := _marks.multimesh
	var n := 0
	var head_index := 0
	for card in _rows.keys():
		var row: Dictionary = _rows[card]
		row.flash = maxf(0.0, float(row.flash) - delta)
		var index := 0
		if row.anchor == &"head":
			if _from_above:
				continue
			index = head_index
			head_index += 1
		var flashing := float(row.flash) > 0.0
		for i in int(row.count):
			if n >= MAX_MARKS:
				break
			var at := _row_point(row, i, index)
			if not at.is_finite():
				continue
			var lit := 0.0
			if i < int(row.lit):
				lit = 2.2 if flashing else 1.0
			n = _put_mark(mm, n, at, mark_size, row.color, int(row.shape), 0.0, lit)
		if float(row.timer) >= 0.0 and row.anchor == &"head" and n < MAX_MARKS:
			var bar := _row_point(row, 0, index)
			if bar.is_finite():
				var centre := caster.global_position + Vector3.UP * (head_row_height + 0.22 * float(index) - 0.13)
				var width := float(int(row.count) - 1) * mark_gap + mark_size * 2.0
				n = _put_mark(mm, n, centre, mark_size, row.color, SHAPE_BAR, float(row.timer), 1.0,
						Vector3(width * 0.5, mark_size * 0.25, 1.0))
	n = _update_resonance(mm, n, delta)
	mm.visible_instance_count = n


## Puts one mark at n and returns the next free index. size_xy overrides the square size.
func _put_mark(mm: MultiMesh, n: int, at: Vector3, size: float, color: Color, shape: int, fill: float, lit: float,
		size_xy := Vector3.ZERO) -> int:
	if n >= MAX_MARKS:
		return n
	var scale := size_xy if size_xy != Vector3.ZERO else Vector3(size, size, 1.0)
	mm.set_instance_transform(n, Transform3D(Basis.IDENTITY.scaled(scale), at))
	mm.set_instance_color(n, color)
	mm.set_instance_custom_data(n, Color(float(shape), fill, lit, 0.0))
	return n + 1


## The resonance marks and the lines between them; returns the next free mark index.
func _update_resonance(mm: MultiMesh, n: int, delta: float) -> int:
	_link_mesh.clear_surfaces()
	var lines: Array[PackedVector3Array] = []
	var line_colors: Array[Color] = []
	for key in _resonance.keys():
		var entry: Dictionary = _resonance[key]
		# Untyped: the enemy may have been freed since.
		var target = entry.target
		if not is_instance_valid(target) or target.get("is_dead") == true:
			_resonance.erase(key)
			continue
		var flash := float(entry.flash)
		if flash > 0.0:
			entry.flash = flash - delta
			if float(entry.flash) <= 0.0:
				_resonance.erase(key)
				continue
		var window := float(entry.get("window", 3.0))
		var has_physical := _time - float(entry.physical) <= window
		var has_magic := _time - float(entry.magic) <= window
		if not has_physical and not has_magic and flash <= 0.0:
			_resonance.erase(key)
			continue
		var body: Vector3 = target.global_position + Vector3.UP * resonance_mark_height
		var a := body + Vector3(-0.28, 0.15, 0.0)
		var b := body + Vector3(0.28, -0.1, 0.0)
		if flash > 0.0:
			var k := 1.0 - flash / 0.15
			a = a.lerp(body, clampf(k, 0.0, 1.0))
			b = b.lerp(body, clampf(k, 0.0, 1.0))
		if has_physical or flash > 0.0:
			n = _put_mark(mm, n, a, resonance_mark_size, resonance_physical_color, SHAPE_DIAMOND, 0.0,
					_resonance_lit(float(entry.physical), window, 0.0, flash))
		if has_magic or flash > 0.0:
			n = _put_mark(mm, n, b, resonance_mark_size, resonance_magic_color, SHAPE_ROUND, 0.0,
					_resonance_lit(float(entry.magic), window, PI, flash))
		if (has_physical and has_magic) or flash > 0.0:
			lines.append(PackedVector3Array([a, b]))
			line_colors.append(resonance_core_color)
	if lines.is_empty():
		return n
	_link_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in lines.size():
		_link_mesh.surface_set_color(line_colors[i])
		_link_mesh.surface_add_vertex(lines[i][0])
		_link_mesh.surface_set_color(line_colors[i])
		_link_mesh.surface_add_vertex(lines[i][1])
	_link_mesh.surface_end()
	return n


## How lit a resonance mark is: it pulses (the two out of step), blinks fast in the last 0.6 s of its window,
## and flares while it resonates.
func _resonance_lit(at: float, window: float, phase: float, flash: float) -> float:
	if flash > 0.0:
		return 2.5
	var left := window - (_time - at)
	var pulse := 0.75 + 0.25 * sin(_time * 6.0 + phase)
	if left < 0.6:
		pulse *= 0.5 + 0.5 * signf(sin(_time * 40.0))
		pulse *= clampf(left / 0.6, 0.2, 1.0)
	return pulse


# --- Shared ---

func _process(delta: float) -> void:
	_time += delta
	_update_blade(delta)
	_update_cue()
	_update_cracks(delta)
	_update_crystals(delta)
	_update_marks(delta)
	_sprites.advance(delta)


func _mesh_node(mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	return node


func _capsule() -> CapsuleMesh:
	var capsule := CapsuleMesh.new()
	capsule.radius = blade_radius
	capsule.height = blade_length
	capsule.radial_segments = 8
	capsule.rings = 4
	return capsule


func _crystal_mesh() -> Mesh:
	var gem := SphereMesh.new()
	gem.radius = 0.06
	gem.height = 0.24
	gem.radial_segments = 4
	gem.rings = 2
	return gem


## A basis whose Y axis is axis.
static func _basis_along(axis: Vector3) -> Basis:
	var side := axis.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = axis.cross(Vector3.RIGHT)
	side = side.normalized()
	return Basis(side, axis, side.cross(axis).normalized())
