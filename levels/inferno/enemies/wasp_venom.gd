extends Node3D
## An elite ember wasp's venom in the commander: it loses health bit by bit until it wears off. A new
## sting starts the time over; it never adds up. Green bubbles rise round it meanwhile.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const VENOM := Color(0.45, 0.9, 0.2)
const BITES := 5
## Seconds between two of them.
const EVERY := 1.0
## Each bite, as a share of the wasp's blow.
const BITE := 0.2

var _left := BITES
var _next := EVERY
var _damage := 1
var _wasp: WeakRef


## Poisons prey for the blow of wasp. A card that keeps ill effects off keeps this off too.
static func sting(prey: Node3D, wasp: Enemy) -> void:
	if prey.has_method(&"resists_debuff") and prey.resists_debuff(wasp):
		return
	var venom: Node3D = prey.get_node_or_null(^"WaspVenom")
	if venom == null:
		venom = new()
		venom.name = "WaspVenom"
		prey.add_child(venom)
	venom._left = BITES
	venom._damage = maxi(1, roundi(wasp.hit_damage() * BITE))
	venom._wasp = weakref(wasp)


## Solid bubbles, not the map's glowing sparks: added light turns their green to nothing on this ground.
func _ready() -> void:
	for look: Array in [[VENOM, 0.13, 12], [VENOM.darkened(0.45), 0.09, 8]]:
		var ball := SphereMesh.new()
		ball.radius = look[1]
		ball.height = look[1] * 2.0
		ball.radial_segments = 8
		ball.rings = 4
		var skin := StandardMaterial3D.new()
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		skin.albedo_color = look[0]
		ball.material = skin
		var bubbles := CPUParticles3D.new()
		bubbles.mesh = ball
		bubbles.amount = look[2]
		bubbles.lifetime = 1.0
		bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		bubbles.emission_ring_axis = Vector3.UP
		bubbles.emission_ring_radius = 0.7
		bubbles.emission_ring_inner_radius = 0.45
		bubbles.emission_ring_height = 1.0
		bubbles.direction = Vector3.UP
		bubbles.spread = 10.0
		bubbles.initial_velocity_min = 0.8
		bubbles.initial_velocity_max = 1.5
		bubbles.gravity = Vector3.ZERO
		var swell := Curve.new()
		swell.add_point(Vector2(0.0, 0.2))
		swell.add_point(Vector2(0.6, 1.0))
		swell.add_point(Vector2(1.0, 0.0))
		bubbles.scale_amount_curve = swell
		bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bubbles.position.y = 0.7
		add_child(bubbles)


func _physics_process(delta: float) -> void:
	var prey := get_parent()
	delta *= TimeManager.arena_scale_for(prey)
	_next -= delta
	if prey.get(&"is_dead") == true:
		queue_free()
		return
	# A dodge puts a bite off, it does not cost it.
	if _next <= 0.0 and prey.get(&"is_dodging") != true:
		_next += EVERY
		_left -= 1
		prey.take_damage(DamageInfo.outgoing(_damage, 1.0, Enums.DamageType.MAGIC, _wasp.get_ref(), 0.0, Vector3.ZERO, true))
		Fx.embers(prey.get_parent(), prey.global_position + Vector3.UP, 6, 2.0, VENOM, 0.5)
		if _left <= 0:
			queue_free()
