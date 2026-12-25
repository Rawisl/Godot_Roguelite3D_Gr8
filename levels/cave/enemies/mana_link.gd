extends MeshInstance3D
## The line of mana from a crystal to the boss it shields: it shoots out to the boss when the crystal stands, then
## beads of light run along it for as long as the crystal feeds the shell. It follows the boss, is hidden while the
## boss is, and weakens as the crystal runs out.

const MATERIAL := preload("res://levels/cave/enemies/fx/cave_mana_link.tres")
## Radius of the cord, metres between two beads, and metres a second they run.
const RADIUS := 0.1
const BEAD_GAP := 2.0
const BEAD_SPEED := 5.0
## Seconds the line takes to reach the boss.
const REACH_TIME := 0.45

## The boss it feeds, and the height on it where the line ends.
var boss: Node3D
var boss_lift := 1.8
## Where it starts, in the world.
var from := Vector3.ZERO
## 1 at full strength, less as the crystal runs out.
var strength := 1.0

var _age := 0.0
var _run := 0.0
var _look: ShaderMaterial


func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cord := CylinderMesh.new()
	cord.top_radius = RADIUS
	cord.bottom_radius = RADIUS
	cord.height = 1.0
	cord.radial_segments = 6
	cord.rings = 40
	cord.cap_top = false
	cord.cap_bottom = false
	mesh = cord
	_look = MATERIAL.duplicate() as ShaderMaterial
	material_override = _look
	_place()


func _process(delta: float) -> void:
	_age += delta
	_run += delta * BEAD_SPEED
	_place()


## Share of the way to the boss the line has reached.
func reached() -> float:
	return clampf(_age / REACH_TIME, 0.0, 1.0)


func _place() -> void:
	visible = is_instance_valid(boss) and boss.is_visible_in_tree()
	if not visible:
		return
	var way := boss.global_position + Vector3.UP * boss_lift * boss.scale.y - from
	var length := maxf(way.length(), 0.01)
	var turn := Basis(Quaternion(Vector3.UP, way / length))
	global_transform = Transform3D(turn * Basis.from_scale(Vector3(1.0, length, 1.0)), from + way * 0.5)
	_look.set_shader_parameter(&"beads", length / BEAD_GAP)
	_look.set_shader_parameter(&"flow", _run / BEAD_GAP)
	_look.set_shader_parameter(&"reach", reached())
	_look.set_shader_parameter(&"strength", strength)
