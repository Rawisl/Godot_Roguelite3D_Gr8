class_name EnemyExplosionFxManager
extends Node
## Plays Suicide Squad and Captain explosions in the level from bounded pools that grow on demand.
## Slots are created lazily because every quad reserves global shader variable slots, which are
## shared with every other effect in the level.
## Listens to EventBus.enemy_exploded, advances active effects on pausable game time,
## arbitrates secondary ember bursts against ParticleBudget, and updates flicker on settings change.

@export var effect_scene: PackedScene = preload("res://art/vfx/enemy_explosion.tscn")

@export_group("Pools")
@export var full_pool_size: int = 8
@export var reduced_pool_size: int = 8

var _full_pool: Array[EnemyExplosion] = []
var _reduced_pool: Array[EnemyExplosion] = []
var _reduced_next: int = 0
var _flicker: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group(ParticleBudget.GROUP)
	_set_reduce_flash(GameState.get_setting(&"reduce_flash", false) == true)
	EventBus.enemy_exploded.connect(_on_enemy_exploded)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.run_started.connect(clear)


## Adds one effect to target when it is below cap; returns null when full.
func _grow(target: Array[EnemyExplosion], cap: int) -> EnemyExplosion:
	if effect_scene == null or target.size() >= maxi(cap, 1):
		return null
	var fx := effect_scene.instantiate() as EnemyExplosion
	if fx == null:
		return null
	add_child(fx)
	fx.set_flicker(_flicker)
	target.append(fx)
	return fx


func _process(delta: float) -> void:
	var tree := get_tree()
	for fx in _full_pool:
		if not fx.is_playing():
			continue
		fx.advance(delta)
		if fx.wants_embers():
			var allowed := ParticleBudget.has_room(tree, fx.ember_count, true)
			fx.start_embers(allowed)
	for fx in _reduced_pool:
		if not fx.is_playing():
			continue
		fx.advance(delta)


func _on_enemy_exploded(position: Vector3, radius: float, damage_center: Vector3) -> void:
	var fx := _idle(_full_pool)
	if fx == null:
		fx = _grow(_full_pool, full_pool_size)
	if fx != null:
		fx.play(position, radius, damage_center, false, _flicker)
		return
	fx = _idle(_reduced_pool)
	if fx == null:
		fx = _grow(_reduced_pool, reduced_pool_size)
	if fx == null and not _reduced_pool.is_empty():
		fx = _reduced_pool[_reduced_next % _reduced_pool.size()]
		_reduced_next = (_reduced_next + 1) % _reduced_pool.size()
	if fx != null:
		fx.play(position, radius, damage_center, true, _flicker)


func _idle(pool: Array[EnemyExplosion]) -> EnemyExplosion:
	for fx in pool:
		if not fx.is_playing():
			return fx
	return null


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_set_reduce_flash(value == true)


func _set_reduce_flash(on: bool) -> void:
	_flicker = 0.0 if on else 1.0
	for fx in _full_pool:
		fx.set_flicker(_flicker)
	for fx in _reduced_pool:
		fx.set_flicker(_flicker)


## Immediately stops and hides every pooled explosion without freeing pool slots.
func clear() -> void:
	for fx in _full_pool:
		fx.stop()
	for fx in _reduced_pool:
		fx.stop()
	_reduced_next = 0


## Total live particles across active bursts for ParticleBudget accounting.
func active_particles() -> int:
	var total := 0
	for fx in _full_pool:
		total += fx.active_particles()
	for fx in _reduced_pool:
		total += fx.active_particles()
	return total


## Number of currently playing explosion instances across both pools.
func get_active_count() -> int:
	var count := 0
	for fx in _full_pool:
		if fx.is_playing():
			count += 1
	for fx in _reduced_pool:
		if fx.is_playing():
			count += 1
	return count


## Snapshot of currently playing explosion instances for inspection.
func get_active_effects() -> Array[EnemyExplosion]:
	var active: Array[EnemyExplosion] = []
	for fx in _full_pool:
		if fx.is_playing():
			active.append(fx)
	for fx in _reduced_pool:
		if fx.is_playing():
			active.append(fx)
	return active
