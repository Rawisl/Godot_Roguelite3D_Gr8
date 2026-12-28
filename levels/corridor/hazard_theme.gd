class_name HazardTheme
extends Resource
## The look of a map's Hazard Trial: the colours of the room, its sky, the way in and out, and its pillars. A
## level sets one on its HazardRoom; with none the room keeps the violet it was made in. The room's own meshes
## and shaders are drawn whatever the colours; a theme may add one mesh of its own things (set_dressing).

@export_group("Island")
@export var floor_color := Color.WHITE
@export var floor_shadow := Color.WHITE
@export var rock_color := Color.WHITE
@export var rock_shadow := Color.WHITE
@export var wall_color := Color.WHITE
@export var wall_shadow := Color.WHITE
## The painted paths, the pads and their glowing marks.
@export var path_color := Color.WHITE
@export var pad_color := Color.WHITE
@export var glow_color := Color.WHITE
## The light of the realm on the floating rocks.
@export var rock_tint := Color.WHITE
@export var sun_color := Color.WHITE

## One mesh of this map's own things in and round the island (hazard_ruins_builder.gd). HazardRoom paints its
## surfaces by their names; none adds nothing.
@export var set_dressing: ArrayMesh

@export_group("Backdrop")
@export var sky_upper := Color.WHITE
@export var sky_lower := Color.WHITE
@export var sky_clouds := Color.WHITE
@export var mountain_crevices := Color.WHITE
@export var mountain_faces := Color.WHITE
@export var mountain_haze := Color.WHITE
@export var mountain_edge := Color.WHITE
## Raw values: the sea of cloud under the mountains.
@export var mountain_sea := Color.WHITE
@export var cloud_color := Color.WHITE
@export var cloud_shade := Color.WHITE

@export_group("Way in and out")
## Raw values, as the shaders take them.
@export var rim_color := Color.WHITE
@export var rim_hot := Color.WHITE
@export var entry_shade := Color.WHITE
@export var entry_glow := Color.WHITE
@export var entry_core := Color.WHITE
@export var exit_ring := Color.WHITE

@export_group("Pillars")
@export var pillar_idle := Color.WHITE
@export var pillar_charge := Color.WHITE
@export var pillar_tint := Color.WHITE
@export var pillar_inner := Color.WHITE
## The pillar's texture with its gems in this theme's colour (tools/art/recolour_pillar_gems.py).
@export var pillar_texture: Texture2D
@export var smoke_light := Color.WHITE
@export var smoke_dark := Color.WHITE
@export var dust_color := Color.WHITE
@export var shield_color := Color.WHITE
@export var warning_color := Color.WHITE
@export var warning_fill := Color.WHITE
@export var beam_color := Color.WHITE
## The pillar orb on the how-to card.
@export var sketch_color := Color.WHITE


## The theme of the run's room, or null for the room's own violet.
static func current(tree: SceneTree) -> HazardTheme:
	var room := tree.get_first_node_in_group(&"hazard_room") as HazardRoom if tree != null else null
	return room.theme if room != null else null


## Colours a laser pillar before it builds.
func dress(pillar: LaserPillar) -> void:
	pillar.idle_color = pillar_idle
	pillar.charge_color = pillar_charge
	pillar.body_tint = pillar_tint
	pillar.inner_color = pillar_inner
	pillar.diffuse = pillar_texture
	pillar.smoke_light = smoke_light
	pillar.smoke_dark = smoke_dark
