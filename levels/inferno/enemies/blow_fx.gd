extends RefCounted
## What the Inferno monsters' blows look like: a mark of its own for each way of hitting, drawn in
## front of the striker as the blow falls, and a spark where one lands. All of it small and gone in a
## quarter second. The materials are the cave's, so nothing new compiles on the web.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")

## Unit id -> the way it hits. The basalt golem and the flame elemental draw their own.
const KINDS: Dictionary[StringName, StringName] = {
	&"fire_slime": &"splat",
	&"cinder_spider": &"bite",
	&"ash_wolf": &"claw",
	&"cinder_beetle": &"gore",
	&"ember_wasp": &"sting",
	&"spore_fiend": &"puff",
	&"magma_crab": &"pincer",
	&"crimson_elemental": &"sweep",
	&"lava_elemental": &"sweep",
	&"ember_golem": &"fist",
	&"fire_golem": &"fist",
}
const COLOURS: Dictionary[StringName, Color] = {
	&"splat": Color(1.0, 0.5, 0.08),
	&"bite": Color(1.0, 0.32, 0.06),
	&"claw": Color(1.0, 0.72, 0.3),
	&"gore": Color(0.95, 0.6, 0.28),
	&"sting": Color(1.0, 0.85, 0.35),
	&"puff": Color(0.92, 0.64, 0.1),
	&"pincer": Color(1.0, 0.66, 0.2),
	&"sweep": Color(1.0, 0.24, 0.06),
	&"fist": Color(1.0, 0.45, 0.1),
}
## Marks drawn in one stretch of WINDOW physics frames before blows on buildings stop drawing theirs:
## a crowd at the wall stays readable and cheap. Blows at the commander always show.
const MOST := 5
const WINDOW := 12

static var _window := -1
static var _drawn := 0
static var _needle: ArrayMesh


## The mark of unit's blow, as it falls. False when none was drawn.
static func swing(unit: Enemy, at_hero: bool) -> bool:
	var kind: StringName = KINDS.get(unit.data.id, &"")
	if kind == &"" or not _room(at_hero):
		return false
	var holder := unit.get_parent()
	var colour: Color = COLOURS[kind]
	var body := unit.data.agent_radius
	var yaw := unit.rotation.y
	var way := Vector3(sin(yaw), 0.0, cos(yaw))
	var floor_at := unit.global_position
	var reach := body + 0.7
	match kind:
		&"claw":
			claw(holder, floor_at + Vector3.UP * 0.8, yaw, reach, colour)
		&"bite":
			Fx.Cave.bite(holder, floor_at + way * reach + Vector3.UP * 0.6, yaw, 0.65, colour)
		&"pincer":
			Fx.Cave.bite(holder, floor_at + way * reach + Vector3.UP * 0.8, yaw, 1.25, colour)
		&"sting":
			needle(holder, floor_at + way * body + Vector3.UP * 1.0, yaw, 1.1, colour)
		&"sweep":
			Fx.Cave.arc(holder, floor_at + Vector3.UP * 1.2, yaw, reach + 0.4, Color(colour, 0.85), 140.0, 0.3, 0.38, 0.22)
		&"gore":
			Fx.Cave.arc(holder, floor_at + Vector3.UP * 0.4, yaw, reach, Color(colour, 0.8), 90.0, 0.0, 0.3, 0.18)
			Fx.dust(holder, floor_at + way * reach, 0.45, 5)
		&"splat":
			Fx.ring(holder, floor_at + way * reach, body * 1.5, Color(colour, 0.8), 0.25, 0.3)
			_sparks(holder, floor_at + way * reach + Vector3.UP * 0.2, 6, 2.6, colour)
		&"puff":
			Fx.Cave.cloud(holder, floor_at + way * reach + Vector3.UP * 0.8, 0.35, 6, 0.3, Color(colour, 0.9))
		&"fist":
			# The ground answers the weight of it.
			var at := floor_at + way * (reach + 0.2)
			Fx.ring(holder, at, body * 1.3, Color(Fx.ASH, 0.75), 0.28, 0.25)
			Fx.dust(holder, at, body * 0.6, 6)
			Fx.rocks(holder, at + Vector3.UP * 0.2, 3, body, 0.15 * body, floor_at.y, 0.45)
	return true


## The spark where unit's blow lands: on the commander, or on the face of what it is hacking at.
static func impact(unit: Enemy, hero: Node3D = null) -> void:
	var yaw := unit.rotation.y
	var at := unit.global_position + Vector3(sin(yaw), 0.0, cos(yaw)) * (unit.data.agent_radius + 0.8)
	if hero != null:
		at = hero.global_position
	spark(unit.get_parent(), at + Vector3.UP * 0.9, COLOURS.get(KINDS.get(unit.data.id, &""), Fx.FIRE),
			0.5 + unit.data.agent_radius * 0.5)


static func spark(holder: Node, at: Vector3, colour: Color, size := 1.0) -> void:
	CoopMode.echo(&"blow_fx", &"spark", [holder, at, colour, size])
	Fx.flash(holder, at, colour, size, 0.13)
	_sparks(holder, at, 5, 3.0, colour)


## Three parallel scratches swept across the front.
static func claw(holder: Node, at: Vector3, yaw: float, reach: float, colour: Color) -> void:
	CoopMode.echo(&"blow_fx", &"claw", [holder, at, yaw, reach, colour])
	for i in 3:
		Fx.Cave.arc(holder, at + Vector3.UP * (0.24 * i - 0.24), yaw, reach - 0.05 * absf(i - 1.0), colour, 85.0, 0.6,
				0.12, 0.2)


## A thin streak stabbed out along yaw.
static func needle(holder: Node, at: Vector3, yaw: float, length: float, colour: Color) -> void:
	CoopMode.echo(&"blow_fx", &"needle", [holder, at, yaw, length, colour])
	var root := Fx.Cave._root(holder, at)
	root.rotation.y = yaw
	var material := Fx.Cave.glow_material(colour)
	var streak := Fx.Cave._mesh(root, _needle_mesh(), material)
	streak.scale = Vector3(1.0, 1.0, length * 0.3)
	var tween := streak.create_tween().set_parallel()
	tween.tween_property(streak, "scale:z", length, 0.09).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.18).set_ease(Tween.EASE_IN)
	Fx.Cave._free_after(root, 0.22)


## Two crossed slivers from the origin to one metre along z, sharp at the tip.
static func _needle_mesh() -> ArrayMesh:
	if _needle != null:
		return _needle
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tail := Vector3.ZERO
	var tip := Vector3(0.0, 0.0, 1.0)
	for side: Vector3 in [Vector3(0.09, 0.0, 0.0), Vector3(0.0, 0.09, 0.0)]:
		var middle := Vector3(0.0, 0.0, 0.65)
		for point: Array in [[tail, 0.0], [middle + side, 0.9], [tip, 1.0], [tail, 0.0], [tip, 1.0], [middle - side, 0.9]]:
			tool.set_color(Color(1.0, 1.0, 1.0, point[1]))
			tool.add_vertex(point[0])
	_needle = tool.commit()
	return _needle


## Sparks only while the particle limit of the Graphics tab has room for them.
static func _sparks(holder: Node, at: Vector3, count: int, speed: float, colour: Color) -> void:
	if ParticleBudget.has_room(holder.get_tree(), count, true):
		Fx.embers(holder, at, count, speed, colour, 0.35)


static func _room(at_hero: bool) -> bool:
	var now := Engine.get_physics_frames() / WINDOW
	if now != _window:
		_window = now
		_drawn = 0
	_drawn += 1
	return at_hero or _drawn <= MOST
