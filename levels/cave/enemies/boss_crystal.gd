extends "res://levels/cave/enemies/ice_golem.gd"
## The crystal golem. It fights as the ice golem does, and plants clusters of crystal about the field
## that armour it and choke a tower each. Smash them.

const ANCHOR := preload("res://levels/cave/enemies/cave_anchor.tscn")
const ANCHOR_DATA := preload("res://levels/cave/enemies/anchor_data.tres")

const PLANT := &"golem_plant"
const PLANT_AT := 1.2
const PLANT_LENGTH := 2.2
const PLANT_COOLDOWN := 16.0
const CRYSTALS := 3
const CRYSTAL_RING := 7.0
## A crystal's health, as a share of the boss's.
const CRYSTAL_HP := 0.07
const WARD_TAKEN_MULT := 0.25
const PLANT_RADIUS := 1.7

var crystals: Array[Node3D] = []

var _plant_left := 5.0
var _plant_spots: Array[Vector3] = []
var _ward: MeshInstance3D


func _tick_cooldowns(delta: float) -> void:
	super(delta)
	crystals = crystals.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.is_dead)
	if crystals.is_empty():
		_plant_left = maxf(0.0, _plant_left - delta)
	_show_ward(not crystals.is_empty())


func get_taken_mult(info: DamageInfo = null) -> float:
	var mult := super(info)
	return mult if crystals.is_empty() else mult * WARD_TAKEN_MULT


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	if _plant_left <= 0.0 and crystals.is_empty():
		return PLANT
	return super(cmd, distance)


func _begin(id: StringName, target: Node3D) -> void:
	if id != PLANT:
		super(id, target)
		return
	play_anim(&"golem/Erupt")
	_sound(&"downswing")
	_plant_spots.clear()
	var map := get_world_3d().navigation_map
	for i in CRYSTALS:
		var turn := rotation.y + TAU * i / CRYSTALS + PI / CRYSTALS
		var at := global_position + Vector3(sin(turn), 0.0, cos(turn)) * CRYSTAL_RING
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			at = NavigationServer3D.map_get_closest_point(map, at)
		at.y = 0.0
		_plant_spots.append(at)
		_warn_circle(PLANT, at, PLANT_RADIUS, PLANT_AT)


func _tick_move(delta: float) -> void:
	if move != PLANT:
		super(delta)
		return
	if _strikes == 0 and move_time >= PLANT_AT:
		_strikes = 1
		_plant()
	if move_time >= PLANT_LENGTH:
		_end_move()


func _plant() -> void:
	_plant_left = PLANT_COOLDOWN
	_sound(&"impact")
	EventBus.screen_shake_requested.emit(0.45, &"cave_enemy")
	var free_towers: Array[Node3D] = []
	for tower in get_tree().get_nodes_in_group(&"tower"):
		if tower is Node3D and tower.has_method(&"apply_fire_slow") and not in_hazard_room:
			free_towers.append(tower)
	for at in _plant_spots:
		_strike_hero(at, PLANT_RADIUS, 1.0, 7.0)
		Fx.ring(get_parent(), at, PLANT_RADIUS * 1.3, Fx.FROST, 0.4)
		Fx.shards(get_parent(), at + Vector3.UP * 0.3, 10, 2.6, 0.3, 0.5)
		var crystal := ANCHOR.instantiate() as Enemy
		crystal.set(&"kind", &"crystal")
		crystal.set(&"owner_boss", self)
		crystal.data = ANCHOR_DATA.duplicate()
		crystal.data.base_hp = maxi(roundi(health.max_hp * CRYSTAL_HP), 40)
		crystal.in_hazard_room = in_hazard_room
		get_parent().add_child(crystal)
		crystal.global_position = at
		crystals.append(crystal)
		# Each takes the nearest tower left.
		var held: Node3D = null
		for tower in free_towers:
			if held == null or tower.global_position.distance_squared_to(at) < held.global_position.distance_squared_to(at):
				held = tower
		if held != null:
			free_towers.erase(held)
			crystal.call(&"hold", held)


func _show_ward(on: bool) -> void:
	if _ward == null:
		if not on:
			return
		var shell := SphereMesh.new()
		shell.radius = 2.2
		shell.height = 4.4
		shell.radial_segments = 8
		shell.rings = 4
		_ward = MeshInstance3D.new()
		_ward.mesh = shell
		_ward.material_override = Fx.glow_material(Color(0.35, 0.85, 1.0, 0.2))
		_ward.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ward.position.y = 1.8
		add_child(_ward)
	_ward.visible = on and not is_dead


func _on_cut(id: StringName) -> void:
	if id == PLANT:
		_plant_left = PLANT_COOLDOWN
	else:
		super(id)


func _on_boss_gone() -> void:
	for crystal in crystals:
		if is_instance_valid(crystal):
			crystal.call(&"crumble")
	crystals.clear()
	_show_ward(false)
