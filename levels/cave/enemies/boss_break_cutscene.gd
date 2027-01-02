extends Node
## The moment a boss's armour gives way, staged: the battle stands still and the view goes down
## before the boss between two black bars. The clip slows while the boss gathers itself, the armour
## bursts with a held frame and a white flash, the view springs back to take it in, rests on the boss,
## and goes back. Every boss is shot its own way (SHOTS).
## The pause goes through TimeManager: the shot runs at x1 and the chosen speed comes back after, and
## it waits while anything else (the pause menu) holds the game. Esc or a tap skips it. With the
## reduced_motion setting the view cuts there and back (ViewCut); screen_shake and reduce_flash tone it down.
## Call play right after the armour breaks, before the fight has run on (staged_boss.gd,
## BREAK_STAGE). The cave's bosses, the campaign's Bulwarks and centipedes and the turn of the fight of
## the dark point's (DemonScene, which has their shots) are all filmed here. A boss may bring its own
## shot (StagedBoss.break_shot, the Inferno's do): the same keys as one of SHOTS, and if it likes
## "face", "longest", "clearance" and "keep_floor". With "about_facing" the boss is not turned to the
## lens: the lens comes round to the way the boss faces, by one of the shot's "angles" (ShotAngles), or
## from high up when something stands in all of them; "lens" is its field of view. A shot with "directed" is a scene that
## runs itself (Viêm Long's): it gives its "length", runs at its own time (StagedBoss.run_break) and
## says where the lens is (StagedBoss.break_view); "shade" and "clear" are all else it may give.

signal finished

## Each boss's shot.
## from, to, drift: degrees round from the game's view as it begins, at the burst, and moved on after.
## pitch: degrees looked down (up, below zero) as it begins, as the armour goes, and after.
## shown: metres the picture shows top to bottom at the boss, at the same three moments.
## focus, rise: metres over its feet looked at, and how far that climbs after the burst.
## lean: degrees the picture tips while it gathers.
## face: degrees the boss stands turned from the lens (FACE_OFF without it). longest, clearance: its
## own LONGEST and CLEARANCE.
## build, crawl, snap, after: how fast the break clip runs gathering, crawling for the last CRAWL clip
## seconds before the burst, snapping through the last SNAP of them, and after it.
## hitstop, hold: seconds of the held frame at the burst, and of the rest on the boss.
## kicks: how far through the gathering the view is jolted. again: seconds after the burst, again.
const SHOTS := {
	# Bang Thach: low and heavy, jolted as the stone comes up.
	&"golem": {"from": 46.0, "to": 24.0, "drift": -7.0, "pitch": [-3.0, -5.0, -12.0], "shown": [7.4, 5.6, 9.6],
			"focus": 2.0, "rise": 0.8, "lean": 0.0, "build": 0.85, "crawl": 0.38, "snap": 1.15, "after": 0.65,
			"hitstop": 0.16, "hold": 1.35, "kicks": [0.18, 0.42, 0.66, 0.86], "again": []},
	# Tinh Thach: a wide turn across its front, from above down to the crystals.
	&"crystal": {"from": -55.0, "to": 10.0, "drift": 16.0, "pitch": [17.0, 3.0, -6.0], "shown": [9.6, 6.8, 11.0],
			"focus": 2.2, "rise": 0.6, "lean": 0.0, "build": 0.8, "crawl": 0.6, "snap": 1.5, "after": 0.65,
			"hitstop": 0.22, "hold": 1.2, "kicks": [], "again": []},
	# Chu Vuc: from the floor, looking up at what hangs over it; a long dread and a long held frame.
	&"abyss": {"from": 6.0, "to": 20.0, "drift": 9.0, "pitch": [-6.0, -16.0, -12.0], "shown": [9.6, 7.8, 11.6],
			"focus": 3.0, "rise": 0.6, "lean": 0.0, "build": 0.8, "crawl": 0.3, "snap": 1.0, "after": 0.55,
			"hitstop": 0.3, "hold": 1.45, "kicks": [], "again": []},
	# Cai Nguc: from the other side, tipped, jolted by each chain that catches; it breaks out fast.
	&"jailer": {"from": -48.0, "to": -22.0, "drift": -6.0, "pitch": [-7.0, -3.0, -10.0], "shown": [8.6, 6.0, 9.8],
			"focus": 2.0, "rise": 0.8, "lean": 8.0, "build": 1.0, "crawl": 0.28, "snap": 1.8, "after": 0.8,
			"hitstop": 0.1, "hold": 1.15, "kicks": [0.13, 0.22, 0.31, 0.4, 0.49, 0.58], "again": []},
	# Khien Mo: swings round from its flank to dead ahead, for the hoops; jolted by both claps.
	&"shield": {"from": 74.0, "to": 3.0, "drift": -3.0, "pitch": [3.0, -2.0, -5.0], "shown": [8.6, 6.4, 10.4],
			"focus": 2.0, "rise": 0.5, "lean": 0.0, "build": 0.95, "crawl": 0.5, "snap": 1.3, "after": 1.2,
			"hitstop": 0.06, "hold": 1.6, "kicks": [], "again": [0.34]},
	# Chu Te: a crane, down from over the rite and then up the column of fire.
	&"priest": {"from": 30.0, "to": 18.0, "drift": 8.0, "pitch": [27.0, -3.0, -16.0], "shown": [10.0, 6.4, 12.0],
			"focus": 2.2, "rise": 1.7, "lean": 0.0, "build": 0.8, "crawl": 0.35, "snap": 1.0, "after": 0.65,
			"hitstop": 0.14, "hold": 1.75, "kicks": [], "again": []},
	# Campaign. Pha Thanh: from low in front, up at the raised mace; the ground takes the blow.
	&"gatebreaker": {"from": 34.0, "to": 10.0, "drift": -6.0, "pitch": [1.0, -9.0, -11.0], "shown": [9.0, 7.6, 11.4],
			"focus": 2.2, "rise": 0.5, "lean": 0.0, "build": 0.85, "crawl": 0.35, "snap": 1.6, "after": 0.7,
			"hitstop": 0.2, "hold": 1.35, "kicks": [0.34, 0.62], "again": [0.22]},
	# Bach Cot: round from its flank as it rears, jolted by each clatter of its ribs.
	&"white_bone": {"from": -70.0, "to": -16.0, "drift": 10.0, "pitch": [16.0, 6.0, -13.0], "shown": [9.4, 8.4, 10.8],
			"focus": 1.5, "rise": 1.1, "lean": -6.0, "build": 0.8, "crawl": 0.45, "snap": 1.3, "after": 0.7,
			"hitstop": 0.14, "hold": 1.5, "kicks": [0.4, 0.93], "again": []},
	# Thiet Bich: dead ahead of the gate, closing in on it until it goes.
	&"iron_wall": {"from": -3.0, "to": 3.0, "drift": 5.0, "pitch": [-2.0, -4.0, -9.0], "shown": [9.4, 6.0, 11.0],
			"focus": 2.0, "rise": 0.5, "lean": 0.0, "build": 0.8, "crawl": 0.3, "snap": 1.5, "after": 0.7,
			"hitstop": 0.24, "hold": 1.3, "kicks": [0.5, 0.74, 0.9], "again": []},
	# Doc Vi: from behind its flank, where the tail is, and round to its face.
	&"stinger": {"from": 108.0, "to": 40.0, "drift": -14.0, "pitch": [15.0, 1.0, -8.0], "shown": [9.6, 7.4, 10.4],
			"focus": 1.8, "rise": 0.6, "lean": 0.0, "build": 0.8, "crawl": 0.35, "snap": 1.4, "after": 0.65,
			"hitstop": 0.16, "hold": 1.45, "kicks": [], "again": [0.45]},
	# Do Te: the whole of him for the throw, off after the axe, back for what he tears off.
	&"butcher": {"from": -30.0, "to": -8.0, "drift": 5.0, "pitch": [-3.0, -5.0, -9.0], "shown": [9.6, 7.4, 11.0],
			"focus": 2.0, "rise": 0.3, "lean": 0.0, "build": 0.85, "crawl": 0.45, "snap": 1.5, "after": 0.75,
			"hitstop": 0.14, "hold": 1.4, "kicks": [0.43, 0.83, 0.92], "again": []},
	# Da Dao: low on the coil in the dark, then out and above as the blades go round.
	&"night_blade": {"from": 14.0, "to": -16.0, "drift": -10.0, "pitch": [-6.0, -4.0, 14.0], "shown": [9.0, 7.6, 12.4],
			"focus": 2.0, "rise": -0.3, "lean": 0.0, "build": 0.75, "crawl": 0.7, "snap": 0.8, "after": 0.6,
			"hitstop": 0.12, "hold": 1.5, "kicks": [], "again": [0.2]},
}
## The metres the picture closes in while the view rests.
const HEIGHT_DRIFT := 0.8
## Seconds: the way in and the way out.
const IN := 0.6
const WAY_OUT := 0.45
## Clip seconds before the burst that crawl, and that then snap.
const CRAWL := 0.52
const SNAP := 0.14
## The longest it may run, whatever goes wrong.
const LONGEST := 9.0
## What is left of the armour break once the battle runs again.
const BREAK_LEFT := 0.5
## Seconds the boss takes to turn to the lens, and how far off it stays, for a three-quarter face.
const TURN := 0.3
const FACE_OFF := 0.35
const PERSPECTIVE_FOV := 45.0
## The most the lens glides round from the game's view; farther round, the view is cut to instead.
const GLIDE_MOST := PI * 0.5
## When something stands in every angle about the boss: from high and far off through a narrow lens, and so
## many times as much of the field. From the first of HIGH_ROUND (degrees off the way the boss faces) with
## nothing in the way: its back is shown only when walls close off all its front, as at the gate.
const HIGH_VIEW := {"from": -8.0, "to": 0.0, "drift": 6.0, "pitch": [52.0, 48.0, 46.0], "lens": 24.0, "lean": 0.0}
const HIGH_WIDER := 1.25
const HIGH_ROUND: Array[float] = [0.0, 45.0, -45.0, 80.0, -80.0, 135.0, -135.0, 180.0]
## The soft light from the lens's side on a boss filmed about its facing, which may have its back to the sun.
const FILL := 1.3
const FILL_COLOR := Color(1.0, 0.78, 0.6)
## What is nearer the lens than this far short of the boss is cut away: rock and pillars in the way.
const CLEARANCE := 9.0
## The group of floating words that are put away while a shot plays.
const OVERHEAD_TEXT := &"overhead_text"
## Units standing this close to the line from the boss to the lens are hidden.
const STAGE_HALF_WIDTH := 2.0
## Filmed about its facing, the lens may come down beside someone: who stands within this share of the
## lens's distance from it is hidden too.
const BESIDE_LENS := 0.6
## A Fortress wall this near the boss on the lens's side would fill the picture, so the shot is taken
## from another side: these are tried in turn, in degrees added to the shot's own (NAN: mirrored).
const WALL_REACH := 9.0
const OTHER_SIDES: Array[float] = [0.0, NAN, 90.0, -90.0, 180.0]
## Each black bar's share of the screen.
const BAR_SHARE := 0.11
## The shake of the burst and the seconds it takes to die, and the rumble while the boss gathers.
const SHAKE := 0.3
const KICK := 0.11
const SHAKE_SECONDS := 0.6
const RUMBLE := 0.035
const FLASH := 0.6
const FLASH_SECONDS := 0.35
const SHADE := 0.75
## Seconds before a press can skip it, so one already on its way does not.
const SKIP_AFTER := 0.6
## Seconds of a step of timing_of: the shot as it runs at sixty frames a second.
const TIMING_STEP := 1.0 / 60.0
const SCREEN := preload("res://levels/cave/enemies/fx/break_screen.gdshader")
const ViewCut := preload("res://entities/enemy/cutscene/view_cut.gd")
const RockSight := preload("res://entities/enemy/cutscene/demon/rock_sight.gd")
const ShotAngles := preload("res://entities/enemy/cutscene/shot_angles.gd")
const BreakFx := preload("res://levels/cave/enemies/break_fx.gd")

var playing := false

var _boss: StagedBoss
## The boss's shot, and the jolts of it still to come.
var _shot: Dictionary
var _kicks: Array = []
var _again: Array = []
var _time := 0.0
## Seconds into the boss's break clip.
var _clip := 0.0
## When the armour burst, and when the way out starts.
var _burst_time := 0.0
var _out := INF
var _burst_done := false
## The boss's scene says where the lens is, not a shot of this stage's.
var _directed := false
## The voices set running through the pause (AudioManager.keep_voices_through_pause).
var _voices: Array = []
var _screen := ColorRect.new()
var _screen_material := ShaderMaterial.new()
var _shake := 0.0
## How fast the boss's break clip runs now.
var _pace := 1.0
var _dark: DarknessRule
var _rocks := RockSight.new()
var _camera: Camera3D
var _previous: Camera3D
## The two ends of the camera's way: {at, yaw, pitch, height, distance}.
var _from: Dictionary = {}
var _to: Dictionary = {}
var _boss_yaw := 0.0
## Degrees added to the shot's angles to keep a wall out of the way.
var _turned := 0.0
## The third-person view is cut from instead of glided from (view_cut.gd), and what the shot is turned from.
var _cuts := false
var _base_yaw := 0.0
## The lens keeps to the boss's facing (the shot's "about_facing"), with its fill light.
var _about := false
var _fill: OmniLight3D
var _dip := ColorRect.new()
## The speed the game ran at, given back after.
var _speed := 1
## Standing still because something else holds the game.
var _held := false
## Co-op, on a player's machine: the server said how long the room stands (show), and the shot goes until it moves again.
var _by_server := false
## Seconds the room stood on for when that shot began.
var _left := INF
## The player's screen_shake and reduce_flash settings.
var _shake_scale := 1.0
var _flashes := true
## Hidden for the shot, to be shown again.
var _hidden: Array[Node] = []
## Effects born during the shot, which run although the battle stands: [node, the mode it had].
var _kept: Array[Array] = []
## The mode the boss's model had.
var _model_mode := Node.PROCESS_MODE_INHERIT
var _holder: Node
var _bars: CanvasLayer
var _top := ColorRect.new()
var _bottom := ColorRect.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bars = CanvasLayer.new()
	_bars.layer = 120
	_bars.visible = false
	add_child(_bars)
	_screen_material.shader = SCREEN
	_screen.material = _screen_material
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.anchor_right = 1.0
	_screen.anchor_bottom = 1.0
	_bars.add_child(_screen)
	for bar: ColorRect in [_top, _bottom]:
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		_bars.add_child(bar)
	_dip.color = Color.BLACK
	_dip.anchor_right = 1.0
	_dip.anchor_bottom = 1.0
	_dip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.add_child(_dip)


func _exit_tree() -> void:
	# Never leaves the battle frozen or changed behind it. The speed is not given back: a run that is
	# being left goes to x1 by itself.
	if playing:
		playing = false
		_give_back()


## Stages the break of boss. Does nothing while one runs or while the game is paused; the break then
## plays where it is.
func play(boss: StagedBoss) -> void:
	if CoopMode.is_server():
		_hold_room(boss)
		return
	# A player's machine films when the server says that the room stands (show).
	if CoopMode.is_client():
		return
	if playing or not is_instance_valid(boss) or boss.is_dead or TimeManager.is_paused \
			or not _can_stage(boss):
		return
	_previous = get_viewport().get_camera_3d()
	if _previous == null:
		return
	_by_server = false
	_speed = TimeManager.get_time_scale()
	TimeManager.set_time_scale(TimeManager.SCALE_MIN)
	TimeManager.request_pause(TimeManager.REASON_BOSS_BREAK)
	_film(boss)


## A player's machine: the room stands left seconds more, as the server said, and boss's break is filmed meanwhile.
func show(boss: StagedBoss, left: float, plan: Dictionary) -> void:
	if playing or not is_instance_valid(boss) or boss.is_dead:
		return
	_previous = get_viewport().get_camera_3d()
	if _previous == null:
		return
	boss.ready_break(plan)
	if not _can_stage(boss):
		return
	_by_server = true
	_left = left
	_speed = TimeManager.get_time_scale()
	_film(boss)


## The co-op server draws nothing: the room stands for as long as the players watch the shot on their own machines, and
## the boss is then left as the shot would have left it. With nothing to film, it breaks where it is, as ever.
func _hold_room(boss: StagedBoss) -> void:
	if not is_instance_valid(boss) or boss.is_dead:
		return
	var number := boss.coop_number()
	if TimeManager.is_paused or not _can_stage(boss):
		CoopMode.tell(["boss_break", number, 0.0, {}])
		boss.crack_in_place()
		return
	var timing := timing_of(boss)
	var plan := boss.break_plan()
	boss.stand_for_break(true)
	TimeManager.begin_boss_scene(timing.length)
	CoopMode.tell(["boss_break", number, timing.length, plan])
	await TimeManager.boss_scene_finished
	if is_instance_valid(boss):
		boss.finish_unseen(timing.clip)
		boss.end_break_within(BREAK_LEFT)
		boss.stand_for_break(false)


## The shot of boss's break.
static func shot_of(boss: StagedBoss) -> Dictionary:
	var shot := boss.break_shot()
	if shot.is_empty():
		shot = SHOTS.get(boss.break_style(), SHOTS[&"golem"])
	if DemonScene.has(boss.break_style()):
		shot = DemonScene.shot(boss.break_style(), (boss as DemonBoss).turn_shot())
	return shot


## {length, clip}: how long the shot of boss's break runs and the second of its break clip it leaves the boss at. It is
## what _process does, without filming it.
static func timing_of(boss: StagedBoss) -> Dictionary:
	var shot := shot_of(boss)
	if shot.get("directed", false):
		return {"length": float(shot.length), "clip": float(shot.length)}
	var burst_at := boss.break_burst_at()
	var clip := boss.break_position()
	var pace: float = shot.build
	var longest: float = shot.get("longest", LONGEST)
	var time := 0.0
	var burst_time := -1.0
	var out := INF
	while time < minf(out + WAY_OUT, longest):
		time += TIMING_STEP
		clip += TIMING_STEP * pace
		if burst_time < 0.0 and clip >= burst_at:
			burst_time = time
			out = time + float(shot.hitstop) + float(shot.hold)
		pace = _speed_of(shot, burst_time >= 0.0, time - burst_time, burst_at - clip)
	return {"length": time, "clip": clip}


## The shot itself, with the battle already standing and _previous the camera it starts from.
func _film(boss: StagedBoss) -> void:
	playing = true
	_boss = boss
	_held = false
	_shake_scale = clampf(float(GameState.get_setting(&"screen_shake", 1.0)), 0.0, 1.0)
	_flashes = GameState.get_setting(&"reduce_flash", false) != true
	_time = 0.0
	_burst_done = false
	_shake = 0.0
	_clip = boss.break_position()
	_burst_time = 0.0
	_shot = shot_of(boss)
	var colour: Color = BreakFx.STYLES.get(boss.break_style(), BreakFx.STYLES[&"golem"]).color
	if DemonScene.has(boss.break_style()):
		colour = DemonScene.BOSSES[boss.break_style()]
	_directed = _shot.get("directed", false)
	_out = float(_shot.length) - WAY_OUT if _directed else INF
	if _directed and _by_server:
		_out = minf(_out, _left - WAY_OUT)
	_kicks = (_shot.get("kicks", []) as Array).duplicate()
	_again = (_shot.get("again", []) as Array).duplicate()
	_screen_material.set_shader_parameter(&"flash_tint", colour.lerp(Color.WHITE, 0.75))
	# The blow that broke the armour has only just flashed it white, and that flash would hold.
	get_tree().call_group(HitReactionManager.GROUP, &"end_flashes")
	var model := boss.get_node(^"Model") as Node3D
	_model_mode = model.process_mode
	model.process_mode = Node.PROCESS_MODE_ALWAYS
	boss.be_filmed(true)
	_dark = DarknessRule.find(get_tree())
	# One filmed as it stands is taken facing the way it is seen to, which may trail behind its turn.
	if _shot.get("about_facing", false):
		boss.snap_pose(boss.shown_yaw())
	_boss_yaw = boss.rotation.y + model.rotation.y
	_holder = boss.get_parent()
	_holder.child_entered_tree.connect(_keep_running)
	_pace = 1.0 if _directed else float(_shot.build)
	boss.pace_break(_pace)
	boss.crack_break()
	# The fight may have cracked the armour already, before the holder was being watched.
	var effect := boss.break_effect()
	if effect != null and effect.process_mode != Node.PROCESS_MODE_ALWAYS:
		_keep_running(effect)
	_let_sounds_play()
	_set_camera()
	_clear_the_view()
	_bars.visible = true
	_show_moment()


## Only a break still on its way to the burst, on a boss that has what the shot needs.
func _can_stage(boss: StagedBoss) -> bool:
	return boss.is_inside_tree() and boss.is_burst_due() and boss.can_film_break() and boss.has_node(^"Model")


## Ends the shot now and lets the battle run.
func stop() -> void:
	if not playing:
		return
	playing = false
	if is_instance_valid(_boss):
		if not _burst_done:
			_boss.burst_break()
		_boss.end_break_within(BREAK_LEFT)
	# A run reset under the shot has dropped its hold, and its speed is not to be brought back.
	var ours := not _by_server and TimeManager.has_pause_reason(TimeManager.REASON_BOSS_BREAK)
	_give_back()
	if ours:
		TimeManager.restore_time_scale(_speed)
	if is_instance_valid(_previous) and _previous.is_inside_tree():
		_previous.make_current()
	_camera.queue_free()
	finished.emit()


## Puts back all the shot changed but the camera and the game's speed, and lets go of the pause.
func _give_back() -> void:
	if is_instance_valid(_boss):
		(_boss.get_node(^"Model") as Node).process_mode = _model_mode
		_boss.pace_break(1.0)
	if is_instance_valid(_dark):
		_dark.lift_for_shot(0.0)
	if is_instance_valid(_holder) and _holder.child_entered_tree.is_connected(_keep_running):
		_holder.child_entered_tree.disconnect(_keep_running)
	for entry in _kept:
		if is_instance_valid(entry[0]):
			entry[0].process_mode = entry[1]
	_kept.clear()
	# After those: a voice of its own may be among them.
	if is_instance_valid(_boss):
		_boss.be_filmed(false)
	AudioManager.give_voices_back(_voices)
	_voices.clear()
	for node in _hidden:
		if is_instance_valid(node):
			node.call(&"show")
	_hidden.clear()
	_rocks.give_back()
	_bars.visible = false
	# The room's standing is the server's to end, also when the shot ends before it.
	if not _by_server:
		TimeManager.release_pause(TimeManager.REASON_BOSS_BREAK)


## The shot has the controls while it runs: nothing pressed reaches the game under it (the HUD key
## would bring the HUD back over the picture). Esc or a tap skips it; in its first moment neither
## does, and Esc opens the pause menu then. A click does not skip: it is the attack button.
## One that a co-op room stands for cannot be skipped, and nothing opens over it.
func _input(event: InputEvent) -> void:
	if not playing or not event.is_pressed() or ScreenManager.has_dialog() \
			or TimeManager.is_paused_besides(TimeManager.REASON_BOSS_BREAK):
		return
	if _by_server:
		get_viewport().set_input_as_handled()
		return
	var esc := event.is_action_pressed(&"pause")
	if esc and _time < SKIP_AFTER:
		return
	get_viewport().set_input_as_handled()
	if _time >= SKIP_AFTER and (esc or event is InputEventScreenTouch):
		stop()


func _process(delta: float) -> void:
	if not playing:
		return
	var longest: float = float(_shot.length) + 1.0 if _directed else float(_shot.get("longest", LONGEST))
	# One the room stands for does not run out by itself: every machine ends it as the room moves again.
	if not is_instance_valid(_boss) or _boss.is_dead or not _by_server and _time >= minf(_out + WAY_OUT, longest) \
			or not TimeManager.has_pause_reason(TimeManager.REASON_BOSS_BREAK):
		stop()
		return
	if TimeManager.is_paused_besides(TimeManager.REASON_BOSS_BREAK) != _held:
		_hold(not _held)
	if _held:
		return
	_time += delta
	# The clip ran at the speed set last frame.
	_clip += delta * _pace
	_boss.run_break(delta * _pace)
	_shake = maxf(0.0, _shake - delta * SHAKE / SHAKE_SECONDS)
	if not _burst_done and not _kicks.is_empty() and _boss.break_progress() >= _kicks[0]:
		_kicks.pop_front()
		_shake = maxf(_shake, KICK)
	if _burst_done and not _again.is_empty() and _time - _burst_time >= _again[0]:
		_again.pop_front()
		_shake = SHAKE
	if not _burst_done and _clip >= _boss.break_burst_at():
		_burst_done = true
		_burst_time = _time
		if not _directed:
			_out = _left - WAY_OUT if _by_server else _time + _shot.hitstop + _shot.hold
		_boss.burst_break()
		_let_sounds_play()
		_shake = SHAKE
	_pace = _clip_speed()
	_boss.pace_break(_pace)
	_show_moment()


func _clip_speed() -> float:
	if _directed:
		return 1.0
	return _speed_of(_shot, _burst_done, _time - _burst_time, _boss.break_burst_at() - _clip)


## How fast the break clip runs: with left seconds of it before the armour goes, or since seconds after it has.
static func _speed_of(shot: Dictionary, is_burst: bool, since: float, left: float) -> float:
	if is_burst:
		return 0.0 if since < float(shot.hitstop) else float(shot.after)
	if left <= SNAP:
		return shot.snap
	return lerpf(shot.crawl, shot.build, smoothstep(CRAWL - 0.15, CRAWL, left))


## The bars and the shade as they are at _time; how far the view is the cutscene's own, 0 to 1.
func _frame() -> float:
	var k := smoothstep(0.0, IN, _time) * (1.0 - smoothstep(_out, _out + WAY_OUT, _time))
	_top.anchor_bottom = BAR_SHARE * k
	_bottom.anchor_top = 1.0 - BAR_SHARE * k
	_bottom.anchor_bottom = 1.0
	_dip.color.a = ViewCut.darkness(_time, _out + WAY_OUT) if _cuts else 0.0
	if _cuts:
		k = ViewCut.closeness(_time, _out + WAY_OUT)
	if is_instance_valid(_dark):
		_dark.lift_for_shot(k)
	return k


## The white of the burst, since so many seconds ago.
func _flash_screen(since: float) -> void:
	_screen_material.set_shader_parameter(&"flash",
			FLASH * pow(clampf(1.0 - since / FLASH_SECONDS, 0.0, 1.0), 2.0) if _burst_done and _flashes else 0.0)


## A scene that runs itself: the lens goes from the game's view to where the boss says, and back.
func _show_scene() -> void:
	var k := _frame()
	var since := _time - _burst_time if _burst_done else 0.0
	_screen_material.set_shader_parameter(&"shade", float(_shot.get("shade", SHADE)) * k)
	_flash_screen(since)
	var view: Dictionary = _boss.break_view()
	_shake = maxf(_shake, float(view.shake) * SHAKE)
	var back := Vector3(sin(_from.yaw) * cos(_from.pitch), sin(_from.pitch), cos(_from.yaw) * cos(_from.pitch))
	var from_eye: Vector3 = (_from.at as Vector3) + back * float(_from.distance)
	var from_fov := rad_to_deg(2.0 * atan(float(_from.height) * 0.5 / float(_from.distance)))
	# The way out as the way in: a lens far round from the game's view is cut from, not swung round.
	if not _cuts and _time >= _out - ViewCut.UP and _far_round(view.eye - (view.at as Vector3)):
		_cuts = true
	var eye := from_eye.lerp(view.eye, k)
	_camera.global_position = eye
	_camera.look_at((_from.at as Vector3).lerp(view.at, k))
	_camera.fov = lerpf(from_fov, view.fov, k)
	_camera.near = lerpf(_previous.near, 0.1, k)
	var shake := _shake * _shake_scale
	_camera.h_offset = _previous.h_offset * (1.0 - k) + sin(_time * 71.0) * shake
	_camera.v_offset = _previous.v_offset * (1.0 - k) + sin(_time * 53.0) * shake


## The camera, the boss's facing, the bars and the screen as they are at _time.
func _show_moment() -> void:
	if _directed:
		_show_scene()
		return
	var k := _frame()
	if not _about:
		var lens_yaw := _base_yaw + deg_to_rad(float(_shot.to) + 6.0 + _turned)
		var face: float = deg_to_rad(_shot.face) if _shot.has("face") else FACE_OFF
		var turned_to_lens := smoothstep(0.0, TURN, _time)
		# Every machine's lens is its own and the server turns nobody: back the way it stood before the room moves.
		if _by_server:
			turned_to_lens *= 1.0 - smoothstep(_out, _out + WAY_OUT, _time)
		_boss.snap_pose(lerp_angle(_boss_yaw, lens_yaw - face, turned_to_lens))

	var charge := 1.0 if _burst_done else _boss.break_progress()
	# After the burst: how far the view has sprung back, and drifted on.
	var since := _time - _burst_time if _burst_done else 0.0
	var hitstop: float = _shot.hitstop
	var spring := 1.0 - pow(1.0 - clampf((since - hitstop * 0.5) / 0.3, 0.0, 1.0), 3.0)
	var drift := clampf(since / (hitstop + float(_shot.hold)), 0.0, 1.0)
	_screen_material.set_shader_parameter(&"shade", float(_shot.get("shade", SHADE)) * k * (0.55 + 0.45 * charge - 0.5 * spring))
	_flash_screen(since)

	var size := _boss.scale.y
	var gathered := smoothstep(0.0, 1.0, charge)
	var turn := lerpf(_shot.from, _shot.to, gathered) + float(_shot.drift) * drift + _turned
	var shown := lerpf(lerpf(_shot.shown[0], _shot.shown[1], gathered), _shot.shown[2], spring)
	shown = (shown - HEIGHT_DRIFT * drift) * size
	var looked: Vector3 = (_to.at as Vector3) + Vector3.UP * float(_shot.rise) * size * spring
	looked = _boss.break_look(looked, since if _burst_done else -1.0)
	var at: Vector3 = (_from.at as Vector3).lerp(looked, k)
	var yaw := lerp_angle(_from.yaw, _base_yaw + deg_to_rad(turn), k)
	var pitch := lerpf(_from.pitch, deg_to_rad(lerpf(lerpf(_shot.pitch[0], _shot.pitch[1], gathered),
			_shot.pitch[2], spring)), k)
	var lens := deg_to_rad(float(_shot.get("lens", PERSPECTIVE_FOV)))
	var distance := lerpf(_from.distance, shown * 0.5 / tan(lens * 0.5), k)
	var height := lerpf(_from.height, shown, k)
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_camera.global_position = at + back * distance
	# Looking up at it never takes the lens under the floor.
	_camera.global_position.y = maxf(_camera.global_position.y, _boss.global_position.y + 0.35)
	_camera.look_at(at)
	# Tipped while it strains, level again the moment it is free.
	_camera.rotate_object_local(Vector3.BACK, deg_to_rad(_shot.lean) * k * gathered * (1.0 - spring))
	_camera.fov = rad_to_deg(2.0 * atan(height * 0.5 / distance))
	var near := distance - float(_shot.get("clearance", CLEARANCE))
	if _shot.get("keep_floor", false):
		near = minf(near, _reach_to_floor())
	_camera.near = lerpf(_previous.near, maxf(_previous.near, near), k)
	if is_instance_valid(_fill):
		_fill.global_position = looked + Vector3(back.x, 0.0, back.z).normalized() * 3.0 + Vector3.UP
		_fill.light_energy = FILL * k
	var shake := (_shake + (0.0 if _burst_done else RUMBLE * charge * k)) * _shake_scale
	_camera.h_offset = _previous.h_offset * (1.0 - k) + sin(_time * 71.0) * shake
	_camera.v_offset = _previous.v_offset * (1.0 - k) + sin(_time * 53.0) * shake


## How far the near plane may go before the foot of the frame cuts a hole in the floor.
func _reach_to_floor() -> float:
	var forward := -_camera.global_basis.z
	var drop := -forward.y + Vector2(forward.x, forward.z).length() * tan(deg_to_rad(_camera.fov) * 0.5)
	return (_camera.global_position.y - _boss.global_position.y) / drop * 0.9 if drop > 0.0 else INF


## A camera of its own that starts on the game's picture and ends low before the boss. It is drawn in
## perspective from the start, narrow enough at the game's distance to look as the game does.
func _set_camera() -> void:
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.environment = _previous.environment
	_camera.attributes = _previous.attributes
	_camera.far = _previous.far
	_camera.keep_aspect = _previous.keep_aspect

	var back := _previous.global_basis.z.normalized()
	var was_yaw := atan2(back.x, back.z)
	_base_yaw = ViewCut.base_yaw(_previous) if ViewCut.is_needed(_previous) else was_yaw
	_about = _shot.get("about_facing", false)
	if _about and not _directed:
		_aim_about_boss()
	var focus := _boss.global_position + Vector3.UP * float(_shot.get("focus", 2.0)) * _boss.scale.y
	var distance := maxf((_previous.global_position - focus).dot(back), 1.0)
	var height := _previous.size
	if _previous.projection == Camera3D.PROJECTION_PERSPECTIVE:
		height = 2.0 * distance * tan(deg_to_rad(_previous.fov) * 0.5)
	_from = {"at": _previous.global_position - back * distance, "yaw": was_yaw,
			"pitch": asin(clampf(back.y, -1.0, 1.0)), "height": height, "distance": distance}
	_cuts = ViewCut.is_needed(_previous) or ((_boss is DemonBoss or _about) and ViewCut.is_far(_previous, _boss.global_position)) \
			or GameState.get_setting(&"reduced_motion", false) == true
	if _directed:
		_turned = 0.0
		var view: Dictionary = _boss.break_view()
		_cuts = _cuts or _far_round(view.eye - (view.at as Vector3))
	elif _about:
		_turned = 0.0
		for turn: float in [float(_shot.from), float(_shot.to) + float(_shot.drift)]:
			var yaw := _base_yaw + deg_to_rad(turn)
			_cuts = _cuts or _far_round(Vector3(sin(yaw), 0.0, cos(yaw)))
	elif _boss is DemonBoss:
		_turned = RockSight.find_turn(_boss, _shot, _base_yaw)
	else:
		_turned = _clear_side(_base_yaw)
	_to = {"at": focus, "yaw": _base_yaw + deg_to_rad(float(_shot.get("to", 0.0)) + _turned)}
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.make_current()


## Lays the shot about the boss as it stands: one of its angles, or else the high view.
func _aim_about_boss() -> void:
	var picked := ShotAngles.pick(_boss, _boss.break_style(), _shot, _boss_yaw, FACE_OFF, PERSPECTIVE_FOV)
	if not picked.is_empty():
		_shot = picked
		_base_yaw = ShotAngles.base_yaw(picked, _boss_yaw, FACE_OFF)
	else:
		var high := _shot.merged(HIGH_VIEW, true)
		high.shown = (_shot.shown as Array).map(func(metres: float) -> float: return metres * HIGH_WIDER)
		_shot = high
		# Before the boss if it can be: its back only when walls close off all its front, as at the gate.
		_base_yaw = _boss_yaw
		for round_it in HIGH_ROUND:
			var yaw := _boss_yaw + deg_to_rad(round_it)
			if ShotAngles.blocked(_boss, high, yaw, high.lens) == 0:
				_base_yaw = yaw
				break
	_fill = OmniLight3D.new()
	_fill.top_level = true
	_fill.light_color = FILL_COLOR
	_fill.light_energy = 0.0
	_fill.omni_range = 9.0
	_camera.add_child(_fill)


## Whether a lens that way from what it looks at is too far round from the game's view to glide to.
func _far_round(way: Vector3) -> bool:
	return absf(angle_difference(_from.yaw, atan2(way.x, way.z))) > GLIDE_MOST


## Degrees to add to the shot's angles so that no Fortress wall stands between lens and boss.
func _clear_side(base: float) -> float:
	var space := _previous.get_world_3d().direct_space_state
	var from := _boss.global_position + Vector3.UP * float(_shot.focus) * _boss.scale.y
	for other in OTHER_SIDES:
		var turned: float = -2.0 * float(_shot.to) if is_nan(other) else other
		var yaw := base + deg_to_rad(float(_shot.to) + turned)
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3(sin(yaw), 0.0, cos(yaw)) * WALL_REACH)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or not (hit.collider as Node).is_in_group(&"fortress"):
			return turned
	return 0.0


## Freezes the shot where it is, or lets it go on. The bars make way for whatever holds the game.
func _hold(held: bool) -> void:
	_held = held
	_bars.visible = not held
	(_boss.get_node(^"Model") as Node).process_mode = _model_mode if held else Node.PROCESS_MODE_ALWAYS
	for entry in _kept:
		if is_instance_valid(entry[0]):
			entry[0].process_mode = entry[1] if held else Node.PROCESS_MODE_ALWAYS


## Hides the HUD, and whoever stands between the lens and the boss.
func _clear_the_view() -> void:
	# The run's own screens only: the pause menu and the fades belong to autoloads.
	var run: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	for node in run.find_children("*", "CanvasLayer", true, false):
		var layer := node as CanvasLayer
		if layer != _bars and layer.visible:
			layer.hide()
			_hidden.append(layer)
	# Words floating over the field's devices.
	for words: Node3D in get_tree().get_nodes_in_group(OVERHEAD_TEXT):
		if words.visible:
			words.hide()
			_hidden.append(words)
	var toward := Vector3(sin(_to.yaw), 0.0, cos(_to.yaw))
	var units := get_tree().get_nodes_in_group(&"enemy") + get_tree().get_nodes_in_group(&"commander") \
			+ get_tree().get_nodes_in_group(&"hazard_pillar") + get_tree().get_nodes_in_group(SkillActor.SHOWN)
	if _boss is DemonBoss:
		_rocks.clear(_boss, _shot, _base_yaw + deg_to_rad(_turned))
	var far := 0.0
	if _about:
		far = float(_shot.shown[1]) * _boss.scale.y * 0.5 / tan(deg_to_rad(float(_shot.get("lens", PERSPECTIVE_FOV))) * 0.5)
	for node in units:
		var unit := node as Node3D
		if unit == null or unit == _boss or not unit.visible:
			continue
		var off := unit.global_position - _boss.global_position
		off.y = 0.0
		var ahead := off.dot(toward)
		# A scene's lens goes all round: everything near is moved out of it.
		var in_the_way := off.length() < float(_shot.get("clear", STAGE_HALF_WIDTH)) if _directed \
				else ahead > 0.0 and (off - toward * ahead).length() < float(_shot.get("clear", STAGE_HALF_WIDTH))
		if in_the_way or (off - toward * far).length() < far * BESIDE_LENS:
			unit.hide()
			_hidden.append(unit)


func _keep_running(node: Node) -> void:
	_kept.append([node, node.process_mode])
	node.process_mode = Node.PROCESS_MODE_ALWAYS


## Battle sounds stop with the battle; the burst has to be heard over the still field.
func _let_sounds_play() -> void:
	_voices.append_array(AudioManager.keep_voices_through_pause())
