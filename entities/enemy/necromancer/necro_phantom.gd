class_name NecroPhantom
extends NecroSpell

## A phantom of an earlier boss: only its model, one clip and a see-through material that fades in
## at the start and out at the end of the clip. It has no health, no collision and no brain, takes
## no hits and blocks nothing; the Necromancer opens the hit zones of its move by the clip's clock.

var clip: StringName = &""
var speed: float = 1.0
var fade_in: float = 0.15
var fade_out: float = 0.15

var _model: Node3D
var _anim: AnimationPlayer
var _material: ShaderMaterial
var _t: float = 0.0
var _length: float = 1.0
var _alpha: float = 0.0
var _circle: MeshInstance3D


## model_scene: the boss model to show; model_scale: its size; material: the see-through look.
func setup(model_scene: PackedScene, model_scale: float, material: ShaderMaterial) -> void:
	CoopMode.repeat(self, &"setup", [model_scene, model_scale, material])
	add_to_group(&"necro_phantom")
	_model = model_scene.instantiate() as Node3D
	_model.scale = Vector3.ONE * model_scale
	add_child(_model)
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_material = material.duplicate() as ShaderMaterial
	for mesh in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		mi.material_override = _material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The rune it was called up on, and motes rising off it.
	_circle = NecroFx.ground(NecroFx.SIGIL, 1.2 * model_scale, {&"spin": 1.5})
	_circle.position.y = 0.06
	add_child(_circle)
	var motes := NecroFx.particles(NecroFx.shard(), NecroFx.solid(&"crystal"), 10, 0.6, 0.18 * model_scale)
	NecroFx.from_ring(motes, 0.9 * model_scale, 0.4, 3.0)
	motes.one_shot = true
	motes.explosiveness = 0.7
	add_child(motes)
	motes.emitting = true
	_set_alpha(0.0)


## Clip length in clip seconds; 1 when the model has no such clip.
func clip_length(p_clip: StringName) -> float:
	if _anim == null or not _anim.has_animation(p_clip):
		return 1.0
	return _anim.get_animation(p_clip).length


## Starts the clip at speed; the phantom is gone when the clip ends. The clip is driven by tick.
func play(p_clip: StringName, p_speed: float, p_fade_in: float, p_fade_out: float) -> void:
	CoopMode.repeat(self, &"play", [p_clip, p_speed, p_fade_in, p_fade_out])
	clip = p_clip
	speed = maxf(0.05, p_speed)
	fade_in = p_fade_in
	fade_out = p_fade_out
	_length = clip_length(clip)
	_t = 0.0
	if _anim != null and _anim.has_animation(clip):
		_anim.play(clip, 0.0, 0.0)
		_anim.seek(0.0, true)


## Clip seconds played so far.
func clip_time() -> float:
	return _t * speed


func alpha() -> float:
	return _alpha


func tick(delta: float) -> bool:
	_t += delta
	var real_length := _length / speed
	if _anim != null and _anim.has_animation(clip):
		_anim.seek(minf(clip_time(), _length), true)
	var a := 1.0
	if fade_in > 0.0:
		a = minf(a, _t / fade_in)
	if fade_out > 0.0:
		a = minf(a, (real_length - _t) / fade_out)
	_set_alpha(clampf(a, 0.0, 1.0))
	return _t < real_length


func _set_alpha(a: float) -> void:
	_alpha = a
	if _material != null:
		_material.set_shader_parameter(&"alpha", a)
	if _circle != null:
		NecroFx.set_param(_circle, &"fade", a)
