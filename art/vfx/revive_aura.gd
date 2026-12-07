extends Node3D
## The aura lights up on revival, while the buff can still be waiting in town. It stays out of the
## commander's white hit flash: the flash overlay would paint the whole square under the ring.

const FIRE_RING := preload("res://art/shaders/revive_fire_ring.gdshader")
const RING_RADIUS := 0.86
const EMBER_COUNT := 40
const COLORS := {
	&"NORMAL": Color("#ff9e36"),
	&"BOSS": Color("#f04173"),
	&"ARMOR": Color("#47d6ff"),
}

var _ring_material := ShaderMaterial.new()
var _embers := CPUParticles3D.new()
var _elapsed := 0.0


func _ready() -> void:
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.8, 2.8)
	var ring := MeshInstance3D.new()
	ring.mesh = plane
	ring.position.y = 0.07
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_material.shader = FIRE_RING
	_ring_material.set_shader_parameter(&"radius", RING_RADIUS)
	ring.material_override = _ring_material
	add_child(ring)
	_make_embers()
	EventBus.revive_buff_changed.connect(_on_buff_changed)
	EventBus.commander_died.connect(_clear)
	EventBus.run_started.connect(_clear)
	EventBus.run_ended.connect(_clear.unbind(2))
	_clear()


func _process(delta: float) -> void:
	_elapsed += delta
	_ring_material.set_shader_parameter(&"elapsed", _elapsed)


func _make_embers() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var spark := QuadMesh.new()
	spark.size = Vector2(0.09, 0.125)
	spark.material = material
	var points := PackedVector3Array()
	for index in EMBER_COUNT:
		var angle := TAU * index / EMBER_COUNT
		points.append(Vector3(cos(angle) * RING_RADIUS, 0.08, sin(angle) * RING_RADIUS))
	_embers.mesh = spark
	_embers.emitting = false
	_embers.amount = EMBER_COUNT
	_embers.lifetime = 1.1
	_embers.lifetime_randomness = 0.35
	_embers.local_coords = true
	_embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	_embers.emission_points = points
	_embers.direction = Vector3.UP
	_embers.spread = 24.0
	_embers.gravity = Vector3(0, 0.32, 0)
	_embers.initial_velocity_min = 0.42
	_embers.initial_velocity_max = 1.46
	_embers.scale_amount_min = 0.7
	_embers.scale_amount_max = 1.2
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color.WHITE, Color(1, 1, 1, 0.0)])
	_embers.color_ramp = fade
	add_child(_embers)


func _on_buff_changed(buff: StringName, _seconds_left: float, _running: bool) -> void:
	_set_buff(buff)


func _set_buff(buff: StringName) -> void:
	if not COLORS.has(buff):
		_clear()
		return
	var color: Color = COLORS[buff]
	_ring_material.set_shader_parameter(&"fire_color", color)
	_embers.color = color.lightened(0.28)
	_embers.emitting = true
	show()
	set_process(true)


func _clear() -> void:
	hide()
	set_process(false)
	_embers.restart()
	_embers.emitting = false
	_elapsed = 0.0
