class_name BossSlamFxManager
extends Node
## Plays Bulwark ground slam effects in the level from a lazy capped pool (hard ceiling 4).
## Listens to EventBus.boss_slam_impacted, advances active effects on pausable game time,
## arbitrates rock and dust bursts against ParticleBudget, and enforces reduce_flash + <=3 white flashes/s.

const MAX_POOL_CAP: int = 4
const MAX_WHITE_FLASHES_PER_SECOND: int = 3
const FLASH_WINDOW_SECONDS: float = 1.0

@export var effect_scene: PackedScene = preload("res://art/vfx/boss_slam.tscn")

@export_group("Pools")
@export var pool_cap: int = 4

var _pool: Array[BossSlam] = []
var _spawn_seq: int = 0
var _reduce_flash: bool = false
## Pausable real-time accumulator used strictly for the white-flash admission window.
var _pausable_real_clock: float = 0.0
var _flash_timestamps: Array[float] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group(ParticleBudget.GROUP)
	_set_reduce_flash(GameState.get_setting(&"reduce_flash", false) == true)
	EventBus.boss_slam_impacted.connect(_on_boss_slam_impacted)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.run_started.connect(_on_run_started)


func _process(delta: float) -> void:
	_pausable_real_clock += delta / maxf(Engine.time_scale, 0.001)
	_prune_flash_window()
	var tree := get_tree()
	for fx in _pool:
		if not fx.is_playing():
			continue
		fx.advance(delta)
		if fx.wants_rocks():
			var allowed := ParticleBudget.has_room(tree, fx.get_rock_budget_cost(), true)
			fx.start_rocks(allowed)
		if fx.wants_dust():
			var dust_allowed := ParticleBudget.has_room(tree, fx.get_dust_budget_cost(), true)
			fx.start_dust(dust_allowed)


func _on_boss_slam_impacted(position: Vector3, radius: float) -> void:
	var reduced := false
	var fx := _idle()
	if fx == null:
		fx = _grow()
	if fx == null:
		fx = _pick_recycle_target()
		reduced = true
	if fx == null:
		return

	var flicker := _admit_white_flash()
	_spawn_seq += 1
	fx.spawn_order = _spawn_seq
	fx.play(position, radius, reduced, flicker)


func _effective_cap() -> int:
	return clampi(pool_cap, 1, MAX_POOL_CAP)


func _idle() -> BossSlam:
	for fx in _pool:
		if not fx.is_playing():
			return fx
	return null


func _grow() -> BossSlam:
	if effect_scene == null or _pool.size() >= _effective_cap():
		return null
	var fx := effect_scene.instantiate() as BossSlam
	if fx == null:
		return null
	add_child(fx)
	_pool.append(fx)
	return fx


func _pick_recycle_target() -> BossSlam:
	var best_tail: BossSlam = null
	var best_any: BossSlam = null
	for fx in _pool:
		if not fx.is_playing():
			return fx
		if best_any == null or fx.spawn_order < best_any.spawn_order:
			best_any = fx
		if fx.is_past_air_phase():
			if best_tail == null or fx.spawn_order < best_tail.spawn_order:
				best_tail = fx
	return best_tail if best_tail != null else best_any


func _prune_flash_window() -> void:
	var cutoff := _pausable_real_clock - FLASH_WINDOW_SECONDS
	var kept: Array[float] = []
	for ts in _flash_timestamps:
		if ts > cutoff:
			kept.append(ts)
	_flash_timestamps = kept


func _admit_white_flash() -> float:
	_prune_flash_window()
	if _reduce_flash or _flash_timestamps.size() >= MAX_WHITE_FLASHES_PER_SECOND:
		return 0.0
	_flash_timestamps.append(_pausable_real_clock)
	return 1.0


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_set_reduce_flash(value == true)


func _set_reduce_flash(on: bool) -> void:
	_reduce_flash = on
	if on:
		for fx in _pool:
			if fx.is_playing():
				fx.set_flicker(0.0)


func _on_run_started() -> void:
	clear()
	_flash_timestamps.clear()
	_pausable_real_clock = 0.0


## Immediately stops and hides every pooled slam without freeing pool slots.
func clear() -> void:
	for fx in _pool:
		fx.stop()


## Total live particles across active bursts for ParticleBudget accounting.
func active_particles() -> int:
	var total := 0
	for fx in _pool:
		total += fx.active_particles()
	return total


## Number of currently playing slam instances in the pool.
func get_active_count() -> int:
	var count := 0
	for fx in _pool:
		if fx.is_playing():
			count += 1
	return count


## Snapshot of currently playing slam instances for inspection.
func get_active_effects() -> Array[BossSlam]:
	var active: Array[BossSlam] = []
	for fx in _pool:
		if fx.is_playing():
			active.append(fx)
	return active


## Number of lazily allocated slots currently held in the pool.
func get_pool_size() -> int:
	return _pool.size()
