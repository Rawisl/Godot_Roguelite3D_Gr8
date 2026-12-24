class_name FrostCrust
extends MeshInstance3D
## The ice that has grown over the blade of the ice sword: a rough, broken shell round the steel with crystals
## standing off its edges, every face lighter or darker than the next (frost_sword_crust.gdshader). Part of the
## sword's blade scene, in the blade's own axes: Y along it, X across, Z through it.

## Where the ice starts above the guard, where it begins to draw in to the point, and where it ends.
@export var from_y := 0.5
@export var shoulder_y := 1.95
@export var to_y := 2.16
## Half the width and half the thickness of the shell.
@export var half := Vector2(0.185, 0.085)
@export var rows := 15
## Share of the shell's faces that are missing, so the steel shows.
@export_range(0.0, 1.0) var gaps := 0.2
@export var crystals := 34
## Length of a crystal, in the same units.
@export var lengths := Vector2(0.09, 0.27)


func _ready() -> void:
	mesh = _build()


func _build() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tool_ := IceCrystals.begin()
	var corners: Array[PackedVector3Array] = []
	for row in rows + 1:
		var share := float(row) / rows
		var y := lerpf(from_y, to_y, share) + (rng.randf_range(-0.035, 0.035) if row > 0 and row < rows else 0.0)
		var ring := PackedVector3Array()
		for i in 6:
			var turn := TAU * i / 6.0
			var lump := rng.randf_range(0.86, 1.3)
			ring.append(Vector3(cos(turn) * half.x * lump, 0.0, sin(turn) * half.y * lump * 1.15) * _width(y) + Vector3(0.0, y + rng.randf_range(-0.03, 0.03), 0.0))
		corners.append(ring)
	for row in rows:
		for i in 6:
			if rng.randf() < gaps:
				continue
			var j := (i + 1) % 6
			var a := corners[row]
			var b := corners[row + 1]
			var uv := Vector2(float(row) / rows, float(row + 1) / rows)
			# Two flat triangles of their own shade: hewn, not smooth.
			IceCrystals.face(tool_, [a[i], a[j], b[i]], [Vector2(0, uv.x), Vector2(1, uv.x), Vector2(0, uv.y)], Vector3.ZERO, Vector3.UP, Vector2(0.0, rng.randf()))
			IceCrystals.face(tool_, [b[i], a[j], b[j]], [Vector2(0, uv.y), Vector2(1, uv.x), Vector2(1, uv.y)], Vector3.ZERO, Vector3.UP, Vector2(0.0, rng.randf()))
	for i in crystals:
		var y := lerpf(from_y, to_y - 0.12, (i + rng.randf()) / crystals)
		var side := 1.0 if i % 2 == 0 else -1.0
		var foot := Vector3(side * half.x * _width(y) * rng.randf_range(0.55, 0.95), y, half.y * rng.randf_range(-0.6, 0.6))
		var way := Vector3(side * rng.randf_range(0.35, 0.95), 1.0, rng.randf_range(-0.55, 0.55)).normalized()
		var long := rng.randf_range(lengths.x, lengths.y)
		IceCrystals.add(tool_, foot, way * long, long * rng.randf_range(0.14, 0.22) + 0.012, 1.0, rng, 4)
	return tool_.commit()


## Share of the full width at a height: the shell follows the blade to its point.
func _width(y: float) -> float:
	return 1.0 if y <= shoulder_y else lerpf(1.0, 0.18, clampf((y - shoulder_y) / maxf(to_y - shoulder_y, 0.001), 0.0, 1.0))
