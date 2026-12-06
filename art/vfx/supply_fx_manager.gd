class_name SupplyFxManager
extends Node
## Visuals for the carried shop items:
## - potion: a lime smoke aura around the commander and three plus icons that pop up one after
##   another, grow and float above its head before fading (about 1 s in all)
## - scroll: a turning circle on the ground for the whole cast; near the end it closes in while
##   the commander sinks. On arrival in the quarter the same circle opens again, quicker.
## Listens to EventBus only; the commander plays its own sink and rise clips.

@export_group("Potion")
@export var plus_material: ShaderMaterial = preload("res://art/materials/heal_plus.tres")
@export var smoke_material: ShaderMaterial = preload("res://art/materials/heal_smoke.tres")
@export var smoke_color := Color(0.55, 1.0, 0.25, 0.55)
@export var plus_count := 3
## Seconds between two plus icons.
@export var plus_stagger := 0.2
## Seconds one plus icon lives.
@export var plus_life := 0.6
## Full size of a plus icon, in metres.
@export var plus_size := 0.42
## Height a plus icon starts at and the height it ends at, above the commander's feet.
@export var plus_start_height := 0.9
@export var plus_end_height := 2.1
@export var plus_spread := 0.45

@export_group("Scroll circle")
@export var circle_material: ShaderMaterial = preload("res://art/materials/travel_circle.tres")
@export var circle_radius := 1.0
@export var circle_lift := 0.04
## Turns per second.
@export var circle_spin_speed := 0.35
## Seconds before the end of the cast when the circle starts to close in.
@export var circle_close_time := 0.5
## Length of the opening on arrival.
@export var arrive_time := 0.35
@export var fade_time := 0.15

enum CirclePhase { NONE, CASTING, CLOSING, CANCELLED, OPENING }

var _circle: MeshInstance3D
var _circle_phase := CirclePhase.NONE
var _circle_fade := 0.0
var _circle_spin := 0.0
var _arrive_left := 0.0


func _ready() -> void:
	_circle = MeshInstance3D.new()
	_circle.name = "TravelCircle"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * circle_radius
	_circle.mesh = plane
	_circle.material_override = circle_material
	_circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_circle.visible = false
	add_child(_circle)
	ShaderParams.set_param(_circle, &"outer_radius", circle_radius)
	EventBus.potion_used.connect(_on_potion_used)
	EventBus.scroll_cast_changed.connect(_on_scroll_cast_changed)
	EventBus.scroll_travel_arrived.connect(_on_scroll_travel_arrived)


func _commander() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D


#region Potion
func _on_potion_used() -> void:
	var commander := _commander()
	if commander == null:
		return
	_spawn_smoke(commander)
	for i in plus_count:
		var angle := TAU * float(i) / float(plus_count) + randf_range(-0.4, 0.4)
		var offset := Vector3(cos(angle), 0.0, sin(angle)) * plus_spread * randf_range(0.5, 1.0)
		get_tree().create_timer(plus_stagger * i, false).timeout.connect(_spawn_plus.bind(commander, offset))


func _spawn_smoke(commander: Node3D) -> void:
	var smoke := CPUParticles3D.new()
	smoke.name = "PotionSmoke"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.5
	smoke.mesh = quad
	smoke.material_override = smoke_material
	smoke.amount = 26
	smoke.lifetime = 0.8
	smoke.one_shot = true
	smoke.explosiveness = 0.15
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	smoke.emission_ring_axis = Vector3.UP
	smoke.emission_ring_radius = 0.55
	smoke.emission_ring_inner_radius = 0.3
	smoke.emission_ring_height = 0.2
	smoke.direction = Vector3.UP
	smoke.spread = 15.0
	smoke.gravity = Vector3.ZERO
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 1.2
	smoke.damping_min = 0.6
	smoke.damping_max = 1.0
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.1
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 1.4))
	smoke.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(smoke_color, 0.0))
	ramp.set_color(1, Color(smoke_color, 0.0))
	ramp.add_point(0.2, smoke_color)
	ramp.add_point(0.6, Color(smoke_color.lightened(0.2), smoke_color.a * 0.6))
	smoke.color_ramp = ramp
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Follows the commander, so the aura stays around it while it walks.
	commander.add_child(smoke)
	smoke.position = Vector3.UP * 0.15
	smoke.emitting = true
	smoke.finished.connect(smoke.queue_free)


func _spawn_plus(commander: Node3D, offset: Vector3) -> void:
	if not is_instance_valid(commander):
		return
	var plus := MeshInstance3D.new()
	plus.name = "PotionPlus"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * plus_size
	plus.mesh = quad
	plus.material_override = plus_material
	plus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	commander.add_child(plus)
	plus.position = offset + Vector3.UP * plus_start_height
	plus.scale = Vector3.ONE * 0.3
	ShaderParams.set_param(plus, &"fade", 0.0)
	var pop := plus_life * 0.2
	var tween := plus.create_tween()
	# Fades in small, then grows to full size while it rises past the head and fades out.
	tween.tween_method(func(v: float) -> void: ShaderParams.set_param(plus, &"fade", v), 0.0, 1.0, pop)
	tween.tween_property(plus, ^"scale", Vector3.ONE, plus_life - pop) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(plus, ^"position:y", plus_end_height, plus_life - pop) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(func(v: float) -> void: ShaderParams.set_param(plus, &"fade", v), 1.0, 0.0,
			(plus_life - pop) * 0.45).set_delay((plus_life - pop) * 0.55)
	tween.tween_callback(plus.queue_free)
#endregion


#region Scroll
func _on_scroll_cast_changed(cast_left: float) -> void:
	if cast_left > 0.0:
		_circle_phase = CirclePhase.CLOSING if cast_left <= circle_close_time else CirclePhase.CASTING
		_set_circle_scale(clampf(cast_left / circle_close_time, 0.0, 1.0) if _circle_phase == CirclePhase.CLOSING else 1.0)
	elif _circle_phase == CirclePhase.CASTING or _circle_phase == CirclePhase.CLOSING:
		# A finished cast is followed by scroll_travel_arrived; a cancelled one only fades.
		_circle_phase = CirclePhase.CANCELLED


func _on_scroll_travel_arrived() -> void:
	_circle_phase = CirclePhase.OPENING
	_arrive_left = arrive_time
	_circle_fade = 1.0
	_set_circle_scale(0.0)


func _process(delta: float) -> void:
	var commander := _commander()
	if commander == null or _circle_phase == CirclePhase.NONE:
		_circle.visible = false
		return
	var step := delta / maxf(fade_time, 0.001)
	match _circle_phase:
		CirclePhase.CASTING, CirclePhase.CLOSING:
			_circle_fade = move_toward(_circle_fade, 1.0, step)
		CirclePhase.CANCELLED:
			_circle_fade = move_toward(_circle_fade, 0.0, step)
			if _circle_fade <= 0.0:
				_circle_phase = CirclePhase.NONE
		CirclePhase.OPENING:
			_arrive_left = maxf(0.0, _arrive_left - delta)
			var t := 1.0 - _arrive_left / maxf(arrive_time, 0.001)
			_set_circle_scale(ease(t, 0.4))
			if _arrive_left <= 0.0:
				_circle_phase = CirclePhase.CANCELLED
	# The circle turns faster as it closes in or opens, like it winds up.
	var boost := 3.0 if _circle_phase == CirclePhase.CLOSING or _circle_phase == CirclePhase.OPENING else 1.0
	_circle_spin = fmod(_circle_spin + delta * circle_spin_speed * TAU * boost, TAU)
	_circle.visible = _circle_fade > 0.0 and _circle.scale.x > 0.01
	_circle.global_position = commander.global_position + Vector3.UP * circle_lift
	ShaderParams.set_param(_circle, &"fade", _circle_fade)
	ShaderParams.set_param(_circle, &"spin", _circle_spin)


func _set_circle_scale(value: float) -> void:
	_circle.scale = Vector3(maxf(value, 0.001), 1.0, maxf(value, 0.001))
#endregion
