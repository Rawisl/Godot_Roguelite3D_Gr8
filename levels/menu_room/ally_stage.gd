class_name AllyStage
extends Node3D
## What the ally screen puts up before the door of the tavern: the heroes the account has, those of the party a step ahead
## in a gold ring, the price of a roll on a board by the door, and the place where the one a roll brings comes in. The
## spots, lamps and cameras are nodes to be moved in the editor.

## Size of the heroes next to the fox and the door.
@export var figure_scale := 1.25

var _figures: Dictionary[StringName, AllyFigure] = {}
## Who stands on each of the front spots, empty for nobody: a hero keeps its side while the other one changes.
var _front: Array[StringName] = []
var _guest: AllyFigure

@onready var _lineup: Node3D = %Lineup
@onready var _waiting: Node3D = %Waiting
@onready var _ahead: Node3D = %Ahead
@onready var _price: Label3D = %Price
@onready var _guest_from: Marker3D = %GuestFrom
@onready var _guest_to: Marker3D = %GuestTo
@onready var _guest_lamp: Light3D = %GuestLamp
@onready var lineup_camera: Camera3D = %LineupCamera
@onready var guest_camera: Camera3D = %GuestCamera


func _ready() -> void:
	_front.resize(_ahead.get_child_count())
	_guest_lamp.hide()
	for ring: Node3D in _rings():
		ring.hide()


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


## True when a ray meets the door.
func door_on(from: Vector3, to: Vector3) -> bool:
	var door := %Door as CollisionShape3D
	var size := (door.shape as BoxShape3D).size
	return AABB(-size * 0.5, size).intersects_segment(door.to_local(from), door.to_local(to)) != null


## Clears the stage for the one who comes: everybody else and the price go out of sight.
func clear_for_guest() -> void:
	_lineup.hide()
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
	_lineup.show()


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
