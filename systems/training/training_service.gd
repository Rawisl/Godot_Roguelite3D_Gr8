class_name TrainingService
extends Node
## The training room (RunState.is_training), in its own scene (RunLoader.TRAINING_SCENE): the arena's
## front yard before the Fortress, where no wave ever starts. The commander is kept inside a square
## (the yard, drawn on the ground in the scene) and cannot be hurt; skeleton dummies stand in a row
## at its far side, never move or swing, and are healed and put back in place every refill_time
## seconds. Every weapon is lent for the visit, changes with no cooldown and never wears. The
## training HUD picks any skill into any slot (RewardService.grant) or takes a weapon; this node counts
## the damage the commander's hits do to the dummies: sword hits apart, everything else on the
## skill cast last, both for its last cast and in total.

## damage_rows changed: an Array of {"id", "last", "total"}, the sword first, then by cast order.
signal damage_changed(rows: Array)

## Row id of the sword's own hits (and the weapon's effects on them).
const SWORD := &"sword"
## Row id of a skill hit before any skill was cast (a passive's own damage).
const OTHER := &"other"
## HUD parts that mean nothing without waves, shop or rewards; kept hidden while the room is open.
const HIDDEN_HUD: Array[StringName] = [&"StartWaveButton", &"WaveCounter", &"WaveDeckSlot", &"RewardPick",
	&"TutorialHint", &"TutorialSpotlight", &"BossBar", &"FortressBar", &"EmergencyRepair", &"SuppliesBar",
	&"TownGatePrompt", &"TownStallPrompt", &"WeatherChip", &"HazardGuideButton"]

## Middle of the yard and half its size on x and z, in metres. The YardBorder meshes in the scene
## outline the same square.
@export var yard_center := Vector3(-5.0, 0.0, 0.0)
@export var yard_half := Vector2(6.0, 6.0)
## Where the commander starts, inside the yard.
@export var commander_start := Vector3(-9.0, 0.0, 0.0)
## The dummies: their enemy types and where each one stands, facing the commander's start.
@export var dummy_types: Array[StringName] = [&"grunt", &"knight", &"brute"]
@export var dummy_spots: Array[Vector3] = [Vector3(-1.0, 0.0, -3.5), Vector3(0.0, 0.0, 0.0), Vector3(-1.0, 0.0, 3.5)]
@export var dummy_hp := 20000
## Seconds between refills: the dummies get full HP and go back to their spots, the commander full HP.
@export var refill_time := 5.0
## Seconds before a dummy that still died comes back.
@export var respawn_time := 1.0
## DPS counts the damage of this many recent seconds.
@export var dps_window := 3.0

var _dummies: Array[Enemy] = []
var _last_skill: StringName = &""
## id -> {"last": int, "total": int}, and the ids in the order they first hit.
var _damage: Dictionary = {}
var _order: Array[StringName] = []
## Game time of the first hit since the count started, -1 before it; and the recent hits as
## [time, amount] for DPS.
var _first_hit := -1.0
var _recent: Array[Vector2] = []
var _refill_left := 0.0
var _active := false
## The PREP route drawing: there is no wave to walk it.
var _routes: Array[Node] = []


func _ready() -> void:
	add_to_group(&"training")
	# Keeps the HUD parts hidden while the skill board pauses the run.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After the commander's own movement, so the yard clamp has the last word each frame.
	process_physics_priority = 100
	EventBus.run_started.connect(_on_run_started)
	EventBus.skill_cast.connect(_on_skill_cast)
	EventBus.weapon_equipped.connect(_on_weapon_equipped)


func is_active() -> bool:
	return _active


func _on_run_started() -> void:
	var run_state := get_tree().get_first_node_in_group(&"run_state")
	_active = run_state != null and bool(run_state.get(&"is_training"))
	if not _active:
		return
	# The commander is spawned on the same signal; place it once the frame is over.
	_set_up.call_deferred()


func _set_up() -> void:
	var commander := _commander()
	if commander != null:
		commander.global_position = commander_start
		var health := commander.get(&"health") as HealthComponent
		if health != null:
			health.invulnerable = true
	var run_state := _run_state()
	if run_state != null:
		run_state.lend_weapons(GameConfig.boss_drop_weapons)
	for i in mini(dummy_types.size(), dummy_spots.size()):
		_spawn_dummy(i)
	_refill_left = refill_time
	reset_damage()
	if get_tree().current_scene != null:
		_routes = get_tree().current_scene.find_children("*", "EnemyRoute", true, false)


func _process(delta: float) -> void:
	if not _active:
		return
	_hide_hud()
	_hold_dummies()
	if TimeManager.is_paused or get_tree().paused:
		return
	_refill_left -= delta
	if _refill_left <= 0.0:
		_refill_left = refill_time
		_refill()


func _physics_process(_delta: float) -> void:
	if not _active:
		return
	var commander := _commander()
	if commander == null:
		return
	var at := commander.global_position
	var low := yard_center - Vector3(yard_half.x, 0.0, yard_half.y)
	var high := yard_center + Vector3(yard_half.x, 0.0, yard_half.y)
	var kept := Vector3(clampf(at.x, low.x, high.x), at.y, clampf(at.z, low.z, high.z))
	if not kept.is_equal_approx(at):
		commander.global_position = kept


## True when point (on the ground) lies inside the yard.
func in_yard(point: Vector3) -> bool:
	return absf(point.x - yard_center.x) <= yard_half.x and absf(point.z - yard_center.z) <= yard_half.y


func reset_damage() -> void:
	_damage.clear()
	_order.clear()
	_first_hit = -1.0
	_recent.clear()
	_last_skill = &""
	damage_changed.emit(damage_rows())


## All the damage since the count started; that over the seconds since its first hit; and DPS, the
## damage of the last dps_window seconds over that window. Game time: the skill board's pause
## does not count.
func damage_summary() -> Dictionary:
	var now := TimeManager.game_time
	var total := 0
	for id in _damage:
		total += int(_damage[id]["total"])
	while not _recent.is_empty() and _recent[0].x < now - dps_window:
		_recent.pop_front()
	var recent := 0.0
	for hit in _recent:
		recent += hit.y
	var span := maxf(now - _first_hit, 1.0) if _first_hit >= 0.0 else 1.0
	return {"total": total, "per_second": float(total) / span if total > 0 else 0.0, "dps": recent / dps_window}


## The damage so far: {"id", "last", "total"} per source, the sword first, then in the order they hit.
func damage_rows() -> Array:
	var rows: Array = []
	var ids: Array[StringName] = []
	if _damage.has(SWORD):
		ids.append(SWORD)
	for id in _order:
		if id != SWORD:
			ids.append(id)
	for id in ids:
		rows.append({"id": id, "last": int(_damage[id]["last"]), "total": int(_damage[id]["total"])})
	return rows


func _on_skill_cast(skill_id: StringName, _slot: int, _level: int, _origin: Vector3, _radius: float) -> void:
	if not _active:
		return
	_last_skill = skill_id
	if _damage.has(skill_id):
		_damage[skill_id]["last"] = 0
		damage_changed.emit(damage_rows())


## The change cooldown starts after this signal, so it is cleared once the change is done.
func _on_weapon_equipped(_weapon_id: StringName) -> void:
	var run_state := _run_state()
	if _active and run_state != null:
		run_state.clear_weapon_swap_cooldown.call_deferred()


func _on_dummy_damaged(amount: int, info: DamageInfo) -> void:
	if amount <= 0 or info == null or not info.is_from_commander():
		return
	if info.source != null and is_instance_valid(info.source) and info.source.is_in_group(&"tower"):
		return
	var id := _source_of(info)
	if not _damage.has(id):
		_damage[id] = {"last": 0, "total": 0}
		_order.append(id)
	_damage[id]["last"] += amount
	_damage[id]["total"] += amount
	var now := TimeManager.game_time
	if _first_hit < 0.0:
		_first_hit = now
	_recent.append(Vector2(now, amount))
	damage_changed.emit(damage_rows())


## The sword's swings carry poise or a sword push, and its weapon's effects are marked (a skill's burn is marked as a
## skill's too); every other
## hit of the commander comes from the skill cast last.
func _source_of(info: DamageInfo) -> StringName:
	if info.poise_damage > 0 or info.sword_knockback > 0.0 or info.is_weapon_effect and not info.is_skill:
		return SWORD
	return _last_skill if _last_skill != &"" else OTHER


func _spawn_dummy(i: int) -> void:
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	var scene := waves.get_enemy_scene(dummy_types[i]) if waves != null else null
	if scene == null:
		scene = load("res://entities/enemy/%s.tscn" % dummy_types[i]) as PackedScene
	if scene == null:
		return
	var dummy := scene.instantiate() as Enemy
	if dummy == null:
		return
	var holder: Node = waves.enemy_container if waves != null and is_instance_valid(waves.enemy_container) else get_parent()
	holder.add_child(dummy)
	dummy.global_position = dummy_spots[i]
	dummy.look_at(commander_start, Vector3.UP, true)
	dummy.spawn_grace = false
	dummy.is_in_spawn_zone = false
	dummy.speed_multiplier = 0.0
	dummy.change_state(Enums.EnemyState.ADVANCE)
	dummy.health.max_hp = dummy_hp
	dummy.health.hp = dummy_hp
	dummy.health.damaged.connect(_on_dummy_damaged)
	dummy.health.died.connect(_on_dummy_died.bind(i))
	dummy.set_meta(&"training_index", i)
	while _dummies.size() <= i:
		_dummies.append(null)
	_dummies[i] = dummy


## The dummies stand: no target, no chase, no swing; pushes and pulls still move them until the refill.
func _hold_dummies() -> void:
	for dummy in _dummies:
		if not is_instance_valid(dummy) or dummy.is_dead:
			continue
		dummy.current_target = null
		dummy._retarget_timer = 0.0
		if dummy.current_state == Enums.EnemyState.CHASE or dummy.current_state == Enums.EnemyState.ATTACK:
			dummy.change_state(Enums.EnemyState.ADVANCE)


func _refill() -> void:
	var commander := _commander()
	var health := commander.get(&"health") as HealthComponent if commander != null else null
	if health != null:
		health.heal(health.max_hp)
	for i in _dummies.size():
		var dummy := _dummies[i]
		if not is_instance_valid(dummy) or dummy.is_dead:
			continue
		dummy.health.hp = dummy_hp
		dummy.global_position = dummy_spots[i]
		dummy.velocity = Vector3.ZERO


func _on_dummy_died(i: int) -> void:
	get_tree().create_timer(respawn_time, false).timeout.connect(func() -> void:
		if _active and is_inside_tree():
			_spawn_dummy(i))


func _hide_hud() -> void:
	var hud := get_tree().current_scene.get_node_or_null(^"Hud/Root") if get_tree().current_scene != null else null
	if hud == null:
		return
	for part in HIDDEN_HUD:
		var node := hud.get_node_or_null(NodePath(String(part))) as CanvasItem
		if node != null and node.visible:
			node.visible = false
	for route in _routes:
		if is_instance_valid(route) and (route as Node3D).visible:
			(route as Node3D).visible = false


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState


func _commander() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D
