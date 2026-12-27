extends Node3D
## The three arrows of an elite frost archer. They fly low along the strips that warned of them, and ice bursts out of
## the floor behind each. Whoever is in the way is hurt and slowed once, however many of the arrows find it.

const CaveEnemy := preload("res://levels/cave/enemies/cave_enemy.gd")
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const SPIKE_GAP := 0.9
const BODY := 0.4

var _source: Enemy
var _numbers: FrostArcherData
var _ways: Array[Vector3] = []
var _damage := 0
var _for_ally := false
var _gone := 0.0
var _spiked := 0.0
var _shafts: Array[MeshInstance3D] = []
var _met: Array[Node3D] = []


## Call before it is added to the tree.
func setup(source: Enemy, numbers: FrostArcherData, ways: Array[Vector3], damage: int) -> void:
	_source = source
	_numbers = numbers
	_ways = ways
	_damage = damage
	_for_ally = BattleSide.is_ally(source)


func _ready() -> void:
	add_to_group(&"enemy_skill_object")
	var box := BoxMesh.new()
	box.size = Vector3(0.07, 0.07, 1.3)
	var material := Fx.glow_material(Fx.FROST)
	for way in _ways:
		var shaft := MeshInstance3D.new()
		shaft.mesh = box
		shaft.material_override = material
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shaft.basis = Basis.looking_at(way, Vector3.UP)
		add_child(shaft)
		_shafts.append(shaft)


func _physics_process(delta: float) -> void:
	var before := _gone
	_gone = minf(_gone + _numbers.fan_speed * delta * TimeManager.arena_scale_for(self), _numbers.fan_reach)
	for i in _ways.size():
		_shafts[i].position = _ways[i] * _gone + Vector3.UP * lerpf(1.2, 0.3, _gone / _numbers.fan_reach)
	while _spiked + SPIKE_GAP <= _gone:
		_spiked += SPIKE_GAP
		for way in _ways:
			Fx.spikes(get_parent(), global_position + way * _spiked, _numbers.fan_width * 0.3, 3, 1.1, 0.0, 0.7)
	for foe in BattleSide.foes(get_tree(), _for_ally):
		if not _met.has(foe) and _meets(foe, before):
			_met.append(foe)
			if SkillEnemy.hurt_commander(foe, _damage, _numbers.damage_type,
					_source if is_instance_valid(_source) else null, 0.0, foe.global_position - global_position, false, true):
				CaveEnemy.slow_commander(foe, _numbers.fan_slow, _numbers.fan_slow_seconds)
				Fx.flash(get_parent(), foe.global_position + Vector3.UP, Fx.FROST, 2.4)
	if _gone >= _numbers.fan_reach:
		queue_free()


func _meets(foe: Node3D, before: float) -> bool:
	var offset := foe.global_position - global_position
	offset.y = 0.0
	for way in _ways:
		var along := offset.dot(way)
		if along >= before - BODY and along <= _gone + BODY \
				and (offset - way * along).length() <= _numbers.fan_width * 0.5:
			return true
	return false
