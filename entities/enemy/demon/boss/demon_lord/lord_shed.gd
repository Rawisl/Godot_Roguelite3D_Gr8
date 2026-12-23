extends Node3D
## The plates that burst off the Demon Lord as a stage begins: the very meshes of its armour, thrown out from its
## middle, turning over once and gone before they lie still. Only a picture, no bodies.

const LIFE := 0.9
const SHRINK_TIME := 0.25
const OUT_SPEED := 4.5
const UP_SPEED := 4.0
const FALL := 13.0
const SPIN := 2.4

var _pieces: Array[MeshInstance3D] = []
var _speeds: Array[Vector3] = []
var _turns: Array[Vector3] = []
var _age := 0.0


## In the tree already. Takes a copy of each plate as it stands on the lord now.
func throw_off(plates: Array[MeshInstance3D], middle: Vector3) -> void:
	name = "ShedPlates"
	for plate in plates:
		var piece := MeshInstance3D.new()
		piece.mesh = plate.mesh
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
		piece.global_transform = plate.global_transform
		var out := (plate.global_transform * plate.get_aabb().get_center() - middle) * Vector3(1.0, 0.0, 1.0)
		out = out.normalized() if out.length_squared() > 0.01 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		_pieces.append(piece)
		_speeds.append(out * OUT_SPEED * randf_range(0.7, 1.2) + Vector3.UP * UP_SPEED * randf_range(0.7, 1.2))
		_turns.append(out.cross(Vector3.DOWN) * SPIN * randf_range(0.6, 1.3))


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _age >= LIFE:
		queue_free()
		return
	var size := clampf((LIFE - _age) / SHRINK_TIME, 0.01, 1.0)
	for i in _pieces.size():
		_speeds[i] += Vector3.DOWN * FALL * delta
		var turned := _pieces[i].global_basis.orthonormalized()
		if _turns[i].length_squared() > 0.0:
			turned = Basis(_turns[i].normalized(), _turns[i].length() * delta) * turned
		_pieces[i].global_transform = Transform3D(turned.scaled(Vector3.ONE * size), _pieces[i].global_position + _speeds[i] * delta)
