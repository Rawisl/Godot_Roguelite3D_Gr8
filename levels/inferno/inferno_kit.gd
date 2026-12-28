@tool
extends "res://levels/cave/cave_kit.gd"
## What the inferno's builders share on top of the cave's: its warm shadows, closed prisms (the chase
## camera sees under things) and the Kenney models (CC0, see CREDITS.md).

const MODEL_DIR := "res://contents/assets/environment/inferno_kenney/"
## Washes over the packs' bright colour maps.
const CHARRED := Color(0.56, 0.4, 0.35)
const BASALT_ROCK := Color(0.2, 0.145, 0.14)
const BASALT_DARK := Color(0.13, 0.09, 0.095)
const InfernoFx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const ShotAngles := preload("res://entities/enemy/cutscene/shot_angles.gd")


func _init() -> void:
	shadow_tint = Color(0.42, 0.16, 0.14)
	prop_tint = Color(0.84, 0.7, 0.62)
	closed = true


## A mark where something stands tall with no body, for a film's camera to look round
## (shot_angles.gd).
func screens(at: Vector3, radius: float) -> void:
	var mark := Node3D.new()
	mark.position = at
	mark.set_meta(&"radius", radius)
	mark.add_to_group(ShotAngles.VIEW_BLOCKERS)
	add_child(mark)


## Too thin to hide anything from afar, but not to have a lens beside: standing spears, banners, posts.
func clutters(at: Vector3, radius: float) -> void:
	var mark := Node3D.new()
	mark.position = at
	mark.set_meta(&"radius", radius)
	mark.add_to_group(ShotAngles.VIEW_CLUTTER)
	add_child(mark)


## A model ("castle/siege-catapult") washed with tint over its colour map. The nature pack has no
## map and takes tint as its colour.
func model(id: String, at: Vector3, size: float, yaw := 0.0, tint := CHARRED, parent: Node3D = self,
		tilt := 0.0) -> Node3D:
	var holder := _prop(MODEL_DIR + id + ".glb", at, size, yaw, parent, tint)
	if id.begins_with("nature/"):
		var flat := toon(tint, 0.12)
		for mesh: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				mesh.set_surface_override_material(surface, flat)
	if tilt != 0.0:
		holder.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt) * Basis.from_scale(Vector3.ONE * size)
	return holder
