class_name SpiritTalismanFx
extends Node3D
## The talismans of Spirit Talisman, drawn from a live SpiritTalismanSkill so the picture can never drift from
## the logic: a fan of paper talismans hangs behind the commander at shoulder height, dimmer than a blast and
## swaying, leaning back as the commander runs; each talisman the skill sends leaves its slot and flies as the
## skill flies it, a thin trail behind. A blast (the skill's blast signal) flashes a rune and a small round
## burst and throws a few paper embers; only the last blast of the cast shakes the camera, flashes light and
## stops the game for a moment. The cast opens a thin ring under the feet. Talismans still in the fan when
## the skill ends burn into embers. Time is game time, so it holds on Pause; flicker 0 (Reduce flashing)
## keeps the runes still. Frees itself once the skill is gone and its sprites have faded.

const SKILL_ID := &"spirit_talisman"

@export var talisman_material: ShaderMaterial = preload("res://art/materials/skill_talisman.tres")
## The paper's size in metres (width, length).
@export var talisman_size := Vector2(0.3, 0.62)
## The tint of a talisman of each colour (red, yellow, blue, white), laid over the paper.
@export var kind_tints: Array[Color] = [Color(1.0, 0.34, 0.28), Color(1.0, 0.86, 0.25), Color(0.3, 0.55, 1.0), Color(1.0, 1.0, 1.0)]
## The fan: seconds it takes to open at the cast, degrees it sways, seconds a sway takes.
@export var fan_open_time := 0.25
@export_range(0.0, 45.0) var sway_degrees := 6.0
@export var sway_time := 2.4
## How far the fan leans back at a run: degrees at the speed lean_speed (metres a second) and above.
@export_range(0.0, 60.0) var lean_degrees := 28.0
@export var lean_speed := 6.0
## A talisman in flight turns about its flight line, radians a second.
@export var flight_spin := 7.0
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## A blast: height of its flash above the ground, the rune's size as a share of the blast radius (the round
## burst is as wide as the blast), and the seconds each lasts.
@export var blast_height := 0.9
@export_range(0.1, 1.0) var rune_share := 0.7
@export var rune_life := 0.3
@export var burst_life := 0.28
## Paper embers of a blast, and of a talisman burning away in the fan: how many a talisman (fewest, most), their size and
## the seconds they live.
@export var embers_min := 4
@export var embers_max := 6
@export var ember_size := 0.12
@export var ember_life := 0.55
## The trail of a talisman in flight: seconds between two trail sprites, their size and life.
@export var trail_gap := 0.03
@export var trail_size := 0.16
@export var trail_life := 0.12

var _skill: SpiritTalismanSkill
var _feel: SkillFeelFx
var _tier := 0
var _radius := 1.5
var _time := 0.0
var _trail_left := 0.0
var _sprites: SkillSprites
var _mm: MultiMesh
var _node: MultiMeshInstance3D
## The glow colours the sprites take from the material.
var _glow := Color.WHITE
var _core := Color.WHITE
var _paper := Color.WHITE
## Where the commander and the fan were last frame, to burn what is left of it when the skill ends.
var _last_origin := Vector3.ZERO
var _last_facing := Vector3.FORWARD
var _last_fan := 0
var _ended := false
var _rng := RandomNumberGenerator.new()


## skill is the live SpiritTalismanSkill; feel plays the main beat; radius is the blast radius; flicker is 1,
## or 0 to keep the runes still.
func setup(skill: SpiritTalismanSkill, feel: SkillFeelFx, tier: int, radius: float, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_radius = radius
	_rng.randomize()
	talisman_material = talisman_material.duplicate() as ShaderMaterial
	_glow = talisman_material.get_shader_parameter(&"core_color")
	_core = talisman_material.get_shader_parameter(&"core_color")
	_paper = talisman_material.get_shader_parameter(&"paper_color")
	talisman_material.set_shader_parameter(&"flicker", flicker)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_fan()
	skill.blast.connect(_on_blast)
	_remember(skill)
	InstantCastRing.play(_sprites, _last_origin, cast_ring_size, cast_ring_life, _glow)
	_update()


func _build_fan() -> void:
	var quad := QuadMesh.new()
	quad.size = talisman_size
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = SpiritTalismanSkill.TALISMAN_COUNT
	_mm.visible_instance_count = 0
	_mm.custom_aabb = AABB(Vector3(-300.0, -60.0, -300.0), Vector3(600.0, 120.0, 600.0))
	_node = MultiMeshInstance3D.new()
	_node.name = "Talismans"
	_node.multimesh = _mm
	_node.material_override = talisman_material
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.top_level = true
	add_child(_node)
	_node.global_transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion():
		_remember(_skill)
		_update()
		_shed_trail(delta)
		return
	_finish()


## The skill is gone: the talismans left in the fan burn, then the node waits for its sprites to fade.
func _finish() -> void:
	if not _ended:
		_ended = true
		_mm.visible_instance_count = 0
		for i in _last_fan:
			var index := SpiritTalismanSkill.TALISMAN_COUNT - _last_fan + i
			_embers(SpiritTalismanSkill.fan_slot(_last_origin, _last_facing, index))
	if not _sprites.busy():
		queue_free()


func _remember(skill: SpiritTalismanSkill) -> void:
	var caster := skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	_last_origin = caster.global_position
	_last_facing = skill.fan_facing()
	_last_fan = skill.fan_count()


## Lays out the talismans still in the fan, then the ones in flight, in the multimesh.
func _update() -> void:
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	var open := clampf(_time / maxf(fan_open_time, 0.001), 0.0, 1.0)
	var lean := _lean_axis(caster)
	var count := 0
	for index in range(SpiritTalismanSkill.TALISMAN_COUNT - _skill.fan_count(), SpiritTalismanSkill.TALISMAN_COUNT):
		var at := SpiritTalismanSkill.fan_slot(caster.global_position, _last_facing, index)
		var out := at - caster.global_position
		out.y = 0.0
		var basis := Basis.looking_at(out.normalized() if not out.is_zero_approx() else Vector3.BACK, Vector3.UP)
		basis = basis.rotated(basis.z, sin(_time * TAU / maxf(sway_time, 0.001) + float(index)) * deg_to_rad(sway_degrees))
		if not lean.is_zero_approx():
			basis = Basis(lean.normalized(), -deg_to_rad(lean_degrees) * minf(lean.length(), 1.0)) * basis
		_place(count, at, basis.scaled(Vector3.ONE * open), 0.0, index, open)
		count += 1
	for state in _skill.flight_states():
		var dir: Vector3 = state.dir
		var side := dir.cross(Vector3.UP)
		side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
		var basis := Basis(side, dir, side.cross(dir)).rotated(dir, _time * flight_spin + float(state.index))
		_place(count, state.pos, basis, 1.0, int(state.index), 1.0)
		count += 1
	_mm.visible_instance_count = count
	ShaderParams.set_param(_node, &"game_time", _time)


func _place(slot: int, at: Vector3, basis: Basis, flying: float, index: int, alpha: float) -> void:
	_mm.set_instance_transform(slot, Transform3D(basis, at))
	var tint := kind_tints[_skill.kind_of(index)]
	_mm.set_instance_color(slot, Color(tint.r, tint.g, tint.b, alpha))
	_mm.set_instance_custom_data(slot, Color(flying, float(index) / float(SpiritTalismanSkill.TALISMAN_COUNT), 0.0, 0.0))


## The axis the fan tilts about when the commander runs, as long as the share of lean_speed it runs at.
func _lean_axis(caster: Node3D) -> Vector3:
	var velocity: Variant = caster.get(&"velocity")
	if not velocity is Vector3:
		return Vector3.ZERO
	var run := Vector3((velocity as Vector3).x, 0.0, (velocity as Vector3).z)
	if run.length() < 0.1:
		return Vector3.ZERO
	return Vector3.UP.cross(run.normalized()) * clampf(run.length() / maxf(lean_speed, 0.001), 0.0, 1.0)


## A thin trail: a small spark behind each talisman in flight, every trail_gap seconds.
func _shed_trail(delta: float) -> void:
	_trail_left -= delta
	if _trail_left > 0.0:
		return
	_trail_left = trail_gap
	for state in _skill.flight_states():
		_sprites.spawn(SkillSprites.KIND_SPARK, state.pos, Vector3.ZERO, trail_size, trail_life, _glow)


## A blast: a rune and a round burst as wide as the blast, paper embers; the last one also gives the main beat.
func _on_blast(index: int, point: Vector3, is_last: bool) -> void:
	var at := point + Vector3.UP * blast_height
	var kind := _skill.kind_of(index)
	var size := _radius * 2.0 if kind == SpiritTalismanSkill.Kind.RED else SpiritTalismanSkill.TOUCH_RADIUS * 2.0
	_sprites.spawn(SkillSprites.KIND_GLYPH, at, Vector3.ZERO, size * rune_share, rune_life, _core)
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, size, burst_life, kind_tints[kind])
	_embers(at)
	if not is_last or _feel == null:
		return
	_feel.play_flash(SKILL_ID, at, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## Burnt paper: embers thrown up from at, drifting down.
func _embers(at: Vector3) -> void:
	for i in _rng.randi_range(embers_min, embers_max):
		var kick := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.6, 1.6), _rng.randf_range(-1.0, 1.0)) * 1.4
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, at, kick, ember_size * _rng.randf_range(0.8, 1.4),
				ember_life * _rng.randf_range(0.7, 1.0), _paper if _rng.randf() < 0.5 else _glow, 2.5, 1.5)
