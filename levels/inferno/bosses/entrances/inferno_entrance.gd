extends "res://levels/inferno/bosses/breaks/inferno_break.gd"
## How an Inferno boss comes, as a scene of its own that boss_entrance.gd films. The stage has the view and the
## time; this moves the body by that time, with stretches of the boss's own clips, and lays out what it does to
## the field. Each boss has a file beside this one, handed over by its scene (entrance_script), with:
##     STYLE     the armour break whose colour it has
##     TITLE     the picture its name is lettered in, loaded as it comes
##     SHOT      how it is taken, by the words of SHOTS in boss_entrance.gd, and: clear, metres round it kept
##               free; shade, how much the picture is darkened round it; aloft, metres it stands off the ground
##     ACTS      its clips, as in entrance_cave.gd
##     _build()  the first picture: effects and cues are laid out
##     _each(t)  what goes on between the cues
##     _burst()  the moment it is there (LAND)
##     place(t)  where the model is from where it stands

const Acts := preload("res://entities/enemy/cutscene/entrance_cave.gd")
## LAND and TOTAL in boss_entrance.gd.
const LAND := 0.75
const TOTAL := 2.4

## [seconds, Callable], in order.
var _cues: Array[Array] = []
var _voices: Array = []
## Degrees of heat its light has now.
var _heat := 0.0


func _exit_tree() -> void:
	AudioManager.give_voices_back(_voices)
	_voices.clear()


## The stage is t seconds in.
func run(t: float) -> void:
	if not is_instance_valid(_boss):
		return
	var player: AnimationPlayer = _boss.get(&"anim_player")
	var acts: Array = get_script().get_script_constant_map()["ACTS"]
	if Acts.can_act(player, acts):
		Acts.act(player, _skeleton, acts, t)
	while not _cues.is_empty() and _cues[0][0] <= t:
		(_cues.pop_front()[1] as Callable).call()
	_each(t)


func _each(_t: float) -> void:
	pass


func place(_t: float) -> Transform3D:
	return Transform3D.IDENTITY


func _tick_charge(_delta: float) -> void:
	_light.light_energy = _heat


func _tick_burst(_delta: float) -> void:
	_light.light_energy = _heat * clampf((AFTER - _since) / 0.8, 0.0, 1.0)


## Something to do so many seconds in.
func cue(seconds: float, act: Callable) -> void:
	var at := _cues.size()
	while at > 0 and _cues[at - 1][0] > seconds:
		at -= 1
	_cues.insert(at, [seconds, act])


## Fewer of what there are many of on a phone.
func some(count: int) -> int:
	return maxi(1, count / 2) if lean else count


## A sound of the Inferno's; it is heard though the battle is held.
func _sound(id: StringName) -> void:
	EventBus.sfx_requested.emit(id, global_position, -1)
	_voices.append_array(AudioManager.keep_voices_through_pause())


## The sound of its armour going, for the blow it comes with.
func _boom(style: StringName) -> void:
	EventBus.bulwark_sfx.emit(_boss_id, StringName("break_%s" % style))
	_voices.append_array(AudioManager.keep_voices_through_pause())


## Its place in the world, metres ahead of it, to its left and up.
func _at(ahead: float, left := 0.0, up := 0.0) -> Vector3:
	return global_position + _place(ahead, left, up)


## 0 to 1 between two moments.
static func between(from: float, to: float, t: float) -> float:
	return clampf((t - from) / (to - from), 0.0, 1.0)
