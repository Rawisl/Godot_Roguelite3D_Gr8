class_name SpiritLineFx
extends Node3D
## The line of Spirit Line, drawn and heard from a live SpiritLineSkill so neither can drift from the logic: the
## skill's two posts give the ends, its width the width of the faint band on the ground, and its elapsed time how
## much of the time is left. A rune circle lights under each end and a pylon builds up from it, edges of light
## first: a stone foot, the body, a rune core that lands on top and small pieces that fly in and lock round it, the
## far one a moment after the fox's. A ribbon of light is drawn from the fox's pylon to the other and a pulse runs
## back; a band exactly as wide as the line that hits lies under it with runes running along it. Each wave of
## energy lights the pylons. A tick on an enemy rings where it touched, swells the ribbon there and runs along it.
## The runes on the pylons go out from the top as the time runs down. When the posts join the main beat plays:
## flash, camera shake and hit stop, once. At the end the ribbon breaks from its middle and draws back into the
## pylons, which come apart from the top down, their pieces rising in a twist. Time is game time, so it holds on
## Pause; flicker 0 (Reduce flashing) keeps the light still and lowers the core. A line cut before its end fades
## out at once. Frees itself once everything has gone.

const SKILL_ID := &"spirit_line"

@export var ribbon_material: ShaderMaterial = preload("res://art/materials/skill_spirit_line.tres")
@export var ground_material: ShaderMaterial = preload("res://art/materials/skill_spirit_line_ground.tres")
@export var post_material: ShaderMaterial = preload("res://art/materials/skill_spirit_line_post.tres")
@export var crystal_material: ShaderMaterial = preload("res://art/materials/skill_spirit_line_crystal.tres")
@export var circle_material: ShaderMaterial = preload("res://art/materials/skill_spirit_line_circle.tres")
@export var hum_sound: AudioStream = preload("res://audio/sfx/skills/line_hum.ogg")
@export var hum_volume_db := -20.0
## The rune circle under a pylon, metres across; the pieces that fly in to each pylon.
@export var circle_size := 1.5
@export var pieces_per_post := 5
## Seconds after the fox's pylon that the far one starts.
@export var far_delay := 0.06
@export_group("Shape")
## Height of the posts and their side in metres.
@export var post_height := 1.8
@export var post_width := 0.3
## Height of the ribbon's middle above the ground (body height) and of the ribbon itself.
@export var ribbon_centre := 0.9
@export var ribbon_height := 0.45
## Lift of the ground band off the ground (under the 0.05 of enemy markers).
@export var ground_lift := 0.03
@export_group("Timing")
## Seconds the posts take to rise and the ribbon to be drawn from the fox's post to the far one.
@export var rise_time := 0.18
@export var join_time := 0.24
## Seconds the ribbon takes to break from its middle to the posts, and the posts to turn to dust once it has.
@export var break_time := 0.25
@export var dust_time := 0.3
## Seconds the whole thing takes to go out when the skill is cut.
@export var cut_fade_time := 0.15
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## The flash where the posts join: its size and life, and how much dimmer it is when flashing is reduced.
@export var join_flash_size := 2.4
@export var join_flash_life := 0.25
@export_range(0.0, 1.0) var reduced_core := 0.7
## The flare where a tick lands on the ribbon: its size and life, and the most there are in one 0.1 s.
@export var flare_size := 0.9
@export var flare_life := 0.18
@export var flares_per_burst := 6
## The dust of a post at the end: how many specks a post gives, their size, life and how fast they rise.
@export var dust_count := 8
@export var dust_size := 0.22
@export var dust_life := 0.6
@export var dust_rise := 1.2

var _skill: SpiritLineSkill
var _feel: SkillFeelFx
var _tier := 0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _length := 1.0
var _duration := 4.0
var _time := 0.0
var _flicker := 1.0
var _sprites: SkillSprites
var _posts: MultiMeshInstance3D
var _ribbon: MeshInstance3D
var _ground: MeshInstance3D
var _light := Color.WHITE
var _core := Color.WHITE
var _joined := false
## How the line ended: still standing, ran its time out, or was cut.
enum Stage { STANDING, BREAKING, CUT }
var _stage := Stage.STANDING
var _stage_clock := 0.0
var _dusted := false
var _flare_clock := 0.0
var _flares := 0
var _rng := RandomNumberGenerator.new()
var _feet: MultiMesh
var _caps: MultiMesh
var _shards: MultiMesh
var _circles: Array[MeshInstance3D] = []
var _hum: AudioStreamPlayer
var _low_said := false
## Fx second of the last tick on an enemy and where along the ribbon it was.
var _touched_at := -10.0
var _touched_share := 0.5


## skill is the live SpiritLineSkill; feel plays the main beat; flicker is 1, or 0 to keep the light still.
func setup(skill: SpiritLineSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	_from = skill.post_from()
	_to = skill.post_to()
	_length = maxf(_from.distance_to(_to), 0.01)
	_duration = skill.line_time()
	_rng.randomize()
	ribbon_material = ribbon_material.duplicate() as ShaderMaterial
	ground_material = ground_material.duplicate() as ShaderMaterial
	post_material = post_material.duplicate() as ShaderMaterial
	_light = ribbon_material.get_shader_parameter(&"light_color")
	_core = ribbon_material.get_shader_parameter(&"core_color")
	if flicker <= 0.0:
		_core = _core * reduced_core
		_core.a = 1.0
	for material: ShaderMaterial in [ribbon_material, ground_material, post_material]:
		material.set_shader_parameter(&"flicker", flicker)
	ribbon_material.set_shader_parameter(&"length_m", _length)
	ground_material.set_shader_parameter(&"length_m", _length)
	ground_material.set_shader_parameter(&"width_m", skill.value(&"width"))
	post_material.set_shader_parameter(&"post_height", post_height)
	post_material.set_shader_parameter(&"post_width", post_width)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_ground(skill.value(&"width"))
	_build_ribbon()
	_build_posts()
	_build_pylon_parts()
	_start_hum()
	skill.connected.connect(_on_connected)
	skill.ticked.connect(_on_ticked)
	skill.ended.connect(_on_ended)
	InstantCastRing.play(_sprites, _from, cast_ring_size, cast_ring_life, _light)
	_update()


## The band on the ground: a flat quad as long as the line and exactly as wide as the line that hits.
func _build_ground(width: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(_length, width)
	quad.orientation = PlaneMesh.FACE_Y
	_ground = _mesh_node("Ground", quad, ground_material)
	_ground.global_transform = _line_transform(Vector3.UP * ground_lift)


## The ribbon: an upright quad of the line's length, standing between the posts.
func _build_ribbon() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(_length, ribbon_height)
	_ribbon = _mesh_node("Ribbon", quad, ribbon_material)
	_ribbon.global_transform = _line_transform(Vector3.UP * ribbon_centre)


## The two posts: one box mesh drawn twice; instance 0 stands at the fox, instance 1 at the far post.
func _build_posts() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(post_width, post_height, post_width)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = box
	multi.instance_count = 2
	multi.custom_aabb = AABB(Vector3(-400.0, -10.0, -400.0), Vector3(800.0, 20.0, 800.0))
	var ends: Array[Vector3] = [_from, _to]
	for i in 2:
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, ends[i] + Vector3.UP * post_height * 0.5))
		multi.set_instance_custom_data(i, Color(float(i), 0.0, 0.0, 0.0))
	_posts = MultiMeshInstance3D.new()
	_posts.name = "Posts"
	_posts.multimesh = multi
	_posts.material_override = post_material
	_posts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_posts.top_level = true
	add_child(_posts)
	_posts.global_transform = Transform3D.IDENTITY


## The stone feet, the rune cores on top, the pieces round the pylons and the circles on the ground.
func _build_pylon_parts() -> void:
	crystal_material = crystal_material.duplicate() as ShaderMaterial
	var foot := CylinderMesh.new()
	foot.top_radius = post_width * 0.9
	foot.bottom_radius = post_width * 1.35
	foot.height = 0.22
	foot.radial_segments = 6
	foot.rings = 1
	_feet = _multi("Feet", foot, crystal_material, 2)
	var gem := SphereMesh.new()
	gem.radius = 0.2
	gem.height = 0.55
	gem.radial_segments = 4
	gem.rings = 1
	_caps = _multi("Cores", gem, crystal_material, 2)
	var piece := gem.duplicate() as SphereMesh
	piece.radius = 0.07
	piece.height = 0.2
	_shards = _multi("Pieces", piece, crystal_material, pieces_per_post * 2)
	for i in 2:
		var quad := QuadMesh.new()
		quad.size = Vector2(circle_size, circle_size)
		quad.orientation = PlaneMesh.FACE_Y
		var circle := _mesh_node("Circle%d" % i, quad, circle_material.duplicate() as ShaderMaterial)
		circle.global_position = (_from if i == 0 else _to) + Vector3.UP * (ground_lift + 0.01)
		_circles.append(circle)
	_update_pylons(1.0, 1.0)


func _multi(node_name: String, mesh: Mesh, material: Material, count: int) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = count
	multi.custom_aabb = AABB(Vector3(-400.0, -10.0, -400.0), Vector3(800.0, 20.0, 800.0))
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	node.global_transform = Transform3D.IDENTITY
	return multi


func _start_hum() -> void:
	var stream := hum_sound.duplicate() as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = true
	_hum = AudioStreamPlayer.new()
	_hum.stream = stream
	_hum.bus = &"SFX"
	_hum.volume_db = hum_volume_db
	_hum.autoplay = true
	add_child(_hum)


## Puts the parts of both pylons where they are now. left is the share of the pylons still standing (1 whole, 0
## taken apart) and fade how strongly they show.
func _update_pylons(left: float, fade: float) -> void:
	var ends: Array[Vector3] = [_from, _to]
	var apart := 1.0 - left
	for i in 2:
		var age := maxf(_time - far_delay * float(i), 0.0)
		var built := clampf(age / maxf(rise_time, 0.001), 0.0, 1.0)
		var foot_grow := clampf(age / maxf(rise_time * 0.4, 0.001), 0.0, 1.0)
		_feet.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * foot_grow * left),
				ends[i] + Vector3.UP * 0.11))
		_feet.set_instance_custom_data(i, Color(0.0, 0.0, 0.0, 0.0))
		# The core drops onto the top once the body stands, bobs a little, and lifts off as the pylon comes apart.
		var landed := clampf((age - rise_time) / 0.08, 0.0, 1.0)
		var height := post_height + 0.28 + (1.0 - landed) * 0.7 + sin(_time * 3.0 + float(i)) * 0.04 * _flicker + apart * 0.8
		_caps.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _time * 1.5) * Basis.from_scale(Vector3.ONE * built * left), ends[i] + Vector3.UP * height))
		_caps.set_instance_custom_data(i, Color(1.0, 0.0, 0.0, 0.0))
		for k in pieces_per_post:
			# Flies in from a wide ring, locks close to the body; on the way out rises in a twist.
			var share := float(k) / float(pieces_per_post)
			var locked := clampf((age - rise_time * share) / maxf(rise_time, 0.001), 0.0, 1.0)
			var angle := TAU * share + (1.0 - locked) * 3.0 + apart * 4.0 + _time * 0.4
			var radius := lerpf(0.95, post_width * 0.85, locked * locked) + apart * 0.6
			var at := ends[i] + Vector3(cos(angle) * radius, post_height * (0.18 + 0.7 * share) + apart * 1.4, sin(angle) * radius)
			var basis := Basis(Vector3.UP, -angle) * Basis.from_scale(Vector3.ONE * clampf(age / 0.05, 0.0, 1.0) * left)
			_shards.set_instance_transform(i * pieces_per_post + k, Transform3D(basis, at))
			_shards.set_instance_custom_data(i * pieces_per_post + k, Color(0.3, 0.0, 0.0, 0.0))
		var circle := _circles[i]
		circle.visible = fade > 0.0
		ShaderParams.set_param(circle, &"gather", built)
		ShaderParams.set_param(circle, &"fade", fade * clampf(age / 0.06, 0.0, 1.0))
		ShaderParams.set_param(circle, &"game_time", _time)


func _mesh_node(node_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	return node


## A transform that puts a quad's long side (its X) along the line from the fox's post, its middle halfway between
## the posts and lifted by lift. A flat quad lies on the ground; a standing one faces across the line.
func _line_transform(lift: Vector3) -> Transform3D:
	var dir := _to - _from
	dir.y = 0.0
	dir = dir.normalized()
	return Transform3D(Basis(dir, Vector3.UP, dir.cross(Vector3.UP)), (_from + _to) * 0.5 + lift)


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if _stage == Stage.STANDING and not _low_said and _skill != null and is_instance_valid(_skill) \
			and _skill.elapsed >= _duration * 0.65:
		_low_said = true
		EventBus.skill_moment.emit(SKILL_ID, &"low", _from)
	if _stage != Stage.STANDING and _hum != null:
		_hum.stop()
	_flare_clock += delta
	if _flare_clock >= 0.1:
		_flare_clock = 0.0
		_flares = 0
	if _stage == Stage.STANDING and (_skill == null or not is_instance_valid(_skill) or _skill.is_queued_for_deletion()):
		_to_stage(Stage.CUT)
	if _stage != Stage.STANDING:
		_stage_clock += delta
	_update()
	if _stage == Stage.BREAKING and _stage_clock >= break_time and not _dusted:
		_turn_to_dust()
	if _is_gone() and not _sprites.busy():
		queue_free()


func _to_stage(stage: Stage) -> void:
	if _stage != Stage.STANDING:
		return
	_stage = stage
	_stage_clock = 0.0


## True once nothing of the line is left to show.
func _is_gone() -> bool:
	if _stage == Stage.CUT:
		return _stage_clock >= cut_fade_time
	return _stage == Stage.BREAKING and _stage_clock >= break_time + dust_time


## Puts the posts, the ribbon and the ground band where the skill is now.
func _update() -> void:
	var seen := _skill.elapsed if _skill != null and is_instance_valid(_skill) and _stage == Stage.STANDING else _duration
	var remaining := clampf(1.0 - seen / maxf(_duration, 0.001), 0.0, 1.0)
	var rise := clampf(_time / maxf(rise_time, 0.001), 0.0, 1.0)
	var grow := clampf(_time / maxf(join_time, 0.001), 0.0, 1.0)
	var fade := 1.0
	var crack := 0.0
	var post_fade := 1.0
	match _stage:
		Stage.CUT:
			fade = 1.0 - clampf(_stage_clock / maxf(cut_fade_time, 0.001), 0.0, 1.0)
			post_fade = fade
		Stage.BREAKING:
			crack = clampf(_stage_clock / maxf(break_time, 0.001), 0.0, 1.0)
			fade = 1.0 - crack * 0.6
			post_fade = 1.0 - clampf((_stage_clock - break_time) / maxf(dust_time, 0.001), 0.0, 1.0)
	var ribbon_fade := fade * lerpf(0.65, 1.0, remaining) if _stage == Stage.STANDING else fade
	if _stage == Stage.BREAKING and crack >= 1.0:
		ribbon_fade = 0.0
	_posts.visible = post_fade > 0.0
	_ribbon.visible = ribbon_fade > 0.0
	_ground.visible = fade > 0.0
	ShaderParams.set_param(_posts, &"remaining", remaining)
	ShaderParams.set_param(_posts, &"rise", rise)
	ShaderParams.set_param(_posts, &"fade", 1.0 if _stage == Stage.BREAKING else post_fade)
	var eat := 1.0 - post_fade if _stage == Stage.BREAKING else 0.0
	ShaderParams.set_param(_posts, &"eat", eat)
	# Each wave of light on the ribbon lights the pylons as it leaves and as it arrives.
	var beat := pow(maxf(sin(_time * 1.8 * TAU), 0.0), 6.0) * 0.6 * _flicker
	var since_join := _time - join_time
	var lit := maxf(beat if _stage == Stage.STANDING else 0.0, clampf(1.0 - since_join / 0.2, 0.0, 1.0) if since_join >= 0.0 else 0.0)
	ShaderParams.set_param(_posts, &"pulse", lit)
	crystal_material.set_shader_parameter(&"flash", lit * 0.6)
	_update_pylons(1.0 - eat, post_fade)
	var echo := since_join / 0.18
	ShaderParams.set_param(_ribbon, &"echo", echo if echo >= 0.0 and echo <= 1.0 else -1.0)
	var touch := (_time - _touched_at) / 0.18
	ShaderParams.set_param(_ribbon, &"bulge", clampf(1.0 - touch, 0.0, 1.0))
	ShaderParams.set_param(_ribbon, &"bulge_at", _touched_share)
	ShaderParams.set_param(_posts, &"game_time", _time)
	ShaderParams.set_param(_ribbon, &"grow", grow)
	ShaderParams.set_param(_ribbon, &"crack", crack)
	ShaderParams.set_param(_ribbon, &"fade", ribbon_fade)
	ShaderParams.set_param(_ribbon, &"game_time", _time)
	ShaderParams.set_param(_ground, &"grow", grow)
	ShaderParams.set_param(_ground, &"fade", fade)
	ShaderParams.set_param(_ground, &"game_time", _time)


## The posts join: a flash on the ribbon's middle, a burst at each post, and the main beat (once).
func _on_connected(from: Vector3, to: Vector3) -> void:
	if _joined:
		return
	_joined = true
	var middle := (from + to) * 0.5 + Vector3.UP * ribbon_centre
	_sprites.spawn(SkillSprites.KIND_BURST, middle, Vector3.ZERO, join_flash_size, join_flash_life, _core)
	for post: Vector3 in [from, to]:
		_sprites.spawn(SkillSprites.KIND_BURST, post + Vector3.UP * ribbon_centre, Vector3.ZERO, join_flash_size * 0.6, join_flash_life, _light)
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, middle, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## A tick on an enemy: a small flare where it touched the ribbon, nothing else; at most flares_per_burst in 0.1 s.
func _on_ticked(point: Vector3) -> void:
	if _flares >= flares_per_burst:
		return
	_flares += 1
	_touched_at = _time
	_touched_share = clampf(Vector2(point.x - _from.x, point.z - _from.z).length() / _length, 0.0, 1.0)
	_sprites.spawn(SkillSprites.KIND_GLYPH, point + Vector3.UP * ribbon_centre, Vector3.ZERO, flare_size * 0.9, flare_life * 1.4, _light)
	_sprites.spawn(SkillSprites.KIND_SPARK, point + Vector3.UP * ribbon_centre, Vector3.ZERO, flare_size, flare_life, _core)


## The time ran out: the ribbon breaks from the middle toward the posts.
func _on_ended() -> void:
	_to_stage(Stage.BREAKING)
	_sprites.spawn(SkillSprites.KIND_BURST, (_from + _to) * 0.5 + Vector3.UP * ribbon_centre, Vector3.ZERO, join_flash_size * 0.5,
			join_flash_life, _core)


## The posts turn to light dust that drifts up as they go.
func _turn_to_dust() -> void:
	_dusted = true
	EventBus.skill_moment.emit(SKILL_ID, &"dissolve", _from)
	for post: Vector3 in [_from, _to]:
		for i in dust_count:
			var at := post + Vector3(_rng.randf_range(-0.12, 0.12), post_height * (float(i) + _rng.randf()) / float(dust_count), _rng.randf_range(-0.12, 0.12))
			var drift := Vector3(_rng.randf_range(-0.3, 0.3), dust_rise * _rng.randf_range(0.6, 1.0), _rng.randf_range(-0.3, 0.3))
			_sprites.spawn(SkillSprites.KIND_SPARK, at, drift, dust_size * _rng.randf_range(0.7, 1.3),
					dust_life * _rng.randf_range(0.7, 1.0), _light if _rng.randf() < 0.6 else _core, 1.5)
