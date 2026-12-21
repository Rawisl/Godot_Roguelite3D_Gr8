class_name StarChartMotesFx
extends Node3D
## The waiting stars of Star Chart, drawn from the live StarChartRecorder: a beam comes down where a dash began and
## opens into a geometric mark on the ground that turns slowly (skill_star_chart_sigil.gdshader, an eight pointed
## figure, nothing like the round warning of an enemy attack), with a small blinking point of light over it. Both
## fade in the last fade_time seconds of the star's time. All the marks are one multimesh and all the points another. The node lives as long as the recorder does, whether
## or not the skill is cast, and frees itself when the recorder is freed. Time is game time, so it holds on Pause;
## flicker 0 (Reduce flashing) keeps the blink still.

@export var mote_material: ShaderMaterial = preload("res://art/materials/skill_star_chart_mote.tres")
## Size of a mote in metres and its height over the ground.
@export var mote_size := 1.3
@export var mote_height := 0.6
## Seconds before a star runs out that it starts to fade.
@export var fade_time := 2.0
@export var sigil_material: ShaderMaterial = preload("res://art/materials/skill_star_chart_sigil.tres")
## The mark on the ground: metres across, lift, seconds it takes to open and how strongly it shows while waiting.
@export var sigil_size := 1.5
@export var sigil_lift := 0.035
@export var open_time := 0.25
@export_range(0.0, 1.0) var sigil_light := 0.75
## The beam that comes down: its height in metres and seconds.
@export var beam_height := 4.0
@export var beam_time := 0.18

var _recorder: StarChartRecorder
var _time := 0.0
var _mm: MultiMesh
var _node: MultiMeshInstance3D
var _sigils: MultiMesh
var _sigil_node: MultiMeshInstance3D
var _sprites: SkillSprites
var _voice: AudioStreamPlayer
## Fx second each star was first seen, by its place.
var _born: Dictionary = {}


## recorder is the live StarChartRecorder; flicker is 1, or 0 to keep the blink still.
func setup(recorder: StarChartRecorder, flicker: float) -> void:
	_recorder = recorder
	mote_material = mote_material.duplicate() as ShaderMaterial
	mote_material.set_shader_parameter(&"flicker", flicker)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = StarChartRecorder.MAX_STARS
	_mm.visible_instance_count = 0
	_mm.custom_aabb = AABB(Vector3(-300.0, -60.0, -300.0), Vector3(600.0, 120.0, 600.0))
	_node = MultiMeshInstance3D.new()
	_node.name = "Motes"
	_node.multimesh = _mm
	_node.material_override = mote_material
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.top_level = true
	add_child(_node)
	_node.global_transform = Transform3D.IDENTITY
	sigil_material = sigil_material.duplicate() as ShaderMaterial
	sigil_material.set_shader_parameter(&"flicker", flicker)
	var floor_quad := PlaneMesh.new()
	floor_quad.size = Vector2.ONE
	_sigils = MultiMesh.new()
	_sigils.transform_format = MultiMesh.TRANSFORM_3D
	_sigils.use_custom_data = true
	_sigils.mesh = floor_quad
	_sigils.instance_count = StarChartRecorder.MAX_STARS
	_sigils.visible_instance_count = 0
	_sigils.custom_aabb = _mm.custom_aabb
	_sigil_node = MultiMeshInstance3D.new()
	_sigil_node.name = "Sigils"
	_sigil_node.multimesh = _sigils
	_sigil_node.material_override = sigil_material
	_sigil_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sigil_node.top_level = true
	add_child(_sigil_node)
	_sigil_node.global_transform = Transform3D.IDENTITY
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"SFX"
	_voice.stream = preload("res://audio/sfx/skills/chart_place.ogg")
	_voice.volume_db = -9.0
	add_child(_voice)
	_update()


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if _recorder == null or not is_instance_valid(_recorder) or _recorder.is_queued_for_deletion():
		queue_free()
		return
	_update()


## Puts a mote on every star the recorder holds.
func _update() -> void:
	var points := _recorder.points()
	var left := _recorder.times_left()
	for i in points.size():
		var key := points[i]
		if not _born.has(key):
			_born[key] = _time
			_arrive(key)
		var opened := clampf((_time - float(_born[key]) - beam_time * 0.6) / maxf(open_time, 0.001), 0.0, 1.0)
		var at := points[i] + Vector3.UP * mote_height
		_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * mote_size), at))
		var fade := clampf(left[i] / maxf(fade_time, 0.001), 0.0, 1.0)
		var phase := fposmod(points[i].x * 0.37 + points[i].z * 0.71, 1.0)
		_mm.set_instance_custom_data(i, Color(fade * opened, phase, 0.0, 0.0))
		_sigils.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sigil_size, 1.0, sigil_size)),
				points[i] + Vector3.UP * sigil_lift))
		_sigils.set_instance_custom_data(i, Color(fade * sigil_light, phase, 1.0 - pow(1.0 - opened, 3.0), 0.0))
	_mm.visible_instance_count = points.size()
	_sigils.visible_instance_count = points.size()
	ShaderParams.set_param(_sigil_node, &"game_time", _time)
	for key: Vector3 in _born.keys():
		if not points.has(key):
			_born.erase(key)
	ShaderParams.set_param(_node, &"game_time", _time)


## A new star: a beam of light drops to the spot, more lights ring out where it lands.
func _arrive(point: Vector3) -> void:
	var colour: Color = sigil_material.get_shader_parameter(&"star_color")
	for i in 7:
		var height := beam_height * float(i) / 6.0
		_sprites.spawn(SkillSprites.KIND_SPARK, point + Vector3.UP * height, Vector3.DOWN * height / beam_time, 0.45,
				beam_time, colour)
	_sprites.spawn(SkillSprites.KIND_RING, point + Vector3.UP * 0.06, Vector3.ZERO, sigil_size * 1.4, 0.35, colour)
	if _voice.is_inside_tree():
		_voice.pitch_scale = 1.0 + 0.08 * float(_born.size() - 1)
		_voice.play()
