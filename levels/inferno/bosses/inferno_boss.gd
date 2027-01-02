extends "res://levels/cave/enemies/cave_boss.gd"
## An Inferno boss on the ground. It walks, chooses whom to fight, breaks its armour and is taken to the
## Hazard Trial as the cave's bosses are; what it does in a fight is a script of its own (boss_moves.gd).

const Moves := preload("res://levels/inferno/bosses/boss_moves.gd")
const InfernoFx := preload("res://levels/inferno/enemies/inferno_fx.gd")
## Metres between two of its steps, for the thud and the dust.
const STRIDE := 1.7
## What a blow costs it more while it is spent after a big move.
const OPEN_MULT := 1.3
## A move it has just made is this much less likely to come again.
const AGAIN := 0.2
## The wait between two of its moves, as a share of its data's attack interval.
const GAP_SHARE := 0.7

## Its moves: a boss_moves.gd script.
@export var moves_script: GDScript
## Its armour break: one of breaks/.
@export var break_script: GDScript
## How it comes: one of entrances/.
@export var entrance_script: GDScript

var moves: Moves

var _rests: Dictionary[StringName, float] = {}
var _last: StringName = &""
var _walked := 0.0


func _ready() -> void:
	super()
	moves = moves_script.new()
	moves.name = "Moves"
	add_child(moves)
	moves.setup(self, find_children("*", "Skeleton3D", true, false)[0])


func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead or moves == null:
		return
	moves.tick(delta * TimeManager.arena_scale_for(self))
	_walked += Vector2(velocity.x, velocity.z).length() * delta
	if _walked >= STRIDE and move == &"":
		_walked = 0.0
		EventBus.sfx_requested.emit(&"inf_step_heavy", global_position, -1)
		InfernoFx.dust(get_parent(), global_position, 1.0, 5)


#region Co-op
## Its moves are played over on the players' machines, for their looks (boss_stage.gd).
func pack() -> Array:
	return moves.pack()


func follow(state: Array) -> void:
	moves.follow(state)


func roll_along(delta: float) -> void:
	if is_dead:
		if moves.running:
			moves.cut()
		return
	moves.tick(delta * TimeManager.arena_scale_for(self))
#endregion


func _get_attack_interval() -> float:
	return super() * GAP_SHARE


func _tick_cooldowns(delta: float) -> void:
	for id in _rests:
		_rests[id] -= delta


func _close_reach() -> float:
	return moves.close_reach() if moves != null else super()


func _pick_move(_cmd: Node3D, distance: float) -> StringName:
	var forced := moves.must(distance)
	if forced != &"":
		return forced
	var weights := moves.options(distance)
	var total := 0.0
	for id: StringName in weights:
		if _rests.get(id, 0.0) > 0.0:
			weights[id] = 0.0
		elif id == _last:
			weights[id] *= AGAIN
		total += weights[id]
	if total <= 0.0:
		return &""
	var roll := _ai_roll() * total
	for id: StringName in weights:
		roll -= weights[id]
		if weights[id] > 0.0 and roll <= 0.0:
			return id
	return &""


func _siege_move() -> StringName:
	return moves.siege()


func _begin(id: StringName, target: Node3D) -> void:
	_last = id
	_rests[id] = moves.rest_of(id)
	moves.start(id, target)


func _tick_move(_delta: float) -> void:
	velocity.x = moves.push.x
	velocity.z = moves.push.z
	if not moves.running:
		_end_move()


func _clear_move() -> void:
	moves.cut()


## Its blow on the building it stands at.
func strike_building() -> void:
	if not _at_hero:
		_execute_melee_strike()


func hit_damage() -> int:
	return scaled_damage if scaled_damage > 0 else data.base_damage


func get_taken_mult(info: DamageInfo = null) -> float:
	return super(info) * (OPEN_MULT if moves != null and moves.open else 1.0)


## It fights the commander alone, so it cannot be called back to fight for them.
func can_change_sides() -> bool:
	return false


func _sound(action: StringName) -> void:
	if action == &"death":
		EventBus.sfx_requested.emit(&"inf_die_stone", global_position, -1)


## The core, plates and vents the other bosses borrow from the Bulwark do not suit its body: what it
## shows as the armour bursts is its own, in _burst().
func wants_core_fx() -> bool:
	return false


func entrance() -> GDScript:
	return entrance_script


func break_style() -> StringName:
	return break_script.STYLE


func break_burst_at() -> float:
	return break_script.BURST


func break_shot() -> Dictionary:
	# The lens comes to the boss as it stands, and its field's floor runs right up to a low one.
	return break_script.SHOT.merged({"about_facing": true, "keep_floor": true})


func _play_break() -> void:
	play_anim(&"stage/Break")


func _new_break_fx() -> BreakFx:
	return break_script.new()


func _settle_clip() -> StringName:
	return &"idle"
