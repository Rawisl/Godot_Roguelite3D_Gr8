class_name SkillFeelFx
extends Node
## Hit feedback of the single tier skills, played at the hit moment of a skill: a flash of light at
## the hit point, one camera shake, and for a bolt skill the bolt itself. The strength comes from
## SkillFeelConfig by the skill's rarity tier. "Reduce flashing" drops the flash light and cuts the
## shake to reduced_shake_scale. Time is game time: it holds on Pause and runs faster at x2 and x3.
## A skill can also ask for a global hit stop at its heaviest moment (play_hit_stop): the whole game holds still for
## the tier's hit_stop seconds (TimeManager.hit_stop). An enemy that takes any hit also freezes its own animation
## a moment (HitReactionManager).
## The skills in SkillFeelConfig.hits do not call this: their feel comes off their hits on enemies (_on_hit_landed).

@export var config: SkillFeelConfig = preload("res://data/config/skill_feel.tres")
@export var bolt_material: ShaderMaterial = preload("res://art/materials/skill_lightning_bolt.tres")
@export var sparks_material: ShaderMaterial = preload("res://art/materials/skill_lightning_sparks.tres")
## Bolt height and width of its quad in metres. The main bolt is the widest; each extra bolt is
## width_scale as wide and lands up to spread metres from the point.
@export var bolt_height := 14.0
@export var bolt_width := 3.2
@export var extra_bolts := 5
@export var extra_width_scale := 0.6
@export var spread := 4.5
## Nearest an extra bolt lands to the point, in metres.
@export var spread_min := 1.2
## Fewest metres between any two bolts, the main one included, so they do not bunch up. When no
## spot keeps it after bolt_tries tries, the spot farthest from the others is used.
@export var bolt_gap := 1.6
@export var bolt_tries := 24
## Seconds the tip takes to reach the ground, the longest wait before an extra bolt starts, the
## seconds a bolt stays at full strength, and the seconds it takes to fade.
@export var reach_time := 0.06
@export var extra_delay := 0.05
@export var bolt_hold := 0.08
@export var bolt_fade := 0.3
## Streaks darting along the ground from where each bolt lands: half size of their square in
## metres, and the seconds the whole play lasts. It ends with the bolt it belongs to.
@export var spark_radius := 3.5
## The same for the streaks round each extra bolt.
@export var extra_spark_radius := 2.2
@export var spark_life := 0.32
## Seconds between two waves of one or two streaks, and the seconds one streak lives.
@export var spark_wave_gap := 0.02
@export var spark_streak_life := 0.1
@export var ground_lift := 0.06
## Fewest seconds between two small flashes of one skill.
@export var flash_gap := 0.05
## Hits of one skill closer than this are one blow: a crowd struck at once is felt once.
@export var one_blow := 0.06

@export_group("Bolt sprites")
## Where a bolt lands: a burst and a ring on the floor (widths in metres for the main bolt; the
## extra bolts take extra_sprite_scale of them), sparks sprayed up and out, and a few embers that
## rise and fade.
@export var strike_burst := 3.2
@export var strike_ring := 6.0
@export var strike_sparks := 16
@export var strike_embers := 6
@export var spark_size := 0.18
@export var extra_sprite_scale := 0.55

## Whose skills these effects belong to: the other player's fox in a co-op run, null for the local commander.
var hero: Node3D = null
var _reduce_flash := false
var _effects: Array[Dictionary] = []
var _last_play: Dictionary = {}
## Skill id -> {blow, beat, stop, heavy}: this node's clock at its last hit, beat, hit stop and heavy hit.
var _beats: Dictionary[StringName, Dictionary] = {}
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
var _sprites: SkillSprites
var _glow := Color(0.55, 0.72, 1.0)
var _core := Color(1.0, 1.0, 1.0)
## Bolts that have not landed yet: {at (seconds of this node's clock), foot, scale}.
var _strikes: Array[Dictionary] = []


## Whether what is happening right now is the doing of the player these effects belong to.
func is_ours() -> bool:
	return SkillActor.current == hero


## The fox the effects follow.
func hero_node() -> Node3D:
	return hero if hero != null else get_tree().get_first_node_in_group(&"commander") as Node3D


func _ready() -> void:
	_rng.randomize()
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	_glow = bolt_material.get_shader_parameter(&"glow_color")
	_core = bolt_material.get_shader_parameter(&"core_color")
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = 0.0 if _reduce_flash else 1.0
	add_child(_sprites)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.commander_hit_landed.connect(_on_hit_landed)


## Plays the feedback of skill_id at point. tier is the skill's rarity tier (RewardConfig.Tier).
func play_hit(skill_id: StringName, point: Vector3, tier: int) -> void:
	if config == null:
		return
	if _clock - float(_last_play.get(skill_id, -INF)) < config.min_gap:
		return
	_last_play[skill_id] = _clock
	_shake(config.shake_of(tier))
	_flash(config.color_of(skill_id), point, tier)


## Plays the sky bolts of a bolt skill, the streaks along the ground at the foot of each, and the
## hit feedback.
func play_bolt(skill_id: StringName, point: Vector3, tier: int) -> void:
	play_hit(skill_id, point, tier)
	_add_bolt(point, bolt_width, 0.0, spark_radius)
	var feet: Array[Vector3] = [point]
	for i in extra_bolts:
		var foot := _spread_foot(point, feet)
		feet.append(foot)
		_add_bolt(foot, bolt_width * extra_width_scale, _rng.randf_range(0.0, extra_delay), extra_spark_radius)


## A landing spot round point at least bolt_gap from every spot in taken (the farthest tried when
## none is).
func _spread_foot(point: Vector3, taken: Array[Vector3]) -> Vector3:
	var best := point
	var best_gap := -1.0
	for attempt in bolt_tries:
		var side := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(spread_min, spread)
		var foot := point + Vector3(side.x, 0.0, side.y)
		var gap := INF
		for other in taken:
			gap = minf(gap, foot.distance_to(other))
		if gap >= bolt_gap:
			return foot
		if gap > best_gap:
			best_gap = gap
			best = foot
	return best


func _add_bolt(foot: Vector3, width: float, delay: float, sparks_radius: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(width, bolt_height)
	var mesh := _mesh(quad, bolt_material, foot + Vector3.UP * bolt_height * 0.5)
	ShaderParams.set_param(mesh, &"seed_value", _rng.randf() * 100.0)
	ShaderParams.set_param(mesh, &"reach", 0.0)
	ShaderParams.set_param(mesh, &"aspect", width * 0.5 / bolt_height)
	ShaderParams.set_param(mesh, &"fade", 0.0)
	_effects.append({"kind": &"bolt", "mesh": mesh, "elapsed": -delay, "life": bolt_hold + bolt_fade})
	_add_sparks(foot, sparks_radius, delay + reach_time)
	_strikes.append({"at": _clock + delay + reach_time, "foot": foot, "scale": 1.0 if width >= bolt_width else extra_sprite_scale})


func _add_sparks(point: Vector3, radius: float, delay: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * radius
	var mesh := _mesh(plane, sparks_material, point + Vector3.UP * ground_lift)
	ShaderParams.set_param(mesh, &"seed_value", _rng.randf() * 100.0)
	ShaderParams.set_param(mesh, &"progress", 0.0)
	ShaderParams.set_param(mesh, &"wave_gap", spark_wave_gap / spark_life)
	ShaderParams.set_param(mesh, &"streak_span", spark_streak_life / spark_life)
	ShaderParams.set_param(mesh, &"fade", 0.0)
	_effects.append({"kind": &"sparks", "mesh": mesh, "elapsed": -delay, "life": spark_life})


func _mesh(shape: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = material
	add_child(mesh)
	mesh.global_position = at
	return mesh


## Only the light flash of a small hit, at share of the tier's strength (no shake). A flash comes at
## most once per flash_gap seconds for each skill.
func play_flash(skill_id: StringName, point: Vector3, tier: int, share := 0.5) -> void:
	if config == null:
		return
	var key := StringName(String(skill_id) + "_flash")
	if _clock - float(_last_play.get(key, -INF)) < flash_gap:
		return
	_last_play[key] = _clock
	_flash(config.color_of(skill_id), point, tier, share)


## Only the camera shake of skill_id at share of its tier's strength, for a skill that shakes once.
func play_shake(skill_id: StringName, tier: int, share := 1.0) -> void:
	if config != null:
		_shake(config.shake_of(tier) * share)


## The global hit stop of the skill's tier, share of it (0..1). Off with "Reduce flashing".
func play_hit_stop(tier: int, share := 1.0) -> void:
	# The other player's blows neither hold this player's game nor shake the camera.
	if hero != null:
		return
	if config == null or _reduce_flash:
		return
	TimeManager.hit_stop(config.hit_stop_of(tier) * share)


## A heavy impact shake of the skill's tier, share of its strength: the camera rig gives it a larger, slower shake
## that holds through a hit stop (source "skill_impact"). Off to the reduced scale with "Reduce flashing".
func play_impact_shake(tier: int, share := 1.0) -> void:
	if config != null:
		_shake(config.shake_of(tier) * share, &"skill_impact")


## A hit of a skill took HP off an enemy. For a skill in config.hits it is a beat of its feel, or a tremble between two
## beats (SkillHitFeel).
func _on_hit_landed(target: Node3D, info: DamageInfo) -> void:
	if config == null or info == null or not info.is_skill or info.is_passive or info.is_dot or not is_instance_valid(target):
		return
	var feel: SkillHitFeel = config.hits.get(info.skill_id)
	if feel == null:
		return
	var last: Dictionary = _beats.get_or_add(info.skill_id, {"blow": -INF, "beat": -INF, "stop": -INF, "heavy": -INF})
	var tier := SkillRunner.REWARD_CONFIG.tier_of(info.skill_id)
	# A slash lights up in the colour of the sword it is cut with.
	var sword := SwordFx.held_by(info.source) if info.damage_type == Enums.DamageType.PHYSICAL else null
	var color := sword.light_color if sword != null else config.color_of(info.skill_id)
	if info.heavy_number:
		if _clock - float(last.heavy) >= one_blow:
			last.heavy = _clock
			last.blow = _clock
			last.beat = _clock
			last.stop = _clock
			_flash(color, target.global_position, tier)
			play_impact_shake(tier)
			play_hit_stop(tier)
		return
	if _clock - float(last.blow) < one_blow:
		return
	last.blow = _clock
	if _clock - float(last.beat) < feel.beat_gap:
		_shake(config.shake_of(tier) * feel.shake_share * feel.between_share)
		return
	last.beat = _clock
	_flash(color, target.global_position, tier, feel.shake_share)
	if feel.impact:
		play_impact_shake(tier, feel.shake_share)
	else:
		_shake(config.shake_of(tier) * feel.shake_share)
	if feel.stop_share > 0.0 and _clock - float(last.stop) >= feel.stop_gap:
		last.stop = _clock
		play_hit_stop(tier, feel.stop_share)


func _shake(intensity: float, source := &"skill_hit") -> void:
	if hero != null:
		return
	if _reduce_flash:
		intensity *= config.reduced_shake_scale
	if intensity > 0.0:
		EventBus.screen_shake_requested.emit(intensity, source)


func _flash(color: Color, point: Vector3, tier: int, share := 1.0) -> void:
	if _reduce_flash:
		return
	var energy := config.energy_of(tier) * share
	if energy <= 0.0:
		return
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = config.range_of(tier) * share
	light.shadow_enabled = false
	add_child(light)
	light.global_position = point + Vector3.UP * config.flash_height
	_effects.append({"kind": &"light", "light": light, "energy": energy, "elapsed": 0.0, "life": config.flash_time})


func _process(delta: float) -> void:
	_clock += delta
	_sprites.advance(delta)
	for i in range(_strikes.size() - 1, -1, -1):
		if _clock >= float(_strikes[i].at):
			_land(_strikes[i].foot, _strikes[i].scale)
			_strikes.remove_at(i)
	for i in range(_effects.size() - 1, -1, -1):
		var fx := _effects[i]
		fx.elapsed += delta
		var t: float = fx.elapsed
		var life: float = fx.life
		var light: OmniLight3D = fx.get("light")
		if light != null and is_instance_valid(light):
			light.light_energy = float(fx.energy) * clampf(1.0 - t / life, 0.0, 1.0)
		var mesh: MeshInstance3D = fx.get("mesh")
		if mesh != null and is_instance_valid(mesh) and t >= 0.0:
			if fx.kind == &"bolt":
				ShaderParams.set_param(mesh, &"reach", clampf(t / maxf(reach_time, 0.001), 0.0, 1.0))
				ShaderParams.set_param(mesh, &"fade", 1.0 - clampf((t - bolt_hold) / maxf(bolt_fade, 0.001), 0.0, 1.0))
			else:
				ShaderParams.set_param(mesh, &"progress", clampf(t / life, 0.0, 1.0))
				ShaderParams.set_param(mesh, &"fade", 1.0)
		if t < life:
			continue
		var node: Node = light if light != null else mesh
		if node != null and is_instance_valid(node):
			node.queue_free()
		_effects.remove_at(i)


## A bolt lands at foot: a burst and a ring on the floor, sparks sprayed up and out, embers rising.
func _land(foot: Vector3, scale: float) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, foot + Vector3.UP * 0.4, Vector3.ZERO, strike_burst * scale, 0.3, _glow)
	_sprites.spawn(SkillSprites.KIND_RING, foot + Vector3.UP * (ground_lift + 0.02), Vector3.ZERO, strike_ring * scale, 0.4, _glow)
	_sprites.spawn(SkillSprites.KIND_GLOW, foot + Vector3.UP * 0.3, Vector3.ZERO, strike_burst * scale * 1.2, 0.25, _core)
	for i in int(strike_sparks * scale):
		var a := _rng.randf() * TAU
		var out := _rng.randf_range(1.0, 4.5) * scale
		_sprites.spawn(SkillSprites.KIND_SPARK, foot + Vector3.UP * 0.1, Vector3(cos(a) * out, _rng.randf_range(2.0, 6.0),
			sin(a) * out), spark_size * _rng.randf_range(0.8, 1.6), _rng.randf_range(0.25, 0.55),
			_core if _rng.randf() < 0.5 else _glow, 1.5, 12.0)
	for i in int(strike_embers * scale):
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.2, 1.6) * scale
		_sprites.spawn(SkillSprites.KIND_SPARK, foot + Vector3(cos(a) * r, 0.1, sin(a) * r),
			Vector3(0.0, _rng.randf_range(0.6, 1.4), 0.0), spark_size * _rng.randf_range(0.6, 1.0), _rng.randf_range(0.6, 1.0), _glow, 0.5)


## Removes every running effect, at the start of a run.
func clear() -> void:
	_sprites.clear()
	_strikes.clear()
	_beats.clear()
	for fx in _effects:
		var node: Node = fx.get("light") if fx.has("light") else fx.get("mesh")
		if node != null and is_instance_valid(node):
			node.queue_free()
	_effects.clear()


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_reduce_flash = value == true
		_sprites.flicker = 0.0 if _reduce_flash else 1.0
