class_name TelegraphFxManager
extends Node
## Attack telegraphs: a red ring on the ground for every EventBus.telegraph_started, a sector or
## box in front of the attacker for every EventBus.melee_telegraph_started (slash, stab, the swing
## of a common enemy), and a ring with a clear middle for every EventBus.band_telegraph_started.
## EventBus.telegraph_updated moves one whose attacker was pushed, telegraph_turned turns one that still aims.
## The area fills from the centre and a countdown arc sweeps round over the wind-up, so the
## hit time reads without sound. Drawn without depth test, so nothing hides it.
## Runs on game time: it follows x2 / x3 and holds while the game is paused, like the wind-up.
## Never dropped to save particles: a telegraph is never a minor effect.
## Every ring is cleared when the state leaves BOSS_COMBAT, so a boss dying mid wind-up leaves
## nothing behind. EventBus.telegraph_cancelled clears the ones of an attack that was cut short.

const BOSS_STATE := &"BOSS_COMBAT"
## Values of the shader's shape uniform.
const SHAPE_RING := 0
const SHAPE_SECTOR := 1
const SHAPE_BOX := 2

## Colour, line and hatching are tuned in this material; radius, progress and fade are set per ring.
@export var ring_material: ShaderMaterial = preload("res://art/materials/telegraph_ring.tres")
## Fainter look for the quick swing of a common enemy: up to eight overlap round the commander, and
## a heavy swing or a boss attack has to stand out over them.
@export var swing_material: ShaderMaterial = preload("res://art/materials/telegraph_swing.tres")
## A common swing with a wind-up at least this long is a heavy one and keeps ring_material.
@export var heavy_swing_time := 0.6
## Seconds to fade out after the hit. Fades, never blinks.
@export var fade_time := 0.15
## Seconds before the hit in which the shape brightens: the moment to be gone.
@export var last_call_time := 0.25
## Height above the given position, enough to stay above the floor.
@export var ring_lift := 0.05
## Room outside the radius for the outline.
@export var ring_margin := 0.3

var _rings: Array[Dictionary] = []  # {mesh, kind, pos, duration, elapsed}


func _ready() -> void:
	EventBus.telegraph_started.connect(_on_telegraph_started)
	EventBus.melee_telegraph_started.connect(_on_melee_telegraph_started)
	EventBus.telegraph_cancelled.connect(_on_telegraph_cancelled)
	EventBus.telegraph_updated.connect(_on_telegraph_updated)
	EventBus.band_telegraph_started.connect(_on_band_telegraph_started)
	EventBus.telegraph_turned.connect(_on_telegraph_turned)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))


## Lays a ring in each look at pos for the moment, so their shader is ready before an attack needs them (RunRehearsal).
## clear() takes them away.
func show_samples(pos: Vector3) -> void:
	for kind: StringName in [&"", Enemy.SWING_MARK]:
		_add_shape(kind, SHAPE_RING, pos, Vector3.FORWARD, 1.0, PI, 0.0, heavy_swing_time * 0.5)


## Number of telegraphs still on screen, fading ones included.
func get_active_count() -> int:
	return _rings.size()


func clear() -> void:
	for ring in _rings:
		ring.mesh.queue_free()
	_rings.clear()


func _on_state_changed(new_state: StringName) -> void:
	if new_state != BOSS_STATE:
		clear()


func _on_telegraph_started(kind: StringName, pos: Vector3, radius: float, duration: float) -> void:
	_add_shape(kind, SHAPE_RING, pos, Vector3.FORWARD, radius, PI, 0.0, duration)


## A sector (width 0) or a box (width > 0) laid from origin along forward, like the slash and stab hitboxes.
func _on_melee_telegraph_started(kind: StringName, origin: Vector3, forward: Vector3, reach: float,
		arc_deg: float, width: float, duration: float) -> void:
	var shape := SHAPE_BOX if width > 0.0 else SHAPE_SECTOR
	_add_shape(kind, shape, origin, forward, reach, deg_to_rad(arc_deg) * 0.5, width, duration)


## A ring whose middle, out to inner, is safe.
func _on_band_telegraph_started(kind: StringName, pos: Vector3, inner: float, radius: float, duration: float) -> void:
	_add_shape(kind, SHAPE_RING, pos, Vector3.FORWARD, radius, PI, 0.0, duration, inner)


## Drops the telegraphs of this kind laid at pos: their attack will not come.
func _on_telegraph_cancelled(kind: StringName, pos: Vector3) -> void:
	for i in range(_rings.size() - 1, -1, -1):
		var ring := _rings[i]
		if ring.kind == kind and (ring.pos as Vector3).is_equal_approx(pos):
			ring.mesh.queue_free()
			_rings.remove_at(i)


func _on_telegraph_updated(kind: StringName, pos: Vector3, new_pos: Vector3, elapsed: float) -> void:
	# Backwards: the newest one, not one still fading at the same place.
	for i in range(_rings.size() - 1, -1, -1):
		var ring := _rings[i]
		if ring.kind == kind and (ring.pos as Vector3).is_equal_approx(pos):
			ring.pos = new_pos
			ring.elapsed = elapsed
			ring.mesh.global_position = new_pos + Vector3.UP * ring_lift
			return


## Turns the telegraphs of this kind laid at pos: the attack still follows its target.
func _on_telegraph_turned(kind: StringName, pos: Vector3, forward: Vector3) -> void:
	for ring in _rings:
		if ring.kind == kind and (ring.pos as Vector3).is_equal_approx(pos):
			(ring.mesh as MeshInstance3D).rotation.y = atan2(forward.x, forward.z)


func _add_shape(kind: StringName, shape: int, pos: Vector3, forward: Vector3, radius: float, half_arc: float,
		width: float, duration: float, hole := 0.0) -> void:
	var plane := PlaneMesh.new()
	# A box wider than it is long needs the plane to cover its half width too, or its sides are cut off.
	plane.size = Vector2.ONE * 2.0 * (maxf(radius, width * 0.5) + ring_margin)
	var mesh := MeshInstance3D.new()
	mesh.name = "Telegraph"
	mesh.mesh = plane
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quick_swing := kind == Enemy.SWING_MARK and duration < heavy_swing_time
	mesh.material_override = swing_material if quick_swing else ring_material
	ShaderParams.set_param(mesh, &"shape", shape)
	ShaderParams.set_param(mesh, &"radius", radius)
	ShaderParams.set_param(mesh, &"half_arc", half_arc)
	ShaderParams.set_param(mesh, &"box_width", width)
	ShaderParams.set_param(mesh, &"progress", 0.0)
	ShaderParams.set_param(mesh, &"hole", hole)
	ShaderParams.set_param(mesh, &"fade", 1.0)
	add_child(mesh)
	mesh.global_position = pos + Vector3.UP * ring_lift
	if shape != SHAPE_RING:
		# The shader lays the shape along local +Z.
		mesh.rotation.y = atan2(forward.x, forward.z)
	_rings.append({"mesh": mesh, "kind": kind, "pos": pos, "duration": maxf(duration, 0.001), "elapsed": 0.0})


func _process(delta: float) -> void:
	# Backwards, so remove_at never skips a ring.
	for i in range(_rings.size() - 1, -1, -1):
		var ring := _rings[i]
		var mesh: MeshInstance3D = ring.mesh
		ring.elapsed += delta
		var progress: float = minf(ring.elapsed / ring.duration, 1.0)
		var fade := 1.0 - clampf((ring.elapsed - ring.duration) / maxf(fade_time, 0.001), 0.0, 1.0)
		ShaderParams.set_param(mesh, &"progress", progress)
		var to_hit: float = ring.duration - ring.elapsed
		ShaderParams.set_param(mesh, &"last_call", clampf(1.0 - to_hit / maxf(last_call_time, 0.001), 0.0, 1.0))
		ShaderParams.set_param(mesh, &"fade", fade)
		if fade <= 0.0:
			mesh.queue_free()
			_rings.remove_at(i)
