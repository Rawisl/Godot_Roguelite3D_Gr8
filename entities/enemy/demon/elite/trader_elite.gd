extends DemonEliteMove
## A thread to the commander that, unless it gets out of reach or behind rock first, draws a share of its blood out. The
## blood drifts to the strongest demon near and heals it twice over, or back to the commander who touches it on the way.

const LOAN := "res://entities/enemy/demon/elite/blood_loan.tscn"
const THREAD := 0.2

var _thread: DemonBeam


func _wants() -> bool:
	var who := hero_within(data().elite_range)
	return who != null and unit._hero_hp(who) > 1 and _heir() != null


## The strongest demon near it, itself when there is no other.
func _heir() -> Enemy:
	var other := (unit as LifeTrader)._strongest_near()
	return other if other != null else unit


func _begin() -> void:
	face(hero().global_position)
	unit.play_strike(&"blow", data().elite_windup)
	unit.charge_on("Body", data().elite_windup, 1.4, LifeTrader.CLOT_OFFSET)
	_thread = DemonBeam.link(unit.get_parent(), hero(), unit, unit.look_of_fx(), data().elite_windup, THREAD)
	_thread.set_lifts(Vector3.UP * 0.9, Vector3.UP * 1.2 * unit.scale.y * unit.model_size())


func _run(_delta: float) -> void:
	var who := hero_within(data().elite_length)
	if who == null:
		cut()
		return
	face(who.global_position)
	if age < data().elite_windup:
		return
	finish()
	# Nothing to hold on to in the middle of a dodge.
	if who.get(&"is_dodging") == true:
		return
	var before := unit._hero_hp(who)
	var taken := mini(maxi(1, roundi(before * data().elite_share)), before - 1)
	if taken <= 0:
		return
	var draw := DamageInfo.new(taken, unit.data.damage_type, unit)
	draw.is_true = true
	draw.is_dot = true
	who.call(&"take_damage", draw)
	taken = before - unit._hero_hp(who)
	if taken <= 0:
		return
	unit._sound_attack(&"enemy_siege")
	var loan := put_down(LOAN, who.global_position) as BloodLoan
	loan.carry(taken, _heir(), data().elite_seconds, unit.look_of_fx())


func _cut() -> void:
	if is_instance_valid(_thread):
		_thread.snap_off()
	unit._drop_charges()
