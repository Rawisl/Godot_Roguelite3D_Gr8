extends "res://levels/inferno/enemies/inferno_model.gd"
## Look of an Inferno boss or of the knights one calls up. Its walk also goes by the name the cave's
## bosses step round with.


func _init() -> void:
	pack = "res://contents/assets/characters/inferno_bosses/%s.glb"


func _ready() -> void:
	super()
	var library := AnimationLibrary.new()
	library.add_animation(&"Walking_A", player.get_animation(&"walk"))
	player.add_animation_library(&"move", library)
	if player.has_animation(&"break"):
		# The name the break stage knows a break clip by.
		var stage := AnimationLibrary.new()
		stage.add_animation(&"Break", player.get_animation(&"break"))
		player.add_animation_library(&"stage", stage)
