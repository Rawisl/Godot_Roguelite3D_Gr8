class_name BloodPactFx
extends Node3D
## The seal and spikes of Blood Pact, drawn from a live BloodPactSkill so the picture can never drift from the
## logic. When something was paid a gold light clings to the body and wavy threads of it run down into the ground.
## A seal on the ground closes from the burst radius to the feet over the wind-up, slowly at first and then fast,
## following the caster, with runes turning both ways, threads running to its middle and the ground cracking. At
## the burst (the skill's burst signal) crystal spikes break out from the middle outwards, each at its own moment,
## big and small, the last ring ending exactly on the radius. The higher the multiplier the taller and sharper
## they stand, the brighter their core, the more veins run inside, and past half of it small side crystals split
## from their feet. A core flash and one wave that stops on the radius go with it, and it is the only beat that
## shakes the camera, flashes light and stops the game for a moment. Then every spike cracks from the middle out
## and breaks into pieces that fly and fall, and gold dust drifts up. Time is game time, so it holds on Pause;
## flicker 0 (Reduce flashing) lowers the light of the core. A skill cut before the burst takes the seal and
## threads away at once. Frees itself once the spikes and sprites are gone.

const SKILL_ID := &"blood_pact"
## Spikes in the three rings, from the inside out. Together they are the 24 of the picture.
const RING_COUNTS: Array[int] = [4, 8, 12]
## The ground wave sprite runs out to this share of its size.
const WAVE_EDGE := 0.95
## The share of the top strength past which the side crystals show, and how many a spike gets.
const BRANCH_FROM := 0.45
const BRANCHES := 2

@export var spike_material: ShaderMaterial = preload("res://art/materials/skill_blood_pact.tres")
@export var seal_material: ShaderMaterial = preload("res://art/materials/skill_blood_pact_seal.tres")
@export_group("Seal")
## Metres the seal's quad reaches past the radius, its lift off the ground and the metres it closes to.
@export var seal_margin := 0.4
@export var seal_lift := 0.05
@export var seal_end_radius := 0.4
## The seal closes as the wind-up's progress to this power: above 1 it is slow at first and fast at the end.
@export var seal_ease := 2.5
## Seconds the seal takes to appear, and to go out after the burst.
@export var seal_in_time := 0.16
@export var seal_out_time := 0.12
@export_group("Spikes")
## A spike's width across its base and its height in metres, before the multiplier and the ring.
@export var spike_width := 0.8
@export var spike_height := 2.0
## Share of its height each ring reaches (inner to outer) and the opacity of each ring; the inner rings are
## lower and clearer so the commander in the middle stays in view.
@export var ring_heights: Array[float] = [0.55, 0.8, 1.0]
@export var ring_alphas: Array[float] = [0.7, 0.9, 1.0]
## How much taller the spikes stand at the top multiplier (0.6 is 60% taller).
@export var height_gain := 0.6
## Seconds between one ring's spikes coming up and the next ring's.
@export var ring_gap := 0.07
## Seconds a spike takes to come up, to stand whole and to crack and crumble.
@export var rise_time := 0.1
## Most seconds a spike comes after the others of its ring.
@export var start_jitter := 0.045
@export var hold_time := 0.12
@export var crumble_time := 0.5
## Degrees a spike leans from the upright, at most.
@export var lean_degrees := 8.0
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## Strands from the body to the ground: how many, how long they run (seconds), seconds between two sparks
## of a strand, the height they start at, where they end (metres from the feet), spark size and life.
@export var strand_count := 8
@export var strand_time := 0.36
@export var strand_gap := 0.03
@export var strand_height := 1.1
@export var strand_reach := 2.4
@export var strand_size := 0.1
@export var strand_life := 0.2
## The burst: height of the core flash and its size in metres and seconds, and the seconds the wave takes.
@export var burst_height := 0.9
@export var core_size := 3.0
@export var core_life := 0.3
@export var wave_life := 0.38
## The dust of a spike as it crumbles: size, seconds and how hard it is thrown up.
@export var dust_size := 0.16
@export var dust_life := 0.6
@export var dust_kick := 1.2

var _skill: BloodPactSkill
var _feel: SkillFeelFx
var _tier := 0
var _radius := 5.0
var _top_mult := 1.6
var _time := 0.0
var _strand_left := 0.0
var _strand_clock := 0.0
var _sprites: SkillSprites
var _seal: MeshInstance3D
var _mm: MultiMesh
var _node: MultiMeshInstance3D
## The colours the sprites take from the material.
var _rim := Color.WHITE
var _plum := Color.WHITE
var _core := Color.WHITE
## The burst: whether it happened, game seconds since it did, where, and the strength of the multiplier (0 to 1).
var _burst_done := false
var _burst_time := 0.0
var _burst_point := Vector3.ZERO
var _power := 0.0
## Per spike: {pos, yaw, axis, lean, ring, seed, start, dusted}.
var _spikes: Array[Dictionary] = []
var _ended := false
var _branch_mm: MultiMesh
var _full_said := false
var _break_said := false
var _rng := RandomNumberGenerator.new()


## A five-sided spike one unit high whose base circle has a radius of half a unit, standing on the origin. Its
## facets do not share vertices so they shade flat; UV maps each facet as a triangle (u across, v up).
static func spike_mesh() -> ArrayMesh:
	var sides := 5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apex := Vector3(0.0, 1.0, 0.0)
	for i in sides:
		var a := Vector3(cos(TAU * float(i) / sides) * 0.5, 0.0, sin(TAU * float(i) / sides) * 0.5)
		var b := Vector3(cos(TAU * float(i + 1) / sides) * 0.5, 0.0, sin(TAU * float(i + 1) / sides) * 0.5)
		_add_vertex(tool, a, Vector2(0.0, 0.0))
		_add_vertex(tool, apex, Vector2(0.5, 1.0))
		_add_vertex(tool, b, Vector2(1.0, 0.0))
	tool.generate_normals()
	return tool.commit()


static func _add_vertex(tool: SurfaceTool, at: Vector3, uv: Vector2) -> void:
	tool.set_uv(uv)
	tool.add_vertex(at)


## Where the spikes of ring ring (0 to 2) stand, measured from the middle: the last ring's spikes end on radius.
static func ring_radius(ring: int, radius: float, spike_half_width: float) -> float:
	var last := radius - spike_half_width
	return last * [0.28, 0.62, 1.0][clampi(ring, 0, 2)]


## skill is the live BloodPactSkill; feel plays the main beat; radius is the burst radius; flicker is 1, or 0
## to lower the core's light.
func setup(skill: BloodPactSkill, feel: SkillFeelFx, tier: int, radius: float, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_radius = radius
	_top_mult = maxf(skill.value(&"low_hp_mult"), 1.001)
	_rng.randomize()
	spike_material = spike_material.duplicate() as ShaderMaterial
	seal_material = seal_material.duplicate() as ShaderMaterial
	_rim = spike_material.get_shader_parameter(&"rim_color")
	_plum = spike_material.get_shader_parameter(&"body_color")
	_core = spike_material.get_shader_parameter(&"core_color")
	spike_material.set_shader_parameter(&"flicker", flicker)
	seal_material.set_shader_parameter(&"flicker", flicker)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_spikes()
	_build_branches()
	_build_seal()
	_strand_left = strand_time if skill.paid_amount() > 0 else 0.0
	skill.burst.connect(_on_burst)
	InstantCastRing.play(_sprites, skill.caster.global_position, cast_ring_size, cast_ring_life, _rim)
	if skill.paid_amount() > 0:
		var body := skill.caster.global_position
		for i in 3:
			_sprites.spawn(SkillSprites.KIND_GLOW, body + Vector3.UP * (0.4 + 0.45 * float(i)), Vector3.ZERO, 1.3, strand_time, _rim)
	_update_seal()


## The side crystals at the feet of the big spikes: the same mesh and material, one set of BRANCHES a spike.
func _build_branches() -> void:
	_branch_mm = MultiMesh.new()
	_branch_mm.transform_format = MultiMesh.TRANSFORM_3D
	_branch_mm.use_colors = true
	_branch_mm.use_custom_data = true
	_branch_mm.mesh = _mm.mesh
	_branch_mm.instance_count = _spike_total() * BRANCHES
	_branch_mm.visible_instance_count = 0
	_branch_mm.custom_aabb = _mm.custom_aabb
	var node := MultiMeshInstance3D.new()
	node.name = "Branches"
	node.multimesh = _branch_mm
	node.material_override = spike_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	node.global_transform = Transform3D.IDENTITY


func _build_spikes() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = spike_mesh()
	_mm.instance_count = _spike_total()
	_mm.visible_instance_count = 0
	_mm.custom_aabb = AABB(Vector3(-300.0, -60.0, -300.0), Vector3(600.0, 120.0, 600.0))
	_node = MultiMeshInstance3D.new()
	_node.name = "Spikes"
	_node.multimesh = _mm
	_node.material_override = spike_material
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.top_level = true
	add_child(_node)
	_node.global_transform = Transform3D.IDENTITY


static func _spike_total() -> int:
	var total := 0
	for count in RING_COUNTS:
		total += count
	return total


## The seal: a flat quad two units wide, scaled to the radius and placed under the caster each frame.
func _build_seal() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.orientation = PlaneMesh.FACE_Y
	_seal = MeshInstance3D.new()
	_seal.name = "Seal"
	_seal.mesh = quad
	_seal.material_override = seal_material
	_seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seal.top_level = true
	add_child(_seal)


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if _ended:
		_free_when_quiet()
		return
	if not _burst_done:
		if not _skill_alive():
			_cut()
			return
		_update_seal()
		_shed_strands(delta)
		return
	_burst_time += delta
	spike_material.set_shader_parameter(&"game_time", _time)
	_update_spikes()
	_update_seal()
	if _burst_time >= seal_out_time:
		_seal.visible = false
	if _spikes_gone():
		_ended = true
		_free_when_quiet()


func _skill_alive() -> bool:
	return _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion()


func _free_when_quiet() -> void:
	if not _sprites.busy():
		queue_free()


## The skill went before its burst: the seal and the strands go with it.
func _cut() -> void:
	_ended = true
	_seal.visible = false
	_mm.visible_instance_count = 0
	_free_when_quiet()


## The seal's ring is on the radius at the start and on seal_end_radius at the burst, slow then fast.
func _update_seal() -> void:
	var centre := _burst_point
	if not _burst_done:
		centre = _skill.caster.global_position
	var progress := 1.0
	if not _burst_done:
		progress = clampf(_skill.elapsed / BloodPactSkill.BURST_DELAY, 0.0, 1.0)
	var ring := lerpf(_radius, seal_end_radius, pow(progress, seal_ease))
	var half := _radius + seal_margin
	_seal.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(half, 1.0, half)),
			Vector3(centre.x, centre.y + seal_lift, centre.z))
	var fade := clampf(_time / maxf(seal_in_time, 0.001), 0.0, 1.0)
	if _burst_done:
		fade *= 1.0 - clampf(_burst_time / maxf(seal_out_time, 0.001), 0.0, 1.0)
	ShaderParams.set_param(_seal, &"edge", ring / half)
	ShaderParams.set_param(_seal, &"closing", progress)
	ShaderParams.set_param(_seal, &"fade", fade)
	ShaderParams.set_param(_seal, &"game_time", _time)


## Thin gold strands: every strand_gap seconds a spark leaves the body of each strand for the ground, so the
## sparks in a row draw a line from the body into the seal.
func _shed_strands(delta: float) -> void:
	if _strand_left <= 0.0:
		return
	_strand_left -= delta
	_strand_clock -= delta
	if _strand_clock > 0.0:
		return
	_strand_clock = strand_gap
	var origin := _skill.caster.global_position
	for i in strand_count:
		var angle := TAU * (float(i) + 0.5) / float(strand_count) + _time * 0.8
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var from := origin + Vector3.UP * strand_height + out * 0.18
		var to := origin + out * minf(strand_reach, _radius) * 0.55 + Vector3.UP * seal_lift
		# The wobble to the side makes the thread waver like something poured.
		var side := Vector3(-out.z, 0.0, out.x) * sin(_time * 17.0 + float(i) * 2.0) * 0.8
		_sprites.spawn(SkillSprites.KIND_SPARK, from, (to - from) / strand_life + side + Vector3.UP * 2.0, strand_size,
				strand_life, _rim, 0.0, 4.0 / strand_life)


## The burst: the spikes stand up ring by ring, a core flash and a wave out to the radius, and the main beat.
func _on_burst(point: Vector3, radius: float, multiplier: float) -> void:
	_burst_done = true
	_burst_time = 0.0
	_burst_point = point
	_radius = radius
	_power = clampf((multiplier - 1.0) / (_top_mult - 1.0), 0.0, 1.0)
	_lay_out_spikes(point)
	_mm.visible_instance_count = _spike_total()
	_full_said = false
	_break_said = false
	spike_material.set_shader_parameter(&"game_time", _time)
	_update_spikes()
	var at := point + Vector3.UP * burst_height
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, core_size, core_life, _core)
	# The wave stops on the radius: the ring sprite runs out to WAVE_EDGE of the quad's half width.
	_sprites.spawn(SkillSprites.KIND_RING, Vector3(point.x, point.y + seal_lift, point.z), Vector3.ZERO,
			radius * 2.0 / WAVE_EDGE, wave_life, _rim)
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, at, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## Where each spike stands: three rings round the point, the last one ending on the radius.
func _lay_out_spikes(point: Vector3) -> void:
	_spikes.clear()
	var half_width := spike_width * 0.5
	for ring in RING_COUNTS.size():
		var count := RING_COUNTS[ring]
		var distance := ring_radius(ring, _radius, half_width)
		var turn := _rng.randf() * TAU
		for i in count:
			var angle := turn + TAU * float(i) / float(count)
			var lean_axis := Vector3(-sin(angle), 0.0, cos(angle))
			_spikes.append({"pos": point + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance),
					"yaw": _rng.randf() * TAU, "axis": lean_axis, "lean": deg_to_rad(_rng.randf_range(0.0, lean_degrees)), "ring": ring, "seed": _rng.randf(),
					"start": ring_gap * float(ring) + (_rng.randf() * start_jitter if ring > 0 else 0.0), "dusted": false,
					"size": _rng.randf_range(1.0, 1.18) if i % 2 == 0 else _rng.randf_range(0.68, 0.88)})


## Writes every spike for the time since the burst: it rises, stands, then cracks and crumbles.
func _update_spikes() -> void:
	var reach := height_gain * _power
	var branches := 0
	for i in _spikes.size():
		var spike := _spikes[i]
		var age := _burst_time - float(spike.start)
		var grow := clampf(age / maxf(rise_time, 0.001), 0.0, 1.0)
		grow = 1.0 - (1.0 - grow) * (1.0 - grow)
		var crumble := clampf((age - rise_time - hold_time) / maxf(crumble_time, 0.001), 0.0, 1.0)
		if crumble > 0.0 and not spike.dusted:
			spike.dusted = true
			_dust(spike)
		var ring := int(spike.ring)
		var height := spike_height * ring_heights[ring] * float(spike.size) * (1.0 + reach) * grow * (1.0 - 0.35 * crumble)
		var width := spike_width * float(spike.size) * (1.0 - 0.2 * _power) * (1.0 - 0.2 * crumble)
		if age < 0.0 or crumble >= 1.0:
			height = 0.0
		var basis := Basis(spike.axis as Vector3, float(spike.lean)) * Basis(Vector3.UP, float(spike.yaw))
		basis = basis.scaled_local(Vector3(width, height, width))
		_mm.set_instance_transform(i, Transform3D(basis, spike.pos))
		_mm.set_instance_color(i, Color(1.0, 1.0, 1.0, ring_alphas[ring]))
		_mm.set_instance_custom_data(i, Color(crumble, float(spike.seed), _power, 0.0))
		if _power < BRANCH_FROM or float(spike.size) < 1.0 or height <= 0.0:
			continue
		for side in BRANCHES:
			var turn := float(spike.yaw) + PI * float(side) + 0.6
			var out := Vector3(cos(turn), 0.0, sin(turn))
			var branch := Basis(Vector3(-out.z, 0.0, out.x).normalized(), -0.65)
			branch = branch.scaled_local(Vector3(width * 0.45, height * 0.34 * _power, width * 0.45))
			_branch_mm.set_instance_transform(branches, Transform3D(branch, (spike.pos as Vector3) + out * width * 0.3))
			_branch_mm.set_instance_color(branches, Color(1.0, 1.0, 1.0, ring_alphas[ring]))
			_branch_mm.set_instance_custom_data(branches, Color(crumble, fmod(float(spike.seed) + 0.37, 1.0), _power, 0.0))
			branches += 1
	_branch_mm.visible_instance_count = branches
	if not _full_said and _burst_time >= ring_gap * float(RING_COUNTS.size() - 1) + rise_time:
		_full_said = true
		EventBus.skill_moment.emit(SKILL_ID, &"full", _burst_point)
	if not _break_said and _burst_time >= rise_time + hold_time:
		_break_said = true
		EventBus.skill_moment.emit(SKILL_ID, &"shatter", _burst_point)


## What a spike breaks into: pieces thrown from along it that fall, and a little gold dust drifting up.
func _dust(spike: Dictionary) -> void:
	var tall := spike_height * ring_heights[int(spike.ring)] * float(spike.size)
	for i in 3:
		var from: Vector3 = (spike.pos as Vector3) + Vector3.UP * tall * _rng.randf_range(0.2, 0.9)
		var kick := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.4, 1.6), _rng.randf_range(-1.0, 1.0)) * dust_kick * 1.6
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, from, kick, dust_size * _rng.randf_range(0.8, 1.5),
				dust_life * _rng.randf_range(0.7, 1.0), _plum if _rng.randf() < 0.5 else _rim, 1.0, 7.0)
	_sprites.spawn(SkillSprites.KIND_SPARK, (spike.pos as Vector3) + Vector3.UP * tall * 0.3, Vector3.UP * 0.8,
			dust_size, dust_life, _rim, 1.0)


func _spikes_gone() -> bool:
	var total := rise_time + hold_time + crumble_time + ring_gap * float(RING_COUNTS.size() - 1)
	return _burst_time >= total
