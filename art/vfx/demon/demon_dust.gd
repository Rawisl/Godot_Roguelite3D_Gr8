class_name DemonDust
extends CPUParticles3D
## A one-shot puff of dust, freed when it is done. An extra: left out when the particle budget is full.

const LOOK := preload("res://art/materials/demon_dust.tres")
const LIFE := 0.6
const FEWEST := 5
const MOST := 14


## Kicked up over the ground of a blow.
static func puff(parent: Node, area: DemonArea, look: DemonFxLook, strength: float = 1.0) -> void:
	CoopMode.echo(&"demon_dust", &"puff", [parent, area, look, strength])
	var middle := area.origin
	if area.shape != DemonArea.Shape.CIRCLE:
		middle += area.way * area.reach * 0.5
	var spread := area.reach * (0.6 if area.shape == DemonArea.Shape.CIRCLE else 0.4)
	puff_at(parent, middle + Vector3.UP * 0.15, look, clampi(roundi(area.reach * 2.5 * strength), FEWEST, MOST), spread)


## Kicked up round a point.
static func puff_at(parent: Node, at: Vector3, look: DemonFxLook, count: int = FEWEST, spread_radius: float = 0.4) -> void:
	CoopMode.echo(&"demon_dust", &"puff_at", [parent, at, look, count, spread_radius])
	if not ParticleBudget.has_room(parent.get_tree(), count, true):
		return
	var dust := DemonDust.new()
	dust.name = "Dust"
	dust._set_up(look, count, spread_radius)
	parent.add_child(dust)
	dust.global_position = at
	dust.emitting = true


func _set_up(look: DemonFxLook, count: int, spread_radius: float) -> void:
	add_to_group(ParticleBudget.GROUP)
	emitting = false
	one_shot = true
	explosiveness = 0.95
	amount = maxi(count, 1)
	lifetime = LIFE
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = QuadMesh.new()
	material_override = LOOK
	emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emission_sphere_radius = spread_radius
	direction = Vector3.UP
	spread = 65.0
	initial_velocity_min = 1.2
	initial_velocity_max = 2.8
	gravity = Vector3(0.0, -2.5, 0.0)
	scale_amount_min = 0.7
	scale_amount_max = 1.4
	var fading := Gradient.new()
	fading.set_color(0, look.dust)
	fading.set_color(1, Color(look.dust, 0.0))
	color_ramp = fading
	finished.connect(queue_free)


func active_particles() -> int:
	return amount if emitting else 0


func _process(_delta: float) -> void:
	speed_scale = TimeManager.arena_scale_for(self)
