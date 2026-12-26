class_name TowerSkillFxManager
extends Node
## Draws the shots of the tower cards: the lightning of Loi Tien between the enemies it jumps to, and the
## beam of Phao Laser, the hit of a Cu Tien giant arrow and the ring under an enemy marked by Ten Chi Diem. Picks up towers as they enter the tree, like HitFxManager. Everything of a kind is
## one MultiMesh, and it runs on game time. The hole in the ground draws itself (LaserHole).

const BOLT_MATERIAL := preload("res://art/materials/skill_chain_bolt.tres")
const BEAM_MATERIAL := preload("res://art/materials/tower_laser_beam.tres")
## Most lightning legs and beams at once; when full the oldest gives way.
const BOLTS := 48
const BEAMS := 8
const MARK_MATERIAL := preload("res://art/materials/tower_mark_ring.tres")
const MARKS := 96
## The mark ring fades over its last seconds.
const MARK_FADE := 0.6

@export var bolt_width := 0.9
@export var bolt_life := 0.22
@export var beam_width := 1.1
@export var beam_life := 0.35
## Height on the enemy the lightning and the beam end at.
@export var chest_height := 1.0
## Height of the row of zaps over the feet, and how long it shows.
@export var shock_height := 2.3
@export var shock_life := 0.5
@export var bolt_color := Color(0.6, 0.55, 1.0)
@export var beam_color := Color(1.0, 0.55, 0.2)
@export var giant_color := Color(0.45, 1.0, 0.78)
## Height of the mark ring over the feet, and the metres it reaches past the body.
@export var mark_lift := 0.07
@export var mark_margin := 0.45

## Pieces showing now: {from, to, age, seed}.
var _bolts: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
## Marked enemies -> radius of their ring. Untyped: an enemy can be freed while in it.
var _marked: Dictionary = {}
var _mark_node: MultiMeshInstance3D
var _bolt_node: MultiMeshInstance3D
var _beam_node: MultiMeshInstance3D
var _sprites: SkillSprites


func _ready() -> void:
	_bolt_node = _make_pieces("Bolts", BOLTS, BOLT_MATERIAL)
	_beam_node = _make_pieces("Beams", BEAMS, BEAM_MATERIAL)
	_mark_node = _make_pieces("Marks", MARKS, MARK_MATERIAL)
	_sprites = SkillSprites.new()
	add_child(_sprites)
	_set_reduce_flash(GameState.get_setting(&"reduce_flash", false) == true)
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduce_flash":
			_set_reduce_flash(value == true))
	get_tree().node_added.connect(_on_node_added)
	for node in get_tree().get_nodes_in_group(&"tower"):
		_on_node_added(node)


func _make_pieces(label: String, count: int, base: ShaderMaterial) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	var box := AABB(Vector3(-300.0, -20.0, -300.0), Vector3(600.0, 80.0, 600.0))
	var multi := SkillMultiMesh.make(quad, count, box, true, true)
	multi.visible_instance_count = 0
	return SkillMultiMesh.attach(self, label, multi, base.duplicate() as ShaderMaterial)


func _set_reduce_flash(on: bool) -> void:
	_sprites.flicker = 0.0 if on else 1.0
	(_bolt_node.material_override as ShaderMaterial).set_shader_parameter(&"flicker", 0.0 if on else 1.0)
	(_beam_node.material_override as ShaderMaterial).set_shader_parameter(&"core_gain", 0.7 if on else 1.4)


func _on_node_added(node: Node) -> void:
	var tower := node as Tower
	if tower == null or tower.chain_struck.is_connected(play_chain):
		return
	tower.chain_struck.connect(play_chain)
	tower.laser_fired.connect(play_laser)
	tower.enemy_marked.connect(show_mark)
	tower.giant_struck.connect(play_giant_hit)
	tower.enemy_shocked.connect(show_shock)


func play_chain(points: PackedVector3Array) -> void:
	var up := Vector3.UP * chest_height
	for i in range(1, points.size()):
		_add(_bolts, BOLTS, points[i - 1] + up, points[i] + up)
		_sprites.spawn(SkillSprites.KIND_BURST, points[i] + up, Vector3.ZERO, 0.8, bolt_life, bolt_color)


func play_laser(from: Vector3, to: Vector3) -> void:
	var at := to + Vector3.UP * chest_height
	_add(_beams, BEAMS, from, at)
	_sprites.spawn(SkillSprites.KIND_GLOW, from, Vector3.ZERO, 1.4, beam_life, beam_color)
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, 2.2, beam_life, beam_color)
	_sprites.spawn(SkillSprites.KIND_RING, to + Vector3.UP * 0.1, Vector3.ZERO, 3.0, beam_life, beam_color)
	for i in 10:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 10.0)
		_sprites.spawn(SkillSprites.KIND_SPARK, at, way * randf_range(2.0, 5.0) + Vector3.UP * randf_range(1.0, 4.0),
				0.22, randf_range(0.3, 0.6), beam_color, 1.5, 9.0)


## A row of sparks over the head, one for each zap; a burst when they stun.
func show_shock(e: Enemy, stacks: int, stunned: bool) -> void:
	var at := e.global_position
	if stunned:
		_sprites.spawn(SkillSprites.KIND_BURST, at + Vector3.UP * chest_height, Vector3.ZERO, 2.4, 0.35, bolt_color)
		_sprites.spawn(SkillSprites.KIND_RING, at + Vector3.UP * 0.1, Vector3.ZERO, 2.4, 0.35, bolt_color)
		return
	var camera := get_viewport().get_camera_3d()
	var across := camera.global_basis.x if camera != null else Vector3.RIGHT
	for i in stacks:
		_sprites.spawn(SkillSprites.KIND_GLOW, at + Vector3.UP * shock_height + across * (float(i) - 0.5 * float(stacks - 1)) * 0.3,
				Vector3.ZERO, 0.35, shock_life, bolt_color)


func play_giant_hit(pos: Vector3, radius: float) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, pos, Vector3.ZERO, radius, 0.3, giant_color)
	_sprites.spawn(SkillSprites.KIND_RING, pos, Vector3.ZERO, 2.0 * radius, 0.35, giant_color)
	for i in int(5.0 * radius):
		var way := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		_sprites.spawn(SkillSprites.KIND_SPARK, pos, way * randf_range(3.0, 7.0) + Vector3.UP * randf_range(1.0, 4.0),
				0.2, randf_range(0.3, 0.5), giant_color, 1.5, 9.0)


func show_mark(e: Enemy) -> void:
	if _marked.has(e):
		return
	# How far the body reaches: a point well outside it, less its distance to the hurt box.
	var away := 20.0
	var body := away - sqrt(e.flat_hit_distance_sq(e.global_position + Vector3.RIGHT * away))
	_marked[e] = clampf(body, 0.3, 4.0) + mark_margin


func _draw_marks() -> void:
	var multi := _mark_node.multimesh
	var used := 0
	for e: Variant in _marked.keys():
		if not is_instance_valid(e) or e.is_dead or e.mark_timer <= 0.0:
			_marked.erase(e)
			continue
		if used >= MARKS:
			continue
		var size: float = _marked[e] * 2.0
		# The quad lies flat, facing up.
		multi.set_instance_transform(used, Transform3D(Basis(Vector3.RIGHT * size, Vector3.FORWARD * size, Vector3.UP),
				e.global_position + Vector3.UP * mark_lift))
		multi.set_instance_custom_data(used, Color(e.mark_pct / TowerCards.mark_value(&"commander_bonus_max", 1),
				minf(e.mark_timer / MARK_FADE, 1.0), 0.0, 0.0))
		used += 1
	multi.visible_instance_count = used


func _add(list: Array[Dictionary], limit: int, from: Vector3, to: Vector3) -> void:
	if from.is_equal_approx(to):
		return
	if list.size() >= limit:
		list.pop_front()
	list.append({"from": from, "to": to, "age": 0.0, "seed": randf() * 90.0})


func _process(delta: float) -> void:
	_sprites.advance(delta)
	_draw_marks()
	_draw(_bolt_node.multimesh, _bolts, bolt_width, bolt_life, delta)
	_draw(_beam_node.multimesh, _beams, beam_width, beam_life, delta)


func _draw(multi: MultiMesh, list: Array[Dictionary], width: float, life: float, delta: float) -> void:
	if list.is_empty() and multi.visible_instance_count == 0:
		return
	for i in range(list.size() - 1, -1, -1):
		list[i].age += delta
		if list[i].age >= life:
			list.remove_at(i)
	for i in list.size():
		var piece := list[i]
		var axis: Vector3 = piece.to - piece.from
		var across := axis.cross(Vector3.UP)
		across = across.normalized() if across.length() > 0.001 else Vector3.RIGHT
		var share: float = piece.age / life
		multi.set_instance_transform(i, Transform3D(Basis(axis, across * width, axis.cross(across).normalized()),
				(piece.from + piece.to) * 0.5))
		# Read by the bolt shader only: strength, opacity, drawn back; then age, gain, shape seed.
		multi.set_instance_color(i, Color(0.35, 1.0 - share, 0.0, 1.0))
		multi.set_instance_custom_data(i, Color(piece.age, 1.2, piece.seed, 0.0) if multi == _bolt_node.multimesh
				else Color(share, 0.0, 0.0, 0.0))
	multi.visible_instance_count = list.size()
