class_name StagedBoss
extends BossEnemy
## A boss whose armour break is a moment of its own: a break clip, an effect that gathers on it and
## bursts, and a stage (BREAK_STAGE) that may film it. A boss that came without armour has no second
## phase, so it plays the same at its Enrage, for show. The cave's bosses and the campaign's Bulwarks
## and centipedes are built on this; each says how its own break looks.

const BreakFx := preload("res://levels/cave/enemies/break_fx.gd")
const Flash := preload("res://levels/cave/enemies/cave_fx.gd")
## Whoever stages a break for the camera joins this group and takes play(boss); with nobody in it
## the break plays where it is.
const BREAK_STAGE := &"boss_break_stage"
## Metres up a boss of scale 1 that the crack flashes.
const CRACK_HEIGHT := 2.3
## Seconds the change of clip after a break takes.
const SETTLE_BLEND := 0.3

## The break is on its way: its crack not yet shown, its armour not yet burst.
var _crack_due := false
var _burst_due := false
## Seconds of fight until the burst.
var _burst_left := 0.0
var _break_fx: BreakFx
## The Enrage show: waiting for the running move to end; then the seconds of it left.
var _enrage_show_due := false
var _enrage_show_left := 0.0


# --- What each boss says about its own break -----------------------------------------------------

## Which break it has: its effect, colour, sounds and camera.
func break_style() -> StringName:
	return &""


## Seconds into its break clip at which the armour bursts.
func break_burst_at() -> float:
	return 0.0


## Its shot, for a boss whose camera is its own; empty, the stage has it by style.
func break_shot() -> Dictionary:
	return {}


## Where the lens is in a shot that is "directed": {eye, at, fov, shake}.
func break_view() -> Dictionary:
	return {}


## Plays the break clip, named "<library>/Break".
func _play_break() -> void:
	pass


## A new effect for this break, not yet set up.
func _new_break_fx() -> BreakFx:
	return null


## What the burst changes on the boss: armour or a weapon coming off.
func _burst() -> void:
	pass


## Whether its Enrage plays the break: a boss that came with armour has had its break already.
func _shows_enrage() -> bool:
	return armorless


## Whether no move of its own is running, so the Enrage show can begin.
func _break_can_start() -> bool:
	return not is_in_attack_state()


## The Enrage show has just taken the boss: whatever it was winding up is dropped, as an armour
## break drops it.
func _on_show_started() -> void:
	stop_attack_sequence()
	attack_windup_timer = 0.0
	attack_recovery_timer = 0.0
	is_attacking_active = false
	if current_state == Enums.EnemyState.ATTACK:
		current_state = Enums.EnemyState.ADVANCE


## One frame of the Enrage show, for what the boss's body does while it holds.
func _tick_show(_delta: float, _scaled: float) -> void:
	pass


# --- The flow ------------------------------------------------------------------------------------

func _start_armor_break_transition() -> void:
	if phase_broken:
		return
	super()
	begin_break()


## Plays the break from its beginning and calls the stage. Changes nothing about phase or numbers.
func begin_break() -> void:
	ready_break()
	# The co-op server draws no crack: only one that nobody films is cracked where it is (crack_in_place).
	_crack_due = not CoopMode.is_server()
	# At the end of the frame: the blow that broke it may still be being dealt.
	get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, BREAK_STAGE, &"play", self)


## The break at its start, its crack and its burst still to come. Also what a co-op player's copy does before its stage
## films it; plan is what the server settled of the shot (break_plan).
func ready_break(_plan := {}) -> void:
	if anim_player != null and not anim_player.animation_finished.is_connected(_on_break_over):
		anim_player.animation_finished.connect(_on_break_over)
	_play_break()
	_crack_due = true
	_burst_due = true
	_burst_left = break_burst_at()


## Co-op server: what of the shot every machine must have alike, told with its length. Override.
func break_plan() -> Dictionary:
	return {}


## Co-op server: the room begins to stand for this break, or has stopped. For a boss whose fight waits for its shot.
func stand_for_break(_on: bool) -> void:
	pass


## Co-op server: nobody films this break, so its crack comes where it is.
func crack_in_place() -> void:
	_crack_due = true


## Co-op server, once the room has stood as long as the players watched: the boss is left as the shot would have left it,
## with the break clip at the second clip. Nothing of its burst is told: every player's machine made its own.
func finish_unseen(clip: float) -> void:
	_crack_due = false
	_burst_due = false
	var scenery := CoopMode.link as CoopScenery
	var was_muted := scenery != null and scenery.relay.muted
	if scenery != null:
		scenery.relay.muted = true
	_burst()
	if scenery != null:
		scenery.relay.muted = was_muted
	if anim_player == null or not String(anim_player.current_animation).ends_with("/Break"):
		return
	var playing_clip := anim_player.current_animation
	var length := anim_player.current_animation_length
	anim_player.seek(minf(clip, length), true)
	if clip >= length:
		_on_break_over(playing_clip)


## Co-op client: the armour leaves the model with nothing filmed. One that came without armour keeps what it holds.
func drop_armour(quiet: bool) -> void:
	if not armorless:
		_show_broken(quiet)


## Co-op: a staged boss's armour goes by the word of its break (drop_armour, or the shot's burst), not of its phase.
## One made in the middle of the fight has it gone already.
func _drops_armour_with_phase(quiet: bool) -> bool:
	return quiet


# A break clip is over before the fight runs again (a stage holds the battle), and a boss left on its
# last frame reads as a hitch. So a boss that names an idle gives way to it at once, and every change
# of clip round the break is blended.

## The idle that follows the break; &"" keeps the plain cuts, and the last frame stays.
func _settle_clip() -> StringName:
	return &""


func _on_break_over(clip: StringName) -> void:
	var rest := _settle_clip()
	if not is_dead and rest != &"" and String(clip).ends_with("/Break") and anim_player.has_animation(rest):
		anim_player.play(rest, SETTLE_BLEND)


## The break clip blends in out of whatever is playing.
func _stop_for_break() -> void:
	if _settle_clip() == &"":
		super()


func _walk_on() -> void:
	if anim_player == null or _settle_clip() == &"":
		super()
		return
	var blend := anim_player.playback_default_blend_time
	anim_player.playback_default_blend_time = SETTLE_BLEND
	super()
	anim_player.playback_default_blend_time = blend


func _on_transition_finished() -> void:
	# A break cut short still ends burst.
	if not is_dead:
		crack_break()
		burst_break()
	super()


## Call every physics frame of the fight: the burst comes even with nobody filming it.
func _tick_break(delta: float) -> void:
	crack_break()
	if not _burst_due:
		return
	_burst_left -= delta
	if _burst_left <= 0.0:
		burst_break()


func enter_enrage() -> void:
	var first := not is_enraged and not is_dead
	super()
	if not first or not _shows_enrage():
		return
	# Left on the arena while the fight is in the Hazard room, its stand-in there has the show: it only
	# takes on what the break leaves, so the same break is not staged again on the way back.
	if away_in_hazard:
		_burst()
	else:
		_enrage_show_due = true


func is_showing_break() -> bool:
	return _enrage_show_left > 0.0


## Plays the break out for an Enrage: the boss stands where it is, open to blows as ever, and nothing
## about its armour, phase or numbers changes. True while it holds the boss, whose physics frame then
## ends here. A hazard or a stun takes the boss over, and ends it burst.
func _tick_enrage_show(delta: float, scaled: float) -> bool:
	if not _enrage_show_due and _enrage_show_left <= 0.0:
		return false
	if is_dead:
		_enrage_show_due = false
		_enrage_show_left = 0.0
		return false
	var taken := hazard_hold or hazard_stun_left > 0.0 or away_in_hazard
	if _enrage_show_due:
		# The move it is in lands first.
		if taken or not _break_can_start():
			return false
		_enrage_show_due = false
		var boss_data := data as BossData
		_enrage_show_left = boss_data.transition_duration if boss_data != null else 2.5
		_on_show_started()
		begin_break()
	_enrage_show_left = 0.0 if taken else _enrage_show_left - scaled
	if _enrage_show_left <= 0.0:
		crack_break()
		burst_break()
		if not taken:
			_walk_on()
		return false
	velocity = Vector3.ZERO
	_update_hurt_parts()
	_tick_status(delta)
	_tick_break(scaled)
	_tick_show(delta, scaled)
	return true


## The blow that empties the armour: its sound, and the gathering that leads to the burst. Once a
## break.
func crack_break() -> void:
	if not _crack_due or not is_inside_tree():
		return
	_crack_due = false
	EventBus.bulwark_sfx.emit(get_instance_id(), StringName("break_charge_%s" % break_style()))
	EventBus.screen_shake_requested.emit(0.25, &"boss_break")
	_break_fx = _new_break_fx()
	if _break_fx == null:
		return
	_break_fx.setup(self, break_style())
	get_parent().add_child(_break_fx)
	# Under the effect, so whatever keeps that running keeps the flash running too.
	Flash.flash(_break_fx, global_position + Vector3.UP * CRACK_HEIGHT * scale.x, Color.WHITE, 3.0 * scale.x, 0.18)


## The armour bursts off, as the boss comes up out of its break. Once a break.
func burst_break() -> void:
	if not _burst_due or not is_inside_tree():
		return
	_burst_due = false
	EventBus.bulwark_sfx.emit(get_instance_id(), StringName("break_%s" % break_style()))
	if is_instance_valid(_break_fx):
		_break_fx.burst()
	EventBus.screen_shake_requested.emit(0.6, &"boss_break")
	_burst()


## Whether the armour has cracked and not yet burst.
func is_burst_due() -> bool:
	return _burst_due


## How far its break clip is on the way to the burst, 0 to 1.
func break_progress() -> float:
	if anim_player == null or not String(anim_player.current_animation).ends_with("/Break"):
		return 1.0
	return clampf(anim_player.current_animation_position / maxf(break_burst_at(), 0.01), 0.0, 1.0)


## The effect of the break under way; null before the armour cracks and once it has played out.
func break_effect() -> Node3D:
	return _break_fx if is_instance_valid(_break_fx) else null


# --- For a stage, which runs while the battle stands still ---------------------------------------

## The way it is seen to face, which may trail behind the way it is turned.
func shown_yaw() -> float:
	var model := get_node_or_null(^"Model") as Node3D
	return rotation.y + (model.rotation.y if model != null else 0.0)


## Stands the body straight and faces it to yaw, at once.
func snap_pose(yaw: float) -> void:
	rotation.y = yaw


## Whether a stage can take its break: the clip of it runs.
func can_film_break() -> bool:
	return anim_player != null and String(anim_player.current_animation).ends_with("/Break")


## Seconds into its break as a stage takes it.
func break_position() -> float:
	return anim_player.current_animation_position


## The stage lets its break run at that speed.
func pace_break(speed: float) -> void:
	anim_player.speed_scale = speed


## So many seconds of its break have gone by on a stage. For a boss whose break is no clip that runs by itself.
func run_break(_seconds: float) -> void:
	pass


## How it comes, for a boss with a scene of its own that is not one of the dark point's: a script with TITLE,
## SHOT and STYLE (levels/inferno/bosses/entrances/). Null, boss_entrance.gd has its way by its id.
func entrance() -> GDScript:
	return null


## A stage takes it, or gives it back. For a boss that has more to it than a clip and a model.
func be_filmed(_on: bool) -> void:
	pass


## Where the stage looks, since seconds after the burst (below zero before it): at, unless the effect
## has something of its own to show.
func break_look(at: Vector3, since: float) -> Vector3:
	return _break_fx.look(at, since) if is_instance_valid(_break_fx) else at


## Ends what is left of the break within seconds, once the battle runs again.
func end_break_within(seconds: float) -> void:
	_transition_timer = minf(_transition_timer, seconds)
	_enrage_show_left = minf(_enrage_show_left, seconds)
