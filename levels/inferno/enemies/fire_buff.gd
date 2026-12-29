extends Node
## A demon set alight by the flame elemental: faster and harder for a while. Its edges burn, a turning
## mark lies under it and three motes of fire go round it.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const RIM := preload("res://levels/inferno/enemies/fx/buff_rim.gdshader")
const RUNE := preload("res://levels/inferno/enemies/fx/buff_rune.gdshader")
const LASTS := 6.0
const SPEED := 1.35
const DAMAGE := 1.4
## Seconds it takes to go out at the end.
const FADE := 0.8

var _left := LASTS
var _added := 0
## The unit's speed_multiplier as the fire left it.
var _sped := 0.0
var _rim := ShaderMaterial.new()
var _rune := ShaderMaterial.new()
var _meshes: Array[MeshInstance3D] = []
var _mark: MeshInstance3D
var _motes: Node3D


func _ready() -> void:
	var unit := get_parent() as Enemy
	unit.speed_multiplier *= SPEED
	_sped = unit.speed_multiplier
	_added = roundi(unit.scaled_damage * (DAMAGE - 1.0))
	unit.scaled_damage += _added
	var wide: float = unit.data.agent_radius
	_rim.shader = RIM
	var model := unit.get_node_or_null(^"Model")
	if model != null:
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if mesh.material_overlay == null:
				mesh.material_overlay = _rim
				_meshes.append(mesh)
	_rune.shader = RUNE
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * (wide * 3.6)
	_mark = MeshInstance3D.new()
	_mark.mesh = disc
	_mark.material_override = _rune
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.position.y = 0.08
	unit.add_child(_mark)
	_motes = Node3D.new()
	_motes.position.y = 1.0
	unit.add_child(_motes)
	for i in 3:
		var turn := TAU * i / 3.0
		var mote := Node3D.new()
		mote.position = Vector3(cos(turn), 0.25 * i - 0.25, sin(turn)) * Vector3(wide * 1.5, 1.0, wide * 1.5)
		_motes.add_child(mote)
		var ball := SphereMesh.new()
		ball.radius = 0.11
		ball.height = 0.3
		ball.radial_segments = 6
		ball.rings = 3
		Fx.Cave._mesh(mote, ball, Fx.Cave.glow_material(Color(1.0, 0.75, 0.2, 0.95), false))
		var tail := Fx.rising(0.05, 8, Fx.FIRE, 0.35, 0.18)
		tail.local_coords = false
		mote.add_child(tail)
	Fx.flash(unit.get_parent(), unit.global_position + Vector3.UP, Fx.GOLD, wide * 3.0, 0.25)
	Fx.ring(unit.get_parent(), unit.global_position, wide * 2.2, Fx.GOLD, 0.35, 0.25)
	Fx.embers(unit.get_parent(), unit.global_position + Vector3.UP * 0.3, 16, 4.0, Fx.GOLD)


## Whoever lit it is gone: it fades out now.
func put_out() -> void:
	_left = minf(_left, FADE * 0.5)


func _physics_process(delta: float) -> void:
	var unit := get_parent() as Enemy
	_left -= delta * TimeManager.arena_scale_for(unit)
	if _left > 0.0 and not unit.is_dead:
		_motes.rotation.y += delta * 4.5
		var bright := clampf(_left / FADE, 0.0, 1.0)
		_rim.set_shader_parameter(&"fade", bright)
		_rune.set_shader_parameter(&"fade", bright)
		return
	# A frenzy sets the multiplier afresh, the haste already gone from it.
	if is_equal_approx(unit.speed_multiplier, _sped):
		unit.speed_multiplier /= SPEED
	unit.scaled_damage -= _added
	for mesh in _meshes:
		if is_instance_valid(mesh) and mesh.material_overlay == _rim:
			mesh.material_overlay = null
	_mark.queue_free()
	_motes.queue_free()
	queue_free()
