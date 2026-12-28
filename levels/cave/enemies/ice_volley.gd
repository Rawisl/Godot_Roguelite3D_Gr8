extends "res://levels/cave/enemies/flying_hazard.gd"
## The three arrows of an elite frost archer. They fly low along the strips that warned of them, and ice bursts out of
## the floor behind each. Whoever is in the way is hurt and slowed once, however many of the arrows find it.

const SPIKE_GAP := 0.9
## The arrows come down from the bow to skim the floor at the end of their way.
const BOW_HEIGHT := 1.2
const END_HEIGHT := 0.3

var _numbers: FrostArcherData
var _shafts: Array[MeshInstance3D] = []


## Call before it is added to the tree. from is where the warned strips start.
func setup(source: Enemy, numbers: FrostArcherData, from: Vector3, ways: Array[Vector3], damage: int,
		size := 1.0) -> void:
	_numbers = numbers
	_launch(source, from, ways, numbers.fan_speed, numbers.fan_reach, numbers.fan_width * size, damage,
			numbers.damage_type)


func _build() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.07, 0.07, 1.3)
	var material := Fx.glow_material(Fx.FROST)
	for way in _ways:
		var shaft := _add_mesh(self, box, material)
		shaft.basis = Basis.looking_at(way, Vector3.UP)
		_shafts.append(shaft)


func _travel(_before: float) -> void:
	for i in _ways.size():
		_shafts[i].position = _ways[i] * _gone + Vector3.UP * lerpf(BOW_HEIGHT, END_HEIGHT, _gone / _reach)
	while _next_mark(SPIKE_GAP):
		for way in _ways:
			Fx.spikes(get_parent(), _from + way * _marked, _half_width * 0.6, 3, 1.1, 0.0, 0.7)


func _landed(foe: Node3D) -> void:
	CaveEnemy.slow_commander(foe, _numbers.fan_slow, _numbers.fan_slow_seconds)
	Fx.flash(get_parent(), foe.global_position + Vector3.UP, Fx.FROST, 2.4)
