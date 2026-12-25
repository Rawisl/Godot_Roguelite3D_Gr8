class_name LaneGuide
extends Node3D
## Shows which lanes a wave comes in through, along the whole lane: rune stones on both sides of the track wake and
## light surges down its cracks from the spawn zone to the barrier. Everything is laid along the curve of the Path3D it
## hangs under. Only the lanes of the wave being fought are awake: the next wave's are announced
## (EventBus.wave_lane_chosen) as this one starts, but stay dark until it is cleared, then half awake up to its start.
## The stones have no collision.

## Level of light while the wave is only announced.
const COMING := 0.45

## Name of the spawn zone at the head of this lane, as sent on wave_lane_chosen.
@export var lane: StringName
## The hidden boss comes out of this lane.
@export var is_main: bool = false
@export var glow_material: ShaderMaterial
@export var rune_material: ShaderMaterial
@export var shaft_material: ShaderMaterial
@export var road_half_width: float = 6.0
@export var mirrored: bool = false
## Metres from the middle of the track to a stone, and from one pair of stones to the next.
@export var stone_out: float = 3.5
@export var stone_gap: float = 6.0
## Models of the kit: the stones take turns, the rune hangs over each of them.
@export var stone_pieces: Array[StringName] = [&"ENV_19_Lane_Stone_A", &"ENV_19_Lane_Stone_B"]
@export var rune_piece: StringName = &"ENV_19_Lane_Rune"
@export var stone_scale: float = 1.75
@export var rune_scale: float = 1.35
## Metres from the ground to the rune while it sleeps.
@export var rune_lift: float = 1.0
@export var shaft_height: float = 2.6
@export var fade_time: float = 0.6

## The wave announced last, and whether it uses this lane.
var _next := 0
var _is_next := false
## The wave being fought, 0 for none, and whether it uses this lane.
var _current := 0
var _is_current := false
var _hidden_boss := false
## Where the stones stand, in the lane's own space.
var stone_spots := PackedVector3Array()
var _level := 0.0
var _tween: Tween
var _materials: Array[ShaderMaterial] = []


func _ready() -> void:
	rebuild()
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduced_motion":
			_set_still(value == true))
	EventBus.wave_lane_chosen.connect(_on_wave_lane_chosen)
	EventBus.wave_started.connect(_on_wave_started.unbind(1))
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.hidden_wave_started.connect(_on_hidden_wave.bind(true).unbind(1))
	EventBus.hidden_wave_ended.connect(_on_hidden_wave.bind(false))


## Lays the light and the stones again from the materials, and stays as awake as it was.
func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_materials.clear()
	stone_spots.clear()
	var path := get_parent() as Path3D
	if path == null or path.curve == null:
		return
	var glow := LaneRoad.new()
	glow.name = "Glow"
	glow.material = _own(glow_material)
	glow.half_width = road_half_width
	glow.mirrored = mirrored
	glow.lift = 0.05
	glow.curve = path.curve
	add_child(glow)
	_lay_stones(path.curve)
	_set_level(_level)
	_set_still(GameState.get_setting(&"reduced_motion", false) == true)


## How awake the lane is or is turning: 0, COMING or 1.
func wanted_level() -> float:
	if _hidden_boss:
		return 1.0
	if _current > 0:
		return 1.0 if _is_current else 0.0
	return COMING if _is_next else 0.0


func _on_wave_lane_chosen(wave_index: int, chosen: StringName) -> void:
	if wave_index == _current:
		_is_current = _is_current or chosen == lane
		_refresh()
		return
	# Every lane hears of every other: what was said of another wave no longer holds.
	if wave_index != _next:
		_next = wave_index
		_is_next = false
	_is_next = _is_next or chosen == lane
	_refresh()


func _on_wave_started(wave_index: int) -> void:
	if wave_index == _current:
		return
	_current = wave_index
	_is_current = _is_next and _next == wave_index
	_is_next = false
	_refresh()


func _on_wave_cleared(wave_index: int) -> void:
	# An older wave that falls late changes nothing.
	if wave_index >= _current:
		_current = 0
		_is_current = false
	if wave_index >= _next:
		_is_next = false
	_refresh()


func _on_hidden_wave(started: bool) -> void:
	_hidden_boss = started and is_main
	_refresh()


func _refresh() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_level, _level, wanted_level(), fade_time).set_trans(Tween.TRANS_SINE)


func _set_level(value: float) -> void:
	_level = value
	for material in _materials:
		material.set_shader_parameter(&"level", value)


## Reduced motion: the light stays, nothing runs or sways.
func _set_still(still: bool) -> void:
	for i in _materials.size():
		var source: ShaderMaterial = [glow_material, rune_material, shaft_material][i]
		for key: StringName in [&"pulse_speed", &"sway"]:
			_materials[i].set_shader_parameter(key, 0.0 if still else source.get_shader_parameter(key))


func _own(source: ShaderMaterial) -> ShaderMaterial:
	var copy := source.duplicate() as ShaderMaterial
	_materials.append(copy)
	return copy


func _lay_stones(curve: Curve3D) -> void:
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.34
	shaft.bottom_radius = 0.14
	shaft.height = shaft_height
	shaft.radial_segments = 10
	shaft.rings = 0
	shaft.cap_top = false
	shaft.cap_bottom = false
	var spots: Array[Transform3D] = []
	var metres := PackedFloat32Array()
	var length := curve.get_baked_length()
	var pairs := floori((length - 2.0) / stone_gap)
	# Only along the stretch the track shows on.
	var from: Variant = glow_material.get_shader_parameter(&"track_start")
	var to: Variant = glow_material.get_shader_parameter(&"track_end")
	for i in pairs:
		var offset := stone_gap * (i + 0.5)
		if (from != null and offset < from) or (to != null and offset > to):
			continue
		var way := curve.sample_baked(offset + 0.5) - curve.sample_baked(offset - 0.5)
		var side := way.normalized().cross(Vector3.UP) * stone_out
		for turn: float in [-1.0, 1.0]:
			spots.append(Transform3D(Basis(Vector3.UP, offset * turn), curve.sample_baked(offset) + side * turn))
			metres.append(offset)
			stone_spots.append(spots[-1].origin)
	for k in stone_pieces.size():
		var turns: Array[Transform3D] = []
		for i in range(k, spots.size(), stone_pieces.size()):
			turns.append(spots[i].scaled_local(Vector3.ONE * stone_scale))
		_scatter("Stones%d" % (k + 1), KitPieces.mesh_of(stone_pieces[k]), KitPieces.MATERIAL, turns)
	var runes: Array[Transform3D] = []
	var shafts: Array[Transform3D] = []
	for spot in spots:
		runes.append(spot.translated(Vector3.UP * rune_lift).scaled_local(Vector3.ONE * rune_scale))
		shafts.append(spot.translated(Vector3.UP * (rune_lift + shaft_height * 0.5)))
	_scatter("Runes", KitPieces.mesh_of(rune_piece), _own(rune_material), runes, metres)
	_scatter("Shafts", shaft, _own(shaft_material), shafts, metres)


## metres, how far along the lane each one stands, is for the light that runs past them.
func _scatter(called: String, mesh: Mesh, material: Material, spots: Array[Transform3D], metres := PackedFloat32Array()) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = not metres.is_empty()
	many.mesh = mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
		if many.use_custom_data:
			many.set_instance_custom_data(i, Color(metres[i], 0.0, 0.0))
	var node := MultiMeshInstance3D.new()
	node.name = called
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
