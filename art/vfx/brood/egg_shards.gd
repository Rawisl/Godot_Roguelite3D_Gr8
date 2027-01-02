class_name EggShards
extends MultiMeshInstance3D
## Pieces of a dragon's egg that fly apart as it hatches, fall, lie a moment and sink away. Only a picture. Runs on arena
## time.

const SHELL := preload("res://art/materials/brood_queen_egg_piece.tres")
const PIECES := 11
const PULL := 14.0
const LIE_UNTIL := 1.5
const GONE_AT := 2.0

var _age := 0.0
var _from := Vector3.ZERO
## [velocity, turn axis, turns a second, size] of each.
var _facts: Array[Array] = []


static func fly(parent: Node, at: Vector3) -> EggShards:
	CoopMode.echo(&"egg_shards", &"fly", [parent, at])
	var shards := EggShards.new()
	shards.name = "EggShards"
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = AbyssShapes.slab()
	many.instance_count = PIECES
	shards.multimesh = many
	shards.material_override = SHELL
	shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shards.extra_cull_margin = 6.0
	for i in PIECES:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / PIECES + randf_range(-0.2, 0.2))
		shards._facts.append([out * randf_range(1.5, 3.8) + Vector3.UP * randf_range(2.5, 6.0), out.cross(Vector3.UP), randf_range(4.0, 11.0), randf_range(0.28, 0.52)])
	shards._from = at
	parent.add_child(shards)
	shards._show()
	return shards


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= GONE_AT:
		queue_free()
		return
	_show()


func _show() -> void:
	for i in PIECES:
		var fact := _facts[i]
		var speed: Vector3 = fact[0]
		# Second it comes down at.
		var falls := (speed.y + sqrt(speed.y * speed.y + 2.0 * PULL * maxf(_from.y - 0.08, 0.0))) / PULL
		var seconds := minf(_age, falls)
		var at := _from + speed * seconds + Vector3.DOWN * 0.5 * PULL * seconds * seconds
		at.y -= smoothstep(LIE_UNTIL, GONE_AT, _age) * 0.25
		multimesh.set_instance_transform(i, Transform3D(Basis(fact[1], (fact[2] as float) * seconds).scaled(Vector3.ONE * (fact[3] as float)), at))
