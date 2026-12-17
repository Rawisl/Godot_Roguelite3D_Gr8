class_name BeginnerMarks
extends Node3D
## The marks the beginner run puts in the world: the outline of the gate, and the trail of chevrons on
## the ground that leads to the gate's passage, lying on a band of their own and blinking. The outline
## follows the visible gate geometry, including the arena model that replaces the blockout.

## Colour of the trail, the one of the guide's arrows. Palette `beginner_guide`.
const TRAIL_COLOR := Color("#12deff")
## The band the chevrons lie on, and its edge. Palette `beginner_trail_band`.
const BAND_COLOR := Color(0.11, 0.12, 0.15, 0.42)
const BAND_EDGE := Color(0.85, 0.87, 0.9, 0.35)
## One chevron of the trail lying on the ground, in metres: length from the corners of its back to its
## tip, width of its back, how far the middle of its back bends in toward the tip, thickness of its
## outline, and the space from one chevron to the next.
const CHEVRON_LENGTH := 0.9
const CHEVRON_WIDTH := 0.85
const CHEVRON_BEND := 0.14
const CHEVRON_STROKE := 0.15
const CHEVRON_GAP := 1.2
## Points along the curved back of a chevron, and how far in a sharp corner of its outline may reach, in
## strokes.
const BACK_POINTS := 6
const MITER_MAX := 2.2
## Room from the chevrons to the edges of the band, its edge's thickness, and the length of its pieces.
const BAND_ROOM := 0.16
const BAND_EDGE_WIDTH := 0.05
const BAND_STEP := 0.3
## Metres in front of the commander kept clear of chevrons.
const TRAIL_CLEAR := 1.0
## Metres over the ground the band and the chevrons lie, so the ground does not cover them.
const BAND_LIFT := 0.03
const TRAIL_LIFT := 0.045
## How strongly the handles bend the trail toward its turn in the gate's passage (share of the way).
const TRAIL_BEND := 0.3
## Share of the passage, from its mouth in the quarter to the gate, where the trail turns out: there
## the gatehouse hides the turn.
const TURN_DEPTH := 0.4
## The chevrons blink once each BLINK_TIME seconds, dimming to BLINK_LOW between.
const BLINK_TIME := 1.0
const BLINK_LOW := 0.35
## Metres the commander walks before the trail is laid again; in between only its blink changes.
const REDRAW_STEP := 0.25
## Height the ground is looked for from, over and under the way.
const GROUND_PROBE := 1.5
const GROUND_MASK := 1

var _outlined: Array[MeshInstance3D] = []
## The trail: the band and, drawn over it, the chevrons, each a mesh of its own so only the
## chevrons' material blinks.
var _trail := MeshInstance3D.new()
var _trail_mesh := ImmediateMesh.new()
var _chevrons := MeshInstance3D.new()
var _chevron_mesh := ImmediateMesh.new()
var _chevron_material := StandardMaterial3D.new()
## Where the commander stood when the trail was last laid, INF while none is.
var _drawn_from := Vector3.INF


func _ready() -> void:
	var material := StandardMaterial3D.new()
	_setup_material(material)
	_setup_material(_chevron_material)
	_chevron_material.render_priority = 1
	for part: Array in [[_trail, _trail_mesh, material], [_chevrons, _chevron_mesh, _chevron_material]]:
		var instance := part[0] as MeshInstance3D
		instance.material_override = part[2]
		instance.mesh = part[1]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.top_level = true
		instance.visible = false
		add_child(instance)


static func _setup_material(material: StandardMaterial3D) -> void:
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true


func show_gate(fortress: Fortress) -> void:
	if not _outlined.is_empty():
		return
	var model := get_tree().get_first_node_in_group(&"fortress_model")
	var gate := model.get_node_or_null(^"Gatehouse") if model != null else null
	if gate == null:
		gate = fortress.get_node_or_null(^"Model")
	if gate == null:
		return
	for node in gate.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.material_overlay != null or not mesh.is_visible_in_tree():
			continue
		TownMarkers.add_outline(mesh)
		TownMarkers.set_outline(mesh, true, 1.0)
		_outlined.append(mesh)


func _exit_tree() -> void:
	hide_gate()


func hide_gate() -> void:
	for mesh in _outlined:
		if is_instance_valid(mesh):
			mesh.material_overlay = null
	_outlined.clear()


## Lays the trail from the commander's feet into the gate's passage. It ends at a spot under the
## gatehouse, turned to run out: nothing of it lies past the gate, where the field is open to the
## view. Called every frame: the trail is laid again only once the commander moved REDRAW_STEP, and
## otherwise only blinks.
func show_way_out(from: Vector3, area: TownArea) -> void:
	_blink()
	if _drawn_from.is_finite() and _flat(from - _drawn_from).length() < REDRAW_STEP:
		return
	_drawn_from = from
	var gate := area.gate
	var out := gate.global_basis.x
	out.y = 0.0
	out = out.normalized()
	var curve := Curve3D.new()
	curve.up_vector_enabled = false
	var mouth := area.inside_gate.global_position if area.inside_gate != null else gate.global_position
	var turn := mouth + _flat(gate.global_position - mouth) * TURN_DEPTH
	if (turn - from).dot(out) <= TRAIL_CLEAR:
		# In the passage already: the way on is plain.
		_set_shown(false)
		return
	# Head for the turn, and bend out only close to it.
	var reach := _flat(turn - from).length() * TRAIL_BEND
	curve.add_point(from, Vector3.ZERO, _flat(turn - from).normalized() * reach)
	curve.add_point(turn, -out * reach)
	_draw_trail(curve)


func hide_way_out() -> void:
	_set_shown(false)
	_drawn_from = Vector3.INF


func _set_shown(shown: bool) -> void:
	_trail.visible = shown
	_chevrons.visible = shown


## On at the start of each beat, then fading out until the next: the chevrons' material only.
func _blink() -> void:
	var beat := fmod(TimeManager.real_time, BLINK_TIME) / BLINK_TIME
	_chevron_material.albedo_color.a = lerpf(1.0, BLINK_LOW, ease(beat, 0.6))


func _draw_trail(curve: Curve3D) -> void:
	_trail_mesh.clear_surfaces()
	_chevron_mesh.clear_surfaces()
	var length := curve.get_baked_length()
	var at := length - CHEVRON_LENGTH * 0.5
	if at <= TRAIL_CLEAR:
		_set_shown(false)
		return
	var space := get_world_3d().direct_space_state
	var spots: Array[float] = []
	while at > TRAIL_CLEAR:
		spots.append(at)
		at -= CHEVRON_GAP
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_band(space, curve, spots[-1] - CHEVRON_LENGTH * 0.5 - BAND_ROOM, length)
	_trail_mesh.surface_end()
	# The chevrons lie over the band: their material draws after it.
	_chevron_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for spot in spots:
		var ahead := _ahead(curve, spot)
		if ahead != Vector3.ZERO:
			_add_chevron(_on_ground(space, curve.sample_baked(spot), TRAIL_LIFT), ahead, TRAIL_COLOR)
	_chevron_mesh.surface_end()
	_trail.global_transform = Transform3D.IDENTITY
	_chevrons.global_transform = Transform3D.IDENTITY
	_set_shown(true)


## The way along the curve at this distance, on the ground plane.
static func _ahead(curve: Curve3D, at: float) -> Vector3:
	var length := curve.get_baked_length()
	return _flat(curve.sample_baked(minf(length, at + 0.1)) - curve.sample_baked(maxf(0.0, at - 0.1))).normalized()


## The point straight over or under spot where the ground is, lifted by lift.
func _on_ground(space: PhysicsDirectSpaceState3D, spot: Vector3, lift: float) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * GROUND_PROBE, spot + Vector3.DOWN * GROUND_PROBE, GROUND_MASK)
	var hit := space.intersect_ray(query)
	var ground: Vector3 = hit.position if not hit.is_empty() else spot
	return ground + Vector3.UP * lift


## The band under the chevrons from one distance along the curve to another, square at both ends, with
## a thin lighter edge along each side.
func _add_band(space: PhysicsDirectSpaceState3D, curve: Curve3D, from: float, to: float) -> void:
	var half := CHEVRON_WIDTH * 0.5 + BAND_ROOM
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	var at := from
	while true:
		var ahead := _ahead(curve, at)
		var side := ahead.cross(Vector3.UP).normalized() if ahead != Vector3.ZERO else Vector3.RIGHT
		var middle := curve.sample_baked(clampf(at, 0.0, curve.get_baked_length()))
		left.append(_on_ground(space, middle - side * half, BAND_LIFT))
		right.append(_on_ground(space, middle + side * half, BAND_LIFT))
		if at >= to:
			break
		at = minf(to, at + BAND_STEP)
	for i in left.size() - 1:
		_quad(left[i], right[i], right[i + 1], left[i + 1], BAND_COLOR)
	for edge: Array in [left, right]:
		var inward := 1.0 if edge == left else -1.0
		for i in edge.size() - 1:
			var a: Vector3 = edge[i]
			var b: Vector3 = edge[i + 1]
			var step := (right[i] - left[i]).normalized() * BAND_EDGE_WIDTH * inward
			_quad(a, a + step, b + step, b, BAND_EDGE)
	# The square ends.
	for i: int in [0, left.size() - 1]:
		var along := _flat(left[mini(i + 1, left.size() - 1)] - left[maxi(i - 1, 0)]).normalized() * BAND_EDGE_WIDTH
		along *= 1.0 if i == 0 else -1.0
		_quad(left[i], right[i], right[i] + along, left[i] + along, BAND_EDGE)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_trail_mesh.surface_set_color(color)
	for point: Vector3 in [a, b, c, a, c, d]:
		_trail_mesh.surface_add_vertex(point)


## One chevron round centre, its tip toward ahead, its back bent in toward the tip: the outline of that
## shape, as a ring of strips between it and the same shape drawn the stroke further in.
func _add_chevron(centre: Vector3, ahead: Vector3, color: Color) -> void:
	var side := ahead.cross(Vector3.UP).normalized()
	var back := centre - ahead * CHEVRON_LENGTH * 0.5
	var tip := centre + ahead * CHEVRON_LENGTH * 0.5
	var left := back - side * CHEVRON_WIDTH * 0.5
	var right := back + side * CHEVRON_WIDTH * 0.5
	# Tip, left corner, the curved back from left to right, right corner: once round.
	var outer: Array[Vector3] = [tip, left]
	var bow := back + ahead * CHEVRON_BEND * 2.0
	for i in range(1, BACK_POINTS):
		var t := float(i) / BACK_POINTS
		outer.append(left.lerp(bow, t).lerp(bow.lerp(right, t), t))
	outer.append(right)
	var inner := _inset(outer, ahead, CHEVRON_STROKE)
	_chevron_mesh.surface_set_color(color)
	for i in outer.size():
		var j := (i + 1) % outer.size()
		for point: Vector3 in [outer[i], outer[j], inner[j], outer[i], inner[j], inner[i]]:
			_chevron_mesh.surface_add_vertex(point)


## The outline moved in by width on the ground plane, each corner along the bisector of its two sides;
## a sharp corner goes in no further than MITER_MAX widths, so its line thins there instead of poking out.
static func _inset(outline: Array[Vector3], ahead: Vector3, width: float) -> Array[Vector3]:
	var inner: Array[Vector3] = []
	var count := outline.size()
	# The way round the outline: inward is to the left of it for this winding, or to the right.
	var turn := signf(ahead.cross(Vector3.UP).dot(outline[1] - outline[0]))
	for i in count:
		var before := _flat(outline[i] - outline[(i - 1 + count) % count]).normalized()
		var after := _flat(outline[(i + 1) % count] - outline[i]).normalized()
		var n1 := before.cross(Vector3.UP) * turn
		var n2 := after.cross(Vector3.UP) * turn
		var bisector := (n1 + n2).normalized()
		var reach := minf(width / maxf(0.01, bisector.dot(n1)), width * MITER_MAX)
		inner.append(outline[i] + bisector * reach)
	return inner


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
