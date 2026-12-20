class_name IceLotusSkill
extends TimedSkill
## Ice Lotus: an ice bud is planted at the aim point (clamped to cast_range from the caster) and waits up to
## duration seconds. A plain sword swing that hit at least one enemy within radius of the bud (measured to the
## enemy's hurt box, or to where it stood when the swing killed it) opens one layer; a swing that comes less
## than LAYER_GAP after the last layer is dropped, never queued. Layers 1, 2 and 3 hit every enemy within
## LAYER_SHARES of radius (2, 3, 4 m for a 4 m radius, so the card's meta level scales them all), each enemy once
## per layer. After the third layer the lotus shatters SHATTER_DELAY later; when the time runs out earlier it
## shatters at once with the layers it has. The shatter hits everything within radius for shatter_damage plus
## layer_bonus for each open layer. Swings after the third layer do nothing. The bud is left on the field: it
## plays on when the commander dies, dodges or enters Commander mode, and the cooldown counts from the cast. It
## never stuns, slows or moves an enemy. Its moments for the sound are "bloom" (a layer opens) and "shatter".
## A single tier skill.

## Layers the bud can open.
const MAX_LAYERS := 3
## Fewest game seconds between two layers.
const LAYER_GAP := 0.3
## Game seconds from the third layer to the shatter.
const SHATTER_DELAY := 0.4
## Share of radius each layer reaches, first layer first.
const LAYER_SHARES: Array[float] = [0.5, 0.75, 1.0]

## A layer opened: index is 0 to MAX_LAYERS - 1, reach the metres it hit round point (the bud's foot).
signal layer_opened(index: int, point: Vector3, reach: float)
## The lotus shattered with layers open, hitting everything within reach metres of point.
signal shattered(layers: int, point: Vector3, reach: float)

var _layers := 0
## Game second of the last opened layer, far in the past before the first.
var _last_layer_at := -INF
## Game second the lotus shatters at once the third layer is open; INF before that.
var _burst_at := INF
var _done := false
var _planted := false


func effect_length() -> float:
	return 0.0


## Layers open now.
func layers() -> int:
	return _layers


## Game seconds the bud waits at most.
func wait_time() -> float:
	return value(&"duration")


## Game second the shatter comes at: SHATTER_DELAY after the third layer, or when the time runs out if that is first.
func shatter_time() -> float:
	return minf(_burst_at, wait_time())


## Metres layer index (0 based) reaches round the bud.
func layer_reach(index: int) -> float:
	return value(&"radius") * LAYER_SHARES[clampi(index, 0, MAX_LAYERS - 1)]


## True once the lotus has shattered.
func is_done() -> bool:
	return _done


func _ready() -> void:
	super._ready()
	EventBus.commander_sword_hit.connect(_on_sword_hit)


func _advance(_from: float, to: float) -> bool:
	if not _planted:
		_planted = true
		EventBus.skill_moment.emit(data.id, &"plant", global_position)
	if to < shatter_time():
		return true
	_shatter()
	return false


func _on_sword_hit(_combo_step: int, _direction: Vector3, targets: Array) -> void:
	if _done or _layers >= MAX_LAYERS or elapsed >= shatter_time():
		return
	if elapsed - _last_layer_at < LAYER_GAP - 0.0001:
		return
	if not targets.any(_within_reach):
		return
	_open_layer()


## True when the enemy stands within radius of the bud: its hurt box counts, and a dead enemy counts where it fell.
func _within_reach(enemy: Variant) -> bool:
	if not is_instance_valid(enemy):
		return false
	var node := enemy as Node3D
	if node == null:
		return false
	var reach := value(&"radius")
	if node.get("is_dead") != true and node.has_method(&"has_hurt_shape") and node.call(&"has_hurt_shape"):
		return float(node.call(&"flat_hit_distance_sq", global_position)) <= reach * reach
	var offset := node.global_position - global_position
	offset.y = 0.0
	return offset.length() <= reach


func _open_layer() -> void:
	var index := _layers
	_layers += 1
	_last_layer_at = elapsed
	if _layers >= MAX_LAYERS:
		_burst_at = elapsed + SHATTER_DELAY
	var reach := layer_reach(index)
	EventBus.skill_moment.emit(data.id, &"bloom", global_position)
	layer_opened.emit(index, global_position, reach)
	for enemy in targets_in_circle(global_position, reach):
		if is_instance_valid(enemy):
			hit(enemy, value(&"damage"), flat_dir(global_position, enemy))


func _shatter() -> void:
	_done = true
	var reach := value(&"radius")
	var base := value(&"shatter_damage") + value(&"layer_bonus") * float(_layers)
	EventBus.skill_moment.emit(data.id, &"shatter", global_position)
	shattered.emit(_layers, global_position, reach)
	for enemy in targets_in_circle(global_position, reach):
		if is_instance_valid(enemy):
			hit(enemy, base, flat_dir(global_position, enemy), true)
