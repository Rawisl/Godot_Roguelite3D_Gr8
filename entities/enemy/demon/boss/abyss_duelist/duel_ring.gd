class_name DuelRing
extends MeshInstance3D
## The ground of the Abyss Duelist's challenge. Swords come down round its edge one after the other during the wind-up
## and a curtain of fire joins them. For as long as it stands a commander outside of it is slowed, on a burning leash to
## the nearest sword. In its last moment the swords sink and the fire goes out.

## Game seconds from one slow to the next.
const BEAT := 0.25
const FENCE := preload("res://art/materials/abyss_duelist_fence.tres")
const SWORD_LOOK := preload("res://art/materials/abyss_duelist_ring_sword.tres")
const LEASH_LOOK := preload("res://art/materials/abyss_stream.tres")
const FX_LOOK := preload("res://entities/enemy/demon/boss/abyss_duelist/duel_look.tres")
## Colour of its fire once the commander is out.
const WRATH_LOOK := preload("res://art/vfx/demon/looks/abyss.tres")
## Tongues of fire for each metre of its edge.
const TONGUES_PER_METRE := 1.9
## Beats a second its signs flare at.
const PULSE := 0.9
## Metres a sword falls, and the share of the wind-up that takes it.
const DROP := 7.0
const FALL_SHARE := 0.3
## Game seconds the ring takes to go.
const CLOSE_TIME := 0.5
## Metres over a sword's foot its leash hangs, and over the feet of whoever is on it.
const GRIP := 2.0
const CHEST := 0.9

## Rounds a second the signs on it make.
@export var runner_speed: float = 0.05
@export var sword_count: int = 10
@export var sword_scale: float = 1.9
@export var fence_height: float = 3.4

var _radius := 0.0
var _opening := 0.0
var _open_time := 0.01
var _left := 0.0
var _clock := 0.0
var _turn := 0.0
## 0 while the commander keeps inside, 1 while it is out: the fire stands up.
var _wrath := 0.0
var _beat := 0.0
var _fence: MultiMeshInstance3D
var _swords: MultiMeshInstance3D
var _landed := 0
var _leash: DemonBeam


## sword is the mesh that comes down round the edge, its point toward its own -Y; none leaves the edge bare.
func open(radius: float, opening: float, seconds: float, sword: Mesh = null) -> void:
	CoopMode.repeat(self, &"open", [radius, opening, seconds, sword])
	position.y = 0.04
	_radius = radius
	_open_time = maxf(opening, 0.01)
	_opening = _open_time
	_left = seconds
	_build_fence()
	if sword != null:
		_build_swords(sword)
	_grow(0.0)
	_show()


## Whether it slows whoever is outside by now.
func is_binding() -> bool:
	return _radius > 0.0 and _opening <= 0.0


func _physics_process(delta: float) -> void:
	if _radius <= 0.0:
		return
	delta *= TimeManager.arena_scale_for(self)
	_turn = fmod(_turn + delta * runner_speed, 1.0)
	_beat = fmod(_beat + delta * PULSE, 1000.0)
	if _opening > 0.0:
		_opening -= delta
		_grow(1.0 - _opening / _open_time)
		_show()
		return
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	var is_out := hero != null and not DemonArea.circle(global_position, _radius).touches(hero.global_position, 0.0)
	_wrath = move_toward(_wrath, 1.0 if is_out else 0.0, delta * 4.0)
	_hold(hero if is_out else null)
	_show()
	_clock += delta
	if _clock < BEAT:
		return
	_clock -= BEAT
	if is_out:
		hero.call(&"apply_slow_status")


func _grow(share: float) -> void:
	var width := _radius * 2.0 * clampf(share, 0.05, 1.0)
	scale = Vector3(width, 1.0, width)


#region Its look
func _build_fence() -> void:
	var count := roundi(TAU * _radius * TONGUES_PER_METRE)
	_fence = _hang(AbyssFire.bed(count, FENCE), "Fence") as MultiMeshInstance3D
	_fence.global_position = global_position
	for i in count:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / count)
		# Two rows, the low one inside, so that the ring has some depth.
		var is_low := i % 2 == 0
		AbyssFire.set_tongue(_fence, i, out * (_radius - (0.35 if is_low else 0.0)), Vector3.UP, out,
				fence_height * randf_range(0.3, 0.5) if is_low else fence_height * randf_range(0.6, 1.0), randf_range(1.7, 2.6), 1.0 if is_low else 0.7)
	FX_LOOK.paint(_fence)


func _build_swords(sword: Mesh) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = sword
	many.instance_count = sword_count
	_swords = _hang(MultiMeshInstance3D.new(), "Swords") as MultiMeshInstance3D
	_swords.multimesh = many
	_swords.material_override = SWORD_LOOK
	_swords.global_position = global_position


## In metres of the world, whatever the plane of the ring is scaled to.
func _hang(node: GeometryInstance3D, called: String) -> GeometryInstance3D:
	node.name = called
	node.top_level = true
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _show() -> void:
	var opened := 1.0 - clampf(_opening / _open_time, 0.0, 1.0)
	var going := clampf(_left / CLOSE_TIME, 0.0, 1.0)
	ShaderParams.set_param(self, &"turn", _turn)
	ShaderParams.set_param(self, &"drawn", opened)
	ShaderParams.set_param(self, &"fade", going)
	ShaderParams.set_param(self, &"wrath", _wrath)
	# The fire catches once the last sword stands.
	ShaderParams.set_param(self, &"pulse", pow(0.5 + 0.5 * sin(TAU * _beat), 3.0))
	ShaderParams.set_param(_fence, &"power", smoothstep(0.75, 1.0, opened) * going * lerpf(0.7, 1.0, _wrath))
	ShaderParams.set_param(_fence, &"clock", _beat / PULSE)
	ShaderParams.set_param(_fence, &"core_color", FX_LOOK.core.lerp(WRATH_LOOK.core, _wrath))
	ShaderParams.set_param(_fence, &"glow_color", FX_LOOK.glow.lerp(WRATH_LOOK.glow, _wrath))
	if _swords != null:
		_place_swords(opened, going)


func _place_swords(opened: float, going: float) -> void:
	for i in sword_count:
		var start := (1.0 - FALL_SHARE) * i / sword_count
		var fallen := clampf((opened - start) / FALL_SHARE, 0.0, 1.0)
		var spot := _spot_of(i)
		if fallen >= 1.0 and i >= _landed:
			_landed = i + 1
			_show_landing(global_position * Vector3(1.0, 0.0, 1.0) + spot)
		# Its point goes a little into the ground.
		var height := DROP * (1.0 - fallen * fallen) - 0.35 - sword_scale * 2.0 * (1.0 - going)
		var stance := Basis(Vector3.UP, -TAU * i / sword_count) * Basis(Vector3.RIGHT, 0.12)
		var size := sword_scale if fallen > 0.0 else 0.001
		_swords.multimesh.set_instance_transform(i, Transform3D(stance.scaled(Vector3.ONE * size), spot + Vector3.UP * height))


## Steel into stone: sparks up round the blade, dust, and short cracks under it.
func _show_landing(at: Vector3) -> void:
	DemonDust.puff_at(get_parent(), at + Vector3.UP * 0.15, FX_LOOK, 5, 0.4)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, at + Vector3.UP * 0.2, Vector3.UP, 12, FX_LOOK, 9.0, 50.0)
	AbyssRupture.burst(get_parent(), at, 1.2, 4, FX_LOOK, 0.5).with_stones(3, 3).smoulder(1.4)


func _spot_of(index: int) -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, -TAU * index / sword_count) * _radius


## The nearest sword keeps hold of whoever left the ring.
func _hold(runaway: Node3D) -> void:
	if runaway == null:
		if is_instance_valid(_leash):
			_leash.snap_off()
		_leash = null
		return
	if is_instance_valid(_leash):
		_leash.set_lifts(_nearest_sword(runaway) - global_position + Vector3.UP * GRIP, Vector3.UP * CHEST)
		return
	_leash = DemonBeam.link(get_parent(), self, runaway, FX_LOOK, _left, 0.3)
	_leash.wind(LEASH_LOOK, FX_LOOK)
	_leash.set_lifts(_nearest_sword(runaway) - global_position + Vector3.UP * GRIP, Vector3.UP * CHEST)


func _nearest_sword(body: Node3D) -> Vector3:
	var best := global_position + _spot_of(0)
	for i in sword_count:
		var at := global_position + _spot_of(i)
		if at.distance_squared_to(body.global_position) < best.distance_squared_to(body.global_position):
			best = at
	return best


func _exit_tree() -> void:
	if is_instance_valid(_leash):
		_leash.snap_off()
#endregion
