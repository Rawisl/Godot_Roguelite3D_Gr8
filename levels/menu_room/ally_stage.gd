class_name AllyStage
extends Node3D
## What the ally screen puts up in the tavern: the heroes of the party, each passing the time at a place of its own; the sheets that hang on the quest board, each with the dark shape of somebody; what the fox sees as it takes one down and burns it; and the place where the one it calls comes in.
## The spots, lamps and cameras are nodes to be moved in the editor.

const POSTER := preload("res://levels/menu_room/hero_poster.tscn")

## Size of the heroes and the fox next to the door.
@export var figure_scale := 1.25
@export_group("Quest board")
@export var fewest_posters := 2
@export var most_posters := 4
## Width of a sheet when this few hang there, and when it is this many, and how much one may differ from another.
@export var poster_width_few := 0.36
@export var poster_width_many := 0.29
@export var poster_width_varies := 0.12
@export var poster_turn_degrees := 9.0
## The part of the board the sheets keep to, in metres.
@export var board_size := Vector2(1.76, 1.08)
## Light around the board while it waits to be pressed, while it is pointed at, and seconds from one to the other.
@export var glow_waiting := 1.0
@export var glow_pointed := 2.2
@export var glow_time := 0.2
@export_group("Taking a sheet")
## Metres the eyes are from the sheet as the paw takes it, and how far they draw back to look at it.
@export var take_from := 0.8
@export var draw_back := 0.6
@export var step_time := 0.6
@export var reach_time := 0.3
@export var draw_time := 0.55
@export var look_time := 0.75
@export var burn_time := 1.4
## Where the sheet is held before the eyes, how wide it is there, and where the paw has it from the sheet's middle, in
## widths of the sheet.
@export var hold_at := Vector3(-0.03, 0.03, -0.68)
@export var held_width := 0.33
@export var paw_on_sheet := Vector3(0.3, -0.62, 0.06)
## Where the paw comes up from.
@export var paw_from := Vector3(0.55, -0.75, -0.25)
@export_group("Light of the heroes")
## Seconds between one hero and the next as they appear and vanish.
@export var appear_step := 0.18
@export var vanish_step := 0.05
@export_group("")

var _figures: Dictionary[StringName, AllyFigure] = {}
## Which of the poses each of them has.
var _pose_of: Dictionary[StringName, int] = {}
var _guest: AllyFigure
var _posters: Array[HeroPoster] = []
var _fox: TavernFox
var _arm: TavernFox
## The sheet that was taken.
var _taken: HeroPoster
var _taking: Tween
var _glow: ShaderMaterial
var _glowing: Tween
var _time := 0.0

@onready var _lineup: Node3D = %Lineup
## The places to be, each with the clip a hero plays there (metadata clip).
@onready var _poses: Node3D = %Poses
@onready var _guest_from: Marker3D = %GuestFrom
@onready var _guest_to: Marker3D = %GuestTo
@onready var _guest_lamp: Light3D = %GuestLamp
@onready var _board: Marker3D = %BoardMiddle
@onready var _board_glow: MeshInstance3D = %BoardGlow
@onready var _board_top: Marker3D = %BoardTop
@onready var _fox_spot: Marker3D = %FoxSpot
@onready var board_camera: Camera3D = %BoardCamera
## What the fox sees while it takes a sheet.
@onready var eyes: Camera3D = %Eyes
@onready var _hands: Node3D = %Hands
@onready var lineup_camera: Camera3D = %LineupCamera
@onready var guest_camera: Camera3D = %GuestCamera


func _ready() -> void:
	_guest_lamp.hide()
	_glow = _board_glow.mesh.surface_get_material(0).duplicate() as ShaderMaterial
	_board_glow.material_override = _glow
	_glow.set_shader_parameter(&"strength", glow_waiting)
	_fox = TavernFox.create()
	_fox.scale = Vector3.ONE * figure_scale
	add_child(_fox)
	_fox.stand(_fox_spot.transform)
	_fox.hide()
	_arm = TavernFox.as_arm()
	_hands.add_child(_arm)
	_arm.transform = (%ArmSpot as Marker3D).transform
	_arm.hide()
	hang_posters()


func _process(delta: float) -> void:
	# What is held is never quite still.
	_time += delta
	_hands.position = Vector3(sin(_time * 1.3), sin(_time * 2.1), 0.0) * 0.006
	_hands.rotation.z = sin(_time * 1.7) * 0.012


## Has these heroes in the tavern and nobody else: the others go up in light, and those who are not there come out of it
## after a moment, one after the other, each at a place that is free.
func summon(party: Array[StringName], delay: float) -> void:
	_lineup.show()
	for id: StringName in _figures.keys():
		if not party.has(id):
			var gone := _figures[id]
			gone.vanish(0.0)
			gone.create_tween().tween_callback(gone.queue_free).set_delay(1.0)
			_figures.erase(id)
			_pose_of.erase(id)
	var turn := 0
	for id in party:
		if not _figures.has(id):
			var free := range(_poses.get_child_count()).filter(func(place: int) -> bool: return not _pose_of.values().has(place))
			_pose_of[id] = free.pick_random()
			_figures[id] = AllyFigure.of(AllyRoster.find(id))
			_figures[id].scale = Vector3.ONE * figure_scale
			_figures[id].hide()
			_lineup.add_child(_figures[id])
			var place := _poses.get_child(_pose_of[id]) as Marker3D
			_figures[id].stand(place.transform)
			_figures[id].pose(place.get_meta(&"clip"))
		if not _figures[id].visible:
			_figures[id].appear(delay + turn * appear_step)
			turn += 1


func figure(id: StringName) -> AllyFigure:
	return _figures.get(id)


## The heroes from left to right.
func ids() -> Array[StringName]:
	var found: Array[StringName] = []
	found.assign(_figures.keys())
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return _figures[a].position.x < _figures[b].position.x)
	return found


## The heroes go up in light, one after the other. Their lamps stay.
func vanish() -> void:
	var index := 0
	for id in ids():
		_figures[id].vanish(index * vanish_step)
		index += 1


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


## Over the board, for its name.
func board_top() -> Vector3:
	return _board_top.global_position


## The light around the board: one of glow_waiting and glow_pointed, or 0 for none, as when the sheets are looked at.
func light_board(strength: float) -> void:
	if _glowing != null:
		_glowing.kill()
	_glowing = create_tween()
	_glowing.tween_property(_glow, ^"shader_parameter/strength", strength, glow_time)


## Pins up fresh sheets, a few of them, here and there on the board.
func hang_posters() -> void:
	for poster in _posters:
		poster.queue_free()
	_posters.clear()
	var count := randi_range(fewest_posters, most_posters)
	var places := _scatter(count)
	for index in count:
		var poster := POSTER.instantiate() as HeroPoster
		add_child(poster)
		var place := places[index]
		poster.position = _board.position + Vector3(place.get_center().x, place.get_center().y, index * 0.006)
		poster.rotation.z = deg_to_rad(randf_range(-poster_turn_degrees, poster_turn_degrees))
		poster.scale = Vector3.ONE * place.size.x
		_posters.append(poster)


## Places for this many sheets around the middle of the board, at random but clear of each other and not in a row. The best
## of many throws where none is perfect.
func _scatter(count: int) -> Array[Rect2]:
	var best: Array[Rect2] = []
	var least := INF
	var usual := remap(count, fewest_posters, most_posters, poster_width_few, poster_width_many)
	for throw in 400:
		var places: Array[Rect2] = []
		var fault := 0.0
		var heights := Vector2(INF, -INF)
		for index in count:
			var size := Vector2(1.0, 1.5) * usual * randf_range(1.0 - poster_width_varies, 1.0 + poster_width_varies)
			var free := board_size - size
			var place := Rect2(Vector2(randf() - 0.5, randf() - 0.5) * free - size * 0.5, size)
			for other in places:
				fault += place.grow(0.02).intersection(other).get_area()
			heights = Vector2(minf(heights.x, place.get_center().y), maxf(heights.y, place.get_center().y))
			places.append(place)
		fault += maxf(0.16 - (heights.y - heights.x), 0.0)
		if fault < least:
			least = fault
			best = places
		if fault <= 0.0:
			break
	best.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.get_center().x < b.get_center().x)
	return best


## The sheets from left to right.
func posters() -> Array[HeroPoster]:
	return _posters


## The sheet a ray meets first, -1 for none.
func poster_on(from: Vector3, to: Vector3) -> int:
	var best := -1
	var nearest := INF
	for index in _posters.size():
		var distance := _posters[index].hit_by(from, to)
		if distance < nearest:
			nearest = distance
			best = index
	return best


func fox() -> TavernFox:
	return _fox


## Through the eyes of the fox: they come up to a sheet, the paw reaches out and takes it off its pin, holds it close to
## look at it, and it burns away. eyes shows it all; is_taking() tells when that is over.
func take_poster(index: int) -> void:
	var poster := _posters[index]
	var from := board_camera.transform
	var close := Transform3D(Basis.IDENTITY, poster.position + Vector3(0.0, 0.03, take_from))
	var back := Transform3D(Basis.from_euler(Vector3(-0.05, 0.0, 0.0)), close.origin + Vector3(0.0, 0.05, draw_back))
	var hanging := paw_on_sheet * poster.scale.x - Vector3(0.0, 0.03, take_from)
	var held := Transform3D(Basis.from_euler(Vector3(-0.1, 0.06, 0.04)).scaled(Vector3.ONE * held_width), hold_at)
	eyes.transform = from
	_arm.reach_to(paw_from, 0.0)
	_arm.show()
	_taking = create_tween().set_trans(Tween.TRANS_SINE)
	_taking.tween_method(func(way: float) -> void: eyes.transform = from.interpolate_with(close, way), 0.0, 1.0, step_time)
	_taking.parallel().tween_callback(_arm.reach_to.bind(hanging + Vector3(0.05, -0.12, 0.12), step_time * 0.6)).set_delay(step_time * 0.4)
	_taking.tween_callback(_arm.reach_to.bind(hanging, reach_time))
	_taking.tween_interval(reach_time + 0.05)
	_taking.tween_callback(func() -> void:
		_posters.erase(poster)
		_taken = poster
		poster.take_down()
		poster.reparent(_hands)
		AudioManager.play(&"reward_cards")
		_arm.reach_to(hold_at + paw_on_sheet * held_width, draw_time)
		var pull := poster.create_tween().set_trans(Tween.TRANS_SINE)
		pull.tween_method(_pull.bind(poster, poster.transform, held), 0.0, 1.0, draw_time))
	_taking.tween_method(func(way: float) -> void: eyes.transform = close.interpolate_with(back, way), 0.0, 1.0, draw_time)
	_taking.tween_interval(look_time)
	_taking.tween_callback(AudioManager.play.bind(&"film_flame"))
	_taking.tween_method(poster.set_burnt, 0.0, 1.0, burn_time).set_trans(Tween.TRANS_LINEAR)
	_taking.tween_callback(_arm.reach_to.bind(paw_from, 0.3))
	_taking.tween_interval(0.2)


## The sheet on its way from the board to the paw; it does not shrink out of true as it turns.
func _pull(way: float, poster: HeroPoster, from: Transform3D, to: Transform3D) -> void:
	poster.transform = from.interpolate_with(to, way)


func is_taking() -> bool:
	return _taking != null and _taking.is_running()


## Over with the sheet, wherever it was: from outside the fox stands by the board and looks to the door.
func end_taking(index: int) -> void:
	if is_taking():
		_taking.kill()
	if _taken == null and index < _posters.size():
		_taken = _posters.pop_at(index)
	if _taken != null:
		_taken.queue_free()
		_taken = null
	_arm.hide()
	_fox.show()
#endregion


func light_for_guest() -> void:
	_guest_lamp.show()


## The hero comes in through the door. Returns once it stands in the room.
func bring_guest(hero: AllyData) -> void:
	_guest = AllyFigure.of(hero)
	_guest.scale = Vector3.ONE * figure_scale
	add_child(_guest)
	_guest.stand(_guest_from.transform)
	# Its first picture would be the bare model with its arms out.
	_guest.hide()
	get_tree().process_frame.connect(_guest.show, CONNECT_ONE_SHOT)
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
	_fox.hide()
	hang_posters()
