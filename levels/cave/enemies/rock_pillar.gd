extends Node3D
## A spire of rock dropped from the roof into the shield boss's fight: something for its charge to
## crash into. Only the commander bumps into it; the enemies walk past. A ring of stun stars turns
## over its top, so the player reads what it is for before the first crash; it flares when the
## boss lines a charge up on it.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const Rubble := preload("res://levels/cave/enemies/ice_rubble.gd")
const RADIUS := 0.8
const FALL_SECONDS := 0.7
## The layer only the commander reads (the town gate's).
const COMMANDER_ONLY := 256

## Metres above its foot the stars turn at.
const STARS_HEIGHT := 3.6

var _rock: Node3D
var _stars: Node3D


func _ready() -> void:
	_rock = Node3D.new()
	add_child(_rock)
	for piece: Array in [[Vector3.ZERO, 3.2, 1.5, 0.0], [Vector3(0.55, 0.0, 0.25), 1.7, 0.9, 0.35],
			[Vector3(-0.45, 0.0, -0.4), 2.1, 0.95, -0.3], [Vector3(-0.3, 0.0, 0.55), 1.1, 0.7, 0.2]]:
		var spike := MeshInstance3D.new()
		spike.mesh = Fx.spike_mesh()
		spike.material_override = Rubble.stone()
		spike.position = piece[0]
		spike.basis = (Basis(Vector3.BACK, piece[3]) * Basis(Vector3.UP, randf() * TAU)) \
				.scaled_local(Vector3(piece[2], piece[1], piece[2]))
		_rock.add_child(spike)
	_rock.position.y = 12.0
	var fall := _rock.create_tween()
	fall.tween_property(_rock, "position:y", 0.0, FALL_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(_land)


func _land() -> void:
	var holder := get_parent()
	Fx.ring(holder, global_position, 1.8, Fx.PALE, 0.35)
	Fx.cracks(holder, global_position, 1.3, 2.0)
	Rubble.burst(holder, global_position, 6, 2.6, 0.18)
	var body := StaticBody3D.new()
	body.collision_layer = COMMANDER_ONLY
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = RADIUS * 0.8
	cylinder.height = 3.0
	shape.shape = cylinder
	shape.position.y = 1.5
	body.add_child(shape)
	add_child(body)
	for hero in get_tree().get_nodes_in_group(&"commander"):
		if hero is CharacterBody3D:
			(hero as CharacterBody3D).collision_mask |= COMMANDER_ONLY
	_stars = StunStars.new()
	add_child(_stars)
	_stars.position = Vector3.UP * STARS_HEIGHT
	_stars.scale = Vector3.ONE * 0.85


## The boss has lined a charge up on it: it flashes and its stars swell.
func flare() -> void:
	CoopMode.repeat(self, &"flare", [])
	Fx.flash(get_parent(), global_position + Vector3.UP * 2.0, Color(1.0, 0.85, 0.35), 3.2, 0.5)
	if is_instance_valid(_stars):
		var swell := _stars.create_tween()
		swell.tween_property(_stars, "scale", Vector3.ONE * 1.5, 0.15)
		swell.tween_property(_stars, "scale", Vector3.ONE * 0.85, 0.6)


func shatter() -> void:
	CoopMode.repeat(self, &"shatter", [])
	var holder := get_parent()
	Rubble.burst(holder, global_position + Vector3.UP, 14, 5.0, 0.35)
	Fx.cloud(holder, global_position + Vector3.UP * 0.6, 1.4, 14, 1.2, Fx.FROST)
	queue_free()
