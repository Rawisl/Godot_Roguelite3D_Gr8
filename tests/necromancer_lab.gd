extends "res://tests/skill_lab.gd"
## Necromancer lab. Run with F6. The skill lab's floor, real commander, camera, effects and panel,
## with the Necromancer as the dummy, a stand-in Fortress for the big laser and a boss spawn point
## for the stage change. The Boss row fires any of its moves on the spot (cooldowns ignored), shows
## every area its moves really hurt in (Boss hitbox), and has shortcuts to the stage change and the
## last shield. The dummy mode: Idle (only the buttons), Attack only (its brain, no steps) and Free.

const FORTRESS_HP := 1000
const FORTRESS_SPOT := Vector3(-30.0, 0.0, 0.0)
const BOSS_SPAWN_SPOT := Vector3(30.0, 0.0, 0.0)

## Stands in for the Fortress: health and take_damage, as the big laser needs.
class FortressStandIn extends Node3D:
	var health: HealthComponent

	func take_damage(info: Variant) -> int:
		return health.take_damage(info)


## Colour of the boss's real hit areas.
@export var boss_hit_color := Color(1.0, 0.2, 0.75, 0.35)

var _fortress: FortressStandIn
var _boss_hit_on := true
var _boss_hit_material: StandardMaterial3D
var _boss_status: Label


func _ready() -> void:
	_dummy_type = DUMMY_TYPES.find(&"necromancer")
	_dummy_mode = DummyMode.IDLE
	_build_stand_ins()
	super._ready()
	_boss_hit_material = _enemy_hit_material.duplicate()
	_boss_hit_material.albedo_color = boss_hit_color
	Necromancer.hit_observer = _on_boss_hit_area
	_build_boss_rows()
	_show_dummy_pick()


## The Dummy list starts on the Necromancer, as the dummy does.
func _show_dummy_pick() -> void:
	for pick in _rows.find_children("*", "OptionButton", true, false):
		var options := pick as OptionButton
		for i in options.item_count:
			if options.get_item_text(i) == "necromancer":
				options.select(i)


func _exit_tree() -> void:
	super._exit_tree()
	Necromancer.hit_observer = Callable()


func _process(delta: float) -> void:
	super._process(delta)
	_update_boss_status()


#region Stand-ins
## A Fortress with health for the big laser, and the boss spawn point the map centre is measured from.
func _build_stand_ins() -> void:
	_fortress = FortressStandIn.new()
	_fortress.name = "FortressStandIn"
	_fortress.add_to_group(&"fortress")
	_fortress.health = HealthComponent.new()
	_fortress.health.name = "Health"
	_fortress.health.max_hp = FORTRESS_HP
	_fortress.add_child(_fortress.health)
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(4.0, 4.0, 8.0)
	box.mesh = mesh
	box.position.y = 2.0
	_fortress.add_child(box)
	add_child(_fortress)
	_fortress.global_position = FORTRESS_SPOT
	var spawn := Marker3D.new()
	spawn.name = "BossSpawnPoint"
	spawn.add_to_group(&"boss_spawn_point")
	add_child(spawn)
	spawn.global_position = BOSS_SPAWN_SPOT
#endregion


#region Boss row
func _boss() -> Necromancer:
	return _dummy as Necromancer if is_instance_valid(_dummy) else null


func _build_boss_rows() -> void:
	var title := Label.new()
	title.text = "Boss:"
	_rows.add_child(title)
	var flow := HFlowContainer.new()
	for action: StringName in NecromancerBrain.ACTIONS:
		var b := Button.new()
		b.text = String(action)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_trigger.bind(action))
		flow.add_child(b)
	_rows.add_child(flow)
	var tools := HFlowContainer.new()
	_tool(tools, "Hồi chiêu boss", func() -> void:
		var boss := _boss()
		if boss != null:
			for action in boss.cooldowns:
				boss.cooldowns[action] = 0.0)
	_tool(tools, "Hết máu phase 1", func() -> void:
		var boss := _boss()
		if boss != null and boss.stage == 1:
			boss.take_damage(DamageInfo.true_damage(boss.health.hp + 1)))
	_tool(tools, "Khiên 50%", func() -> void:
		var boss := _boss()
		if boss != null and boss.stage >= 2 and not boss.last_stand_used:
			boss.health.hp = int(boss.health.max_hp * 0.52)
			boss.take_damage(DamageInfo.true_damage(int(boss.health.max_hp * 0.03))))
	_tool(tools, "Đầy máu", func() -> void:
		var boss := _boss()
		if boss != null:
			boss.health.hp = boss.health.max_hp
		_fortress.health.hp = FORTRESS_HP)
	_tool(tools, "Boss mới", _spawn_dummy)
	var hits := CheckButton.new()
	hits.text = "Boss hitbox"
	hits.button_pressed = _boss_hit_on
	hits.focus_mode = Control.FOCUS_NONE
	hits.toggled.connect(func(on: bool) -> void: _boss_hit_on = on)
	tools.add_child(hits)
	_rows.add_child(tools)
	_boss_status = Label.new()
	_rows.add_child(_boss_status)


func _tool(row: Container, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	row.add_child(b)


## Starts a move now, whatever its cooldown, after dropping the one in progress.
func _trigger(action: StringName) -> void:
	var boss := _boss()
	if boss == null or boss.is_dead or boss.is_holding():
		return
	boss.cancel_all_moves()
	boss.cooldowns[action] = 0.0
	boss.start_action(action)


func _update_boss_status() -> void:
	if _boss_status == null:
		return
	var boss := _boss()
	if boss == null:
		_boss_status.text = ""
		return
	var fortress_hp: int = _fortress.health.hp
	_boss_status.text = "Phase %d  HP %d/%d  Đang: %s  Thành %d/%d  Không trúng: %.1f s" % [boss.stage,
			boss.health.hp, boss.health.max_hp, String(boss.current_action) if boss.current_action != &"" else "-",
			fortress_hp, FORTRESS_HP, boss.no_hit_time]
#endregion


#region Dummy mode
## The Necromancer always runs its physics so the buttons work: Idle turns its brain off, Attack only
## keeps it from stepping by itself, Free lets it do everything.
func _apply_dummy_mode() -> void:
	var boss := _boss()
	if boss == null:
		super._apply_dummy_mode()
		return
	boss.set_physics_process(true)
	boss.speed_multiplier = 1.0
	boss.brain_enabled = _dummy_mode != DummyMode.IDLE
	boss.ai_moves = _dummy_mode == DummyMode.FREE
#endregion


#region Hit areas
## Draws an area the boss really hurts in: a flat box (width > 0) or a flat disc.
func _on_boss_hit_area(_kind: StringName, size: float, width: float, xform: Transform3D) -> void:
	if not _boss_hit_on:
		return
	var mesh := MeshInstance3D.new()
	if width > 0.0:
		var box := BoxMesh.new()
		box.size = Vector3(width, 0.1, size)
		mesh.mesh = box
	else:
		var disc := CylinderMesh.new()
		disc.top_radius = size
		disc.bottom_radius = size
		disc.height = 0.1
		disc.radial_segments = 48
		mesh.mesh = disc
	xform.origin.y += 0.08
	_add_hit_shape(mesh, _boss_hit_material, xform)
	_hit_shapes[_hit_shapes.size() - 1].until = _clock + HIT_SHAPE_LIFE * 2.0
#endregion
