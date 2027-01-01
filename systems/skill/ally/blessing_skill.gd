class_name BlessingSkill
extends TimedSkill
## The Healer's blessing: the commander and every ally within radius as it is cast deal damage_bonus more damage for
## duration seconds, wherever they go, and get a layer that takes blows up to ward of their own full HP (Blessing).

const GROW_TIME := 0.35
const FADE_TIME := 0.4
const RING_LIFT := 0.05
const RING_MARGIN := 1.0
## Radius of the ring under each of them.
const FOOT_RADIUS := 0.9
## Lights a second that rise round each of them.
const LIGHTS := 14.0
const RING_MATERIAL := preload("res://art/materials/ally_blessing_ring.tres")
const ORANGE := Color("#FF9F3A")
const PALE := Color("#FFE9B8")

## Left without a type on purpose: one may be freed on the way.
var _blessed: Array = []
var _feet: Array[MeshInstance3D] = []
var _ring: MeshInstance3D
var _sprites: SkillSprites
var _lights_due := 0.0


func _ready() -> void:
	super._ready()
	_ring = _make_ring(value(&"radius"))
	_sprites = SkillSprites.new()
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	add_child(_sprites)


func _exit_tree() -> void:
	_end()


## The new one blesses them in its turn.
func _on_cast_again() -> void:
	_blessed.clear()
	queue_free()


func _process(delta: float) -> void:
	_sprites.advance(delta)
	_lights_due += LIGHTS * delta
	while _lights_due >= 1.0:
		_lights_due -= 1.0
		for friend: Variant in _blessed:
			if is_instance_valid(friend):
				var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.4, FOOT_RADIUS)
				_sprites.spawn(SkillSprites.KIND_GLOW, friend.global_position + out + Vector3.UP * 0.1, Vector3.UP * randf_range(1.2, 2.2),
						randf_range(0.18, 0.36), randf_range(0.5, 0.8), ORANGE if randf() < 0.6 else PALE)


func _advance(from: float, to: float) -> bool:
	if from == 0.0 and _feet.is_empty():
		_bless()
	var time := value(&"duration")
	ShaderParams.set_param(_ring, &"radius", value(&"radius") * lerpf(0.2, 1.0, ease(clampf(to / GROW_TIME, 0.0, 1.0), 0.4)))
	ShaderParams.set_param(_ring, &"fade", clampf(1.0 - (to - GROW_TIME) / FADE_TIME, 0.0, 1.0))
	for i in _blessed.size():
		var friend: Variant = _blessed[i]
		if is_instance_valid(friend) and friend.blessing.damage_bonus > 0.0:
			_feet[i].global_position = friend.global_position + Vector3.UP * RING_LIFT
		else:
			_feet[i].visible = false
	if to >= time:
		_end()
	return to < time + FADE_TIME


func _bless() -> void:
	for friend in HealFieldSkill.friends_in(get_tree(), global_position, value(&"radius")):
		var blessing := friend.get(&"blessing") as Blessing
		if blessing == null:
			continue
		blessing.start(value(&"damage_bonus"), roundi((friend.get(&"health") as HealthComponent).max_hp * value(&"ward")))
		_blessed.append(friend)
		_feet.append(_make_ring(FOOT_RADIUS))


func _end() -> void:
	for friend: Variant in _blessed:
		if is_instance_valid(friend):
			friend.blessing.end()
	_blessed.clear()
	for foot in _feet:
		foot.visible = false


func _make_ring(radius: float) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (radius + RING_MARGIN)
	var ring := MeshInstance3D.new()
	ring.mesh = plane
	ring.material_override = RING_MATERIAL
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = RING_LIFT
	add_child(ring)
	ShaderParams.set_param(ring, &"radius", radius)
	ShaderParams.set_param(ring, &"fade", 1.0)
	return ring
