extends Node3D
## Look of the ice golem. The model is a bought Unity Asset Store one (git-ignored: its licence
## forbids sharing the files), so it is loaded when the boss is made and an ice block stands in on a
## machine without it. It comes with a rig and no animation or ice colours: the clips are built here
## and its small palette texture is recoloured in memory (no copy of it is ever written to disk).
## It is the pack's low-poly version with flat patches of colour, drawn with the cast's toon shader.

const Clips := preload("res://levels/cave/enemies/golem_clips.gd")
const TOON := preload("res://art/shaders/toon.gdshader")
const DIR := "res://contents/assets/characters/enemy and boss/golem/"
const HEIGHT := 3.4
## Rock, by how light the palette's colour is (0..1): [light, colour].
const RAMP: Array = [
	[0.08, Color("172126")], [0.23, Color("36464f")], [0.34, Color("526871")], [0.47, Color("6d858e")],
	[0.60, Color("79a8a3")], [0.90, Color("b4cfce")],
]
## Palette colours darker than this are the crevices, which wake teal once the armour breaks.
const CREVICE := 0.2
const GLOW := Color("45e8d8")
## The golem's other forms, each a boss of its own: the same ramp of rock in their colours, what
## glows in them, and how much of it shows while the armour is still up and once it breaks.
const FORMS := {
	&"": {"ramp": RAMP, "glow": GLOW, "calm": 0.0, "blazing": 1.6, "eyes": 0.0},
	&"crystal": {"ramp": [[0.08, Color("0a1020")], [0.23, Color("18243f")], [0.34, Color("253759")],
			[0.47, Color("354d75")], [0.60, Color("4f6f9c")], [0.90, Color("8fb4d8")]],
			"glow": Color("5fe6ff"), "calm": 1.4, "blazing": 2.4, "eyes": 4.0},
	&"abyss": {"ramp": [[0.08, Color("07060b")], [0.23, Color("15121f")], [0.34, Color("211c30")],
			[0.47, Color("302944")], [0.60, Color("463b62")], [0.90, Color("8b7db5")]],
			"glow": Color("b56bff"), "calm": 1.4, "blazing": 2.4, "eyes": 4.0},
}
const Growths := preload("res://levels/cave/enemies/boss_growths.gd")

## Skin and glow mask of each form, made once and shared.
static var _paint: Dictionary = {}
static var _clips: Dictionary = {}
## The clips only the lord of the abyss has.
static var _abyss_clips: AnimationLibrary
## The golem library of each other form: the ice golem's clips with a break of its own.
static var _golem_clips: Dictionary = {}

## crystal or abyss for the other golem bosses; empty is the ice golem.
@export var variant: StringName = &""

var _material: ShaderMaterial
var _eyes: StandardMaterial3D
var _skeleton: Skeleton3D
var _head := -1


func _ready() -> void:
	var path := DIR + "golem_flat.fbx"
	if not ResourceLoader.exists(path):
		_build_stand_in()
		return
	var model := (load(path) as PackedScene).instantiate() as Node3D
	model.name = "Pack"
	add_child(model)
	_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var height := 0.0
	for mesh: MeshInstance3D in meshes:
		height = maxf(height, mesh.get_aabb().end.y)
	var factor := HEIGHT / height
	model.scale = Vector3.ONE * factor
	_material = _make_material()
	for mesh: MeshInstance3D in meshes:
		mesh.material_override = _material
	_head = _skeleton.find_bone("B-head")
	_add_eyes()
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	model.add_child(player)
	if _clips.is_empty():
		_clips = Clips.libraries(_skeleton, String(model.get_path_to(_skeleton)), factor)
	for library: StringName in _clips:
		if library == &"golem" and variant != &"":
			player.add_animation_library(library, _own_golem_clips(String(model.get_path_to(_skeleton))))
		else:
			player.add_animation_library(library, _clips[library])
	if variant == &"abyss":
		if _abyss_clips == null:
			_abyss_clips = Clips.abyss_library(_skeleton, String(model.get_path_to(_skeleton)))
		player.add_animation_library(&"abyss", _abyss_clips)
	player.play(&"general/Idle_A")
	if variant != &"":
		Growths.dress(_skeleton, self, variant)


func _own_golem_clips(path: String) -> AnimationLibrary:
	if not _golem_clips.has(variant):
		var shared: AnimationLibrary = _clips[&"golem"]
		var own := AnimationLibrary.new()
		for clip in shared.get_animation_list():
			if clip != &"Break":
				own.add_animation(clip, shared.get_animation(clip))
		own.add_animation(&"Break", Clips.break_clip(_skeleton, path, variant))
		_golem_clips[variant] = own
	return _golem_clips[variant]


## Where the head is now, in the world.
func head_position() -> Vector3:
	if _skeleton == null:
		return global_position + Vector3.UP * HEIGHT * 0.9
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_head).origin


## Between a hand and the other, in the world: where it holds what it throws.
func grip_position() -> Vector3:
	var hands := hand_positions()
	return (hands[0] + hands[1]) * 0.5


## Its left and right hand, in the world.
func hand_positions() -> Array[Vector3]:
	if _skeleton == null:
		var over := global_position + Vector3.UP * HEIGHT
		return [over, over]
	var hands: Array[Vector3] = []
	for bone: String in ["B-hand.L", "B-hand.R"]:
		hands.append(_skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin)
	return hands


## The stone skin cracks away: the crevices and eyes blaze from here on.
func blaze(on: bool = true) -> void:
	if _material == null:
		return
	var tween := create_tween().set_parallel()
	var form: Dictionary = FORMS[variant]
	tween.tween_property(_material, "shader_parameter/glow_energy", form.blazing if on else form.calm, 0.5)
	tween.tween_property(_eyes, "emission_energy_multiplier", 6.0 if on and form.eyes > 0.0 else (4.0 if on else form.eyes), 0.5)


func _make_material() -> ShaderMaterial:
	var form: Dictionary = FORMS[variant]
	if not _paint.has(variant):
		_paint[variant] = _repaint(form.ramp)
	var material := ShaderMaterial.new()
	material.shader = TOON
	material.set_shader_parameter(&"albedo_texture", _paint[variant][0])
	material.set_shader_parameter(&"rim_strength", 0.1)
	material.set_shader_parameter(&"light_strength", 0.6)
	# The cast's shadows lean blue; on this much blue-grey they would drown the stone's own colour.
	material.set_shader_parameter(&"shadow_tint", Color(0.42, 0.46, 0.45))
	material.set_shader_parameter(&"glow", form.glow)
	material.set_shader_parameter(&"glow_texture", _paint[variant][1])
	material.set_shader_parameter(&"glow_energy", form.calm)
	return material


## The pack's palette mapped by its own light and dark onto the rock ramp, and the mask of what
## glows once the armour breaks.
static func _repaint(rock: Array) -> Array[ImageTexture]:
	var skin := (load(DIR + "golem_flat_01.png") as Texture2D).get_image()
	if skin.is_compressed():
		skin.decompress()
	skin.convert(Image.FORMAT_RGB8)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array(rock.map(func(stop: Array) -> float: return stop[0]))
	ramp.colors = PackedColorArray(rock.map(func(stop: Array) -> Color: return stop[1]))
	var glow := Image.create_empty(skin.get_width(), skin.get_height(), false, Image.FORMAT_RGB8)
	for y in skin.get_height():
		for x in skin.get_width():
			var light := skin.get_pixel(x, y).get_luminance()
			skin.set_pixel(x, y, ramp.sample(light))
			glow.set_pixel(x, y, Color.WHITE if light < CREVICE else Color.BLACK)
	var result: Array[ImageTexture] = []
	for image: Image in [skin, glow]:
		image.generate_mipmaps()
		result.append(ImageTexture.create_from_image(image))
	return result


func _add_eyes() -> void:
	_eyes = StandardMaterial3D.new()
	_eyes.roughness = 1.0
	# Dark sockets until the armour breaks.
	_eyes.albedo_color = Color(0.04, 0.09, 0.1)
	_eyes.emission_enabled = true
	_eyes.emission = FORMS[variant].glow
	_eyes.emission_energy_multiplier = FORMS[variant].eyes
	var at_head := BoneAttachment3D.new()
	_skeleton.add_child(at_head)
	at_head.bone_name = "B-head"
	var rest := _skeleton.get_bone_global_rest(_head)
	for side: float in [-1.0, 1.0]:
		var sphere := SphereMesh.new()
		sphere.radius = 0.035
		sphere.height = 0.05
		sphere.radial_segments = 8
		sphere.rings = 4
		var eye := MeshInstance3D.new()
		eye.mesh = sphere
		eye.material_override = _eyes
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Placed in model space, then carried into the head bone's.
		eye.position = rest.affine_inverse() * (EYE * Vector3(side, 1, 1))
		at_head.add_child(eye)


## Right eye in the model's rest pose.
const EYE := Vector3(0.084, 2.546, 0.295)


func _build_stand_in() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = RAMP[3][1]
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.4, HEIGHT, 1.4)
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.material_override = material
	shape.position.y = HEIGHT * 0.5
	add_child(shape)
