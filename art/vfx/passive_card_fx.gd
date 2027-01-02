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
## What a card holds is a thing in the world round the commander or stuck in an enemy (props, PassiveProps); how far it
## is gathered is told to the HUD (tell_steps).
## When a card answers what an enemy was about to do, counter() shows the same sign for all ten of them.
## Small lights are sprites from one SkillSprites pool (one draw call for every card); the blade light, the
## cracks and the beat ring are one mesh each. Time is game time: it holds on Pause and runs faster at x2
## and x3. PassiveRunner makes one and the cards call it.

const BLADE_MATERIAL := preload("res://art/materials/passive_blade_glow.tres")
const CRACK_MATERIAL := preload("res://art/materials/passive_crack.tres")
const CUE_MATERIAL := preload("res://art/materials/passive_cue_ring.tres")
const PARRY_MATERIAL := preload("res://art/materials/passive_parry_ring.tres")
const PARRY_CUT := preload("res://art/materials/passive_parry_cut.tres")
const PARRY_SPARK := preload("res://art/materials/passive_parry_spark.tres")
## The hit stop, the shakes and the shove of a parry.
const PARRY_FEEL := preload("res://data/config/weapon_feel/parry.tres")
const FOX_CUT := preload("res://art/materials/passive_fox_cut.tres")
const SPIRIT_CUT := preload("res://art/materials/passive_spirit_cut.tres")
const STEEL: SkillPalette = preload("res://art/materials/palettes/skill_palette.tres")
const SHOCK := preload("res://art/materials/passive_shock.tres")
const PETAL := preload("res://art/materials/passive_petal.tres")
const ROCK := preload("res://art/materials/passive_rock.tres")
## Seconds between two sounds of the counter sign.
const COUNTER_GAP := 0.15
## How heavy a blow feels (impact): a small bite, a card going off, a parry or the ground breaking.
enum Weight { LIGHT, MEDIUM, HEAVY }
## Inner edge of a shock ring, as a share of its radius.
const SHOCK_INNER := 0.55
## The slabs of rock that break out, ring after ring: {how many, how far out (a share of the radius), size, seconds after the blow}.
const SLAB_RINGS: Array[Dictionary] = [{"count": 3, "out": 0.24, "size": 0.6, "wait": 0.0}, {"count": 4, "out": 0.52, "size": 0.9, "wait": 0.045},
		{"count": 5, "out": 0.82, "size": 1.25, "wait": 0.09}]
## Stones thrown up with them.
const CHIPS := 8
## Most enemies that get their own hit flash from one blast.
const MAX_HIT_FLASHES := 6

@export_group("Colours")
## Guard Breaker: its steps on the HUD. Its wave, blade light and hits take the colours of the sword (slash_palette).
@export var edge_color := Color(1.0, 0.93, 0.7)
## Aftershock: the blade, the cracks and the shock ring, the dust and clods.
@export var quake_color := Color(0.85, 0.5, 0.22)
@export var quake_dust_color := Color(0.42, 0.3, 0.18)
## Perfect Rhythm: the blade, the beat ring and the perfect hit.
@export var rhythm_color := Color(1.0, 0.8, 0.25)
@export var rhythm_hot_color := Color(1.0, 0.97, 0.85)
## Frost Edge: the blade, the crystals and the freeze.
@export var frost_color := Color(0.55, 0.85, 1.0)
## Corpse Blast: the blade, the gathering and the blast.
@export var corpse_color := Color(0.15, 0.45, 1.0)
@export var corpse_hot_color := Color(0.55, 0.88, 1.0)
## Spirit Fox: its bite.
@export var streak_color := Color(0.4, 0.8, 1.0)
## Soul Harvest: the soul balls, their trails and the flash when one is taken.
@export var soul_color := Color(0.3, 0.95, 0.82)
@export var soul_core_color := Color(0.85, 1.0, 0.98)
## Spell Echo: the blade, the charge marks and the magic blades (light core, deep rim).
@export var spell_color := Color(0.72, 0.5, 1.0)
@export var spell_deep_color := Color(0.42, 0.18, 0.85)
## Spirit Charge: the blade, the steps, the full ring and the release.
@export var charge_color := Color(0.45, 0.72, 1.0)
## The sign that a card answered an enemy, the same for all of them.
@export var counter_color := Color(1.0, 0.92, 0.6)
## Elemental Resonance: the physical orb, the magic orb and the burst core.
@export var resonance_physical_color := Color(1.0, 0.65, 0.25)
@export var resonance_magic_color := Color(0.95, 0.4, 0.85)
@export var resonance_core_color := Color(1.0, 0.88, 0.96)

@export_group("Blade")
## Metres of the blade from the hand mount to the tip, and the light's thickness.
@export var blade_length := 1.0
@export var blade_radius := 0.045
## Seconds a swing light takes to fade after its hold.
@export var blade_fade := 0.25
## Glints a second that run up a blade that is ready to let go (Guard Breaker).
@export var glint_rate := 1.3
## Seconds between two corpse sparks running up the blade while Corpse Blast is held.
@export var corpse_spark_gap := 0.1

@export_group("Feel")
## Metres over an enemy's feet the counter sign stands.
@export var counter_height := 2.4
## Hit stop in seconds and camera shake of a light, a medium and a heavy blow (Weight), and the seconds in which a blow is
## taken as part of the last one: only a heavier one is felt then, so ten enemies hit at once are one jolt.
@export var hit_stops: Array[float] = [0.025, 0.045, 0.075]
@export var shakes: Array[float] = [0.0, 0.12, 0.24]
@export var impact_gap := 0.2
## Metres across and seconds of the sparks of a parry.
@export var parry_spark_size := 5.0
@export var parry_spark_life := 0.4
## Seconds the ring takes to spring open once a blow was turned back.
@export var parry_open_time := 0.32
## Seconds the beat ring takes to fade after its window, and its size in metres.
@export var cue_fade := 0.12
@export var cue_size := 0.45
## Aftershock: seconds the cracks take to open and to fade.
@export var crack_open := 0.12
@export var crack_life := 0.7
## Size in metres of the cracks that gather at the feet, and of the ring that closes before a blow at its widest.
@export var feet_crack_size := 3.2
## Metres the commander walks off the cracks before they close and open anew under its feet.
@export var feet_crack_leash := 0.8
@export var parry_ring_size := 2.8
## Metres of the closed bud Corpse Blast's flower opens from.
@export var bud_size := 1.5
## Seconds between the hit flashes of enemies struck by the same blast, so they do not all light up as one.
@export var flash_step := 0.02

var caster: Node3D
## The skill effects of the player whose cards these are, when that is not this machine's own (group "skill_fx").
var skill_fx: SkillFxManager
var _sprites: SkillSprites
var _blade: MeshInstance3D
var _blade_mat: ShaderMaterial
var _mount: Node3D
## The skeleton the blade hangs on: it moves the blade after every _process, so the light is laid on it once more then.
var _skeleton: Skeleton3D
var _cue: MeshInstance3D
var _cue_mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _flicker := 1.0

## Lasting glows by source (card id): {color, strength, priority, flicker (0..1 how much it flickers), sparks
## (true: small sparks run up the blade), spark_color}.
var _auras: Dictionary[StringName, Dictionary] = {}
var _spark_wait := 0.0
## The things the cards keep in the world.
var props: PassiveProps
## The short meshes the cards go off with.
var bursts: PassiveBursts
var _felt := {"at": -INF, "weight": -1}
## What tell_steps said last, by card, so the HUD only hears of changes.
var _told: Dictionary[StringName, Array] = {}
var _counter_at := -INF
## How much longer than the blade its light is and should be (Guard Breaker); x of the spring.
var _growth := PassiveSpring.new()
var _growth_goal := 0.0
var _ready_to_go := false
## Aftershock's cracks at the commander's feet, and how far they reach now and should.
var _feet_crack: MeshInstance3D
var _feet_mat: ShaderMaterial
var _feet_share := 0.0
var _feet_target := 0.0
var _feet_at := Vector3.ZERO
## The ring that closes before a blow: {left, time, over (seconds since it closed or was answered, -1 before), answered}.
var _parry := {"left": 0.0, "time": 1.0, "over": -1.0, "answered": false}
var _parry_ring: MeshInstance3D
var _spark_mesh: QuadMesh
var _parry_feel := BossFeelPlayer.new(PARRY_FEEL)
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
	props = PassiveProps.new()
	props.name = "Props"
	props.caster = caster
	add_child(props)
	props.souls.joined.connect(func(point: Vector3) -> void:
		_sprites.spawn(SkillSprites.KIND_RING, point, Vector3.ZERO, 1.1, 0.25, soul_color))
	bursts = PassiveBursts.new()
	bursts.name = "Bursts"
	add_child(bursts)
	_feet_mat = CRACK_MATERIAL.duplicate() as ShaderMaterial
	_feet_mat.set_shader_parameter(&"crack_color", quake_color)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * feet_crack_size
	_feet_crack = _mesh_node(plane, _feet_mat)
	_feet_crack.visible = false
	_parry_ring = _mesh_node(PassiveShapes.ring(0.62), PARRY_MATERIAL.duplicate())
	_parry_ring.visible = false
	add_child(_parry_feel)
	EventBus.settings_changed.connect(_on_settings_changed)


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


## Lets the blade light swell share of the blade past its tip. is_ready: the next swing lets it go, glints run up it.
func set_blade_growth(share: float, is_ready := false) -> void:
	_growth_goal = share
	_ready_to_go = is_ready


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
	_growth.pull(Vector3.RIGHT * _growth_goal, 18.0, 0.4, delta)
	if _mount == null or strength <= 0.0:
		_blade.visible = false
		return
	var axis := _mount.global_basis.y.normalized()
	_lay_blade()
	_blade_mat.set_shader_parameter(&"glint", fposmod(_time * glint_rate, 1.0) * 1.6 - 0.2 if _ready_to_go else -1.0)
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


## Lays the light on the blade as it is this moment.
func _lay_blade() -> void:
	if not is_instance_valid(_mount) or not _mount.is_inside_tree():
		return
	var axis := _mount.global_basis.y.normalized()
	var length := maxf(1.0 + _growth.at.x, 0.5)
	var wide := 1.0 + _growth.at.x * 0.5
	_blade.global_transform = Transform3D(_basis_along(axis).scaled_local(Vector3(wide, length, wide)),
			_mount.global_position + axis * blade_length * length * 0.5)


## The pose of the frame is final only now: what hangs on the blade is put back on it, or it lags a frame behind every swing.
func _on_skeleton_updated() -> void:
	if _blade.visible:
		_lay_blade()
	if _cue.visible and is_instance_valid(_mount):
		_cue.global_position = _mount.global_position


func _follow_skeleton(mount: Node3D) -> void:
	var node := mount.get_parent()
	while node != null and not node is Skeleton3D:
		node = node.get_parent()
	if node == _skeleton:
		return
	if is_instance_valid(_skeleton):
		_skeleton.skeleton_updated.disconnect(_on_skeleton_updated)
	_skeleton = node as Skeleton3D
	if _skeleton != null:
		_skeleton.skeleton_updated.connect(_on_skeleton_updated)


## The hand's sword mount of the commander, where the blade starts; its Y axis runs along the blade.
func _find_mount() -> Node3D:
	if is_instance_valid(_mount) and _mount.is_inside_tree():
		return _mount
	if caster == null or not caster.is_inside_tree():
		return null
	for node in get_tree().get_nodes_in_group(&"weapon_mount"):
		if node is Node3D and caster.is_ancestor_of(node):
			_follow_skeleton(node)
			return node
	return null


# --- Counters ---

## Tells the HUD how many of most steps card has gathered; most 0 takes its steps off. time_share fills a bar, -1 none.
func tell_steps(card: StringName, lit: int, most: int, time_share: float, color: Color) -> void:
	# The steps of another player's card are not this player's to read.
	if SkillActor.is_shown_only(caster):
		return
	var said := [lit, most, snappedf(time_share, 0.05)]
	if _told.get(card, []) == said:
		return
	_told[card] = said
	EventBus.card_steps_changed.emit(card, lit, most, time_share, color)


## A card answered what target was about to do or had up: the same sign for every card, a gold-white mark that breaks
## over its head.
func counter(target: Node3D) -> void:
	if is_instance_valid(target) and target.is_inside_tree():
		counter_at(target.global_position)


## The same sign where the one it answers stood.
func counter_at(point: Vector3) -> void:
	var at := point + Vector3.UP * counter_height
	# The mark stands for a moment, then breaks.
	_sprites.spawn(SkillSprites.KIND_GLYPH, at, Vector3.ZERO, 1.2, 0.2, counter_color)
	bursts.after(0.12, func() -> void:
		_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, 1.1, 0.14, counter_color)
		_scatter(SkillSprites.KIND_FRAGMENT, at, 6, 2.8, 2.2, 0.15, 0.45, counter_color, 1.0, 9.0))
	if _time - _counter_at < COUNTER_GAP:
		return
	_counter_at = _time
	if SkillActor.is_heard(caster):
		EventBus.sfx_requested.emit(&"ward_break", point, -1)


# --- Impacts ---

## One jolt for a blow of that weight: a hit stop and a shake. Blows that land together are felt once.
func impact(weight: Weight) -> void:
	# Another player's blows neither hold nor shake this screen.
	if SkillActor.is_shown_only(caster):
		return
	if _time - float(_felt.at) < impact_gap and weight <= int(_felt.weight):
		return
	_felt = {"at": _time, "weight": weight}
	TimeManager.hit_stop(hit_stops[weight])
	if shakes[weight] > 0.0:
		EventBus.screen_shake_requested.emit(shakes[weight] * maxf(_flicker, 0.4), &"passive_card")


## A shock wave running out over the floor to radius: a white front, the card's colour torn up behind it.
func shock(centre: Vector3, radius: float, color: Color, life := 0.4, extra := false) -> void:
	bursts.throw(&"shock", PassiveShapes.ring(SHOCK_INNER), SHOCK, Transform3D(Basis.IDENTITY, centre + Vector3.UP * 0.07), life,
			radius * 0.25, radius, color, Callable(), extra)
	bursts.set_flicker(_flicker)


## A crescent cut in front of from along way: reach metres, lying at tilt degrees.
func cut(key: StringName, material: Material, from: Vector3, way: Vector3, reach: float, arc_deg: float, tilt_deg: float,
		life := 0.24, extra := false) -> void:
	var pose := Basis.looking_at(way) * Basis(Vector3.BACK, deg_to_rad(tilt_deg))
	bursts.play(key, PassiveShapes.arc(arc_deg, 0.55), material, Transform3D(pose, from), life, reach * 0.85, reach,
			{&"seed": _rng.randf()}, _run_cut, extra)


## The head is through the arc in the first third, then the cut hangs and tears.
func _run_cut(node: MeshInstance3D, share: float) -> void:
	ShaderParams.set_param(node, &"head", share / 0.33 * 1.1)
	ShaderParams.set_param(node, &"progress", clampf((share - 0.4) / 0.6, 0.0, 1.0))


## A flash on each enemy hit, one just after the other.
func _flash_bodies(hit: Array[Node3D], color: Color, height := 1.0, size := 0.8) -> void:
	for i in mini(hit.size(), MAX_HIT_FLASHES):
		if not is_instance_valid(hit[i]):
			continue
		var at := hit[i].global_position + Vector3.UP * height
		bursts.after(flash_step * i, func() -> void: _sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, size, 0.13, color))


## Bits of one kind thrown out all round at, evenly spread with a little of their own.
func _scatter(kind: int, at: Vector3, count: int, speed: float, up: float, size: float, life: float, color: Color, drag := 1.0,
		fall := 8.0) -> void:
	for i in count:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * (float(i) + _rng.randf_range(-0.3, 0.3)) / count)
		_sprites.spawn(kind, at, out * speed * _rng.randf_range(0.7, 1.2) + Vector3.UP * up * _rng.randf_range(0.6, 1.2),
				size * _rng.randf_range(0.7, 1.25), life * _rng.randf_range(0.8, 1.15), color, drag, fall)


## A small flash at point with a few sparks flying along dir, in spark_color (color when left clear).
func hit_flash(point: Vector3, color: Color, dir: Vector3, sparks := 3, size := 0.7, spark_color := Color(0, 0, 0, 0)) -> void:
	var tint := color if spark_color.a <= 0.0 else spark_color
	_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, size, 0.16, color)
	var flat := Vector3(dir.x, 0.0, dir.z).normalized() if not Vector3(dir.x, 0.0, dir.z).is_zero_approx() else Vector3.ZERO
	for i in sparks:
		var spread := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.2, 1.0), _rng.randf_range(-1.0, 1.0)) * 1.5
		_sprites.spawn(SkillSprites.KIND_SPARK, point, flat * _rng.randf_range(4.0, 7.0) + spread, 0.12, 0.2, tint, 4.0, 3.0)


# --- Fourth Edge ---

## Who draws the active skills of these cards' player, null when nobody does.
func skill_effects() -> SkillFxManager:
	if is_instance_valid(skill_fx):
		return skill_fx
	return get_tree().get_first_node_in_group(&"skill_fx") as SkillFxManager if is_inside_tree() else null


## The colours of a slash now, the same as for the active skills: steel, or those of the sword in hand when it has an element.
func slash_palette() -> SkillPalette:
	var skills := skill_effects()
	return skills.slash_palette() if skills != null else STEEL


## The wave struck an enemy at point. Its star and streaks are those of a slashing skill (SkillHitFx); the first one struck is
## felt, with a ring over the floor.
func edge_hit(point: Vector3, first: bool) -> void:
	if not first:
		return
	shock(Vector3(point.x, point.y - 1.0, point.z), 1.8, slash_palette().band, 0.3)
	impact(Weight.MEDIUM)


## The wave leaves the blade at from along dir: a short flash, and sparks swept out to both sides.
func edge_release(from: Vector3, dir: Vector3) -> void:
	var colors := slash_palette()
	var side := dir.cross(Vector3.UP)
	_sprites.spawn(SkillSprites.KIND_BURST, from + dir * 0.8 + Vector3.UP * 0.8, Vector3.ZERO, 1.5, 0.12, colors.rim)
	for i in 8:
		var way := side * (1.0 if i % 2 == 0 else -1.0)
		_sprites.spawn(SkillSprites.KIND_SPARK, from + dir * 0.6 + Vector3.UP * 0.5, dir * _rng.randf_range(4.0, 7.0) + way * _rng.randf_range(2.0, 6.0),
				0.15, 0.25, colors.spark, 4.0)


## A guard broke on target: its pieces fly off behind it.
func guard_shatter(target: Node3D) -> void:
	if not is_instance_valid(target) or caster == null:
		return
	var back := target.global_position - caster.global_position
	back.y = 0.0
	back = back.normalized() if not back.is_zero_approx() else Vector3.FORWARD
	var middle := target.global_position + Vector3.UP * 1.1
	# The crack first, the pieces a moment later, thrown on behind it.
	var colors := slash_palette()
	_sprites.spawn(SkillSprites.KIND_BURST, middle, Vector3.ZERO, 2.0, 0.16, colors.rim)
	bursts.after(0.04, func() -> void:
		for i in 14:
			var spread := Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(0.1, 1.0), _rng.randf_range(-0.7, 0.7))
			_sprites.spawn(SkillSprites.KIND_FRAGMENT, middle + spread * 0.5, (back + spread) * _rng.randf_range(4.0, 8.0),
					_rng.randf_range(0.16, 0.34), 0.6, colors.shard, 1.0, 10.0))
	counter(target)


# --- Aftershock ---

## steps of need blows gathered: cracks open at the feet and stones work loose.
func set_quake_charge(steps: int, need: int) -> void:
	_feet_target = float(steps) / maxi(need, 1)
	props.stones.hold(steps, need)


## The cracks stay where the ground broke. Once the commander has walked off they close, and open anew under its feet.
func _update_feet(delta: float) -> void:
	if caster == null:
		_feet_crack.visible = false
		return
	var here := caster.global_position
	if _feet_share <= 0.01:
		_feet_at = here
		_feet_mat.set_shader_parameter(&"seed", _rng.randf())
	var left := Vector2(here.x - _feet_at.x, here.z - _feet_at.z).length() > feet_crack_leash
	_feet_share = move_toward(_feet_share, 0.0 if left else _feet_target, delta * (9.0 if left else 5.0))
	_feet_crack.visible = _feet_share > 0.01
	if not _feet_crack.visible:
		return
	_feet_crack.global_position = _feet_at + Vector3.UP * 0.04
	_feet_mat.set_shader_parameter(&"reveal", _feet_share)
	# It beats faster the nearer it is to breaking.
	_feet_mat.set_shader_parameter(&"fade", 0.7 + 0.25 * sin(_time * lerpf(5.0, 14.0, _feet_share)) * _flicker)


## Slabs of rock break out ring after ring as the shock runs out under them, each thrown up leaning away from the middle.
func _slab_rings(centre: Vector3, radius: float) -> void:
	var nth := 0
	for ring in SLAB_RINGS:
		var start := _rng.randf() * TAU
		for i: int in ring.count:
			var turn := start + TAU * (float(i) + _rng.randf_range(-0.18, 0.18)) / float(ring.count)
			var out := Vector3(sin(turn), 0.0, cos(turn))
			var pose := Basis(Vector3.UP, turn) * Basis.from_euler(Vector3(_rng.randf_range(0.35, 0.65), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.25, 0.25)))
			var size := float(ring.size) * _rng.randf_range(0.85, 1.15)
			var spot := centre + out * radius * float(ring.out)
			var kind := nth % 3
			nth += 1
			bursts.after(float(ring.wait) + _rng.randf_range(0.0, 0.02), func() -> void:
				bursts.throw(StringName("rock%d" % kind), PassiveShapes.rock(kind), ROCK, Transform3D(pose.scaled_local(Vector3.ONE * size), spot),
						1.0, 1.0, 1.0, Color.WHITE, _raise_rock.bind(out)))


## Punched up out of the ground and tipped outwards with it, a little too far and back; it stands, shudders, then goes down on its side.
func _raise_rock(place: Transform3D, share: float, out: Vector3) -> Array:
	var up := PassivePart.springy(share / 0.17)
	var down := smoothstep(0.62, 1.0, share)
	var shudder := sin(share * 160.0) * 0.035 * smoothstep(0.5, 0.62, share) * (1.0 - down)
	var tip := out.cross(Vector3.UP)
	var pose := Basis(tip, 0.75 * (1.0 - up) - 0.5 * down + shudder) * place.basis
	return [Transform3D(pose, place.origin + out * (0.25 * up - 0.25) + Vector3.UP * (-1.5 * (1.0 - up) - 1.5 * down * down)),
			1.0 - smoothstep(0.12, 0.7, share)]


## Stones hurled up from centre that tumble and fall back.
func _throw_chips(centre: Vector3) -> void:
	for i in CHIPS:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * (float(i) + _rng.randf_range(-0.3, 0.3)) / CHIPS)
		var speed := out * _rng.randf_range(2.5, 5.5) + Vector3.UP * _rng.randf_range(5.0, 8.0)
		bursts.throw(&"rock1", PassiveShapes.rock(1), ROCK, Transform3D(Basis.from_euler(out * 2.0).scaled_local(PassiveStones.LUMP * _rng.randf_range(0.2, 0.36)),
				centre + out * 0.5), 0.85, 1.0, 1.0, Color.WHITE, _fly_chip.bind(speed, _rng.randf_range(7.0, 14.0)))


func _fly_chip(place: Transform3D, share: float, speed: Vector3, spin: float) -> Array:
	var time := share * 0.85
	var at := place.origin + speed * time + Vector3.DOWN * 9.5 * time * time
	return [Transform3D(Basis(speed.cross(Vector3.UP).normalized(), -spin * time) * place.basis, at), 1.0 - share]


## The ground breaks at centre: the loose stones slam into it, the cracks open, a white-hot front runs out and the slabs break out behind
## it ring after ring, dust rolling after them and stones that fall back.
func quake(centre: Vector3, radius: float, hit: Array[Node3D]) -> void:
	props.stones.dive(centre)
	_add_crack(centre, radius)
	_slab_rings(centre, radius)
	shock(centre, radius * 1.05, quake_color, 0.45)
	_sprites.spawn(SkillSprites.KIND_BURST, centre + Vector3.UP * 0.4, Vector3.ZERO, radius * 0.6, 0.16, quake_color)
	impact(Weight.HEAVY)
	_throw_chips(centre)
	bursts.after(0.06, func() -> void:
		_scatter(SkillSprites.KIND_GLOW, centre + Vector3.UP * 0.25, 10, radius * 1.1, 0.8, 1.3, 0.7, quake_dust_color, 2.8, 0.0))
	_flash_bodies(hit, quake_color, 0.2, 1.0)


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


## A perfect swing landed at point: a hard flash, a thin shock ring and gold sparks.
func rhythm_impact(point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, 1.6, 0.16, rhythm_hot_color)
	shock(Vector3(point.x, point.y - 0.95, point.z), 1.7, rhythm_color, 0.3)
	_scatter(SkillSprites.KIND_SPARK, point, 6, 6.0, 2.5, 0.14, 0.24, rhythm_color, 4.0, 4.0)
	impact(Weight.LIGHT)


## A blow is about to land on the commander in time seconds: a gold ring closes on it until then.
func parry_cue(time: float) -> void:
	if float(_parry.left) > 0.0 and float(_parry.left) < time:
		return
	_parry = {"left": time, "time": time, "over": -1.0, "answered": false}


func _update_parry(delta: float) -> void:
	if float(_parry.left) > 0.0:
		_parry.left = float(_parry.left) - delta
		if float(_parry.left) <= 0.0:
			_parry.over = 0.0
	elif float(_parry.over) >= 0.0:
		_parry.over = float(_parry.over) + delta
	var over := float(_parry.over)
	var lasts := parry_open_time if bool(_parry.answered) else cue_fade
	_parry_ring.visible = caster != null and (float(_parry.left) > 0.0 or (over >= 0.0 and over < lasts))
	if not _parry_ring.visible:
		return
	var share := float(_parry.left) / maxf(float(_parry.time), 0.001)
	# It closes slowly, then snaps shut: the last moment is the one to swing in.
	var size := lerpf(0.7, parry_ring_size, pow(maxf(share, 0.0), 0.6))
	var bright := lerpf(1.6, 0.35, share)
	var high := 0.12
	if over >= 0.0:
		var gone := over / lasts
		bright = 1.6 * (1.0 - gone) * (1.0 - gone)
		if bool(_parry.answered):
			# Answered it springs open again, off the floor.
			size = lerpf(0.7, parry_ring_size * 1.25, 1.0 - pow(1.0 - gone, 3.0))
			high = lerpf(0.12, 1.0, sqrt(gone))
			bright *= 1.5
	# Slow at first, it spins up as it closes.
	var turn := 1.5 * share + 2.5 * (1.0 - share) * (1.0 - share)
	_parry_ring.global_transform = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(size, 1.0, size)), caster.global_position + Vector3.UP * high)
	ShaderParams.set_param(_parry_ring, &"brightness", bright)
	ShaderParams.set_param(_parry_ring, &"game_time", _time)


## The commander turned a blow back: a burst of sparks where the blades met, felt as the last blow of a combo is (parry.tres), then a gold cut crosses the attacker, a second one against it a moment later.
func riposte(from: Vector3, at: Vector3, way: Vector3) -> void:
	_parry.left = 0.0
	_parry.over = 0.0
	_parry.answered = true
	var gap := Vector2(at.x - from.x, at.z - from.z).length()
	var guard := from + way * clampf(gap * 0.5, 0.5, 1.0) + Vector3.UP * 1.1
	bursts.play(&"parry_spark", _spark_quad(), PARRY_SPARK, Transform3D(Basis.IDENTITY, guard), parry_spark_life,
			parry_spark_size, parry_spark_size * 1.15, {&"seed": _rng.randf(), &"flicker": _flicker})
	if not SkillActor.is_shown_only(caster):
		_parry_feel.play(&"parry", true, Vector3.INF, 1.0, way)
	# A few that fall to the floor, already on their way in the frame the hit stop holds.
	for i in 10:
		var out := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.1, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()
		_sprites.spawn(SkillSprites.KIND_SPARK, guard + out * _rng.randf_range(0.3, 0.9), out * _rng.randf_range(4.0, 8.0), 0.13,
				_rng.randf_range(0.35, 0.6), rhythm_color, 2.0, 12.0)
	var middle := at + Vector3.UP * 1.05
	var reach := 2.3
	# The two cuts come out of the flash one after the other, so each is seen to run.
	bursts.after(0.03, func() -> void: cut(&"parry_cut", PARRY_CUT, middle - way * reach * 0.75, way, reach, 150.0, 24.0, 0.36))
	bursts.after(0.13, func() -> void: cut(&"parry_cut", PARRY_CUT, middle - way * reach * 0.7, way, reach * 0.95, 140.0, 152.0, 0.36, true))


func _spark_quad() -> QuadMesh:
	if _spark_mesh == null:
		_spark_mesh = QuadMesh.new()
		# The shader turns it to the camera, so its box is as deep as it is wide.
		_spark_mesh.custom_aabb = AABB(-Vector3.ONE * 0.5, Vector3.ONE)
	return _spark_mesh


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
		# It falls shut like a hammer, bounces off the beat and throbs while it can still be taken.
		var closed := clampf((_time - start) / maxf(beat - start, 0.001), 0.0, 1.0)
		radius = lerpf(0.9, 0.25, closed * closed)
		if _time >= beat:
			var since := _time - beat
			flash = 1.0 - clampf(since / 0.1, 0.0, 1.0)
			radius += 0.16 * exp(-since * 9.0) * absf(sin(since * 24.0))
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

## A cold layer landed on target: a blue light where the blade cut, and a crystal more turns round it.
func frost_layer(target: Node3D, layers: int) -> void:
	if not is_instance_valid(target):
		return
	_sprites.spawn(SkillSprites.KIND_GLOW, target.global_position + Vector3.UP * 1.1, Vector3.ZERO, 0.7, 0.2, frost_color)
	props.shards.chill(target, layers)


## target froze for seconds: its crystals drive home, and frost bursts off the body as they do.
func frost_freeze(target: Node3D, seconds: float) -> void:
	if not is_instance_valid(target):
		return
	props.shards.freeze(target, seconds)
	var foot := target.global_position
	bursts.after(PassiveShards.SLAM_TIME, func() -> void:
		_sprites.spawn(SkillSprites.KIND_BURST, foot + Vector3.UP, Vector3.ZERO, 1.7, 0.18, frost_color)
		shock(foot, 1.5, frost_color, 0.35, true)
		_scatter(SkillSprites.KIND_FRAGMENT, foot + Vector3.UP, 7, 2.8, 2.2, 0.18, 0.5, frost_color, 1.0, 7.0))


## target's layers ran out (or the card left): its crystals melt into small blue lights.
func frost_clear(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	for point in props.shards.thaw(target):
		_sprites.spawn(SkillSprites.KIND_SPARK, point, Vector3.UP * 0.8, 0.1, 0.4, frost_color, 1.0)


## A shard leaves the commander's side for enemy, which stops dead in the middle of its lunge as it strikes; rime runs out from under it.
func frost_guard(enemy: Node3D, seconds: float) -> void:
	props.shards.throw_at(enemy)
	var middle := enemy.global_position + Vector3.UP * 1.0
	impact(Weight.MEDIUM)
	bursts.after(PassiveShards.DRAW_TIME + PassiveShards.FLY_TIME, func() -> void:
		frost_freeze(enemy, seconds)
		_sprites.spawn(SkillSprites.KIND_BURST, middle, Vector3.ZERO, 2.2, 0.16, frost_color)
		shock(middle - Vector3.UP, 2.2, frost_color, 0.45))


# --- Corpse Blast ---

## The dead enemy at centre is about to burn: over time seconds light is drawn into it from all round, faster and faster, and a bud
## of fire rises out of it, turning, that swells and then holds its breath.
func corpse_gather(centre: Vector3, time: float) -> void:
	var middle := centre + Vector3.UP * 0.7
	bursts.throw(&"petal", PassiveShapes.petals(), PETAL, Transform3D(Basis.IDENTITY, centre), time, 1.0, 1.0, Color.WHITE, _swell_bud)
	_sprites.spawn(SkillSprites.KIND_GLOW, middle, Vector3.ZERO, 0.9, time, corpse_color)
	for i in 8:
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, middle, null, 1.5, TAU * float(i) / 8.0, 5.0, -1.5, -12.0, 0.0, 0.0, 0.16, time,
				corpse_hot_color, 0.05)
	bursts.after(time * 0.7, func() -> void: _sprites.spawn(SkillSprites.KIND_BURST, middle, Vector3.ZERO, 0.7, time * 0.3, corpse_hot_color))


func _swell_bud(place: Transform3D, share: float) -> Array:
	var size := bud_size * (PassivePart.springy(share / 0.65) - 0.3 * smoothstep(0.72, 1.0, share))
	var wide := 1.0 + 0.12 * sin(share * 40.0) * smoothstep(0.5, 1.0, share)
	return [Transform3D(Basis(Vector3.UP, 7.0 * (1.0 - share) * (1.0 - share)).scaled_local(Vector3(wide, 1.0 / wide, wide) * maxf(size, 0.02)),
			place.origin + Vector3.UP * lerpf(-0.2, 0.3, sqrt(share))), 0.0, 0.002]


## The bud opens at centre into a flower of fox fire as wide as the blast, a ring of light under it; embers rise when it has burned.
func corpse_blast(centre: Vector3, radius: float, hit: Array[Node3D]) -> void:
	bursts.throw(&"petal", PassiveShapes.petals(), PETAL,
			Transform3D(Basis.IDENTITY, centre + Vector3.UP * 0.2), 0.62, bud_size * 0.7, radius * 0.95)
	shock(centre, radius, corpse_color, 0.38)
	_sprites.spawn(SkillSprites.KIND_BURST, centre + Vector3.UP * 0.6, Vector3.ZERO, radius * 0.55, 0.14, corpse_hot_color)
	impact(Weight.LIGHT)
	bursts.after(0.18, func() -> void:
		_scatter(SkillSprites.KIND_SPARK, centre + Vector3.UP * 0.5, 9, 1.3, 2.4, 0.13, 0.7, corpse_hot_color, 1.0, -0.6))
	_flash_bodies(hit, corpse_hot_color)


# --- Spirit Fox ---

## A ghost fox bit at point, running along way: its jaws shut, two cuts that meet, and it is gone through in a burst of embers.
func fox_bite(point: Vector3, way: Vector3) -> void:
	cut(&"fox_cut", FOX_CUT, point - way * 0.9 + Vector3.UP * 0.25, way, 1.6, 130.0, 55.0, 0.24)
	cut(&"fox_cut", FOX_CUT, point - way * 0.9 - Vector3.UP * 0.1, way, 1.6, 130.0, 125.0, 0.24)
	_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, 1.5, 0.15, streak_color)
	shock(point - Vector3.UP * 0.95, 1.6, streak_color, 0.32)
	impact(Weight.LIGHT)
	for i in 8:
		var spread := Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(0.0, 0.9), _rng.randf_range(-0.7, 0.7))
		_sprites.spawn(SkillSprites.KIND_SPARK, point, (way + spread) * _rng.randf_range(3.5, 7.0), 0.16, 0.35, streak_color, 3.0, 3.0)


# --- Soul Harvest ---

## A soul leaves the body at point and winds its way to the commander, where it joins the others.
func soul_fly(point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, 1.7, 0.2, soul_core_color)
	_sprites.spawn(SkillSprites.KIND_RING, point, Vector3.ZERO, 1.6, 0.3, soul_color)
	props.souls.come(point)


## Every soul leaves the commander at from at once: a wave of soul light over the floor, a second one behind it, and wisps
## that wind up round it.
func soul_release(from: Vector3) -> void:
	var middle := from + Vector3.UP * 1.1
	_sprites.spawn(SkillSprites.KIND_BURST, middle, Vector3.ZERO, 2.6, 0.2, soul_core_color)
	shock(from, 3.4, soul_color, 0.45)
	bursts.after(0.08, func() -> void: shock(from, 2.3, soul_core_color, 0.4, true))
	for i in 10:
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, Vector3.ZERO, caster, 1.0, TAU * float(i) / 10.0, 7.0, 0.9, 0.0, 0.2, 3.0, 0.17, 0.6,
				soul_color)
	impact(Weight.MEDIUM)


## A soul sent out struck at point: a wave where it hit, and it goes up in wisps.
func soul_hit(point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, 2.2, 0.2, soul_core_color)
	shock(Vector3(point.x, point.y - 0.95, point.z), 2.0, soul_color, 0.38)
	_scatter(SkillSprites.KIND_GLOW, point, 8, 2.2, 3.0, 0.6, 0.6, soul_color, 2.0, -1.0)
	_scatter(SkillSprites.KIND_SPARK, point, 8, 5.0, 3.0, 0.15, 0.4, soul_core_color, 3.0, 2.0)
	impact(Weight.LIGHT)


# --- Spell Echo ---

## A skill was cast with Spell Echo held: violet light gathers behind the commander as the blades come back.
func spell_charged() -> void:
	blade_pulse(spell_color, 1.0, 0.1, 0.15)
	if caster == null:
		return
	var at := caster.global_position + Vector3.UP * 1.5
	for i in 6:
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, at, null, 1.1, TAU * float(i) / 6.0, 8.0, -3.5, 0.0, 0.0, -1.0,
				0.12, 0.28, spell_color, 0.05)


## A magic sword leaves its place at from along dir: a ring opens where it hung and violet light is blown back.
func spell_launch(from: Vector3, dir: Vector3, size: int) -> void:
	_sprites.spawn(SkillSprites.KIND_RING, from, Vector3.ZERO, 1.0 + 0.4 * size, 0.22, spell_color)
	_sprites.spawn(SkillSprites.KIND_BURST, from, Vector3.ZERO, 0.8 + 0.3 * size, 0.12, spell_color)
	for i in 5 + 2 * size:
		var spread := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.6, 1.0), _rng.randf_range(-1.0, 1.0)) * 1.8
		_sprites.spawn(SkillSprites.KIND_SPARK, from, spread - dir * _rng.randf_range(1.5, 3.5), 0.13, 0.3, spell_color, 3.0)


## A magic sword hit at point flying along dir; size 0 to 2, the big one is felt.
func spell_hit(point: Vector3, dir: Vector3, size: int) -> void:
	hit_flash(point, spell_color, dir, 4 + 2 * size, 0.9 + 0.45 * size, spell_deep_color)
	if size >= 2:
		shock(Vector3(point.x, point.y - 0.95, point.z), 2.0, spell_color, 0.35)
	impact(Weight.MEDIUM if size >= 2 else Weight.LIGHT)


## The cast of target breaks: rings of its circle fly apart like glass.
func cast_shatter(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	var at := target.global_position
	shock(at, 1.7, spell_color, 0.4)
	_sprites.spawn(SkillSprites.KIND_GLYPH, at + Vector3.UP * 1.2, Vector3.ZERO, 1.8, 0.25, spell_color)
	_scatter(SkillSprites.KIND_FRAGMENT, at + Vector3.UP * 0.6, 10, 3.6, 3.0, 0.22, 0.55, spell_color, 1.0, 9.0)


# --- Spirit Charge ---

## A sword hit at point drove the nth ghost sword in: a flash that is stronger with each, and a light flies from the hit
## back to the hilt, which flashes.
func spirit_step(point: Vector3, nth: int) -> void:
	bursts.after(PassiveStuckSwords.DIVE_TIME, func() -> void:
		_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, 0.9 + 0.3 * nth, 0.15, charge_color)
		_sprites.spawn(SkillSprites.KIND_RING, point, Vector3.ZERO, 0.9 + 0.4 * nth, 0.25, charge_color)
		_scatter(SkillSprites.KIND_SPARK, point, 3 + nth, 4.0, 2.5, 0.13, 0.25, charge_color, 3.0, 5.0))
	if _mount == null:
		_mount = _find_mount()
	var to := (_mount.global_position if _mount != null else point) - point
	_sprites.spawn(SkillSprites.KIND_SPARK, point, to / 0.2, 0.11, 0.2, charge_color)
	if _mount != null:
		_sprites.spawn(SkillSprites.KIND_BURST, _mount.global_position, Vector3.ZERO, 0.35, 0.12, charge_color)


## count ghost swords burst in an enemy whose middle is at point, seen along way: they whirl round it as light gathers, and stab
## home time seconds later, each with a cut of light across the body, over waves that run out on the floor.
func spirit_burst(point: Vector3, count: int, time: float, way: Vector3) -> void:
	for i in count * 2:
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, point, null, 1.3, TAU * float(i) / float(count * 2), 7.0, -1.3 / time, 0.0, 0.0, 0.0,
				0.14, time, charge_color, 0.05)
	bursts.after(time * 0.88, func() -> void:
		var foot := point - Vector3.UP * 0.95
		_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, 1.4 + 0.8 * count, 0.2, charge_color)
		shock(foot, 1.3 + 0.8 * count, charge_color, 0.42)
		for i in count:
			cut(&"spirit_cut", SPIRIT_CUT, point - way * 1.4, way, 2.4, 150.0, 25.0 + 60.0 * i, 0.3, i > 0)
		_scatter(SkillSprites.KIND_FRAGMENT, point, 4 * count, 5.0, 3.6, 0.24, 0.55, charge_color, 1.0, 8.0)
		_scatter(SkillSprites.KIND_SPARK, point, 4 * count, 3.0, 6.0, 0.17, 0.5, charge_color, 1.5, 6.0)
		bursts.after(0.08, func() -> void: shock(foot, 0.8 + 0.6 * count, charge_color, 0.4, true))
		impact(Weight.MEDIUM if count >= 3 else Weight.LIGHT))


# --- Elemental Resonance ---

## The two orbs race together (PassiveProps); as they meet, a wave of each colour runs out, one behind the other, and light climbs the
## commander.
func resonance_start(centre: Vector3) -> void:
	var meet := props.orbs.join_time
	bursts.after(meet, func() -> void:
		var at := caster.global_position if is_instance_valid(caster) else centre
		shock(at, 3.0, resonance_physical_color, 0.45)
		_sprites.spawn(SkillSprites.KIND_BURST, at + Vector3.UP * 1.3, Vector3.ZERO, 2.6, 0.2, resonance_core_color)
		impact(Weight.MEDIUM)
		for i in 8:
			_sprites.spawn_spiral(SkillSprites.KIND_SPARK, Vector3.ZERO, caster, 0.75, TAU * float(i) / 8.0, 6.0, -0.2, 0.0, 0.1, 3.2, 0.13, 0.65,
					resonance_physical_color if i % 2 == 0 else resonance_magic_color))
	bursts.after(meet + 0.08, func() -> void:
		shock(caster.global_position if is_instance_valid(caster) else centre, 2.4, resonance_magic_color, 0.45))


## A swing of the resonance bursts at centre: the steel wave, the arcane one after it. The swing itself stays the main thing: no jolt.
func resonance_burst(centre: Vector3, radius: float, hit: Array[Node3D]) -> void:
	props.orbs.jolt()
	var middle := centre + Vector3.UP * 1.1
	_sprites.spawn(SkillSprites.KIND_BURST, middle, Vector3.ZERO, radius * 0.45, 0.16, resonance_core_color)
	shock(centre, radius, resonance_physical_color, 0.32)
	bursts.after(0.05, func() -> void: shock(centre, radius * 0.8, resonance_magic_color, 0.34, true))
	_scatter(SkillSprites.KIND_SPARK, middle, 6, 7.0, 1.2, 0.15, 0.22, resonance_magic_color, 5.0, 0.0)
	_flash_bodies(hit, resonance_magic_color)


## An enemy caught in a burst bursts in its turn at centre: one arcane wave and a glint, less than the swing's own.
func resonance_echo(centre: Vector3, radius: float) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, centre + Vector3.UP * 1.1, Vector3.ZERO, radius * 0.35, 0.16, resonance_magic_color)
	shock(centre, radius, resonance_magic_color, 0.34, true)


## A skill cast with Elemental Resonance held: a short line of that skill's damage type runs the blade.
func resonance_cast(magic: bool) -> void:
	blade_pulse(resonance_magic_color if magic else resonance_physical_color, 0.8, 0.08, 0.12)


## Takes away what is playing on the field and what is still to come, at once; the lasting looks of the cards stay.
func clear_effects() -> void:
	_sprites.clear()
	bursts.clear()
	_parry_feel.hush()
	for crack in _cracks:
		(crack.mesh as Node).queue_free()
	_cracks.clear()


# --- Shared ---

func _process(delta: float) -> void:
	_time += delta
	_update_blade(delta)
	_update_cue()
	_update_cracks(delta)
	_update_feet(delta)
	_update_parry(delta)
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


## A basis whose Y axis is axis.
static func _basis_along(axis: Vector3) -> Basis:
	var side := axis.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = axis.cross(Vector3.RIGHT)
	side = side.normalized()
	return Basis(side, axis, side.cross(axis).normalized())
