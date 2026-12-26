class_name TownChat
extends Node
## Talking with the town's people: one of those in reach is picked and turns to the commander, a tag
## floats beside them, E, a click or a tap answers it, and the talk is shown on the wooden board. A child can have its head patted too (TownPat). A
## stall in reach comes first. The game goes on while they talk, the commander stands still, and the
## alarm bell ends the talk.

const DIALOGUE := "res://data/dialogue/town/%s.dialogue"
const FOX := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
const COMMANDER_NAME := "Chỉ huy"
## The shopkeeper stands behind a counter, so it is talked to from further off.
const KEEPER_REACH := 3.2
const LOW_FORTRESS := 0.35
## Over the HUD, under the pause menu.
const BOARD_LAYER := 15
const PROMPT_LAYER := 11
const PICK_RADIUS := 90.0
## The one already picked is kept to this much further off, and until somebody is this much nearer,
## so the pick does not flicker between two.
const KEEP_REACH := 0.5
const KEEP_LEAD := 0.6
const TALK := &"talk"
const PAT := &"pat"
const SHOUTS: Array[String] = ["Chuông kêu rồi!", "Chúng tới kìa!", "Đi đi, chỉ huy!"]

var talk := TownTalk.new()
var balloon := DialogueBalloon.new()
var pat := TownPat.new()
## The one person picked, or being talked to.
var partner: Node3D

var _town: Townsfolk
var prompt := TownPrompt.new()
var _shout := Label3D.new()
var _shout_left := 0.0
var _portraits: Dictionary[String, SubViewport] = {}
## The fortress has been hit since the wave began.
var _damaged := false


func _ready() -> void:
	_town = get_parent() as Townsfolk
	add_child(balloon)
	balloon.layer = BOARD_LAYER
	balloon.closed.connect(_on_talk_closed)

	_shout.font = DialogueBalloon.BODY
	_shout.font_size = 44
	_shout.outline_size = 12
	_shout.pixel_size = 0.008
	_shout.modulate = Color("#ffedb8")
	_shout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_shout.no_depth_test = true
	_shout.visible = false
	add_child(_shout)
	var layer := CanvasLayer.new()
	# Over the HUD so it takes the pointer, under the talk board.
	layer.layer = PROMPT_LAYER
	add_child(layer)
	layer.add_child(prompt)
	prompt.chosen.connect(_do)
	add_child(pat)

	EventBus.wave_started.connect(_on_wave_started.unbind(2))
	EventBus.wave_cleared.connect(func(_wave: int) -> void: talk.tell("hurt" if _damaged else "clean"))
	EventBus.state_changed.connect(func(new_state: StringName, _old: StringName) -> void:
		talk.combat = new_state != &"PREP")
	EventBus.fortress_hp_changed.connect(func(hp: int, max_hp: int, delta: int) -> void:
		talk.low = hp < max_hp * LOW_FORTRESS
		_damaged = _damaged or delta < 0)
	EventBus.commander_revived.connect(func() -> void: talk.tell("revived"))
	EventBus.boss_defeated.connect(func() -> void: talk.tell("boss"))
	EventBus.weather_changed.connect(func(id: StringName, _wave: int) -> void: talk.weather = id)


func _process(delta: float) -> void:
	_shout_left -= delta
	_shout.visible = _shout_left > 0.0
	if balloon.is_open():
		prompt.visible = false
		if not _can_stay():
			balloon.close()
		elif partner != null and partner.name == &"keeper":
			_face(partner, delta)
		return
	if pat.is_running():
		prompt.visible = false
		return
	var held := partner
	_pick_partner(null)
	var tree := get_tree()
	# A guide is in most runs for the late lessons: it only counts while it is holding E back.
	if not TownStallPrompt.usable_inside(tree) or BeginnerRun.holds(tree, TownStallPrompt.ACTION) \
			or TownStallPrompt.stall_in_reach(tree) != TownArea.STALL_NONE or TownStallPanel.is_any_open(tree):
		prompt.visible = false
		return
	var commander := tree.get_first_node_in_group(&"commander") as Node3D
	_pick_partner(nearest(Vector2(commander.global_position.x, commander.global_position.z), held))
	var camera := get_viewport().get_camera_3d()
	if partner == null or camera == null or camera.is_position_behind(partner.global_position):
		prompt.visible = false
		return
	# The chase view holds the pointer for the camera: say how to get it back.
	var note := "Giữ %s để dùng chuột" % OS.get_keycode_string(KEY_ALT) \
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else ""
	var key := "" if PhoneInput.enabled else TownStallPanel.key_text(TownStallPrompt.ACTION)
	prompt.offer(display_name(partner), _actions(partner), key, note, PhoneInput.enabled)
	prompt.place_beside(camera.unproject_position(partner.global_position + Vector3(0, 1.0, 0)),
			camera.unproject_position(commander.global_position + Vector3(0, 1.0, 0)),
			get_viewport().get_visible_rect().size)
	prompt.visible = true


func _actions(who: Node3D) -> Array[Dictionary]:
	var actions: Array[Dictionary] = [{"action": TALK, "text": "Nói chuyện"}]
	if _is_child(who):
		actions.append({"action": PAT, "text": "Xoa đầu"})
	return actions


## Makes `who` the one picked: only that one stops and turns to the commander.
func _pick_partner(who: Node3D) -> void:
	partner = who
	_town.focus = who as Townsperson


func _unhandled_input(event: InputEvent) -> void:
	if partner == null or balloon.is_open() or not prompt.visible:
		return
	for step: int in [-1, 1]:
		if event.is_action_pressed(&"ui_up" if step < 0 else &"ui_down", true):
			get_viewport().set_input_as_handled()
			prompt.move(step)
			return
	var wanted := &""
	if event.is_action_pressed(TownStallPrompt.ACTION) and not event.is_echo():
		wanted = prompt.focused_action()
	elif _is_child(partner) and event.is_action_pressed(TownPat.ACTION) and not event.is_echo():
		wanted = PAT
	# The tag takes its own clicks; these are the ones that miss it.
	var click := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and not PhoneInput.enabled:
		# With the pointer held by the camera there is nothing to aim: a click does the lit one.
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			wanted = prompt.focused_action()
		elif _on_partner(click.position):
			wanted = TALK
	elif touch != null and touch.pressed and not touch.canceled and _on_partner(touch.position):
		wanted = TALK
	if wanted == &"":
		return
	get_viewport().set_input_as_handled()
	_do(wanted)


func _on_partner(at: Vector2) -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera.unproject_position(partner.global_position + Vector3(0, 0.8, 0)).distance_to(at) <= PICK_RADIUS


func _do(action: StringName) -> void:
	if partner == null or balloon.is_open():
		return
	if action == PAT:
		pat_head(partner)
	else:
		open(partner)


## Has the commander pat the child's head.
func pat_head(who: Node3D) -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if not _is_child(who) or commander == null or balloon.is_open():
		return
	_pick_partner(who)
	prompt.visible = false
	_shout_left = 0.0
	_chatter().drop(who as Townsperson)
	pat.start(who as Townsperson, commander)


## The one to pick for a commander at the ground point, null when nobody is in reach. `held` is who
## was picked before, and stays picked unless somebody is clearly nearer.
func nearest(at: Vector2, held: Node3D = null) -> Node3D:
	var best: Node3D = null
	var closest := INF
	var everyone: Array = [_town.get_node(^"keeper")]
	everyone.append_array(_town.people.filter(func(p: Townsperson) -> bool: return p.talkable))
	for who: Node3D in everyone:
		var distance := at.distance_to(Vector2(who.position.x, who.position.z))
		var reach := KEEPER_REACH if who.name == &"keeper" else Townsperson.NOTICE
		if who == held:
			reach += KEEP_REACH
		if distance > reach:
			continue
		if who == held:
			distance -= KEEP_LEAD
		if distance < closest:
			best = who
			closest = distance
	return best


func display_name(who: Node3D) -> String:
	var person := who as Townsperson
	return person.display_name if person != null else Townsfolk.KEEPER_NAME


func open(who: Node3D) -> void:
	_pick_partner(who)
	var person := who as Townsperson
	var picked := pick_for(person)
	if picked.is_empty():
		return
	_chatter().drop(person)
	balloon.portraits[display_name(who)] = _portrait(StringName(who.name))
	balloon.portraits[COMMANDER_NAME] = _portrait(&"commander")
	_show_portraits([String(who.name), "commander"])
	prompt.visible = false
	_shout_left = 0.0
	balloon.start(load(DIALOGUE % picked.book), picked.cue, [_town.words_for(person)])


## What `person` (null for the keeper) says next: {book, cue}.
func pick_for(person: Townsperson) -> Dictionary:
	var names: Array = [_town.keeper_book] if person == null else [person.book, person.spare_book]
	var books: Array = []
	for book: StringName in names:
		if book != &"":
			books.append([String(book), (load(DIALOGUE % book) as DialogueResource).get_cues()])
	if person == null:
		# Her own file's name, so that she greets afresh in a place she has moved to.
		return talk.pick(_town.keeper_book, &"", true, books)
	return talk.pick(person.id, person.trait_name, person.named, books)


func _chatter() -> TownChatter:
	for child in _town.get_children():
		if child is TownChatter:
			return child
	return null


func _can_stay() -> bool:
	if TimeManager.is_paused or ScreenManager.has_dialog():
		return false
	var commander := get_tree().get_first_node_in_group(&"commander")
	if commander == null:
		return true
	var town: TownState = commander.get(&"town_state")
	return town != null and town.in_town and not commander.is_dead


func _on_wave_started() -> void:
	talk.new_round()
	_damaged = false
	var who: Node3D = pat.child if pat.is_running() else (partner if balloon.is_open() else null)
	if who == null:
		return
	balloon.close()
	pat.stop()
	_shout.text = SHOUTS.pick_random()
	_shout.global_position = who.global_position + Vector3(0, 2.4, 0)
	_shout_left = 2.5


static func _is_child(who: Node3D) -> bool:
	var person := who as Townsperson
	return person != null and person.child


func _face(who: Node3D, delta: float) -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if commander == null:
		return
	var toward := commander.global_position - who.global_position
	who.rotation.y = lerp_angle(who.rotation.y, atan2(toward.x, toward.z), 1.0 - exp(-6.0 * delta))


## Draws the pictures of those named and leaves the others of this run as they were.
func _show_portraits(shown: Array) -> void:
	for key: String in _portraits:
		_portraits[key].render_target_update_mode = SubViewport.UPDATE_ALWAYS if key in shown \
				else SubViewport.UPDATE_DISABLED


func _on_talk_closed() -> void:
	_show_portraits([])
	var keeper := _town.get_node_or_null(^"keeper") as Node3D
	if keeper != null:
		keeper.rotation.y = _town.keeper_yaw


## A picture of one speaker from a little world of its own: the model, a sun and a lens.
func _portrait(id: StringName) -> Texture2D:
	var key := String(id)
	if _portraits.has(key):
		return _portraits[key].get_texture()
	var view := SubViewport.new()
	view.size = Vector2i(256, 256)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_2X
	add_child(view)
	_portraits[key] = view

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#3b2a1e")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b9aebc")
	var world := WorldEnvironment.new()
	world.environment = environment
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_color = Color("#ffe2bb")
	view.add_child(sun)

	# Face height and lens distance for each kind of model.
	var model: Node3D
	var face := 1.7
	var distance := 3.0
	var clip := &"Idle_A"
	match id:
		&"commander":
			model = FOX.instantiate()
			clip = &"general/Idle_A"
			face = 1.28
			distance = 2.7
		&"keeper":
			model = Townsfolk.KEEPER.instantiate()
			model.set_script(Townsfolk.KEEPER_SCRIPT)
			clip = &""
			face = 1.62
			distance = 2.0
		_:
			var look: Dictionary = (_town.get_node(NodePath(id)) as Townsperson).look
			model = TownLooks.build(look)
	view.add_child(model)
	if id == &"commander" or id == &"keeper":
		_stand(model, 1.9 if id == &"commander" else 2.1)
	var player := model.find_child("*AnimationPlayer", true, false) as AnimationPlayer
	if clip != &"" and player != null and player.has_animation(clip):
		player.play(clip)

	var camera := Camera3D.new()
	camera.fov = 30
	view.add_child(camera)
	var target := Vector3(0, face, 0)
	camera.position = target + Vector3.BACK.rotated(Vector3.UP, 0.25) * distance + Vector3(0, 0.15, 0)
	camera.look_at_from_position(camera.position, target)
	return view.get_texture()


## Scales a model to the given height with its feet on the ground.
func _stand(model: Node3D, height: float) -> void:
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.visible or mesh.mesh == null:
			continue
		var box := model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	var factor := height / maxf(bounds.size.y, 0.01)
	model.scale = Vector3.ONE * factor
	model.position.y = -bounds.position.y * factor
