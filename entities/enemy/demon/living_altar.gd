class_name LivingAltar
extends DemonEnemy
## An altar that grows out of a lane for one wave. It does not walk or fight. Any demon that brushes it
## is sacrificed for a Dark Seal. It can be broken like a unit, or the commander can stand by it and give
## blood: a share of its HP for more damage for a while, once per altar.
## No part of the wave count: DemonRules raises it and takes it away when the wave is cleared.

const ACTION := &"interact"
const PROMPT_HEIGHT := 2.9
## Pixels round the altar a tap on a phone counts in.
const TAP_RADIUS := 110.0

const Mark := preload("res://entities/enemy/demon/demon_mark.gd")
const Husk := preload("res://entities/enemy/demon/demon_husk.gd")
const RUNES := preload("res://art/materials/demon_altar_runes.tres")
const WAKE := preload("res://art/materials/demon_altar_wake.tres")
const WALL := preload("res://art/materials/demon_altar_wall.tres")
const RUNES_REACH := 1.6
const WALL_REACH := 1.25
const WALL_HEIGHT := 1.5
const GROUND := 0.06
## Where in the altar a demon it takes is drawn to.
const HEART := Vector3(0.0, 0.9, 0.0)
const WAKE_TIME := 0.6
## Seconds the picture of the altar takes to go once the altar itself is gone.
const REMAINS_TIME := 0.9
const SMOKE_COUNT := 12

var _gap_left := 0.0
var _bargained := false
var _prompt: Label3D
var _runes: Mark


func _enter_tree() -> void:
	add_to_group(DarkVeil.SHOWN_GROUP)
	add_to_group(DemonRules.LIVING_ALTAR)


func _ready() -> void:
	super()
	spawn_grace = false
	is_in_spawn_zone = false
	_prompt = Label3D.new()
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.font_size = 64
	_prompt.pixel_size = 0.006
	_prompt.outline_size = 16
	_prompt.position.y = PROMPT_HEIGHT
	_prompt.visible = false
	add_child(_prompt)
	# A server has nobody to see them, and told of them they would lie a second time under the copies.
	if CoopMode.is_server():
		return
	_runes = Mark.lay(self, global_position + Vector3.UP * GROUND, RUNES_REACH, RUNES, look_of_fx(), 0.0) as Mark
	# Goes along if the altar is put somewhere else.
	_runes.top_level = false


## Stands where it grew: no states, no falling, no walking.
func _physics_process(delta: float) -> void:
	if is_dead:
		return
	delta *= TimeManager.arena_scale_for(self)
	_tick_status(delta)
	if is_dead:
		return
	_gap_left = maxf(0.0, _gap_left - delta)
	if _gap_left <= 0.0:
		_take_one()


## Not in _physics_process: the copy of a co-op client does not run that one, and its player bargains at it.
func _process(_delta: float) -> void:
	# The server's commanders are stand-ins: the offer is written where its player is.
	_prompt.visible = not CoopMode.is_server() and can_bargain()
	if _prompt.visible:
		_prompt.text = _prompt_text()


func _take_one() -> void:
	var rules := DemonRules.find(get_tree())
	if rules == null:
		return
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as Enemy
		if unit == null or unit == self or unit.is_dead or unit.is_boss() or unit.spawn_grace:
			continue
		if _flat_distance_to(unit) > demon().altar_touch or not unit.cull(&"OFFERED"):
			continue
		if unit.is_heal_sealed():
			unit.health.heal_blocked.emit()
		else:
			rules.add_seal()
		_gap_left = demon().altar_gap
		_show_taken(unit)
		var word: Variant = CoopMode.word_of_unit(self)
		var taken: Variant = CoopMode.word_of_unit(unit)
		if word != null and taken != null:
			CoopMode.tell(["taken", word, taken])
		return


#region Its look
## The runes light from where the demon touched it all the way round, a wall of light stands up for a moment, and what
## is left of the demon goes into the altar.
func _show_taken(unit: Enemy) -> void:
	var way := unit.global_position - global_position
	var wake := Mark.lay(self, global_position + Vector3.UP * GROUND, RUNES_REACH, WAKE, look_of_fx(), WAKE_TIME)
	wake.rotation.y = atan2(-way.x, -way.z)
	Mark.wall(self, global_position, WALL_REACH, WALL_HEIGHT, WALL, look_of_fx(), WAKE_TIME)
	if not CoopMode.is_server():
		draw_in(unit)


## The runes flare, and what is left of the demon goes into the altar.
func draw_in(unit: Enemy) -> void:
	if _runes != null:
		_runes.flare(WAKE_TIME)
	var model := unit.get_node_or_null(^"Model") as Node3D
	if model == null:
		return
	if not unit.in_dark:
		Husk.leave(get_parent(), model, look_of_fx(), global_position + HEART, REMAINS_TIME)
	# The copy on a co-op client still has to die, and is not to be seen doing it.
	if CoopMode.is_client():
		model.visible = false


## The altar is gone at once; its picture is drawn into the ground.
func cull(reason: StringName) -> bool:
	var gone := super(reason)
	if not gone or not is_inside_tree():
		return gone
	if CoopMode.is_server():
		# A player's machine draws the picture by this word, and the smoke as its copy falls.
		var word: Variant = CoopMode.word_of_unit(self)
		if word != null:
			CoopMode.tell(["given", word])
		return gone
	show_given()
	_leave_smoke()
	return gone


## The picture of the altar is drawn into the ground.
func show_given() -> void:
	var model := get_node_or_null(^"Model") as Node3D
	if model == null:
		return
	Husk.leave(get_parent(), model, look_of_fx(), global_position, REMAINS_TIME)
	if CoopMode.is_client():
		model.visible = false


func _play_death_anim() -> void:
	super()
	if is_inside_tree():
		_leave_smoke()


func _leave_smoke() -> void:
	Mark.lay(get_parent(), global_position + Vector3.UP * GROUND, RUNES_REACH, WAKE, look_of_fx(), REMAINS_TIME)
	DemonDust.puff_at(get_parent(), global_position + Vector3.UP * 0.15, look_of_fx(), SMOKE_COUNT, WALL_REACH)
#endregion


#region The commander's bargain
func can_bargain() -> bool:
	if _bargained or is_dead or DemonRules.find(get_tree()) == null:
		return false
	var hero := _get_valid_commander()
	return hero != null and _flat_distance_to(hero) <= demon().offer_reach


## Takes the blood and gives the strength. False when the commander is too far, or has no HP to spare.
func bargain() -> bool:
	if not can_bargain():
		return false
	var hero := _get_valid_commander()
	if int(hero.call(&"pay_health", demon().offer_hp_share)) <= 0:
		return false
	_bargained = true
	DemonRules.find(get_tree()).grant_bargain(hero, demon().offer_damage_bonus, demon().offer_seconds)
	EventBus.sfx_requested.emit(&"heal_start", global_position, -1)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not _prompt.visible:
		return
	if event.is_action_pressed(ACTION) and not event.is_echo():
		if bargain():
			get_viewport().set_input_as_handled()
		return
	var touch := event as InputEventScreenTouch
	if touch != null and touch.pressed and _is_tapped(touch.position):
		bargain()


func _is_tapped(at: Vector2) -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and camera.unproject_position(global_position + Vector3.UP).distance_to(at) <= TAP_RADIUS


func _prompt_text() -> String:
	var line := tr(&"hud.living_altar.offer").format({
		"hp": roundi(demon().offer_hp_share * 100.0),
		"percent": roundi(demon().offer_damage_bonus * 100.0),
	})
	return line if PhoneInput.enabled else "[%s]  %s" % [TownStallPanel.key_text(ACTION), line]
#endregion


func leaves_spot() -> bool:
	return false


## A stone does not walk and fight.
func can_change_sides() -> bool:
	return false


func _ignores_knockback() -> bool:
	return true


func apply_stun(_duration: float) -> bool:
	return false


func apply_commander_taunt(_commander_node: Node3D, _duration: float) -> void:
	pass


func enter_frenzy() -> void:
	pass


func can_be_recycled() -> bool:
	return false
