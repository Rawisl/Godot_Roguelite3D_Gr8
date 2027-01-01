extends "res://levels/cave/enemies/ice_golem.gd"
## The crystal golem. It fights as the ice golem does, and plants clusters of crystal about the field
## that armour it and choke a tower each. Each feeds its shell through a line of mana: smash them all and the shell
## breaks. Left alone they run out by themselves (CaveAnchorData.crystal_seconds).

const ANCHOR := preload("res://levels/cave/enemies/cave_anchor.tscn")
const ANCHOR_DATA := preload("res://levels/cave/enemies/anchor_data.tres")

const BossFx := preload("res://levels/cave/enemies/boss_fx.gd")

const PLANT := &"golem_plant"

var crystals: Array[Node3D] = []

var _plant_left := 5.0
var _plant_spots: Array[Vector3] = []
var _ward: MeshInstance3D

static var _crystal_data_defaults: CaveCrystalBossData

## This boss's numbers, from its data (CaveCrystalBossData). The defaults when the data is of another kind,
## as in a preview or a test.
func _crystal_data() -> CaveCrystalBossData:
	if data is CaveCrystalBossData:
		return data as CaveCrystalBossData
	if _crystal_data_defaults == null:
		_crystal_data_defaults = CaveCrystalBossData.new()
	return _crystal_data_defaults


func _tick_cooldowns(delta: float) -> void:
	super(delta)
	crystals = crystals.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.is_dead)
	if crystals.is_empty():
		_plant_left = maxf(0.0, _plant_left - delta)
	if crystals.is_empty() and _ward != null and _ward.visible:
		_break_ward()
	_show_ward(not crystals.is_empty())


func get_taken_mult(info: DamageInfo = null) -> float:
	var mult := super(info)
	return mult if crystals.is_empty() else mult * _crystal_data().ward_taken_mult


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	# Its crystals choke towers.
	if _plant_left <= 0.0 and crystals.is_empty() and not is_ally:
		return PLANT
	return super(cmd, distance)


func _begin(id: StringName, target: Node3D) -> void:
	if id != PLANT:
		super(id, target)
		return
	play_anim(&"golem/Erupt")
	_sound(&"downswing")
	_plant_spots.clear()
	for i in _crystal_data().crystals:
		var turn := rotation.y + TAU * i / _crystal_data().crystals + PI / _crystal_data().crystals
		var at := _floor_spot(global_position + Vector3(sin(turn), 0.0, cos(turn)) * _crystal_data().crystal_ring,
				global_position.y if in_hazard_room else 0.0)
		_plant_spots.append(at)
		_warn_circle(PLANT, at, _crystal_data().plant_radius, _crystal_data().plant_at)


func _tick_move(delta: float) -> void:
	if move != PLANT:
		super(delta)
		return
	if _strikes == 0 and move_time >= _crystal_data().plant_at:
		_strikes = 1
		_plant()
	if move_time >= _crystal_data().plant_length:
		_end_move()


func _plant() -> void:
	_plant_left = _crystal_data().plant_cooldown
	_sound(&"impact")
	var free_towers: Array[Node3D] = []
	for tower in get_tree().get_nodes_in_group(&"tower"):
		if tower is Tower and not in_hazard_room:
			free_towers.append(tower)
	for at in _plant_spots:
		_strike_hero(at, _crystal_data().plant_radius, 1.0, 7.0)
		Fx.ring(get_parent(), at, _crystal_data().plant_radius * 1.3, BossFx.CYAN, 0.4)
		BossFx.bloom(get_parent(), at, _crystal_data().plant_radius * 0.75, 7, 0.8, 0.05, 0.35)
		var crystal := ANCHOR.instantiate() as Enemy
		crystal.set(&"kind", &"crystal")
		crystal.set(&"owner_boss", self)
		crystal.data = ANCHOR_DATA.duplicate()
		crystal.data.base_hp = maxi(roundi(health.max_hp * _crystal_data().crystal_hp), 40)
		crystal.in_hazard_room = in_hazard_room
		get_parent().add_child(crystal)
		crystal.global_position = at
		crystals.append(crystal)
		crystal.call(&"feed_boss")
		# Each takes the nearest tower left.
		var held: Node3D = null
		for tower in free_towers:
			if held == null or tower.global_position.distance_squared_to(at) < held.global_position.distance_squared_to(at):
				held = tower
		if held != null:
			free_towers.erase(held)
			crystal.call(&"hold", held)


func _show_slam(radius: float, size: float) -> void:
	BossFx.crystal_blow(get_parent(), _spot, radius)
	Rubble.burst(get_parent(), _spot, 6, 4.5, 0.2 * size)


func _show_sweep(reach: float) -> void:
	BossFx.crystal_sweep(get_parent(), global_position, rotation.y, reach, _golem_data().sweep_arc)


func _show_landing(radius: float) -> void:
	BossFx.crystal_blow(get_parent(), _spot, radius)


func _show_ring(index: int, middle: float, outer: float) -> void:
	BossFx.bloom(get_parent(), global_position, middle, 8 + index * 5, 1.35, 0.02, 0.4)
	Fx.ring(get_parent(), global_position, outer, BossFx.CYAN, 0.5)
	Fx.cracks(get_parent(), global_position, outer, 1.6)


## What it throws bristles with its own crystals in place of the cave's ice.
func _make_rock(size: float) -> void:
	super(size)
	for shard: MeshInstance3D in _rock.get_children():
		shard.mesh = BossFx.crystal_mesh()
		shard.material_override = BossFx.body()
		shard.scale *= 1.5


## The shell goes with the last crystal.
func _break_ward() -> void:
	var middle := global_position + Vector3.UP * _ward.position.y
	Fx.flash(get_parent(), middle, BossFx.CYAN, 5.0, 0.25)
	BossFx.glints(get_parent(), middle, 40, 4.0, 0.0)
	Fx.ring(get_parent(), global_position, 3.4, BossFx.CYAN, 0.45)
	_sound(&"impact")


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
		_plant_left = _crystal_data().plant_cooldown
	else:
		super(id)


func _on_boss_gone() -> void:
	for crystal in crystals:
		if is_instance_valid(crystal):
			crystal.call(&"crumble")
	crystals.clear()
	_show_ward(false)
