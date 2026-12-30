class_name CoopTavern
extends Node3D
## The waiting room of co-op as every player sees it: the tavern of the main menu with a fox for everybody who is in,
## each in the colour of that player's place. The server knows nothing of it. Whoever owns the room has the seat in the
## middle; the others keep the seat of their slot, and who had the middle before gets the owner's.
##
## depart() plays the way out (TavernExit) and ends on a white screen; any key cuts it short.

signal departed

const SEATS := 5
## In the order in which the seats fill: at the bar, on the barrel with a whetstone, against the wall beside it, and
## beside the door.
const LEADER := 0
const DRINKER := 1
const SHARPENER := 2
const IDLER := 3
const LEANER := 4

const FOX_SIZE := 1.32
## How high a fox who sits on something stands over its top, before his scale: below zero, his legs hang.
const SIT_DROP := 0.2575
const BARREL_TOP := 0.9
const CLIPS: Array[StringName] = [&"general/Idle_A", &"menu/Sit_Swing", &"menu/Sit_Swing", &"general/Idle_A", &"general/Idle_A"]
const PLACES: Array[Vector3] = [Vector3(0.05, 0.0, -6.3), Vector3(2.95, BARREL_TOP - SIT_DROP * FOX_SIZE, -6.42),
	Vector3(-3.42, BARREL_TOP - SIT_DROP * FOX_SIZE, -7.45), Vector3(-5.0, 0.0, -7.25), Vector3(-2.0, 0.0, -14.95)]
const TURNS: Array[Vector3] = [Vector3(0.0, -0.05, 0.0), Vector3(0.0, 1.35, 0.0), Vector3(0.0, 0.42, 0.0), Vector3(0.0, 0.6, 0.26),
	Vector3(-0.17, 0.12, 0.0)]
## Where the name of a fox hangs, over his head in his own frame.
const TAG_AT: Array[Vector3] = [Vector3(0.0, 1.84, 0.1), Vector3(0.0, 1.84, 0.1), Vector3(0.0, 1.84, 0.1), Vector3(0.0, 1.84, 0.1),
	Vector3(0.0, 1.95, 0.1)]
## The sword of the main menu's fox, against one of these.
const SWORD_SIZE := 0.67 / 1.6
const MUG_SPOT := Vector3(-0.2, 0.895, 0.66)
const STONE_SPOT := Vector3(0.2, 0.6, 0.5)
## Seconds after the start in which a key does not count yet: the one that started it may still be down.
const SKIP_GRACE := 0.5
const SPARKS := 12
## Lamps of the room that throw no shadow here: the map loads meanwhile, on slow machines too.
const PLAIN_LAMPS: Array[String] = ["LampDoor", "LampBar", "LampFox", "TorchLeft", "TorchBoard"]
## The board of the shop is empty while the shop is closed.
const SHOP_BOARD := "ShopBoard*"

@export var mug_size := 0.31
## Strokes of the whetstone.
@export var stroke_speed := 6.0
@export var stroke_length := 0.09
@export var skip_fade := 0.35
@export var spark_materials: Array[Material] = []
@export_group("Vignette")
## Wider than in the main menu, where the fox sits in the middle.
@export var vignette_inner := 0.6
@export var vignette_outer := 1.25

## By seat, for who is in.
var foxes: Dictionary[int, TavernBody] = {}
## By seat: the sword a fox does not have in his hand.
var swords: Dictionary[int, MeshInstance3D] = {}
var mug: Node3D = null
var stone: Node3D = null
## By seat: the slot of who is there.
var _slots: Dictionary[int, int] = {}
var _exit: TavernExit = null
var _skipping := false
var _is_over := false
var _time := 0.0

@onready var room: MenuRoom = %Room
@onready var camera: Camera3D = %Camera
@onready var white: ColorRect = %White
@onready var _hint: Label = %SkipHint


func _ready() -> void:
	room.clear()
	for lamp in PLAIN_LAMPS:
		(room.find_child(lamp) as Light3D).shadow_enabled = false
	for part in room.find_children(SHOP_BOARD, "MeshInstance3D", true, false):
		(part as MeshInstance3D).hide()
	# The room's own material is shared with the main menu.
	var shade := room.get_node("%Shade") as ColorRect
	shade.material = shade.material.duplicate()
	(shade.material as ShaderMaterial).set_shader_parameter(&"inner", vignette_inner)
	(shade.material as ShaderMaterial).set_shader_parameter(&"outer", vignette_outer)
	camera.current = true
	_hint.hide()


static func seat_of(slot: int, owner_slot: int) -> int:
	if owner_slot < 0 or owner_slot >= SEATS:
		return slot
	if slot == owner_slot:
		return LEADER
	return owner_slot if slot == LEADER else slot


## names: slot -> name of everybody here.
func show_party(names: Dictionary, owner_slot: int) -> void:
	if is_departing():
		return
	var wanted: Dictionary[int, int] = {}
	for slot: int in names:
		wanted[seat_of(slot, owner_slot)] = slot
	for seat in SEATS:
		if _slots.get(seat, -1) == wanted.get(seat, -1):
			continue
		_clear_seat(seat)
		if wanted.has(seat):
			_take_seat(seat, wanted[seat])


## Where on the screen the name of a player belongs; INF for nobody.
func tag_spot(slot: int) -> Vector2:
	for seat: int in _slots:
		if _slots[seat] == slot:
			return camera.unproject_position(foxes[seat].node.global_transform * TAG_AT[seat])
	return Vector2.INF


func is_departing() -> bool:
	return _exit != null


func depart() -> void:
	if is_departing():
		return
	_exit = TavernExit.new(self)
	add_child(_exit)
	_exit.finished.connect(_end)
	_hint.text = tr(&"menu.skip_hint")
	_hint.modulate.a = 0.0
	_hint.show()
	create_tween().tween_property(_hint, ^"modulate:a", 1.0, 0.3).set_delay(SKIP_GRACE)


## Straight to the white screen.
func skip() -> void:
	if not is_departing() or _skipping or _is_over:
		return
	_skipping = true
	var fade := create_tween()
	fade.tween_property(white, ^"color:a", 1.0, skip_fade)
	fade.tween_callback(_end)


func _end() -> void:
	if _is_over:
		return
	_is_over = true
	white.color.a = 1.0
	_exit.set_process(false)
	_hint.hide()
	departed.emit()


## Whoever waits for the end hears of it, too, when the room goes in the middle.
func _exit_tree() -> void:
	if is_departing() and not _is_over:
		_is_over = true
		departed.emit()


func _input(event: InputEvent) -> void:
	if not is_departing() or _is_over or not event.is_pressed() or event.is_echo():
		return
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch):
		return
	get_viewport().set_input_as_handled()
	if _exit.time > SKIP_GRACE:
		skip()


func _process(delta: float) -> void:
	_time += delta
	if is_departing():
		return
	for seat: int in foxes:
		foxes[seat].advance(delta)
		pose(seat, 0.0)


func _take_seat(seat: int, slot: int) -> void:
	var model := CoopAlly.MODEL.instantiate() as Node3D
	add_child(model)
	CoopAlly.paint(model, slot)
	(model.find_child("FoxSword", true, false) as Node3D).hide()
	var body := TavernBody.new(model, model.find_child("FoxAnimationPlayer", true, false) as AnimationPlayer, FOX_SIZE)
	body.place(PLACES[seat], Basis.from_euler(TURNS[seat]))
	# Not all in step.
	body.play(CLIPS[seat], 0.0, 1.0, 0.3 + seat * 0.21)
	foxes[seat] = body
	_slots[seat] = slot
	match seat:
		LEADER:
			swords[seat] = _sword_of(body, Vector3(-0.5, 0.52, 0.32), Vector3(0.02, -1.0, 0.0), Vector3.BACK)
		DRINKER:
			mug = %Mug.duplicate() as Node3D
			add_child(mug)
			mug.global_transform = model.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * mug_size), MUG_SPOT)
			mug.show()
		SHARPENER:
			swords[seat] = _sword_of(body, Vector3(-0.3, 0.5, 0.42), Vector3(0.95, 0.1, 0.12), Vector3(0.0, 0.55, 1.0))
			stone = %Stone.duplicate() as Node3D
			model.add_child(stone)
			stone.position = STONE_SPOT
			stone.show()
	body.advance(0.0)
	pose(seat, 0.0)


## A burst where a foot lands.
func spark(at: Vector3) -> void:
	for i in SPARKS:
		var bit := %Spark.duplicate() as MeshInstance3D
		add_child(bit)
		bit.global_position = at
		bit.material_override = spark_materials[i % spark_materials.size()]
		bit.show()
		var angle := TAU * i / SPARKS
		var way := Vector3(cos(angle), sin(angle), 0.25 * sin(i * 2.3)) * (1.1 + 0.5 * (i % 3))
		var burst := create_tween().set_parallel()
		burst.tween_property(bit, ^"global_position", at + way, 0.32).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		burst.tween_property(bit, ^"scale", Vector3.ONE * 0.01, 0.34).set_ease(Tween.EASE_IN)
		burst.chain().tween_callback(bit.queue_free)


## What the shopkeeper calls out.
func shout(at: Vector3) -> void:
	var word := %Shout as Label3D
	word.text = tr(&"coop.tavern_shout")
	word.global_position = at
	word.scale = Vector3.ONE * 0.2
	word.show()
	create_tween().tween_property(word, ^"scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## One of the AudioStreamPlayers under Sounds.
func sound(which: StringName) -> void:
	(%Sounds.get_node(NodePath(which)) as AudioStreamPlayer).play()


func _clear_seat(seat: int) -> void:
	if not foxes.has(seat):
		return
	foxes[seat].node.queue_free()
	foxes.erase(seat)
	swords.erase(seat)
	_slots.erase(seat)
	if seat == DRINKER:
		mug.queue_free()
		mug = null
	elif seat == SHARPENER:
		stone = null


## A sword with its grip there and its tip along that way.
func _sword_of(body: TavernBody, grip: Vector3, along: Vector3, face: Vector3) -> MeshInstance3D:
	var worn := body.node.find_child("FoxSword", true, false) as MeshInstance3D
	var sword := MeshInstance3D.new()
	sword.mesh = worn.mesh
	sword.material_override = worn.material_override
	body.node.add_child(sword)
	sword.transform = Transform3D(lying(along, face).scaled(Vector3.ONE * SWORD_SIZE), grip)
	return sword


## A basis with y along the first and z as near to the second as it goes.
static func lying(along: Vector3, face: Vector3) -> Basis:
	along = along.normalized()
	face = (face - along * face.dot(along)).normalized()
	return Basis(along.cross(face), along, face)


## What a fox does in his seat, over the clip he plays. busy: 0 to 1, how far the one with the whetstone has looked up.
func pose(seat: int, busy: float) -> void:
	var body := foxes[seat]
	match seat:
		LEADER:
			# One hand on the planted sword, the other on his hip.
			body.turn(&"spine", Vector3.BACK, 5.0)
			body.right_hand(Vector3(-0.5, 0.67, 0.3), Vector3(-0.6, -0.6, -0.6))
			body.left_hand(Vector3(0.27, 0.44, 0.2), Vector3(1.0, 0.1, -0.5))
		DRINKER:
			body.turn(&"spine", Vector3.RIGHT, 8.0)
			body.turn(&"head", Vector3.UP, -12.0)
			body.right_hand(Vector3(-0.2, 0.88, 0.58), Vector3(-1.0, -0.6, 0.0))
			body.left_hand(Vector3(0.14, 0.86, 0.58), Vector3(1.0, -0.6, 0.0))
		LEANER:
			# His back against the wall between the quest board and the door, and a foot on it.
			body.right_hand(Vector3(0.0, 0.57, 0.47), Vector3(-1.0, -0.5, 0.2))
			body.left_hand(Vector3(-0.02, 0.64, 0.47), Vector3(1.0, -0.5, 0.2))
			body.right_leg(Vector3(0.0, -0.45, 1.0), Vector3(0.0, -0.75, -1.0))
			body.turn(&"head", Vector3.RIGHT, 14.0)
		SHARPENER:
			body.turn(&"spine", Vector3.RIGHT, 8.0)
			body.turn(&"head", Vector3.RIGHT, 14.0)
			body.turn(&"head", Vector3.UP, 14.0)
			body.right_hand(Vector3(-0.3, 0.5, 0.42), Vector3(-1.0, -0.4, -0.5))
			var stroke := sin(_time * stroke_speed) * stroke_length * (1.0 - clampf(busy, 0.0, 1.0))
			body.left_hand(Vector3(0.2 + stroke, 0.57, 0.46), Vector3(1.0, -0.2, -0.4))
			stone.position = STONE_SPOT + Vector3.RIGHT * stroke
		IDLER:
			# A shoulder against the wall, ankles crossed.
			body.left_hand(Vector3(0.28, 0.44, 0.24), Vector3(1.0, 0.1, -0.5))
			body.right_hand(Vector3(-0.05, 0.56, 0.47), Vector3(-1.0, -0.5, 0.2))
			body.left_leg(Vector3(-0.42, -1.0, 0.35), Vector3(-0.3, -1.0, 0.0))
			body.turn(&"head", Vector3.BACK, -8.0)
