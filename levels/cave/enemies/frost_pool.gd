extends Node3D
## The frozen ground a big slime or the ice golem leaves: slows the commander and its allies that stand on it,
## hurts nothing, and melts away on its own. It freezes outward from where the slime burst, with crystals round the rim
## and cold mist drifting off it.

const CaveEnemy := preload("res://levels/cave/enemies/cave_enemy.gd")
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const POOL := preload("res://levels/cave/enemies/fx/cave_pool.gdshader")
const DATA: FrostPoolData = preload("res://data/config/frost_pool.tres")
const SPREAD_SECONDS := 0.35
const MELT_SECONDS := 1.5
const CRYSTALS := 13

## Set before it enters the tree to freeze a smaller or wider patch.
var radius: float = DATA.radius
## Left by a unit that fights for the commander: it slows the wild units instead.
var for_ally := false

var _left: float = DATA.seconds
var _material := ShaderMaterial.new()
var _crystals: Array[MeshInstance3D] = []
var _mist: CPUParticles3D


func _ready() -> void:
	add_to_group(&"frost_pool")
	_material.shader = POOL
	_material.set_shader_parameter(&"seed", randf() * 20.0)
	_material.set_shader_parameter(&"spread", 0.1)
	var plane := PlaneMesh.new()
	# The sheet's ragged edge lies at about 0.8 of the plane's half.
	plane.size = Vector2.ONE * radius * 2.5
	var sheet := MeshInstance3D.new()
	sheet.mesh = plane
	sheet.material_override = _material
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.position.y = 0.05
	add_child(sheet)
	create_tween().tween_property(_material, "shader_parameter/spread", 1.0, SPREAD_SECONDS) \
			.from(0.1).set_ease(Tween.EASE_OUT)
	for i in CRYSTALS:
		_add_crystal(TAU * i / CRYSTALS + randf_range(-0.2, 0.2))
	_mist = Fx._particles(14, 1.6, 0.9, Fx.FROST)
	_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_mist.emission_sphere_radius = radius * 0.75
	_mist.direction = Vector3.UP
	_mist.spread = 20.0
	_mist.flatness = 0.0
	_mist.initial_velocity_min = 0.2
	_mist.initial_velocity_max = 0.55
	_mist.position.y = 0.1
	_mist.scale = Vector3(1.0, 0.35, 1.0)
	add_child(_mist)
	_mist.emitting = true


func _add_crystal(turn: float) -> void:
	var out := Vector3(cos(turn), 0.0, sin(turn))
	var crystal := MeshInstance3D.new()
	crystal.mesh = Fx.spike_mesh()
	crystal.material_override = Fx.ice_material()
	crystal.position = out * radius * randf_range(0.72, 0.98)
	crystal.basis = Basis(out.cross(Vector3.DOWN).normalized(), randf_range(0.2, 0.6))
	var tall := randf_range(0.25, 0.75)
	var full := Vector3(tall * 0.45, tall, tall * 0.45)
	crystal.scale = Vector3.ONE * 0.01
	add_child(crystal)
	var tween := crystal.create_tween()
	tween.tween_interval(randf_range(0.1, SPREAD_SECONDS))
	tween.tween_property(crystal, "scale", full, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_crystals.append(crystal)


func _physics_process(delta: float) -> void:
	_left -= delta * TimeManager.arena_scale
	if _left <= 0.0:
		queue_free()
		return
	if _left < MELT_SECONDS:
		var fade := _left / MELT_SECONDS
		_material.set_shader_parameter(&"fade", fade)
		_mist.emitting = false
		for crystal in _crystals:
			crystal.position.y = -(1.0 - fade) * 0.8
	for foe in BattleSide.foes(get_tree(), for_ally):
		var away := foe.global_position - global_position
		if absf(away.y) <= 1.0 and Vector2(away.x, away.z).length() <= radius:
			CaveEnemy.slow_commander(foe, DATA.slow, 0.3)
