extends Node3D
## Look of an Inferno monster: the model of its name (tools/art/build_inferno_monsters.py), its
## clips also added under the names Enemy plays (general/Hit_B and so on).

const PACK := "res://contents/assets/characters/inferno_monsters/%s.glb"
const ALIASES := {&"Idle_A": &"idle", &"Idle_B": &"idle", &"Hit_B": &"hit", &"Death_A": &"death"}
## Seconds one clip takes to hand over to the next.
const BLEND := 0.14

@export var monster := ""
@export var size := 1.0
## Where its model is.
var pack := PACK

var player: AnimationPlayer


func _ready() -> void:
	var model := (load(pack % monster) as PackedScene).instantiate() as Node3D
	model.name = "Pack"
	model.scale = Vector3.ONE * size
	add_child(model)
	player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var library := AnimationLibrary.new()
	for alias: StringName in ALIASES:
		if player.has_animation(ALIASES[alias]):
			library.add_animation(alias, player.get_animation(ALIASES[alias]))
	player.add_animation_library(&"general", library)
	player.playback_default_blend_time = BLEND
	player.play(&"idle")
	# Not all in step with one another.
	player.advance(randf() * player.current_animation_length)


## From now on each name in clips plays the clip given for it. The clips are shared by every unit of
## this look, so this one gets a list of its own.
func swap(clips: Dictionary) -> void:
	var shared := player.get_animation_library(&"")
	var own := AnimationLibrary.new()
	for clip in shared.get_animation_list():
		own.add_animation(clip, shared.get_animation(clips.get(clip, clip)))
	player.remove_animation_library(&"")
	player.add_animation_library(&"", own)
	var general := player.get_animation_library(&"general")
	for alias: StringName in ALIASES:
		if clips.has(ALIASES[alias]) and general.has_animation(alias):
			general.remove_animation(alias)
			general.add_animation(alias, own.get_animation(ALIASES[alias]))
