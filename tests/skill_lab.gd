extends Node3D
## Skill lab. Run with F6. The real commander stands on one large pad with the game's skill logic,
## effects and skill bar: WASD moves, the mouse aims, 1-3 cast, Space dodges, the left button attacks.
## The panel adds a skill (a skill already held gains a level, a new one takes the first empty slot)
## or swaps one into a chosen slot, switches the picked skill between its two rarity tiers (C/B, B/A or
## A/S: the high tier's effects and cast clips), draws each skill's real hit shapes as they are queried (and, with
## "enemy" on, every enemy strike as it lands: boss hit shapes, and the reach cone of a regular swing
## with a dot on the point it measured, so they can be laid over the red telegraphs), and sets
## up one dummy enemy: its type, and a mode cycling Idle, Attack only (stands, swings when in reach)
## and Free (chases and swings). The Necromancer can be picked too: it keeps its own HP (so its
## second stage and last shield can be reached) and its summons come out in the lab. The dummy has DUMMY_HP and the commander COMMANDER_HP; both are
## healed to full every DUMMY_REFILL seconds. A bar over the commander fills over each skill's cast in orange; a skill whose cast can be
## cut without losing its effect (SkillRunner.keep_after) has a white mark there, and the bar turns
## green past it. It turns red, held a moment, when the cast is cut; the clock at the top right counts game milliseconds from the last cast and lists
## when the dummy was hit. The level's hit effects, hit reactions, telegraphs, boss effects, enemy
## projectiles and floating damage numbers run here as they do in the arena (FX_MANAGERS).

const COMMANDER_SCENE := preload("res://entities/commander/commander.tscn")
const SKILL_BAR_SCENE := preload("res://ui/hud/parts/skill_round_bar.tscn")
const ENEMY_SCENE := "res://entities/enemy/%s.tscn"
## The arena's managers the lab needs for hits to look as in the game: scripts made as plain nodes,
## scenes instanced.
const FX_MANAGERS: Array[String] = [
	"res://art/vfx/hit_fx_manager.gd",
	"res://art/vfx/hit_reaction_manager.gd",
	"res://art/vfx/telegraph_fx_manager.gd",
	"res://art/vfx/boss_fx_manager.gd",
	"res://art/vfx/immune_fx_manager.gd",
	"res://art/vfx/weapon_fx_manager.gd",
	"res://art/vfx/destroy_fx_manager.gd",
	"res://art/vfx/enemy_explosion_fx_manager.tscn",
	"res://art/vfx/boss_slam_fx_manager.tscn",
	"res://entities/projectile/projectile_pool.tscn",
]
const DAMAGE_NUMBER_SCRIPT := preload("res://art/vfx/damage_number_layer.gd")
## Canvas layer of the damage numbers, as in the arena.
const DAMAGE_NUMBER_LAYER := 5
## Dummy types: every enemy that keeps standing (no Suicide Squad), then the bosses.
const DUMMY_TYPES: Array[StringName] = [&"grunt", &"brute", &"knight", &"archer", &"sniper", &"assassin",
	&"rider", &"undead", &"captain", &"bulwark", &"skeletal_centipede", &"necromancer"]
## Dummies whose scene is not at ENEMY_SCENE.
const DUMMY_SCENES := {&"necromancer": "res://entities/enemy/necromancer/necromancer.tscn"}
const DUMMY_HP := 10000
const DUMMY_REFILL := 5.0
## The commander's HP in the lab, healed to full every DUMMY_REFILL seconds with the dummy, so the
## dummy's swings can be watched for as long as needed.
const COMMANDER_HP := 10000
const DUMMY_SPOT := Vector3(0.0, 0.0, -8.0)
enum DummyMode { IDLE, ATTACK_ONLY, FREE }
const DUMMY_MODE_TEXT: Array[String] = ["Không làm gì", "Chỉ đánh", "Tự do"]
## The camera keeps the offset it has in the scene from the commander and follows it this fast.
const CAMERA_FOLLOW := 6.0
## Seconds a hit shape stays drawn after its query.
const HIT_SHAPE_LIFE := 0.25
## The cast bar: size in pixels, how high over the commander's feet, how long it stays full after
## a cast ends and how long it stays red after a cast is cut.
const BAR_SIZE := Vector2(90.0, 8.0)
const BAR_HEIGHT := 2.6
const BAR_DONE_HOLD := 0.3
const BAR_CUT_HOLD := 1.0
const BAR_LABEL_SIZE := 6
## Rarity tiers of each skill: the low one, then the high one.
const TIERS := {
	&"whirlwind": ["C", "B"],
	&"sword_wave": ["C", "B"],
	&"firebomb": ["C", "B"],
	&"blade_tempest": ["B", "A"],
	&"ground_pound": ["C", "B"],
	&"vortex_pull": ["B", "A"],
	&"gravity_well": ["A", "S"],
	&"sky_blade": ["C", "B"],
	&"triple_dash": ["B", "A"],
	&"blade_rain": ["A", "S"],
}
const SWORDS: Array[StringName] = [&"sword_base", &"frost", &"chain_lightning", &"burn", &"rampage", &"swift"]
## Floors to try the colours on: the dark lab floor, then the level's grass and dirt (the pad too).
const FLOORS: Array[String] = ["dark", "grass", "dirt"]
const FLOOR_MATERIALS := {
	"grass": preload("res://art/materials/env_grass.tres"),
	"dirt": preload("res://art/materials/env_dirt.tres"),
}

@export var hit_shape_color := Color(1.0, 0.85, 0.2, 0.3)
## Enemy strikes: the shape that really hits (cyan, apart from the red telegraphs), and the dot on
## the measured point, green when it was inside, grey when the strike missed.
@export var enemy_hit_color := Color(0.1, 0.9, 1.0, 0.35)
@export var strike_in_color := Color(0.2, 1.0, 0.3, 0.9)
@export var strike_out_color := Color(0.6, 0.6, 0.6, 0.9)
@export var bar_back_color := Color(0.0, 0.0, 0.0, 0.85)
@export var bar_fill_color := Color(1.0, 0.55, 0.1, 1.0)
@export var bar_kept_color := Color(0.2, 0.85, 0.3, 1.0)
@export var bar_mark_color := Color(1.0, 1.0, 1.0, 1.0)
@export var bar_cut_color := Color(0.9, 0.15, 0.15, 1.0)

@onready var _fx: SkillFxManager = $SkillFxManager
@onready var _rows: VBoxContainer = %Rows
@onready var _globals: HFlowContainer = %Globals
@onready var _ground: MeshInstance3D = $Ground
@onready var _pad: MeshInstance3D = $Pad
@onready var _panel: PanelContainer = %Panel
@onready var _camera: Camera3D = $Camera3D
@onready var _ui: CanvasLayer = $UI

var _commander: CharacterBody3D
var _camera_offset := Vector3.ZERO
## The camera shake the game's CameraRig gives (the lab has no rig): the same trauma maths, with the rig's own numbers.
var _rig := CameraRig.new()
var _trauma := 0.0
var _impact := false
var _shake_time := 0.0
var _last_real := 0.0
var _sword := 0
var _floor := 0
var _dark_ground: Material
var _dark_pad: Material
var _toggles: Dictionary = {}
## While on, every skill is ready again right after its cast.
var _no_cooldown := false
var _skill_ids: Array[StringName] = []
var _skill_pick: OptionButton
var _slot_pick: OptionButton
var _tier_button: Button
var _note: Label
## Hit shapes per skill id: true draws that skill's queries.
var _hit_on: Dictionary = {}
var _hit_material: StandardMaterial3D
var _enemy_hit_material: StandardMaterial3D
var _enemy_hit_on := false
var _hit_shapes: Array[Dictionary] = []
## Shape instance id -> its entry in _hit_shapes while it shows.
var _shape_drawings: Dictionary = {}
var _clock := 0.0

var _dummy: Enemy
var _dummy_type := 0
var _dummy_mode := DummyMode.IDLE
var _dummy_refill_at := 0.0

## Clock of the last cast, in game milliseconds, and the hits on the dummy since.
var _timer_label: Label
## Frame rate readout under the clock: now, and the worst frame since the last cast (real time, so
## it is not changed by the game speed or Pause).
var _fps_label: Label
var _worst_frame := 0.0
var _timer_skill: StringName = &""
var _timer_ms := 0.0
var _timer_hits: PackedStringArray = []

enum Bar { HIDDEN, RUNNING, DONE, CUT }
var _bar: Control
var _bar_fill: ColorRect
var _bar_mark: ColorRect
## Seconds into the cast past which a cut keeps the effect; INF when none.
var _bar_keep := INF
var _bar_state := Bar.HIDDEN
var _bar_total := 0.0
var _bar_elapsed := 0.0
var _bar_hold := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the panel works under Pause; the world holds
	_fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	# Steers the dummy before it runs its own physics step.
	process_physics_priority = -10
	_camera_offset = _camera.global_position
	_last_real = TimeManager.real_time
	EventBus.screen_shake_requested.connect(_on_shake)
	# Space is the dodge: no button of the lab may take the focus and be pressed by it.
	get_tree().node_added.connect(_drop_button_focus)
	_hit_material = StandardMaterial3D.new()
	_hit_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hit_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hit_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hit_material.no_depth_test = true
	_hit_material.albedo_color = hit_shape_color
	_enemy_hit_material = _hit_material.duplicate()
	_enemy_hit_material.albedo_color = enemy_hit_color
	for data in SkillRunner.SKILLS:
		_skill_ids.append(data.id)
	_bake_navigation()
	_add_fx_managers()
	_spawn_commander()
	_build_globals()
	_build_skill_rows()
	_build_hit_rows()
	_build_dummy_row()
	_build_panel_toggle()
	_build_skill_bar()
	_build_timer()
	_build_cast_bar()
	HitboxQuery.observer = _on_query
	Enemy.strike_observer = _on_enemy_strike
	EventBus.skill_cast.connect(_on_skill_cast)
	EventBus.boss_summon_requested.connect(_on_boss_summon_requested)
	EventBus.skill_cast_interrupted.connect(_on_skill_cast_interrupted)
	EventBus.weapon_equipped.emit(SWORDS[_sword])
	_spawn_dummy()


func _exit_tree() -> void:
	SingularityFx.hidden_layers.clear()
	_rig.free()
	HitboxQuery.observer = Callable()
	Enemy.strike_observer = Callable()


#region World
## A navigation mesh over the floor, so the dummy can walk in Free mode.
func _bake_navigation() -> void:
	var region := NavigationRegion3D.new()
	var nav := NavigationMesh.new()
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nav.geometry_source_group_name = &"skill_lab_nav"
	region.navigation_mesh = nav
	add_child(region)
	$GroundBody.add_to_group(&"skill_lab_nav")
	region.bake_navigation_mesh(false)


func _add_fx_managers() -> void:
	for path in FX_MANAGERS:
		var res := load(path)
		var node: Node
		if res is PackedScene:
			node = (res as PackedScene).instantiate()
		else:
			node = Node.new()
			node.set_script(res)
		node.name = path.get_file().get_basename().to_pascal_case()
		add_child(node)
	var numbers := CanvasLayer.new()
	numbers.name = "DamageNumbers"
	numbers.layer = DAMAGE_NUMBER_LAYER
	add_child(numbers)
	var layer := Control.new()
	layer.name = "DamageNumberLayer"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_script(DAMAGE_NUMBER_SCRIPT)
	numbers.add_child(layer)


func _spawn_commander() -> void:
	_commander = COMMANDER_SCENE.instantiate() as CharacterBody3D
	add_child(_commander)
	_commander.global_position = Vector3.ZERO
	_fill_commander()


## Raises the commander's max HP to COMMANDER_HP through a lab entry in its stats (so a level-up
## keeps it) and heals it to full.
func _fill_commander() -> void:
	if _commander == null or not is_instance_valid(_commander):
		return
	var block: StatBlock = _commander.stat_block
	block.set_add(&"commander_max_hp", &"skill_lab", 0.0)
	block.set_add(&"commander_max_hp", &"skill_lab", COMMANDER_HP - block.get_max_hp())
	var health: HealthComponent = _commander.health
	health.set_max_hp(block.get_max_hp())
	health.hp = health.max_hp


func _physics_process(_delta: float) -> void:
	_steer_dummy()
	if _no_cooldown and _runner().has_cooldown_left():
		_runner().reset_cooldowns()


func _process(delta: float) -> void:
	if _commander != null and is_instance_valid(_commander):
		var to := _commander.global_position + _camera_offset
		_camera.global_position = _camera.global_position.lerp(to, minf(1.0, delta * CAMERA_FOLLOW))
	_update_shake()
	_update_cast_bar(delta)
	_update_fps_label()
	if get_tree().paused:
		return
	_clock += delta
	_timer_ms += delta * 1000.0
	_update_timer_label()
	_expire_hit_shapes()
	_refill_dummy_when_due()

## Adds trauma the way CameraRig does: an impact shake (source "skill_impact") is the heavy kind.
func _on_shake(intensity: float, source: StringName) -> void:
	if intensity <= 0.0 or float(GameState.get_setting(&"screen_shake", 1.0)) <= 0.0:
		return
	_trauma = minf(_trauma + intensity, 1.0)
	_impact = _impact or source == &"skill_impact"


## Shakes the lab's camera with CameraRig's numbers, on real time (it goes on through a hit stop and Pause).
func _update_shake() -> void:
	var real_delta := maxf(TimeManager.real_time - _last_real, 0.0)
	_last_real = TimeManager.real_time
	if _trauma <= 0.0:
		_impact = false
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
		return
	if not (_impact and TimeManager.is_hit_stopped()):
		_trauma = maxf(_trauma - (_rig.impact_decay if _impact else _rig.shake_decay) * real_delta, 0.0)
	_shake_time += real_delta
	var amount := _rig.shake_max_offset * float(GameState.get_setting(&"screen_shake", 1.0)) * _trauma * _trauma * (_rig.impact_offset_scale if _impact else 1.0)
	var phase := _shake_time * TAU * (_rig.impact_frequency if _impact else _rig.shake_frequency)
	_camera.h_offset = amount * (0.6 * sin(phase) + 0.4 * sin(phase * 2.3 + 1.7))
	_camera.v_offset = amount * (0.6 * sin(phase * 1.3 + 0.5) + 0.4 * sin(phase * 2.9 + 2.9))
#endregion


#region Skills
## Skill list with Add, and a slot list with Swap; both act on the commander's SkillRunner.
func _build_skill_rows() -> void:
	var row := HBoxContainer.new()
	_skill_pick = OptionButton.new()
	_skill_pick.custom_minimum_size.x = 150
	for id in _skill_ids:
		_skill_pick.add_item(String(id))
	_skill_pick.item_selected.connect(_refresh_tier_button.unbind(1))
	row.add_child(_skill_pick)
	_tier_button = Button.new()
	_tier_button.custom_minimum_size.x = 64
	_tier_button.pressed.connect(_toggle_tier)
	row.add_child(_tier_button)
	var add := Button.new()
	add.text = "Thêm skill"
	add.pressed.connect(_add_skill)
	row.add_child(add)
	_slot_pick = OptionButton.new()
	for i in SkillRunner.SLOT_IDS.size():
		_slot_pick.add_item("Ô %d" % (i + 1))
	row.add_child(_slot_pick)
	var swap := Button.new()
	swap.text = "Swap vào ô"
	swap.pressed.connect(_swap_skill)
	row.add_child(swap)
	_note = Label.new()
	row.add_child(_note)
	_rows.add_child(row)
	_refresh_tier_button()


## Switches the picked skill between its low and high tier; casts from then on use it.
func _toggle_tier() -> void:
	var runner := _runner()
	var id := _skill_ids[_skill_pick.selected]
	runner.high_tier[id] = not runner.is_high_tier(id)
	_refresh_tier_button()


func _refresh_tier_button() -> void:
	var id := _skill_ids[_skill_pick.selected]
	var tiers: Array = TIERS.get(id, ["-", "-"])
	var high := _runner().is_high_tier(id)
	_tier_button.text = "Bậc %s" % tiers[1 if high else 0]
	_tier_button.tooltip_text = "%s/%s" % [tiers[0], tiers[1]]


func _runner() -> SkillRunner:
	return _commander.skill_runner if _commander != null else null


func _skill_data(id: StringName) -> SkillData:
	for data in SkillRunner.SKILLS:
		if data.id == id:
			return data
	return null


## A skill already held gains a level (up to its max); a new one takes the first empty slot.
func _add_skill() -> void:
	var runner := _runner()
	var id := _skill_ids[_skill_pick.selected]
	if runner.state.active.has(id):
		var level := mini(runner.state.get_level(id) + 1, _skill_data(id).get_max_level())
		runner.set_skill_level(id, level)
		_note.text = "%s lên cấp %d" % [id, level]
	elif runner.set_skill_level(id, 1) == -1:
		_note.text = "Đủ 3 ô, dùng Swap"
	else:
		_note.text = "Đã thêm %s" % id
	_announce_slots()


## Puts the picked skill into the picked slot; the skill there leaves, and a skill moved from
## another slot keeps its level.
func _swap_skill() -> void:
	var runner := _runner()
	var id := _skill_ids[_skill_pick.selected]
	var slot := _slot_pick.selected
	var old := runner.get_skill_id(slot)
	if old == id:
		return
	if old != &"":
		runner.remove_skill(old)
	runner.set_skill_slot(id, slot, maxi(runner.state.get_level(id), 1))
	_note.text = "Ô %d: %s" % [slot + 1, id]
	_announce_slots()


## The skill bar fills from the same signal the reward service sends in a run.
func _announce_slots() -> void:
	var runner := _runner()
	EventBus.skill_slots_changed.emit(runner.state.active.duplicate(), [], runner.state.levels.duplicate())
	for slot in SkillRunner.SLOT_IDS.size():
		var id := runner.get_skill_id(slot)
		if id != &"":
			var total := runner.cooldown_of(id)
			EventBus.skill_cooldown_changed.emit(SkillRunner.SLOT_IDS[slot], runner.get_cooldown_left(slot), total)


func _build_skill_bar() -> void:
	var bar := SKILL_BAR_SCENE.instantiate() as Control
	_ui.add_child(bar)
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 38.0
	bar.offset_right = 38.0 + bar.custom_minimum_size.x
	bar.offset_top = -148.0
	bar.offset_bottom = -148.0 + bar.custom_minimum_size.y
#endregion


#region Hit shapes
## One toggle per skill: its hit queries are drawn as they run.
func _build_hit_rows() -> void:
	var title := Label.new()
	title.text = "Hitbox:"
	var flow := HFlowContainer.new()
	flow.add_child(title)
	for id in _skill_ids:
		_hit_on[id] = false
		var c := CheckButton.new()
		c.text = String(id)
		c.toggled.connect(func(on: bool) -> void: _hit_on[id] = on)
		flow.add_child(c)
	var enemy := CheckButton.new()
	enemy.text = "enemy"
	enemy.toggled.connect(func(on: bool) -> void: _enemy_hit_on = on)
	flow.add_child(enemy)
	_rows.add_child(flow)


## Called by every HitboxQuery while the lab runs; draws the shapes of a skill that is switched on,
## and those of an enemy attack (one that hits the commander's hurt layer) when "enemy" is on.
func _on_query(tag: StringName, shapes: Array, xform: Transform3D, mask: int = 0) -> void:
	var by_enemy := (mask & HitboxQuery.COMMANDER_HURT_LAYER) != 0
	if by_enemy and not _enemy_hit_on:
		return
	if not by_enemy and not _hit_on.get(tag, false):
		return
	for shape in shapes:
		# A shape queried again while its drawing still shows (a moving blade) moves that drawing
		# instead of adding another, so a sweep reads as one box travelling.
		var key := (shape as Shape3D).get_instance_id()
		var shown: Dictionary = _shape_drawings.get(key, {})
		if not shown.is_empty() and is_instance_valid(shown.node):
			var drawn := shown.node as MeshInstance3D
			drawn.mesh = (shape as Shape3D).get_debug_mesh()
			drawn.global_transform = xform
			shown.until = _clock + HIT_SHAPE_LIFE
			continue
		var mesh := MeshInstance3D.new()
		mesh.mesh = (shape as Shape3D).get_debug_mesh()
		_add_hit_shape(mesh, _enemy_hit_material if by_enemy else _hit_material, xform)
		_shape_drawings[key] = _hit_shapes[_hit_shapes.size() - 1]


## Called by every regular enemy melee strike while the lab runs: the cone that really hits, flat
## on the ground from where the unit stands at the strike, and a dot on the point it measured.
func _on_enemy_strike(_unit: Enemy, origin: Vector3, forward: Vector3, reach: float, arc_deg: float,
		point: Vector3) -> void:
	if not _enemy_hit_on:
		return
	var flat := point - origin
	flat.y = 0.0
	var inside := flat.length() <= reach and (arc_deg >= 360.0 or flat.length_squared() < 0.0001
			or forward.angle_to(flat.normalized()) <= deg_to_rad(arc_deg) * 0.5)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _sector_mesh(reach, arc_deg)
	var basis := Basis.looking_at(-forward, Vector3.UP) if forward.length_squared() > 0.0001 else Basis()
	_add_hit_shape(mesh, _enemy_hit_material, Transform3D(basis, Vector3(origin.x, 0.05, origin.z)))
	var dot := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	dot.mesh = sphere
	var dot_material: StandardMaterial3D = _hit_material.duplicate()
	dot_material.albedo_color = strike_in_color if inside else strike_out_color
	_add_hit_shape(dot, dot_material, Transform3D(Basis(), Vector3(point.x, 0.15, point.z)))


## A flat fan of radius reach opening arc_deg around +Z (a full disc at 360).
func _sector_mesh(reach: float, arc_deg: float) -> ArrayMesh:
	var steps := 32
	var half := deg_to_rad(minf(arc_deg, 360.0)) * 0.5
	var verts := PackedVector3Array()
	for i in steps:
		var a0 := -half + 2.0 * half * float(i) / steps
		var a1 := -half + 2.0 * half * float(i + 1) / steps
		verts.append(Vector3.ZERO)
		verts.append(Vector3(sin(a0), 0.0, cos(a0)) * reach)
		verts.append(Vector3(sin(a1), 0.0, cos(a1)) * reach)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_hit_shape(mesh: MeshInstance3D, material: Material, xform: Transform3D) -> void:
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	mesh.global_transform = xform
	_hit_shapes.append({"node": mesh, "until": _clock + HIT_SHAPE_LIFE})


func _expire_hit_shapes() -> void:
	for i in range(_hit_shapes.size() - 1, -1, -1):
		if _clock >= float(_hit_shapes[i].until):
			(_hit_shapes[i].node as Node).queue_free()
			_shape_drawings.erase(_shape_drawings.find_key(_hit_shapes[i]))
			_hit_shapes.remove_at(i)
#endregion


#region Dummy
func _build_dummy_row() -> void:
	var row := HBoxContainer.new()
	var title := Label.new()
	title.text = "Dummy:"
	row.add_child(title)
	var type_pick := OptionButton.new()
	for id in DUMMY_TYPES:
		type_pick.add_item(String(id))
	type_pick.item_selected.connect(func(index: int) -> void:
		_dummy_type = index
		_spawn_dummy())
	row.add_child(type_pick)
	var mode := Button.new()
	mode.text = DUMMY_MODE_TEXT[_dummy_mode]
	mode.pressed.connect(func() -> void:
		_dummy_mode = wrapi(_dummy_mode + 1, 0, DUMMY_MODE_TEXT.size()) as DummyMode
		mode.text = DUMMY_MODE_TEXT[_dummy_mode]
		_apply_dummy_mode())
	row.add_child(mode)
	var back := Button.new()
	back.text = "Đặt lại chỗ"
	back.pressed.connect(func() -> void:
		if is_instance_valid(_dummy):
			_dummy.global_position = DUMMY_SPOT)
	row.add_child(back)
	_rows.add_child(row)


func _spawn_dummy() -> void:
	if is_instance_valid(_dummy):
		_dummy.queue_free()
	_clear_summons()
	var id := DUMMY_TYPES[_dummy_type]
	var scene := load(DUMMY_SCENES.get(id, ENEMY_SCENE % id)) as PackedScene
	_dummy = scene.instantiate() as Enemy
	add_child(_dummy)
	_dummy.global_position = DUMMY_SPOT
	_dummy.spawn_grace = false
	_dummy.is_in_spawn_zone = false
	_dummy.change_state(Enums.EnemyState.ADVANCE)
	# The Necromancer keeps its own HP so its fall into stage 2 and its last shield can be reached.
	if not _dummy is Necromancer:
		_dummy.health.max_hp = DUMMY_HP
		_dummy.health.hp = DUMMY_HP
	_dummy.health.damaged.connect(_on_dummy_damaged)
	_dummy.health.died.connect(_on_dummy_died)
	_dummy_refill_at = _clock + DUMMY_REFILL
	_apply_dummy_mode()


## A boss runs its own attack choice, so Idle stops it whole; a regular enemy keeps its physics
## (pushes and pulls still move it) and is held without a target in _steer_dummy.
func _apply_dummy_mode() -> void:
	if not is_instance_valid(_dummy):
		return
	_dummy.set_physics_process(not (_dummy.is_boss() and _dummy_mode == DummyMode.IDLE))
	_dummy.speed_multiplier = 1.0 if _dummy_mode == DummyMode.FREE else 0.0
	if _dummy_mode == DummyMode.IDLE and not _dummy.is_boss():
		_dummy.current_target = null
		_dummy.change_state(Enums.EnemyState.ADVANCE)


func _steer_dummy() -> void:
	if not is_instance_valid(_dummy) or _dummy.is_dead or _commander == null:
		return
	if _dummy_mode == DummyMode.IDLE:
		if not _dummy.is_boss():
			_dummy.current_target = null
			_dummy._retarget_timer = 0.0
			if _dummy.current_state == Enums.EnemyState.CHASE or _dummy.current_state == Enums.EnemyState.ATTACK:
				_dummy.change_state(Enums.EnemyState.ADVANCE)
		return
	if _dummy.current_target != _commander:
		_dummy.set_target(_commander)


## Heals the dummy and the commander to full every DUMMY_REFILL seconds.
func _refill_dummy_when_due() -> void:
	if _clock < _dummy_refill_at:
		return
	_dummy_refill_at = _clock + DUMMY_REFILL
	_fill_commander()
	if is_instance_valid(_dummy) and not _dummy.is_dead and not _dummy is Necromancer:
		_dummy.health.hp = DUMMY_HP


func _on_dummy_damaged(amount: int, _info: DamageInfo) -> void:
	if _timer_skill != &"":
		_timer_hits.append("%d ms (-%d)" % [roundi(_timer_ms), amount])


## A dummy that still died (true damage over its HP) comes back a moment later. The Necromancer's
## stage 1 ends with the same signal but it rises again, so it only comes back once it is dead.
func _on_dummy_died() -> void:
	get_tree().create_timer(1.0, false).timeout.connect(func() -> void:
		if not is_instance_valid(_dummy) or _dummy.is_dead:
			_spawn_dummy())


## There is no wave in the lab: the Necromancer's summons come out here, and go with the dummy.
func _on_boss_summon_requested(enemy_ids: Array[StringName], positions: Array[Vector3]) -> void:
	for i in enemy_ids.size():
		var scene := load(ENEMY_SCENE % enemy_ids[i]) as PackedScene
		if scene == null:
			continue
		var unit := scene.instantiate() as Enemy
		unit.add_to_group(&"necro_summon")
		add_child(unit)
		unit.global_position = positions[i] if i < positions.size() else DUMMY_SPOT
		unit.spawn_grace = false
		unit.is_in_spawn_zone = false
		unit.change_state(Enums.EnemyState.ADVANCE)


func _clear_summons() -> void:
	for unit in get_tree().get_nodes_in_group(&"necro_summon"):
		unit.queue_free()
#endregion


#region Clock and cast bar
func _build_timer() -> void:
	_timer_label = Label.new()
	_timer_label.anchor_left = 1.0
	_timer_label.anchor_right = 1.0
	_timer_label.offset_left = -640.0
	_timer_label.offset_right = -12.0
	_timer_label.offset_top = 12.0
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ui.add_child(_timer_label)
	_update_timer_label()
	_fps_label = Label.new()
	_fps_label.anchor_left = 1.0
	_fps_label.anchor_right = 1.0
	_fps_label.offset_left = -640.0
	_fps_label.offset_right = -12.0
	_fps_label.offset_top = 96.0
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ui.add_child(_fps_label)


func _update_timer_label() -> void:
	if _timer_skill == &"":
		_timer_label.text = "Chưa dùng skill"
		return
	var text := "%s: %d ms" % [_timer_skill, roundi(_timer_ms)]
	if not _timer_hits.is_empty():
		text += "\nTrúng: " + ", ".join(_timer_hits)
	_timer_label.text = text


func _update_fps_label() -> void:
	var frame := get_process_delta_time() / maxf(Engine.time_scale, 0.001)
	_worst_frame = maxf(_worst_frame, frame)
	_fps_label.text = "FPS %d (%.1f ms)\nTệ nhất từ lần dùng skill: %d FPS (%.1f ms)" % [
		roundi(Engine.get_frames_per_second()), frame * 1000.0,
		roundi(1.0 / maxf(_worst_frame, 0.0001)), _worst_frame * 1000.0]


func _build_cast_bar() -> void:
	_bar = Control.new()
	_bar.size = BAR_SIZE
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.visible = false
	var back := ColorRect.new()
	back.color = bar_back_color
	back.size = BAR_SIZE
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(back)
	_bar_fill = ColorRect.new()
	_bar_fill.color = bar_fill_color
	_bar_fill.size = Vector2(0.0, BAR_SIZE.y)
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_bar_fill)
	_bar_mark = ColorRect.new()
	_bar_mark.color = bar_mark_color
	_bar_mark.size = Vector2(2.0, BAR_SIZE.y)
	_bar_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_bar_mark)
	var label := Label.new()
	label.text = "Thi triển"
	label.add_theme_font_size_override(&"font_size", BAR_LABEL_SIZE)
	label.position = Vector2(0.0, -float(BAR_LABEL_SIZE) - 4.0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(label)
	_ui.add_child(_bar)


func _on_skill_cast(skill_id: StringName, _slot: int, _level: int, _origin: Vector3, _radius: float) -> void:
	_timer_skill = skill_id
	_timer_ms = 0.0
	_worst_frame = 0.0
	_timer_hits.clear()
	# The commander sets its cast time right after the runner announces the cast.
	_start_cast_bar.call_deferred()


func _start_cast_bar() -> void:
	var casting: bool = _commander.get(&"is_using_skill") == true
	_bar_total = float(_commander.get(&"_skill_timer")) if casting else 0.0
	_bar_elapsed = 0.0
	_bar_state = Bar.RUNNING if _bar_total > 0.0 else Bar.DONE
	_bar_hold = BAR_DONE_HOLD
	_bar_fill.color = bar_fill_color
	_bar_keep = SkillRunner.keep_after(_timer_skill, _runner().is_high_tier(_timer_skill))
	_bar_mark.visible = _bar_total > 0.0 and _bar_keep < _bar_total
	if _bar_mark.visible:
		_bar_mark.position.x = BAR_SIZE.x * _bar_keep / _bar_total - 1.0
	_bar.visible = true


func _on_skill_cast_interrupted(_skill_id: StringName) -> void:
	if _bar_state != Bar.RUNNING:
		return
	_bar_state = Bar.CUT
	_bar_hold = BAR_CUT_HOLD
	_bar_fill.color = bar_cut_color


func _update_cast_bar(delta: float) -> void:
	if _bar_state == Bar.HIDDEN:
		return
	var paused := get_tree().paused
	match _bar_state:
		Bar.RUNNING:
			if not paused:
				_bar_elapsed += delta
			if _bar_elapsed >= _bar_keep:
				_bar_fill.color = bar_kept_color
			if _bar_elapsed >= _bar_total or _commander.get(&"is_using_skill") != true:
				_bar_state = Bar.DONE
				_bar_elapsed = _bar_total
		Bar.DONE, Bar.CUT:
			if not paused:
				_bar_hold -= delta
			if _bar_hold <= 0.0:
				_bar_state = Bar.HIDDEN
				_bar.visible = false
				return
	var fraction := 1.0 if _bar_total <= 0.0 else clampf(_bar_elapsed / _bar_total, 0.0, 1.0)
	if _bar_state == Bar.DONE:
		fraction = 1.0
	_bar_fill.size = Vector2(BAR_SIZE.x * fraction, BAR_SIZE.y)
	var head := _commander.global_position + Vector3.UP * BAR_HEIGHT
	_bar.visible = not _camera.is_position_behind(head)
	_bar.position = _camera.unproject_position(head) - Vector2(BAR_SIZE.x * 0.5, BAR_SIZE.y)
#endregion


#region Panel
## Buttons never keep the focus, so Space (and Enter) go to the game instead of the last clicked button.
func _drop_button_focus(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).focus_mode = Control.FOCUS_NONE


func _build_globals() -> void:
	_button("Speed x1", _cycle_speed, &"speed")
	_button("Pause", _toggle_pause, &"pause")
	# Starts from the saved setting: the game keeps it (and this toggle changes it) on close.
	var reduce_flash: bool = GameState.get_setting(&"reduce_flash", false) == true
	var c := CheckButton.new()
	c.text = "Reduce flashing"
	c.button_pressed = reduce_flash
	c.toggled.connect(func(on: bool) -> void: EventBus.settings_changed.emit(&"settings", &"reduce_flash", on))
	_globals.add_child(c)
	_button("Sword: sword_base", _cycle_sword, &"sword")
	_button("Clear VFX", func() -> void: _fx.clear())
	_button("Reset cooldown", func() -> void: _runner().reset_cooldowns())
	var no_cd := CheckButton.new()
	no_cd.text = "No cooldown"
	no_cd.toggled.connect(func(on: bool) -> void:
		_no_cooldown = on
		if on:
			_runner().reset_cooldowns())
	_globals.add_child(no_cd)
	_button("Floor: dark", _cycle_floor, &"floor")
	# Gravity Well layers: tick to hide one, to find which draws wrongly on this machine.
	for layer in SingularityFx.LAYERS:
		var l := CheckButton.new()
		l.text = "Ẩn %s" % layer
		l.toggled.connect(func(on: bool) -> void:
			if on:
				SingularityFx.hidden_layers[layer] = true
			else:
				SingularityFx.hidden_layers.erase(layer))
		_globals.add_child(l)


func _button(text: String, cb: Callable, key: StringName = &"") -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	_globals.add_child(b)
	if key != &"":
		_toggles[key] = b


## A button outside the panel that hides and shows it; H does the same.
func _build_panel_toggle() -> void:
	var toggle := Button.new()
	toggle.text = "Ẩn panel (H)"
	toggle.position = Vector2(12, 12)
	_ui.add_child(toggle)
	toggle.pressed.connect(_toggle_panel)
	_toggles[&"panel"] = toggle


func _toggle_panel() -> void:
	_panel.visible = not _panel.visible
	(_toggles[&"panel"] as Button).text = "Ẩn panel (H)" if _panel.visible else "Hiện panel (H)"


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_H:
		_toggle_panel()


func _cycle_speed() -> void:
	var next := 1 if TimeManager.get_time_scale() == 3 else TimeManager.get_time_scale() + 1
	TimeManager.set_time_scale(next)
	(_toggles[&"speed"] as Button).text = "Speed x%d" % next


func _toggle_pause() -> void:
	if TimeManager.is_paused:
		TimeManager.release_pause(TimeManager.REASON_USER)
	else:
		TimeManager.request_pause(TimeManager.REASON_USER)
	(_toggles[&"pause"] as Button).text = "Resume" if TimeManager.is_paused else "Pause"


func _cycle_floor() -> void:
	if _dark_ground == null:
		_dark_ground = _ground.get_surface_override_material(0)
		_dark_pad = _pad.get_surface_override_material(0)
	_floor = wrapi(_floor + 1, 0, FLOORS.size())
	var floor_name := FLOORS[_floor]
	_ground.set_surface_override_material(0, FLOOR_MATERIALS.get(floor_name, _dark_ground))
	_pad.set_surface_override_material(0, FLOOR_MATERIALS.get(floor_name, _dark_pad))
	(_toggles[&"floor"] as Button).text = "Floor: %s" % floor_name


func _cycle_sword() -> void:
	_sword = wrapi(_sword + 1, 0, SWORDS.size())
	EventBus.weapon_equipped.emit(SWORDS[_sword])
	(_toggles[&"sword"] as Button).text = "Sword: %s" % SWORDS[_sword]
#endregion
