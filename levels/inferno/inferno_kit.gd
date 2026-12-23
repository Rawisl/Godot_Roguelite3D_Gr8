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


func _init() -> void:
	shadow_tint = Color(0.42, 0.16, 0.14)
	prop_tint = Color(0.84, 0.7, 0.62)
	closed = true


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


## The cave's drifting motes, round: a square of ash reads as a mistake.
func motes(at: Vector3, extents: Vector3, count: int, color: Color, rise: float, size := 0.07) -> void:
	super(at, extents, count, color, rise, size * 1.3)
	var material := (get_child(get_child_count() - 1) as CPUParticles3D).mesh.surface_get_material(0) as StandardMaterial3D
	material.albedo_texture = InfernoFx.dot()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
