class_name LaneGuide
extends Node3D
## Shows which lanes enemies come in through: once the first one of a wave has spawned in this lane, the crystals over
## the stones beside the track catch fire one after another from the spawn zone in, each with its own note, and light runs
## in down the cracks with them. They burn until that wave is cleared. Nothing is lit for a wave that is only announced.
## Everything is laid along the curve of the Path3D it hangs under. The stones have no collision.

const GROUP := &"lane_guide"
const CATCH := preload("res://audio/sfx/dark_point/crystal_catch.wav")
## Half tones over the first crystal, one after another; the later ones go on an octave higher.
const NOTES: Array[int] = [0, 3, 5, 7, 10]
const VOICES := 4
## Seconds the fire runs on past the last crystal, for its blaze to settle.
const SETTLE := 1.5

## Name of the spawn zone at the head of this lane, as sent on wave_lane_chosen.
@export var lane: StringName
## The hidden boss comes out of this lane.
@export var is_main: bool = false
@export var glow_material: ShaderMaterial
@export var rune_material: ShaderMaterial
@export var flame_material: ShaderMaterial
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
## Width and height of the flame on a crystal, and metres from the ground to its foot.
@export var flame_size := Vector2(1.3, 1.9)
@export var flame_lift: float = 1.2
## Loudness of a crystal catching fire.
@export var catch_db: float = -7.0
@export var fade_time: float = 0.6

## The latest wave with units in this lane; it goes out with it.
var _wave := 0
var _lit := false
## Metres along the lane the fire has come, and the crystal that catches next.
var _front := 0.0
var _next := 0
var _running := false
## For each crystal in the order they catch: metres along the lane, and its place in stone_spots.
var _order: Array[Vector2] = []
var _voices: Array[AudioStreamPlayer3D] = []
var _still := false
## Where the stones stand, in the lane's own space.
var stone_spots := PackedVector3Array()
var _level := 0.0
var _tween: Tween
var _materials: Array[ShaderMaterial] = []


func _ready() -> void:
	add_to_group(GROUP)
	rebuild()
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduced_motion":
			_set_still(value == true))
	EventBus.enemy_spawned.connect(_on_enemy_spawned)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.run_started.connect(go_out)
	EventBus.hidden_wave_started.connect(_on_hidden_wave.unbind(1))
	EventBus.hidden_wave_ended.connect(go_out)


## Lays the light and the stones again from the materials, and stays as awake as it was.
func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_materials.clear()
	stone_spots.clear()
	_order.clear()
	_voices.clear()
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
	for i in VOICES:
		_voices.append(_new_voice())
	_set_level(_level)
	_set_front(_front)
	_set_still(GameState.get_setting(&"reduced_motion", false) == true)


func is_lit() -> bool:
	return _lit


## The wave it burns for, 0 while it is dark. One lit with no unit yet, as for the hidden boss, counts as the first.
func lit_wave() -> int:
	return maxi(_wave, 1) if _lit else 0


## Co-op client: lights as for the first unit of that wave.
func follow(wave: int) -> void:
	_wave = maxi(_wave, wave)
	light_up()


## The same for one who comes in once it burns already: all of it at once, and without a sound.
func stand_lit(wave: int) -> void:
	_wave = maxi(_wave, wave)
	_lit = true
	if _tween != null:
		_tween.kill()
	_set_level(1.0)
	_next = _order.size()
	_set_front(_end())
	_running = false
	for voice in _voices:
		voice.stop()


func _on_enemy_spawned(node: Node) -> void:
	var unit := node as Enemy
	if unit == null or unit is LivingAltar or unit.lane_path != get_parent():
		return
	_wave = maxi(_wave, unit.spawn_wave)
	light_up()


func _on_wave_cleared(wave_index: int) -> void:
	# An older wave that falls late leaves the lane of the one after it lit.
	if wave_index >= _wave:
		go_out()


func _on_hidden_wave() -> void:
	if is_main:
		light_up()


func light_up() -> void:
	if _lit:
		return
	_lit = true
	if _tween != null:
		_tween.kill()
	_set_level(1.0)
	_next = 0
	_set_front(0.0)
	_running = true
	if _still:
		# All at once, with the sound of one.
		_catch(0)
		_next = _order.size()
		_set_front(_end())
		_running = false


func go_out() -> void:
	_wave = 0
	_running = false
	if not _lit:
		return
	_lit = false
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_level, _level, 0.0, fade_time).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	if not _running:
		return
	_set_front(_front + _speed() * delta)
	while _next < _order.size() and _order[_next].x <= _front:
		_catch(_next)
		_next += 1
	_running = _front < _end()


func _catch(index: int) -> void:
	if index >= _order.size() or _voices.is_empty():
		return
	var voice := _voices[index % _voices.size()]
	voice.position = stone_spots[int(_order[index].y)] + Vector3.UP * flame_lift
	var tone := NOTES[index % NOTES.size()] + 12 * (index / NOTES.size())
	voice.pitch_scale = pow(2.0, tone / 12.0)
	voice.play()


## Heard as loud from anywhere on the map, from the side the lane lies on.
func _new_voice() -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = CATCH
	voice.bus = &"SFX"
	voice.volume_db = catch_db
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	add_child(voice)
	return voice


func _speed() -> float:
	return flame_material.get_shader_parameter(&"catch_speed")


func _end() -> float:
	return (_order[-1].x if not _order.is_empty() else 0.0) + _speed() * SETTLE


func _set_front(metres: float) -> void:
	_front = metres
	for material in _materials:
		material.set_shader_parameter(&"catch_front", metres)


func _set_level(value: float) -> void:
	_level = value
	for material in _materials:
		material.set_shader_parameter(&"level", value)


## Reduced motion: the light stays, nothing runs or sways.
func _set_still(still: bool) -> void:
	_still = still
	for i in _materials.size():
		var source: ShaderMaterial = [glow_material, rune_material, flame_material][i]
		for key: StringName in [&"pulse_speed", &"sway"]:
			if source.get_shader_parameter(key) != null:
				_materials[i].set_shader_parameter(key, 0.0 if still else source.get_shader_parameter(key))


func _own(source: ShaderMaterial) -> ShaderMaterial:
	var copy := source.duplicate() as ShaderMaterial
	copy.set_shader_parameter(&"catch_speed", _speed())
	_materials.append(copy)
	return copy


func _lay_stones(curve: Curve3D) -> void:
	var flame := QuadMesh.new()
	flame.size = flame_size
	flame.center_offset = Vector3.UP * flame_size.y * 0.5
	var spots: Array[Transform3D] = []
	# For each of them how far along the lane it stands, and where the fire lights it: the two of a pair take turns.
	var metres := PackedVector2Array()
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
			metres.append(Vector2(offset, offset + (stone_gap * 0.5 if turn > 0.0 else 0.0)))
			_order.append(Vector2(metres[-1].y, stone_spots.size()))
			stone_spots.append(spots[-1].origin)
	_order.sort()
	for k in stone_pieces.size():
		var turns: Array[Transform3D] = []
		for i in range(k, spots.size(), stone_pieces.size()):
			turns.append(spots[i].scaled_local(Vector3.ONE * stone_scale))
		_scatter("Stones%d" % (k + 1), KitPieces.mesh_of(stone_pieces[k]), KitPieces.MATERIAL, turns)
	var runes: Array[Transform3D] = []
	var flames: Array[Transform3D] = []
	for spot in spots:
		runes.append(spot.translated(Vector3.UP * rune_lift).scaled_local(Vector3.ONE * rune_scale))
		flames.append(Transform3D(Basis.IDENTITY, spot.origin + Vector3.UP * flame_lift))
	_scatter("Runes", KitPieces.mesh_of(rune_piece), _own(rune_material), runes, metres)
	_scatter("Flames", flame, _own(flame_material), flames, metres)


## metres is for the light that runs past them: how far along the lane each one stands, and where the fire lights it.
func _scatter(called: String, mesh: Mesh, material: Material, spots: Array[Transform3D], metres := PackedVector2Array()) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = not metres.is_empty()
	many.mesh = mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
		if many.use_custom_data:
			many.set_instance_custom_data(i, Color(metres[i].x, metres[i].y, 0.0))
	var node := MultiMeshInstance3D.new()
	node.name = called
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The flames turn to the camera and flare out of the box they are reckoned in.
	node.extra_cull_margin = 3.0
	add_child(node)
