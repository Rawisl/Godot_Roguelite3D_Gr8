extends "res://levels/cave/enemies/cave_monster_model.gd"
## The snow troll's look: the pack's model, moving with the clips of troll_clips.gd.

const Clips := preload("res://levels/cave/enemies/troll_clips.gd")
## Name Enemy plays -> clip of ours.
const PLAYED := {
	&"Idle_A": &"Idle",
	&"Idle_B": &"Idle",
	&"Hit_B": &"Hit",
	&"Death_A": &"Death",
}


func _prepare_clips(player: AnimationPlayer) -> void:
	super(player)
	var skeleton := find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var path := str(player.get_node(player.root_node).get_path_to(skeleton))
	var library := Clips.library(skeleton, path, (get_node(^"Pack") as Node3D).scale.x)
	player.add_animation_library(&"troll", library)
	var general := player.get_animation_library(&"general")
	for played: StringName in PLAYED:
		general.add_animation(played, library.get_animation(PLAYED[played]))
	player.play(&"troll/Idle")
