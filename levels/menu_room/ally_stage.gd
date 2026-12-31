class_name AllyStage
extends Node3D
## What the ally screen puts up in the tavern: the heroes the account has before the door, those of the party a step ahead
## in a gold ring; the quest board, with sheets that show only the dark shape of somebody; the fox, who takes one down and
## burns it; and the place where the one it calls comes in. The spots, lamps and cameras are nodes to be moved in the editor.

const POSTER := preload("res://levels/menu_room/hero_poster.tscn")

## Size of the heroes and the fox next to the door.
@export var figure_scale := 1.25
@export_group("Quest board")
@export var fewest_posters := 2
@export var most_posters := 4
## Width of a sheet when this few hang there, and when it is this many.
@export var poster_width_few := 0.56
@export var poster_width_many := 0.33
## Room the sheets share on the board, in metres.
@export var board_width := 1.4
## Where the fox stands to take a sheet: this far to the side of it and before it.
@export var take_side := 0.7
@export var take_reach := 0.95
@export var reach_time := 0.28
@export var turn_time := 0.5
@export var burn_time := 1.3
## Where the paw holds the sheet up, in the fox's own space.
@export var hold_at := Vector3(-0.5, 0.8, 0.38)
## Width of the sheet in its paw.
@export var held_width := 0.66

var _figures: Dictionary[StringName, AllyFigure] = {}
## Who stands on each of the front spots, empty for nobody: a hero keeps its side while the other one changes.
var _front: Array[StringName] = []
var _guest: AllyFigure
var _posters: Array[HeroPoster] = []
var _fox: TavernFox
## The sheet that was taken, how far it is from the board to the paw, and where it hung.
var _taken: HeroPoster
var _carried := 0.0
var _hung := Transform3D()
var _taking: Tween

@onready var _lineup: Node3D = %Lineup
@onready var _waiting: Node3D = %Waiting
@onready var _ahead: Node3D = %Ahead
@onready var _price: Label3D = %Price
@onready var _guest_from: Marker3D = %GuestFrom
@onready var _guest_to: Marker3D = %GuestTo
@onready var _guest_lamp: Light3D = %GuestLamp
@onready var _board: Marker3D = %BoardMiddle
@onready var _board_lamp: Light3D = %BoardLamp
@onready var _fox_from: Marker3D = %FoxFrom
@onready var _fox_spot: Marker3D = %FoxSpot
@onready var board_camera: Camera3D = %BoardCamera
@onready var lineup_camera: Camera3D = %LineupCamera
@onready var guest_camera: Camera3D = %GuestCamera


func _ready() -> void:
	_front.resize(_ahead.get_child_count())
	_guest_lamp.hide()
	for ring: Node3D in _rings():
		ring.hide()
	_fox = TavernFox.create()
	_fox.scale = Vector3.ONE * figure_scale
	add_child(_fox)
	_fox.hide()
	hang_posters()


func _process(_delta: float) -> void:
	if _taken == null:
		return
	# Held up by its lower edge, upright and towards the camera.
	var from := _hung.orthonormalized()
	var size := lerpf(_hung.basis.x.length(), held_width, _carried)
	var held := Transform3D(Basis.from_euler(Vector3(-0.08, 0.15, 0.06)), to_local(_fox.paw()) + Vector3(-0.22, 0.62, 0.05) * size)
	_taken.transform = Transform3D(from.basis.slerp(held.basis, _carried).scaled(Vector3.ONE * size), from.origin.lerp(held.origin, _carried))


## Shows the heroes of these ids, and has those of the party step ahead and the others go back to their places. at_once
## puts them there without a walk.
func show_heroes(owned: Array[StringName], party: Array[StringName], at_once: bool) -> void:
	for id: StringName in _figures.keys():
		if not owned.has(id):
			_figures[id].queue_free()
			_figures.erase(id)
	for spot in _front.size():
		if not party.has(_front[spot]):
			_front[spot] = &""
	for id in party:
		if not _front.has(id) and _front.has(&""):
			_front[_front.find(&"")] = id
	for index in owned.size():
		var id := owned[index]
		var fresh := not _figures.has(id)
		if fresh:
			_figures[id] = AllyFigure.of(AllyRoster.find(id))
			_figures[id].scale = Vector3.ONE * figure_scale
			_lineup.add_child(_figures[id])
		var spot := _place_of(id)
		if fresh or at_once:
			_figures[id].stand(spot)
		elif not _figures[id].position.is_equal_approx(spot.origin):
			_figures[id].walk_to(spot)
	var rings := _rings()
	for spot in rings.size():
		rings[spot].visible = _front[spot] != &""


func figure(id: StringName) -> AllyFigure:
	return _figures.get(id)


## The heroes from left to right.
func ids() -> Array[StringName]:
	var found: Array[StringName] = []
	found.assign(_figures.keys())
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return _figures[a].position.x < _figures[b].position.x)
	return found


func set_price(text: String, color: Color) -> void:
	_price.text = text
	_price.modulate = color


## The hero a ray meets first, empty for none.
func hero_on(from: Vector3, to: Vector3) -> StringName:
	var best := &""
	var nearest := INF
	for id in _figures:
		var distance := _figures[id].hit_by(from, to)
		if distance < nearest:
			nearest = distance
			best = id
	return best


#region Quest board
## True when a ray meets the board.
func board_on(from: Vector3, to: Vector3) -> bool:
	var board := %Board as CollisionShape3D
	var size := (board.shape as BoxShape3D).size
	return AABB(-size * 0.5, size).intersects_segment(board.to_local(from), board.to_local(to)) != null


## Pins up fresh sheets, a few of them, each with another shape.
func hang_posters() -> void:
	for poster in _posters:
		poster.queue_free()
	_posters.clear()
	var count := randi_range(fewest_posters, most_posters)
	var pictures := range(HeroPoster.PICTURES.size())
	pictures.shuffle()
	var width := remap(count, fewest_posters, most_posters, poster_width_few, poster_width_many)
	for index in count:
		var poster := POSTER.instantiate() as HeroPoster
		add_child(poster)
		poster.show_picture(pictures[index])
		poster.position = _board.position + Vector3((index + 0.5) / count - 0.5, randf_range(-0.03, 0.03), 0.0) * Vector3(board_width, 1.0, 1.0)
		poster.rotation.z = deg_to_rad(randf_range(-3.5, 3.5))
		poster.scale = Vector3.ONE * width
		_posters.append(poster)


## The sheets from left to right.
func posters() -> Array[HeroPoster]:
	return _posters


## The sheet a ray meets, -1 for none.
func poster_on(from: Vector3, to: Vector3) -> int:
	for index in _posters.size():
		if _posters[index].hit_by(from, to) < INF:
			return index
	return -1


## Everybody but the fox goes out of sight, and it walks up to the board.
func open_board() -> void:
	_lineup.hide()
	_board_lamp.show()
	_fox.show()
	_fox.stand(_fox_from.transform)
	_fox.walk_to(_fox_spot.transform)


func close_board() -> void:
	_lineup.show()
	_board_lamp.hide()
	_fox.hide()


func fox() -> TavernFox:
	return _fox


## The fox steps up to a sheet, takes it down, turns round with it and burns it. is_taking() tells when that is over.
func take_poster(index: int) -> void:
	_taken = null
	var poster := _posters[index]
	_hung = poster.transform
	var spot := Transform3D(Basis(Vector3.UP, PI), Vector3(poster.position.x + take_side, 0.0, poster.position.z + take_reach))
	_fox.walk_to(spot)
	_taking = create_tween()
	_taking.tween_interval(_fox.walk_time(spot.origin))
	_taking.tween_callback(func() -> void: _fox.reach_to(_fox.to_local(poster.global_position), reach_time))
	_taking.tween_interval(reach_time)
	_taking.tween_callback(func() -> void:
		_posters.erase(poster)
		_taken = poster
		_carried = 0.0
		poster.take_down()
		AudioManager.play(&"reward_cards")
		_fox.turn_to(0.0, turn_time)
		_fox.reach_to(hold_at, turn_time))
	_taking.tween_property(self, ^"_carried", 1.0, turn_time).set_trans(Tween.TRANS_SINE)
	_taking.tween_interval(0.2)
	_taking.tween_callback(AudioManager.play.bind(&"film_flame"))
	_taking.tween_method(poster.set_burnt, 0.0, 1.0, burn_time)
	_taking.tween_callback(_fox.lower_paw.bind(0.3))


func is_taking() -> bool:
	return _taking != null and _taking.is_running()


## Over with the sheet, wherever it was, and the fox looks to the door.
func end_taking(index: int) -> void:
	if is_taking():
		_taking.kill()
	_fox.lower_paw(0.2)
	if _taken == null and index < _posters.size():
		_taken = _posters.pop_at(index)
	if _taken != null:
		_taken.queue_free()
		_taken = null
	var way := _guest_to.position - _fox.position
	_fox.turn_to(atan2(way.x, way.z), 0.35)
#endregion


func light_for_guest() -> void:
	_guest_lamp.show()


## The hero comes in through the door. Returns once it stands in the room.
func bring_guest(hero: AllyData) -> void:
	_guest = AllyFigure.of(hero)
	_guest.scale = Vector3.ONE * figure_scale
	add_child(_guest)
	_guest.stand(_guest_from.transform)
	await _guest.walk_to(_guest_to.transform)


## Puts the one who comes where it was walking to.
func hurry_guest() -> void:
	if _guest != null:
		_guest.stand(_guest_to.transform)


func guest() -> AllyFigure:
	return _guest


func end_guest() -> void:
	if _guest != null:
		_guest.queue_free()
		_guest = null
	_guest_lamp.hide()
	_fox.stand(_fox_spot.transform)
	hang_posters()


## A hero has the same waiting place whoever else is there.
func _place_of(id: StringName) -> Transform3D:
	var spot := _front.find(id)
	if spot >= 0:
		return (_ahead.get_child(spot) as Node3D).transform
	var index := AllyRoster.all().find(AllyRoster.find(id))
	return (_waiting.get_child(index % _waiting.get_child_count()) as Node3D).transform


func _rings() -> Array[Node3D]:
	var found: Array[Node3D] = []
	for spot in _ahead.get_children():
		found.append(spot.get_child(0) as Node3D)
	return found
