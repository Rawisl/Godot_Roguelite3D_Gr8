extends DemonEliteMove
## Leap after leap, each aimed afresh: DemonData.elite_count of them. When none of them draws blood it is spent and lies
## there stunned for elite_seconds.

var _leaps := 0
var _bled := false


func _wants() -> bool:
	return hero_within(data().elite_range) != null


func _begin() -> void:
	_leaps = 0
	_bled = false
	_leap()


func _leap() -> void:
	var who := hero()
	if who == null:
		finish()
		return
	_leaps += 1
	unit.start_blow(who, data().elite_windup, data().elite_power)


## The unit does the leap itself; this is only asked between two of them.
func _run(_delta: float) -> void:
	if _leaps < data().elite_count:
		_leap()
		return
	finish()
	if not _bled:
		unit.stun_for(data().elite_seconds)


func after_blow(bled: bool) -> void:
	_bled = _bled or bled
	# Straight on to the next one.
	if running:
		unit._recover_left = 0.0
