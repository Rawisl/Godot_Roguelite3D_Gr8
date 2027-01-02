class_name DemonFxLook
extends Resource
## The colours one demon's or boss's effects share: impact, gathering energy, threads and sweeps all read them, so a
## unit is retuned in one file (art/vfx/demon/looks/).

## Brightest point of a flash or a thread.
@export var core := Color(1.0, 0.9, 0.95)
## Body of the effect: shock ring, sweep, energy.
@export var glow := Color(0.72, 0.25, 1.0)
## Dark rim and the cracks in the ground.
@export var ink := Color(0.08, 0.02, 0.12)
## Dust the blow kicks up.
@export var dust := Color(0.3, 0.25, 0.34, 0.7)

## Its effects of the abyss kit (art/vfx/abyss/) are fire, smoke and light with no body, instead of solid low-poly pieces.
@export var soft := false

static var _by_material: Dictionary[Material, DemonFxLook] = {}


## A look drawn from the material a blow throws up, for whatever has none of its own.
static func of_material(material: Material) -> DemonFxLook:
	if _by_material.has(material):
		return _by_material[material]
	var look := DemonFxLook.new()
	var plain := material as BaseMaterial3D
	if plain != null:
		look.glow = plain.emission if plain.emission_enabled else plain.albedo_color
		look.core = look.glow.lerp(Color.WHITE, 0.7)
		look.ink = look.glow.darkened(0.85)
		look.dust = Color(look.glow.lerp(Color(0.3, 0.28, 0.32), 0.75), 0.7)
	_by_material[material] = look
	return look


## As plain values, for the players of a co-op run, and back.
func pack() -> Array:
	return [resource_path] if not resource_path.is_empty() else [core, glow, ink, dust, soft]


static func unpack(values: Array) -> DemonFxLook:
	if values.size() == 1:
		return load(values[0]) as DemonFxLook if ResourceLoader.exists(values[0]) else null
	var look := DemonFxLook.new()
	look.core = values[0]
	look.glow = values[1]
	look.ink = values[2]
	look.dust = values[3]
	look.soft = values[4]
	return look


## Writes the colours to a mesh whose shader has them.
func paint(mesh: GeometryInstance3D) -> void:
	ShaderParams.set_param(mesh, &"core_color", core)
	ShaderParams.set_param(mesh, &"glow_color", glow)
	ShaderParams.set_param(mesh, &"ink_color", ink)
