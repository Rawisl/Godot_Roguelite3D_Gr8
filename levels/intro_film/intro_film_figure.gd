class_name IntroFilmFigure
extends Node3D
## A moving figure of the intro film: one of the game's characters in a single flat material, its clip
## set by hand to any moment, so the film can show every moment on its own.

## People of the quarter, packed by tools/intro_film/bake_cast.gd with the clips they use.
const PEOPLE := "res://art/intro_film/"
const FOX := "res://contents/assets/characters/fox_commander/fox_commander.glb"
## Size that makes the fox 1.75 m tall, ears and hat included.
const FOX_SIZE := 0.922

var _player: AnimationPlayer
var _speed := 1.0
var _offset := 0.0


## clip is one the model brings. Parts whose name contains one of hidden stay out.
static func create(model: String, size: float, clip: String, speed: float, material: Material, hidden: Array[String] = [], offset := 0.0) -> IntroFilmFigure:
	var figure := IntroFilmFigure.new()
	var body := (load(model) as PackedScene).instantiate() as Node3D
	body.scale *= size
	figure.add_child(body)
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		part.material_override = material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for name_part in hidden:
			if part.name.contains(name_part):
				part.visible = false
	figure._speed = speed
	figure._offset = offset
	figure._start_clip(body, clip)
	return figure


func show_at(moment: float) -> void:
	_player.seek(fposmod(_offset + moment * _speed, _player.current_animation_length), true)


func _start_clip(body: Node3D, clip: String) -> void:
	_player = body.find_children("*", "AnimationPlayer", true, false)[0]
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.play(clip)
