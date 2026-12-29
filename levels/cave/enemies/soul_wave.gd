extends "res://levels/cave/enemies/flying_hazard.gd"
## What an elite haunted armour's shield throws back: a wall of soul fire, as wide as its strip, rolling out along
## it. It hurts and shoves whoever it meets.

const SOUL := Color(0.3, 0.85, 1.0)
## Half the angle of the crescent, and the heights of its two crests.
const ARC := 1.1
const CRESTS: Array[float] = [0.35, 1.25]
const TRAIL_GAP := 0.6

var _body: Node3D


## Call before it is added to the tree. from is where the warned strip starts.
func setup(source: Enemy, numbers: HauntedArmourData, from: Vector3, way: Vector3, damage: int, size := 1.0) -> void:
	_launch(source, from, [way], numbers.soul_speed, numbers.soul_reach, numbers.soul_width * size, damage,
			numbers.damage_type)
	_knockback = numbers.soul_knockback


func _build() -> void:
	_body = Node3D.new()
	_body.rotation.y = atan2(_ways[0].x, _ways[0].z)
	add_child(_body)
	# A crescent whose tips are as far apart as the strip is wide, its belly leading.
	var radius := _half_width / sin(ARC)
	var mesh := Fx._band(PI / 2.0 - ARC, PI / 2.0 + ARC, 0.55, 1.0, true)
	var material := Fx.glow_material(Color(SOUL, 0.9))
	for height in CRESTS:
		var crest := _add_mesh(_body, mesh, material)
		crest.scale = Vector3.ONE * radius
		crest.position = Vector3(0.0, height, -radius)


func _travel(_before: float) -> void:
	_body.position = _ways[0] * _gone
	while _next_mark(TRAIL_GAP):
		Fx.cloud(get_parent(), _from + _ways[0] * _marked + Vector3.UP * 0.5, _half_width * 0.7, 6, 0.6, SOUL)


func _landed(foe: Node3D) -> void:
	Fx.flash(get_parent(), foe.global_position + Vector3.UP, SOUL, 3.0, 0.3)
	EventBus.screen_shake_requested.emit(0.25, &"cave_enemy")
