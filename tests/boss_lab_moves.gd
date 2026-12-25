extends VBoxContainer
## Rows of the boss lab that make its boss play one move of its own, once or over and over. It waits until the boss is near enough, and puts the boss where that move belongs: HP down to the
## stage, in the air or on foot. Moves of a stage the boss has left are greyed out; call a new one for them.

## Keeps the boss from picking a move by itself.
const NEVER := 100000.0
## Share of HP the boss is set to below the line a move asks for.
const HP_ROOM := 0.02
## Game seconds the boss gets to walk up before it is put in range.
const MOST_WAIT := 2.0
## Moves that start in the air.
const FROM_AIR: Array[StringName] = [&"landing", &"fire_rain", &"chase_fire", &"dive"]
## Bosses whose placed things are part of the body or the arena, so they stay between two plays.
const KEEPS_ITS_THINGS := &"chained_dragon"

## Game seconds between two plays of a repeated move, and of the rest once the boss may choose again.
@export var repeat_pause: float = 1.2

var move_option := OptionButton.new()
var play_button := Button.new()
var repeat_check := CheckButton.new()

## True while the boss may choose moves by itself between the ones it is told.
var is_free := false:
	set(value):
		is_free = value
		if _wanted == &"":
			_rest_now()

var _boss: DemonBoss
var _listed_stage := 0
var _wanted: StringName = &""
var _pause_left := 0.0
var _waited := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var row := HBoxContainer.new()
	add_child(row)
	move_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	move_option.clip_text = true
	row.add_child(move_option)
	play_button.text = tr(&"debug.boss_lab.move")
	row.add_child(play_button)
	repeat_check.text = tr(&"debug.boss_lab.move_repeat")
	add_child(repeat_check)
	for control: Control in [move_option, play_button, repeat_check]:
		control.focus_mode = Control.FOCUS_NONE
	play_button.pressed.connect(play_chosen)
	repeat_check.toggled.connect(_on_repeat_toggled)
	_list_moves()


func _physics_process(delta: float) -> void:
	_follow_boss()
	if _boss == null:
		return
	if _wanted == &"":
		if not is_free and _boss.move == null:
			_boss._rest = NEVER
		return
	if _boss.move != null:
		_pause_left = repeat_pause
		return
	# A chain that is about to break goes first: the moves after it need the leg or the wing free.
	var due: Variant = _boss.get(&"_due")
	if due is Array and not (due as Array).is_empty():
		_boss._rest = 0.0
		return
	_boss._rest = NEVER
	_pause_left -= delta
	if _pause_left <= 0.0:
		_try_to_play()


## Makes the boss play a move as soon as it can, cutting the one it is in. False when there is no boss or it cannot.
func play(id: StringName) -> bool:
	_follow_boss()
	if _boss == null:
		return false
	var m := _boss.boss().find_move(id)
	if m == null or m.last_stage < _boss.stage:
		return false
	_boss.stop_attack_sequence()
	_wanted = id
	_pause_left = 0.0
	_waited = 0.0
	return true


## No move is wanted any more.
func let_go() -> void:
	_wanted = &""
	_rest_now()


func _rest_now() -> void:
	if is_instance_valid(_boss) and _boss.move == null:
		_boss._rest = repeat_pause if is_free else NEVER


func _try_to_play() -> void:
	var m := _boss.boss().find_move(_wanted)
	var target := _boss._pick_target()
	if m == null or m.last_stage < _boss.stage:
		let_go()
		return
	if target == null or _boss.current_state == Enums.EnemyState.SPAWN or _boss.current_phase == Enums.BossPhase.TRANSITION:
		return
	if _boss.stage < m.first_stage or _boss.get_hp_fraction() > _highest_hp(m):
		_set_hp_share(_highest_hp(m) - HP_ROOM)
		_boss._update_stage()
		return
	if _boss.gap_to(target) > maxf(m.max_range, _boss.boss().attack_range):
		_waited += get_physics_process_delta_time()
		if _waited < MOST_WAIT:
			return
		# Some keep their distance or stand on a chain: they are put where the move reaches.
		_boss.face(target.global_position)
		_boss.global_position = _boss.floor_spot(target.global_position - _boss._facing() * m.max_range * 0.8)
	_waited = 0.0
	_set_in_air(FROM_AIR.has(m.id), m.id)
	_refill(m)
	if repeat_check.button_pressed:
		_clear_field()
	_boss.start_move(m, target)
	if not repeat_check.button_pressed:
		_wanted = &""


## The share of HP under which a move belongs.
func _highest_hp(m: DemonBossMove) -> float:
	var stages := _boss.boss().stages
	var line := stages[m.first_stage - 2] if m.first_stage >= 2 and stages.size() >= m.first_stage - 1 else 1.0
	return minf(line, m.below_hp)


## Moves can be watched for as long as wanted: the boss gets back the HP it lost meanwhile.
func _refill(m: DemonBossMove) -> void:
	var stages := _boss.boss().stages
	var top := stages[_boss.stage - 2] if _boss.stage >= 2 else 1.0
	var share := minf(top, _highest_hp(m))
	if share < 1.0:
		share -= HP_ROOM
	if _boss.get_hp_fraction() < share:
		_set_hp_share(share)


func _set_hp_share(share: float) -> void:
	var left := roundi((_boss.max_armor_hp + _boss.max_core_hp) * share)
	var core := mini(left, _boss.max_core_hp)
	# Broken armour stays broken.
	var armored := left > core and _boss.current_phase == Enums.BossPhase.ARMORED
	_boss.import_hp_state({"armor": left - core if armored else 0, "core": core,
			"phase": Enums.BossPhase.ARMORED if armored else Enums.BossPhase.EXPOSED})


func _set_in_air(from_air: bool, id: StringName) -> void:
	var flying: Variant = _boss.get(&"airborne")
	if not flying is bool:
		return
	if from_air and not flying:
		_boss.call(&"take_off")
	elif flying and not from_air and not (_boss.data.get(&"air_moves") as Array).has(id):
		_boss.set(&"airborne", false)
		_boss.lift = 0.0
	# It neither rises nor lands by its own clock meanwhile.
	_boss.set(&"_mode_left", maxf(_boss.get(&"_mode_left"), 30.0))


## What the last play left behind would pile up.
func _clear_field() -> void:
	if _boss.data.get(&"id") == KEEPS_ITS_THINGS:
		return
	for thing in _boss.placed():
		thing.queue_free()


func _follow_boss() -> void:
	var found: DemonBoss
	for unit in get_tree().get_nodes_in_group(&"enemy"):
		var boss := unit as DemonBoss
		if boss != null and not boss.is_dead and not boss.is_queued_for_deletion() and boss.data is DemonBossData:
			# The last one summoned.
			found = boss
	var known: DemonBoss = _boss if is_instance_valid(_boss) else null
	if found == known and _listed_stage == (found.stage if found != null else 0):
		return
	if found != known:
		_wanted = &""
	_boss = found
	_list_moves()


func _list_moves() -> void:
	var chosen: Variant = move_option.get_selected_metadata() if move_option.selected >= 0 else null
	move_option.clear()
	var none := _boss == null
	move_option.disabled = none
	play_button.disabled = none
	repeat_check.disabled = none
	if none:
		_listed_stage = 0
		move_option.add_item(tr(&"debug.boss_lab.move_none"))
		return
	_listed_stage = _boss.stage
	var own_id: StringName = _boss.data.id
	for m in _boss.boss().moves:
		var at := move_option.item_count
		var label := tr("debug.move.%s.%s" % [own_id, m.id])
		if m.first_stage > 1:
			label = tr(&"debug.boss_lab.move_stage").format({"move": label, "stage": m.first_stage})
		move_option.add_item(label)
		move_option.set_item_metadata(at, m.id)
		move_option.set_item_disabled(at, m.last_stage < _boss.stage)
		if m.id == chosen:
			move_option.select(at)


func play_chosen() -> void:
	if move_option.selected < 0 or _boss == null:
		return
	play(move_option.get_selected_metadata())


func _on_repeat_toggled(on: bool) -> void:
	if not on:
		let_go()
