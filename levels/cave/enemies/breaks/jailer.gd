extends "res://levels/cave/enemies/break_fx.gd"
## Cai Ngục: it is chained down and tears free. Chains shoot out of the floor and catch hold of it,
## drawing taut and glowing hot as it strains; at the burst they all snap and their links fly.

const ChainFx := preload("res://levels/cave/enemies/chain_fx.gd")
## The bone each chain catches, and where that is without one.
const HOLDS := [["upperarm.l", Vector3(0.9, 2.6, 0.0)], ["upperarm.r", Vector3(-0.9, 2.6, 0.0)],
		["chest", Vector3(0.0, 2.3, -0.3)], ["wrist.l", Vector3(1.3, 1.6, 0.4)], ["wrist.r", Vector3(-1.3, 1.6, 0.4)],
		["hips", Vector3(0.0, 1.2, -0.3)]]
## Round the boss, degrees from its front, where each chain comes out of the floor.
const FROM := [70.0, -70.0, 160.0, 35.0, -35.0, 200.0]
const PIECES_PER_CHAIN := 6

var _chains: Array[Dictionary] = []
var _kit: Array[Dictionary]
var _ground: ShaderMaterial


func _build() -> void:
	_kit = Pieces.kit(&"jailer", _boss, _color)
	var spike := {"mesh": Fx.spike_mesh(), "basis": Basis(), "material": _kit[0].material, "longest": 0.9}
	var front := _boss.global_basis.z
	var model := _boss.get_node_or_null(^"Model") as Node3D
	if model != null:
		front = model.global_basis.z
	var faced := atan2(front.x, front.z)
	for i in HOLDS.size():
		var turn := faced + deg_to_rad(FROM[i])
		var anchor := Vector3(sin(turn), 0.0, cos(turn)) * 3.9 * _size
		var chain := ChainFx.new()
		chain.with_hook = false
		add_child(chain)
		var iron := chain.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
		iron.emission_enabled = true
		iron.emission = _color
		var stake := _piece(spike, 1.0, Vector3(0.8, 1.0, 0.8))
		var node := stake.node as Node3D
		node.position = anchor + Vector3.UP * 0.2 * _size
		node.scale = Vector3.ZERO
		_chains.append({"node": chain, "iron": iron, "anchor": anchor, "stake": stake, "late": 0.03 + 0.09 * i,
				"at": anchor, "caught": false})
	_ground = _floor(11.0)
	_ground.set_shader_parameter(&"strength", 0.0)


func _tick_charge(_delta: float) -> void:
	for i in _chains.size():
		var chain := _chains[i]
		var thrown: float = clampf((_charge - chain.late) / 0.1, 0.0, 1.0)
		if thrown <= 0.0:
			continue
		var hold := _bone(HOLDS[i][0], HOLDS[i][1])
		# Shaking harder as it pulls.
		var shake := Vector3(sin(_time * 47.0 + i), sin(_time * 39.0 + i * 2.0), sin(_time * 53.0 + i * 3.0)) \
				* 0.07 * _charge * _size
		var anchor: Vector3 = chain.anchor
		chain.at = anchor.lerp(hold + shake, thrown)
		(chain.node as ChainFx).span(global_position + anchor, global_position + (chain.at as Vector3))
		(chain.iron as StandardMaterial3D).emission_energy_multiplier = 0.1 + 2.2 * _charge * _charge
		var stake := chain.stake.node as Node3D
		stake.scale = (chain.stake.shape as Vector3) * _size * _pop(thrown)
		if thrown >= 1.0 and not chain.caught:
			chain.caught = true
			_sparks(chain.at, 14, 0.15, 2.0, 5.0, 80.0, -9.0)


func _burst() -> void:
	for chain in _chains:
		(chain.node as ChainFx).hide_all()
		var anchor: Vector3 = chain.anchor
		var end: Vector3 = chain.at
		var side := anchor.cross(Vector3.UP).normalized()
		for i in PIECES_PER_CHAIN:
			var u := (i + 0.5) / PIECES_PER_CHAIN
			var link := _piece(_kit[0], randf_range(0.7, 1.1))
			(link.node as Node3D).position = anchor.lerp(end, u)
			# Whipped away from the body, harder nearer to it.
			_throw(link, anchor.normalized() * (2.0 + 9.0 * u) + side * randf_range(-4.0, 4.0)
					+ Vector3.UP * randf_range(2.0, 4.0 + 6.0 * u))
		_throw(chain.stake, anchor.normalized() * 3.0 + Vector3.UP * randf_range(6.0, 9.0))
		_sparks(end, 22, 0.2, 4.0, 10.0, 130.0, -12.0)
	# The iron that grows on it follows the four links in the kit; links again when that did not load.
	var first := 4 if _kit.size() > 4 else 0
	for i in 8:
		var iron := _piece(_kit[first + i % (_kit.size() - first)], randf_range(0.7, 1.2))
		(iron.node as Node3D).position = _chest()
		var turn := TAU * i / 8.0
		_throw(iron, Vector3(cos(turn) * 7.0, randf_range(3.0, 8.0), sin(turn) * 7.0))
	_dust(30, 9.0)


func _tick_burst(_delta: float) -> void:
	_ground.set_shader_parameter(&"wave", _out(0.45) if _since < 0.45 else -1.0)
