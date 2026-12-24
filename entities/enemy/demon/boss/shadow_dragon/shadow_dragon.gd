class_name ShadowDragon
extends DragonBoss
## The Shadow Dragon: it slips through the ground, splits into false copies and takes the light away. The player has
## to find the true one: it keeps its red eyes, in the dark too.
## From the second stage it splits and changes places with a copy; in the last one it eclipses the commander's light.
## Each notch adds a copy. What a move puts down goes through lend() and is gone when the move is cut short.

## Loaded at run time: their scripts, or that of their model, know this one.
const DOUBLE_PATH := "res://entities/enemy/demon/boss/shadow_dragon/shadow_double.tscn"
const HALO_PATH := "res://entities/enemy/demon/boss/shadow_dragon/eclipse_halo.tscn"
const STAIN := preload("res://entities/enemy/demon/boss/shadow_dragon/shadow_stain.tscn")
const NIGHT := preload("res://entities/enemy/demon/boss/shadow_dragon/night_veil.tscn")
const ECLIPSE_RING := preload("res://entities/enemy/demon/boss/shadow_dragon/eclipse_ring.tscn")
const HAND := preload("res://entities/enemy/demon/boss/shadow_dragon/shadow_hand.tscn")
const MIST := preload("res://art/vfx/demon_mist.gd")
const MIST_LOOK := preload("res://art/vfx/demon/looks/shadow_mist.tres")
const Footing := preload("res://entities/enemy/demon/demon_footing.gd")
const VOICE := preload("res://audio/shadow_dragon_sfx.gd")
## Scraps that come off its body as it melts, and as it comes apart.
const MELT_SCRAPS := 28
## Parts a blow that runs along a strip is hit in.
const STRIP_PARTS := 5
## Game seconds a pose of a blow goes on for after it fell.
const SUSTAINS: Dictionary[StringName, float] = {&"howl_night": 0.5, &"howl_eclipse": 0.8}
## Game seconds it takes to be out of the ground, and before that the ground cracks for.
const EMERGE_TIME := 0.32
const CRACK_TIME := 0.7
## How wide each tear of a rend is, as a share of the ground it hits: none like another.
const TEAR_WIDTHS: Array[float] = [0.85, 0.6, 1.0]
## Game seconds a thread ties the two that change places, before they do.
const TIE_TIME := 0.35
## Size of the shade that slips ahead of a dash, for each metre the strip is wide.
const SHADE_SIZE := 0.3
## Metres the end of the mist hangs back for each radian a second the head turns.
const MIST_DRAG := 1.4
## Game seconds its hold on the commander shows for after each beat of slowing ground.
const CLING_TIME := 0.45
## Share of the shakes left for a strip that hits after it has burst.
const STRIP_HIT_SHARE := 0.5
## Seconds of its death: until it lies, and until all of it is gone.
const FALL_TIME := 1.7
const GO_TIME := 1.9
## The shortest dash worth making, metres.
const LEAST_DASH := 5.0
## Game seconds each tick of the eclipse holds the light down for, so it ends by itself with the dragon.
const ECLIPSE_TICK := 0.25
## Metres between two spots of a split.
const SPOT_ROOM := 3.0

## Under the ground: nothing sees, targets or hurts it.
var sunk := false
## Game seconds left of the eclipse.
var eclipse_left := 0.0

## The dark ground it dies into, and the share of it that was gone when something last came off it.
var _halo_scene := load(HALO_PATH) as PackedScene
var _grave: ShadowStain
var _wisps := 0.0
## What the running move has put down.
var _lent: Array[Node] = []
## Says where its copies go.
var pack := ShadowPack.new(self)
var _night: NightVeil
var _night_scraps: UmbraScraps
## The breath that still pours, one sheet over the other.
var _mists: Array[MIST] = []
## Smoke that runs out between its jaws while it fills its breast.
var _leak: UmbraSmoke
## The red strip under a breath that turns, the breath from above, and which side shadow crawled out of last.
var _stream_sign: DragonStreamSign
var _fall: UmbraFall
## Smoke that runs down the breath.
var _billows: UmbraSmoke
var _crawl_side := 1.0
var _body: ShadowDragonModel
var _voice: VOICE
## The dark ground its last dash left, and the game seconds it lies.
var _trail: DemonArea
var _trail_left := 0.0
## What clings to the feet of the commander while something of this dragon slows it.
var _cling: ShadowShroud
## Its collision layer and mask while it passes through bodies, null when it stands.
var _ground_layers: Variant = null


func _ready() -> void:
	super()
	_body = find_child("ShadowDragonModel", true, false) as ShadowDragonModel
	_voice = VOICE.new()
	add_child(_voice)
	_voice.breathe()
	_body.stepped.connect(func(_at: Vector3) -> void: _voice.cue(&"footstep"))
	_body.stepped.connect(func(at: Vector3) -> void: UmbraSmoke.puff(get_parent(), at, 3, 0.35, 0.8, look_of_fx(), Vector3.UP * 0.4, 0.7, 0.8))
	_body.wings_moved.connect(func(open: bool) -> void: _voice.cue(&"wing_open" if open else &"wing_close"))


func own() -> ShadowDragonData:
	var numbers := data as ShadowDragonData
	return numbers if numbers != null else ShadowDragonData.new()


#region Choice
func _may_use(m: DemonBossMove, gap: float) -> bool:
	if not super(m, gap):
		return false
	match m.id:
		&"split":
			return copies().is_empty()
		&"swap":
			return not _far_copies().is_empty()
		&"night_veil":
			return not _is_night()
		&"shadow_dash":
			return clear_way(_way_to(_target), m.size) >= LEAST_DASH
		&"eclipse":
			return _can_eclipse()
	return true


## Its false copies still standing.
func copies() -> Array[ShadowDouble]:
	var found: Array[ShadowDouble] = []
	for thing in placed():
		if thing is ShadowDouble:
			found.append(thing as ShadowDouble)
	return found


## It walks as fast as its copies while there are any.
func _move_speed() -> float:
	return super() * (own().pack_speed if not copies().is_empty() else 1.0)


func _far_copies() -> Array[ShadowDouble]:
	return copies().filter(func(copy: ShadowDouble) -> bool: return _flat_distance_to(copy) >= own().swap_least and not copy.is_under())


func is_swapping() -> bool:
	return move != null and move.id == &"swap"


## A sound of its own voice from where a copy of it is.
func voice_of(copy: Node3D, cue_name: StringName) -> void:
	_voice.cue_from(copy, cue_name)


func _is_night() -> bool:
	return is_instance_valid(_night) and not _night.is_queued_for_deletion()


## Only a map with its dark still on has a light to take.
func _can_eclipse() -> bool:
	var rule := DarknessRule.find(get_tree())
	return eclipse_left <= 0.0 and rule != null and not rule.is_lit()
#endregion


#region Moves
func perform(m: DemonBossMove, target: Node3D) -> void:
	match m.id:
		&"shadow_sink": _sink_away(m)
		&"split": _split(m, target)
		&"void_breath": follow_breath(m, target)
		&"sky_breath": sky_breath(m)
		&"night_veil": strike(0.0, m, func() -> DemonArea: return ground_of(m, target), _spread_night.bind(m))
		&"shadow_hands": _hands(m, target)
		&"rend": _rend(m, target)
		&"swap": _swap(m)
		&"shadow_dash": _dash(m, target)
		&"eclipse": _eclipse(m)
		_: super(m, target)


## Melts into the ground, stays away, then breaks out near the commander where the stain has shown.
func _sink_away(m: DemonBossMove) -> void:
	var up_at := own().melt_time + m.duration
	var spot: Array[Vector3] = []
	beat(0.0, func() -> void:
		take_pose(&"dive", own().melt_time)
		_body.dive(own().melt_time)
		_voice.cue(&"dive")
		_lend_free(UmbraSmoke.pull_in(get_parent(), feet() + _facing() * 1.2 + Vector3.UP * 0.3, 5.0, own().melt_time * 1.5, 16, 1.7, look_of_fx()))
		var under := feet() + _facing() * 1.2
		_lend_free(UmbraScraps.melt(get_parent(), _body.spots(MELT_SCRAPS), under, own().melt_time * 1.3, 0.75))
		stain(under, own().stain_radius * 0.8, own().melt_time + ShadowStain.SPREAD_TIME).lie_along(_facing(), 2.1))
	beat(own().melt_time, func() -> void:
		var who := hero()
		spot.append(spots_round(who.global_position if who != null else feet(), own().rise_ring, 1)[0])
		var from := feet()
		_go_under()
		_stand_at(spot[0])
		stain(spot[0], own().stain_radius, m.duration + ShadowStain.SPREAD_TIME)
		var run := m.duration * 0.4
		stain(from, own().stain_radius * 0.6, run + ShadowStain.SPREAD_TIME).run_to(spot[0], run)
		_voice.cue(&"underground")
		# Spines of it break the ground on the way.
		for i in 5:
			var share := (i + 1.0) / 6.0
			beat(own().melt_time + run * share, func() -> void:
				_lend_free(UmbraSpikes.rise(get_parent(), DemonArea.circle(from.lerp(spot[0], share), 0.8), 0.75, 0.05, 0.05))
				_lend_free(UmbraSmoke.puff(get_parent(), from.lerp(spot[0], share), 4, 0.8, 1.2, look_of_fx(), Vector3.UP * 0.9, 0.8, 0.5))))
	beat(up_at - CRACK_TIME, func() -> void: _crack_ground(spot[0], m.size))
	beat(up_at, _come_up)
	strike(up_at - m.windup, m, func() -> DemonArea: return DemonArea.circle(spot[0], m.size))


## Light in cracks that run out from where it is about to come up, and scraps that are drawn there.
func _crack_ground(at: Vector3, reach: float) -> void:
	felt.rumble(&"crack")
	var turned := randf() * TAU
	for i in 5:
		var way := Vector3.FORWARD.rotated(Vector3.UP, turned + TAU * i / 5.0 + randf_range(-0.3, 0.3))
		var tear := UmbraTear.lay(get_parent(), at + way * 0.4, way, reach * randf_range(0.6, 0.95), 0.7, look_of_fx(), CRACK_TIME * 0.8)
		tear.ajar = 0.3
		_lend_free(tear)
		beat(move_time + CRACK_TIME, func() -> void:
			if is_instance_valid(tear):
				tear.burst(0.08, 0.12))
	_lend_free(UmbraScraps.pull_in(get_parent(), at, reach * 1.2, CRACK_TIME, 18))


## A stain opens on every spot and its splinters run to all of them; then the dragon stands on one and a copy on each of the
## others.
func _split(m: DemonBossMove, target: Node3D) -> void:
	var number := m.count + mini(notches, own().most_notches)
	var spots := spots_apart(aim_point(target), own().double_ring, number + 1)
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		_body.shatter(m.windup)
		_voice.cue(&"dissolve")
		stain(feet(), own().stain_radius, m.windup)
		for spot in spots:
			_lend_free(UmbraScraps.melt(get_parent(), _body.spots(MELT_SCRAPS / spots.size() + 2), spot, m.windup * 1.2, 0.7))
			stain(spot, own().stain_radius, m.windup + ShadowStain.SPREAD_TIME))
	beat(m.windup, func() -> void:
		show_blow()
		_drop_night()
		var own_spot := mini(int(_ai_roll() * spots.size()), spots.size() - 1)
		var side := 1.0
		# In turn, the true one somewhere among them: it must not be told by coming first.
		for i in spots.size():
			if i == own_spot:
				in_turn(_step_out.bind(spots[i]))
				continue
			in_turn(_add_copy.bind(spots[i], side))
			side = -side)
	hold(m.windup + m.recover)


## Where the true one stands after a split.
func _step_out(spot: Vector3) -> void:
	_stand_at(spot)
	_body.gather(0.35)
	_body.let_go()
	_voice.cue(&"emerge")
	_show_risen(feet(), look_of_fx())


## side turns it a little off the commander, so no two of them look the same way.
func _add_copy(spot: Vector3, side: float = 0.0) -> void:
	var copy := (load(DOUBLE_PATH) as PackedScene).instantiate() as ShadowDouble
	copy.layer = self
	copy.life = own().double_life
	copy.wait = 0.6 + _ai_roll() * 1.2
	copy.settle = own().double_settle
	lend(copy, spot)
	var who := hero()
	copy.rotation.y = atan2(who.global_position.x - spot.x, who.global_position.z - spot.z) if who != null else rotation.y
	copy.rotation.y += deg_to_rad(24.0) * side
	copy.appear(0.5)
	_show_risen(spot, copy.look_of_fx())
	_voice.breathe_from(copy)


## A low column of shadow where one of them comes to stand.
func _show_risen(at: Vector3, look: DemonFxLook) -> void:
	var parent := get_parent()
	UmbraSmoke.puff(parent, at + Vector3.UP * 0.3, 9, 1.8, 2.0, look, Vector3.UP * 4.0, 0.9, 1.4)
	UmbraWave.roll(parent, at, 3.0, look, 0.35, 0.35)
	var spots: Array[Vector3] = []
	for i in 9:
		spots.append(at + Vector3(randf_range(-1.4, 1.4), randf_range(0.2, 1.8), randf_range(-1.4, 1.4)))
	_lend_free(UmbraScraps.hover(parent, spots, 2.2, 0.55, 0.45))


func _spread_night(_area: DemonArea, _bled: bool, m: DemonBossMove) -> void:
	_drop_night()
	_night = NIGHT.instantiate() as NightVeil
	_night.follows = self
	_night.slow = own().night_slow
	_night.linger = own().night_linger
	_night.held.connect(func(_who: Node3D) -> void: _cling_on(own().night_linger))
	lend(_night, feet())
	_night.spread(m.size, m.duration)
	_night_scraps = UmbraScraps.orbit(get_parent(), self, m.size * 0.82, 0.9, m.duration, 20, 0.34, 0.7)


func _drop_night() -> void:
	if _is_night():
		_night.queue_free()
	_night = null
	if is_instance_valid(_night_scraps):
		_night_scraps.stop()


## The first hand under the commander, the others round it. The one that catches the commander holds on.
func _hands(m: DemonBossMove, target: Node3D) -> void:
	var middle := aim_point(target)
	var turned := _ai_roll() * TAU
	var blow: Array[DemonStrike] = []
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		_body.light_up("Claws", 1.0)
		_voice.cue(&"charge")
		charge_on("ArmL", m.windup, 1.0)
		charge_on("ArmR", m.windup, 1.0))
	for i in m.count:
		var out := Vector3.ZERO if i == 0 else Vector3.FORWARD.rotated(Vector3.UP, turned + TAU * i / (m.count - 1)) * own().hand_ring
		var area := DemonArea.circle(floor_spot(middle + out), m.size)
		beat(m.gap * i, func() -> void:
			mark(area, m.windup)
			# Small: the red round it has to stay in sight.
			stain(area.origin, area.reach * 0.42, m.windup + ShadowStain.SPREAD_TIME).lie_along(out if out != Vector3.ZERO else _facing(), 1.35))
		beat(m.gap * i + m.windup, func() -> void:
			_marks.erase(area)
			if blow.is_empty():
				blow.append(strike_of(m.power))
				show_blow()
				_sound_blow()
				UmbraWave.roll(get_parent(), feet() + _facing() * 2.6, 3.2, look_of_fx(), 0.5, 0.35)
				feel(&"plant")
			feel(&"hand")
			_voice.cue(&"hand", 1.0 + 0.05 * i)
			UmbraWave.roll(get_parent(), area.origin, area.reach, look_of_fx(), 0.3, 0.3)
			_lend_free(UmbraSmoke.puff(get_parent(), area.origin, 3, 0.7, 0.85, look_of_fx(), Vector3.UP * 0.7, 0.6, 1.4))
			var hand := HAND.instantiate() as ShadowHand
			hand.look = look_of_fx()
			lend(hand, area.origin)
			var inward := middle - area.origin
			hand.rotation.y = atan2(inward.x, inward.z) if inward.length_squared() > 0.1 else rotation.y + PI
			if hit_once(area, m, blow[0], 0.0):
				hand.grip(hero().get(&"status") as StatusComponent, own().grip_slow, own().grip_time)
				_voice.cue(&"grab")
				feel(&"grab", true)
				UmbraWave.roll(get_parent(), hero().global_position, 1.3, look_of_fx(), 0.3, 0.25)
				_cling_on(own().grip_time))
	hold(m.gap * (m.count - 1) + m.windup + m.recover)


## Space is torn along lines that cross where the commander stands; one after the other they burst from end to end.
func _rend(m: DemonBossMove, target: Node3D) -> void:
	var middle := aim_point(target)
	var first := _way_to(target)
	var blow: Array[DemonStrike] = [strike_of(m.power)]
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		_body.light_up("Claws", 1.0)
		_voice.cue(&"charge")
		charge_on("ArmR", m.windup, 1.3)
		_lend_free(UmbraScraps.orbit(get_parent(), _body.mark("ArmR"), 0.9, 0.9, m.windup, 9, 0.24, 5.0)))
	beat(m.windup, func() -> void:
		show_blow()
		_sound_blow()
		_voice.cue(&"slash")
		feel(&"slash")
		var ahead := feet() + _facing() * 1.5 + Vector3.UP * 1.3
		for i in 3:
			UmbraSlash.sweep(get_parent(), ahead + Vector3.UP * 0.5 * (i - 1), _facing(), 4.6 - 0.5 * absf(i - 1), 120.0, look_of_fx(), 1.1, 0.15, 24.0, 0.1, 0.26))
	for i in m.count:
		var way := first.rotated(Vector3.UP, PI * i / m.count)
		var back := open_run(middle, -way, m.size * 0.5)
		var line := DemonArea.line(middle - way * back, way, maxf(back + open_run(middle, way, m.size * 0.5), 1.0), m.width)
		var start := m.gap * i
		var is_last := i == m.count - 1
		var tear: Array[UmbraTear] = []
		beat(start, func() -> void:
			mark(line, m.windup)
			tear.append(UmbraTear.lay(get_parent(), line.origin, line.way, line.reach, line.width * TEAR_WIDTHS[i % TEAR_WIDTHS.size()], look_of_fx(), m.windup * 0.6))
			_lend_free(tear[0])
			_voice.cue(&"rift", 1.0 + 0.12 * i))
		beat(start + m.windup, func() -> void:
			if is_instance_valid(tear[0]):
				tear[0].burst(m.duration, 0.3)
			_voice.cue(&"rift_burst", 0.78 if is_last else 1.1 - 0.1 * i)
			feel(&"rift_last" if is_last else &"rift")
			_lend_free(UmbraScraps.hover(get_parent(), _along(line, 9), 1.5, 0.75, 0.5))
			_lend_free(UmbraSmoke.along(get_parent(), line.origin, line.way, line.reach, line.width * 0.6, 15, 1.5, look_of_fx(), m.duration, 0.85, Vector3.UP * 2.4, 0.7))
			UmbraTear.stand(get_parent(), middle, 4.6 if is_last else 3.6, 1.1, look_of_fx())
			UmbraWave.roll(get_parent(), middle, 4.4 if is_last else 3.0, look_of_fx(), 0.45, 0.35))
		run_strip(start + m.windup, m.duration, m, line, blow, _stand_cut, &"rift_last" if is_last else &"rift")
	hold(m.gap * (m.count - 1) + m.windup + m.duration + m.recover)


func _along(line: DemonArea, count: int) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for i in count:
		spots.append(line.point_at((i + randf()) / count, randf_range(-0.8, 0.8)))
	return spots


## A stain under both and a thread between them, then each stands where the other stood. Nothing bursts: it only went.
func _swap(m: DemonBossMove) -> void:
	var far := _far_copies()
	if far.is_empty():
		hold(m.recover)
		return
	# In an array: the copy may break before the beat comes.
	var picked: Array[ShadowDouble] = [far[mini(int(_ai_roll() * far.size()), far.size() - 1)]]
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		_body.shatter(m.windup, true)
		_voice.cue(&"dissolve")
		_lend_free(UmbraScraps.melt(get_parent(), _body.spots(16), feet(), m.windup, 0.6))
		_lend_free(UmbraScraps.pull(get_parent(), picked[0], Vector3.UP * 1.5, 3.0, m.windup, 12))
		stain(feet(), own().stain_radius, m.windup + ShadowStain.SPREAD_TIME)
		var under := stain(picked[0].global_position, own().stain_radius, m.windup + ShadowStain.SPREAD_TIME)
		under.follows = picked[0])
	beat(maxf(m.windup - TIE_TIME, 0.0), func() -> void:
		if not is_instance_valid(picked[0]) or picked[0].is_dead:
			return
		_voice.cue(&"tie")
		var there := picked[0].global_position
		_lend_free(UmbraThread.tie(get_parent(), feet() + Vector3.UP * 1.4, there + Vector3.UP * 1.4, look_of_fx(), TIE_TIME, 0.12, 0.6))
		for end: Vector3 in [feet(), there]:
			_ring(end, 1.1, 2.6, TIE_TIME))
	beat(m.windup, func() -> void:
		show_blow()
		_body.gather(0.22)
		_body.let_go()
		if not is_instance_valid(picked[0]) or picked[0].is_dead:
			return
		var other := picked[0]
		_drop_night()
		var here := feet()
		_stand_at(other.global_position)
		other.carry_to(here)
		_voice.cue(&"snap")
		feel(&"snap")
		UmbraWave.roll(get_parent(), here, 1.8, other.look_of_fx(), 0.25, 0.25)
		UmbraWave.roll(get_parent(), feet(), 2.8, look_of_fx(), 0.35, 0.3)
		UmbraScraps.scatter(get_parent(), _body.spots(10), 2.0, 0.2, 0.4, 0.45))
	hold(m.windup + m.recover)


## A ring of light that closes round a place from one radius to another.
func _ring(at: Vector3, radius: float, from_radius: float, seconds: float) -> ShadowStain:
	var ring := ECLIPSE_RING.instantiate() as ShadowStain
	lend(ring, at)
	ring.spread(radius, seconds + ShadowStain.SPREAD_TIME)
	ring.close_from(from_radius, seconds)
	return ring


## Right through the commander, leaving a trail that slows.
func _dash(m: DemonBossMove, target: Node3D) -> void:
	face(aim_point(target))
	var line := DemonArea.line(feet(), _facing(), maxf(clear_way(_facing(), m.size), 1.0), m.width)
	var blow: Array[DemonStrike] = [strike_of(m.power)]
	beat(0.0, func() -> void:
		mark(line, m.windup)
		take_pose(m.pose, m.windup)
		_voice.cue(&"charge")
		charge_on("Mouth", m.windup, 1.1)
		_lend_free(UmbraScraps.pull(get_parent(), _body.mark("Body"), Vector3.ZERO, 4.0, m.windup, 14))
		# The shade of its head slips ahead inside the red strip and says which way it will come.
		var size := line.width * SHADE_SIZE
		var last := maxf(line.reach - UmbraShapes.SHADE[0].y * size, 0.5)
		_lend_free(UmbraShade.slip(get_parent(), line.origin, line.origin + line.way * last, m.windup, size)))
	beat(m.windup, func() -> void:
		_pass_bodies()
		show_blow()
		_sound_blow()
		_voice.cue(&"dash")
		feel(&"launch")
		UmbraRush.run(get_parent(), line.origin, line.way, line.reach, line.width, look_of_fx(), m.duration, 0.55)
		UmbraScraps.scatter(get_parent(), _along(line, 16), 2.0, 1.2, 0.5, 0.55, m.duration, -line.way * 4.0)
		UmbraSmoke.along(get_parent(), line.origin + Vector3.UP * 0.9, line.way, line.reach, line.width * 0.8, 22, 2.1, look_of_fx(), m.duration, 1.0, -line.way * 1.8 + Vector3.UP * 0.6, 0.4))
	slide(m.windup, m.duration, func() -> Vector3: return floor_spot(line.origin + line.way * line.reach))
	run_strip(m.windup, m.duration, m, line, blow, Callable(), &"dash_hit")
	beat(m.windup + m.duration, func() -> void:
		_stand_firm()
		_voice.cue(&"footstep", 0.7)
		feel(&"touch_down")
		UmbraWave.roll(get_parent(), feet() + _facing() * 1.5, 2.8, look_of_fx(), 0.35, 0.3)
		lay_pool(line, m)
		_trail = line
		_trail_left = m.pool_seconds)
	hold(m.windup + m.duration + m.recover)


## A ring is put together round the commander as wide as the light that will be left, then the light draws in to it.
func _eclipse(m: DemonBossMove) -> void:
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		_body.light_up("Ridge", 1.0)
		_body.light_up("Veins", 0.9)
		_voice.cue(&"charge", 0.75)
		charge_on("Mouth", m.windup, 1.5)
		var who := hero()
		if who == null or not _can_eclipse():
			return
		felt.rumble(&"closing")
		_ring(who.global_position, own().eclipse_light, own().eclipse_light * 1.9, m.windup).follows = who
		_lend_free(UmbraScraps.pull(get_parent(), who, Vector3.UP * 0.2, own().eclipse_light * 2.2, m.windup, 20, 0.36)))
	beat(m.windup, func() -> void:
		show_blow()
		_sound_blow()
		_voice.cue(&"roar_eclipse")
		var who := hero()
		if who == null or not _can_eclipse():
			return
		eclipse_left = m.duration
		felt.calm()
		feel(&"eclipse")
		EventBus.sfx_requested.emit(&"shadow_eclipse", who.global_position, -1)
		_voice.eclipse(true)
		AbyssFlash.light(get_parent(), who.global_position + Vector3.UP * 2.5, look_of_fx(), own().eclipse_light * 2.0, 2.4, 0.3)
		var halo := _halo_scene.instantiate() as EclipseHalo
		lend(halo, who.global_position)
		halo.ring(who, self, own().eclipse_light)
		var past := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		_lend_free(UmbraScraps.drift(get_parent(), who, own().eclipse_light + 1.0, 11.0, past, m.duration, 26)))
	hold(m.windup + m.recover)
#endregion


#region What the moves show
func show_windup(m: DemonBossMove, area: DemonArea) -> void:
	match m.id:
		&"shadow_bite":
			_gather_in_mouth(m.windup, 1.2)
		&"void_breath", &"sky_breath":
			_gather_in_mouth(m.windup if m.id == &"void_breath" else m.windup - own().rise_time, 2.0)
			_lend_free(UmbraScraps.pull(get_parent(), _body.mark("Mouth"), Vector3.ZERO, 3.4, m.windup, 22))
			# Some of it runs out between its jaws already.
			_leak = UmbraSmoke.stream(get_parent(), [_body.mark("Mouth"), _body.mark("Head")], 9, 0.8, look_of_fx(), Vector3.DOWN * 2.2, 0.8, 0.25)
		&"night_veil":
			_gather_in_mouth(m.windup, 1.4)
			_body.light_up("Veins", 0.8)
			stain(feet(), area.reach * 0.4, m.windup + ShadowStain.SPREAD_TIME).follows = self
		&"shadow_sink":
			_ring(area.origin, 0.7, area.reach * 1.25, m.windup)


## A ball of light in its jaws with scraps winding round it.
func _gather_in_mouth(seconds: float, size: float) -> void:
	_voice.cue(&"charge", 1.25 - size * 0.2)
	_body.light_up("Maw", 1.0)
	charge_on("Mouth", seconds, size)
	_lend_free(UmbraScraps.orbit(get_parent(), _body.mark("Mouth"), size * 0.6, size * 0.4, seconds, 8, 0.2, 5.0))


func show_hit(m: DemonBossMove, area: DemonArea) -> void:
	var parent := get_parent()
	match m.id:
		&"shadow_bite":
			_voice.cue(&"bite")
			UmbraSlash.sweep(parent, area.origin + Vector3.UP * 1.7, area.way, area.reach * 0.92, area.arc_deg * 1.05, look_of_fx(), 3.0, 0.3, 6.0, 0.09, 0.34)
			UmbraSmoke.puff(parent, area.origin + area.way * area.reach * 0.72 + Vector3.UP * 1.3, 8, 2.4, 1.5, look_of_fx(), area.way * 3.0, 0.7, 1.5, 0.6)
			var spots: Array[Vector3] = []
			for i in 12:
				spots.append(area.point_at(randf_range(0.6, 0.95), lerpf(-1.0, 1.0, i / 11.0)) + Vector3.UP * 1.6)
			UmbraScraps.scatter(parent, spots, 2.4, 0.4, 0.4, 0.5, 0.12, area.way * 2.0)
		&"night_veil":
			_voice.cue(&"roar_short", 0.9)
			UmbraWave.roll(parent, area.origin, area.reach, look_of_fx(), 0.8, 0.55)
		&"shadow_sink":
			_voice.cue(&"roar_short")
			var spots: Array[Vector3] = []
			for i in 16:
				spots.append(area.point_at(randf() * 0.5, randf_range(-1.0, 1.0)) + Vector3.UP * 0.3)
			UmbraScraps.scatter(parent, spots, 7.0, 7.0, 0.7, 0.75)
			UmbraSmoke.puff(parent, area.origin, 14, 1.6, 2.4, look_of_fx(), Vector3.UP * 8.0, 1.1, 3.0, 0.5)
			UmbraWave.roll(parent, area.origin, area.reach * 1.7, look_of_fx(), 0.8, 0.45)
			AbyssFlash.light(parent, area.origin + Vector3.UP * 2.0, look_of_fx(), 9.0, 3.5, 0.3)


## The mist comes down along the strip in one thick sheet, over a wide thin one that rolls on slowly after it.
func show_stream(m: DemonBossMove, line: DemonArea) -> void:
	_stop_leak()
	_voice.pour(true)
	_stream_sign = DragonStreamSign.new()
	get_parent().add_child(_stream_sign)
	_stream_sign.lay(line)
	for i in 2:
		var mist := MIST.new()
		mist.pour_time = m.duration + 1.0
		if i == 1:
			mist.fade_time = 0.8
			mist.flow_speed = 6.0
		get_parent().add_child(mist)
		mist.pour(_body.mark("Mouth"), Vector3.ZERO, DemonArea.line(line.origin, line.way, line.reach, line.width * (1.0 if i == 0 else 1.2)), MIST_LOOK)
		if i == 1:
			ShaderParams.set_param(mist, &"vault", 0.35)
			ShaderParams.set_param(mist, &"density", 0.55)
		_mists.append(mist)
	_billows = UmbraSmoke.stream(get_parent(), [_body.mark("Mouth")], 26, 1.9, MIST_LOOK, _pour_way(line), 0.95, 0.25, 1.0, 0.5)


## How the smoke in the breath is thrown so that it comes down on the strip and runs to its end.
func _pour_way(line: DemonArea) -> Vector3:
	return line.way * line.reach * 2.3 + Vector3.DOWN * _body.mark("Mouth").global_position.y * 2.4


## The far end of the mist comes a little after the head.
func move_stream(line: DemonArea) -> void:
	_body.aim(aim_deg)
	_stream_sign.lay(line)
	_billows.aim(_pour_way(line))
	for mist in _mists:
		if is_instance_valid(mist):
			mist.aim(line, -deg_to_rad(aim_pace) * MIST_DRAG)


## Spikes along the strip as it is now, and shadow that crawls out from under one side of it.
func show_stream_beat(_m: DemonBossMove, line: DemonArea) -> void:
	UmbraSpikes.rise(get_parent(), line, 1.0, 0.3, 0.08, 0.28)
	_crawl_side = -_crawl_side
	var side := line.way.cross(Vector3.UP) * _crawl_side
	var spots: Array[Vector3] = []
	for i in 5:
		spots.append(line.origin + line.way * line.reach * randf_range(0.2, 1.0) + side * line.width * 0.45 + Vector3.UP * 0.12)
	UmbraScraps.scatter(get_parent(), spots, 0.8, 0.0, 0.4, 0.8, 0.3, side * 2.6)


func end_stream() -> void:
	_body.aim(0.0)
	_body.breathe_out()
	_voice.pour(false)
	if is_instance_valid(_stream_sign):
		_stream_sign.queue_free()
	for mist in _mists:
		if is_instance_valid(mist):
			mist.stop()
	_mists.clear()
	if is_instance_valid(_billows):
		_billows.stop()


func show_rise(_m: DemonBossMove) -> void:
	_body.light_up("Veins", 0.7)
	_voice.cue(&"wing_open", 0.8)
	beat(own().rise_time * LEAVES_AT, func() -> void:
		_voice.cue(&"wing_open", 0.65)
		UmbraWave.roll(get_parent(), feet(), 4.5, look_of_fx(), 0.6, 0.4)
		UmbraScraps.scatter(get_parent(), _round_feet(12, 1.6), 5.0, 0.6, 0.4, 0.6))


## Out of its mouth in one column, and from where that strikes the ground it rolls out to the edge of the circle.
func show_rain(_m: DemonBossMove, area: DemonArea) -> void:
	_stop_leak()
	_voice.pour(true)
	_fall = UmbraFall.pour(get_parent(), _body.mark("Mouth"), area, MIST_LOOK)
	_lend_free(_fall)


func show_rain_beat(_m: DemonBossMove, area: DemonArea) -> void:
	UmbraWave.roll(get_parent(), area.origin, area.reach, look_of_fx(), 0.7, 0.45)
	UmbraSpikes.rise(get_parent(), area, 1.2, 0.35, 0.1, 0.22)


func end_rain() -> void:
	if not is_instance_valid(_fall):
		return
	_fall.stop()
	_fall = null
	_voice.pour(false)


func show_landing(area: DemonArea) -> void:
	_voice.cue(&"emerge", 0.8)
	_voice.cue(&"grab", 0.7)
	UmbraWave.roll(get_parent(), area.origin, area.reach * 1.5, look_of_fx(), 0.9, 0.4)
	UmbraSmoke.puff(get_parent(), area.origin, 14, 3.0, 2.3, look_of_fx(), Vector3.UP * 2.6, 1.1, 4.5, 0.3)
	UmbraScraps.scatter(get_parent(), _round_feet(14, 2.0), 7.0, 4.0, 0.6, 0.7)


func _round_feet(count: int, radius: float) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for i in count:
		spots.append(feet() + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / count) * radius + Vector3.UP * 0.2)
	return spots


func _stop_leak() -> void:
	if is_instance_valid(_leak):
		_leak.stop()
	_leak = null


## Spikes of shadow, the first where the blow comes from, over the shared impact. On a pedestal those of every demon.
func burst(area: DemonArea) -> void:
	if Footing.is_raised(area.origin):
		super(area)
		return
	_raise_spikes(area, 1.0)


func _raise_spikes(area: DemonArea, share: float) -> void:
	var strength := move.strength if move != null else 1.0
	if share > 0.0:
		DemonImpact.play(get_parent(), area, look_of_fx(), strength * 0.5)
		UmbraSpikes.rise(get_parent(), area, 1.1 + 0.6 * strength, 0.24, 0.16 + 0.1 * strength, share)


## A gash that stands over a point a rift bursts at, turned to the camera.
func _stand_cut(piece: DemonArea) -> void:
	UmbraTear.stand(get_parent(), piece.origin + piece.way * piece.reach * 0.5, randf_range(1.8, 2.8), 0.6, look_of_fx(), 0.1)


## The skills are locked: shadow clings to the commander for as long.
func lock_skills(seconds: float) -> void:
	super(seconds)
	var who := hero()
	if who == null:
		return
	_voice.cue(&"bind")
	var shroud := ShadowShroud.new()
	shroud.lock = get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	get_parent().add_child(shroud)
	shroud.wrap(who, seconds, 0.75, 1.9, look_of_fx())


## Threads of shadow round the feet of the commander for as long as something of this dragon slows it.
func _cling_on(seconds: float) -> void:
	var who := hero()
	if who == null:
		return
	if is_instance_valid(_cling) and not _cling.is_queued_for_deletion():
		_cling.keep(seconds)
		return
	_cling = ShadowShroud.new()
	lend(_cling, feet())
	_cling.wrap(who, seconds, 0.7, 0.5, look_of_fx())


## The bite slows: the commander is caught in a ring of shadow for a moment.
func _afflict(who: Node3D, m: DemonBossMove) -> void:
	super(who, m)
	if m.id != &"shadow_bite":
		return
	UmbraWave.roll(get_parent(), who.global_position, 1.5, look_of_fx(), 0.4, 0.3)
	_cling_on(1.2)
#endregion


#region Helpers for the moves
func _way_to(target: Node3D) -> Vector3:
	var way := (target.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	return way.normalized() if way.length_squared() > 0.01 else _facing()


## Hits the parts of a strip one after the other over some seconds. blow holds the one strike, so nobody is hit twice.
## after(piece) runs with each part. cue is how the one that hits is felt.
func run_strip(start: float, seconds: float, m: DemonBossMove, line: DemonArea, blow: Array[DemonStrike], after := Callable(),
		cue: StringName = &"") -> void:
	var part := line.reach / STRIP_PARTS
	beat(start, func() -> void: _marks.erase(line))
	for i in STRIP_PARTS:
		var piece := DemonArea.line(line.origin + line.way * part * i, line.way, part, line.width)
		beat(start + seconds * (i + 0.5) / STRIP_PARTS, func() -> void:
			if hit_once(piece, m, blow[0]) and cue != &"":
				feel(cue, true, Vector3.INF, STRIP_HIT_SHARE)
			if after.is_valid():
				after.call(piece))


## One part of a blow that lasts: hits whoever it has not hit yet. True when the commander bled.
## thorns is the share of its spikes that come up, 0 for none.
func hit_once(area: DemonArea, m: DemonBossMove, blow: DemonStrike, thorns: float = 1.0) -> bool:
	var who := hero()
	var before := _hero_hp(who)
	blow.spared.append_array(blow.land_in(get_tree(), area))
	_raise_spikes(area, thorns)
	var bled := who != null and _hero_hp(who) < before
	if bled:
		_afflict(who, m)
	return bled


## It has sounds of its own for every blow, and each is felt in its own way (shadow_dragon_feel.tres).
func _sound_blow() -> void:
	pass


func land(area: DemonArea, m: DemonBossMove, power: float = 1.0) -> bool:
	felt.calm()
	return super(area, m, power)


## Places on open ground round a point and in sight of it, apart from each other while there is room.
func spots_round(middle: Vector3, radius: float, number: int) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var turned := _ai_roll() * TAU
	for i in 24:
		if spots.size() == number:
			return spots
		# Steps of 5/12 of a turn: one after the other they lie on far sides of the circle.
		var way := Vector3.FORWARD.rotated(Vector3.UP, turned + TAU * 5.0 * i / 12.0)
		var wide := radius if i < 12 else radius * 0.65
		var at := middle * Vector3(1.0, 0.0, 1.0) + way * wide
		var spot := floor_spot(at)
		if _flat_length(spot - at) > 0.6 or open_run(middle, way, wide) < wide:
			continue
		if spots.all(func(other: Vector3) -> bool: return _flat_length(other - spot) >= SPOT_ROOM):
			spots.append(spot)
	while spots.size() < number:
		spots.append(floor_spot(middle + Vector3.FORWARD.rotated(Vector3.UP, turned + TAU * spots.size() / number) * radius))
	return spots


## Places as far from each other as the ground allows, up to double_room, at about a radius from a point and in sight of it.
func spots_apart(middle: Vector3, radius: float, number: int) -> Array[Vector3]:
	var open: Array[Vector3] = []
	var turned := _ai_roll() * TAU
	for wide: float in [1.0, 1.35, 0.75, 1.7]:
		for i in 12:
			var way := Vector3.FORWARD.rotated(Vector3.UP, turned + TAU * i / 12.0)
			var at := middle * Vector3(1.0, 0.0, 1.0) + way * radius * wide
			var spot := floor_spot(at)
			if _flat_length(spot - at) <= 0.6 and open_run(middle, way, radius * wide) >= radius * wide:
				open.append(spot)
	var best: Array[Vector3] = []
	var most := 0.0
	for first in open:
		var spots: Array[Vector3] = [first]
		var least := INF
		while spots.size() < number and spots.size() < open.size():
			var next := first
			var gap := -1.0
			for spot in open:
				var near := own().double_room
				for other in spots:
					near = minf(near, _flat_length(other - spot))
				if near > gap:
					gap = near
					next = spot
			spots.append(next)
			least = minf(least, gap)
		if spots.size() == number and least > most:
			most = least
			best = spots
	return best if most >= SPOT_ROOM else spots_round(middle, radius, number)


func stain(at: Vector3, radius: float, seconds: float) -> ShadowStain:
	var patch := STAIN.instantiate() as ShadowStain
	lend(patch, at)
	patch.spread(radius, seconds)
	return patch


## Puts something down that goes when the running move is cut short.
func lend(thing: Node3D, at: Vector3) -> void:
	place(thing, at)
	_lent.append(thing)


## The same for something that has put itself in the world.
func _lend_free(thing: Node) -> void:
	if thing == null:
		return
	_things.append(thing)
	_lent.append(thing)


## The trail goes when the dragon does, or with a move that is cut short.
func lay_pool(area: DemonArea, m: DemonBossMove, seconds: float = -1.0) -> DemonPool:
	var pool := super(area, m, seconds)
	_things.append(pool)
	_lent.append(pool)
	return pool


static func _remove(thing: Variant) -> void:
	if not is_instance_valid(thing):
		return
	if thing is Enemy:
		(thing as Enemy).cull(&"MOVE_OVER")
	else:
		(thing as Node).queue_free()


func _stand_at(spot: Vector3) -> void:
	global_position = Vector3(spot.x, global_position.y, spot.z)
	var who := hero()
	if who != null:
		face(who.global_position)
	_body.stand_here()
#endregion


#region Under the ground
func _go_under() -> void:
	sunk = true
	visible = false
	_drop_night()
	_pass_bodies()
	_set_hurt_shapes(false)


func _come_up() -> void:
	_stand_firm()
	if not sunk:
		return
	sunk = false
	visible = true
	_body.emerge(EMERGE_TIME)
	_voice.cue(&"emerge")
	_set_hurt_shapes(true)


func _set_hurt_shapes(on: bool) -> void:
	for shape in _hurt_shapes:
		shape.set_deferred(&"disabled", not on)


## No body stands in the commander's way until _stand_firm().
func _pass_bodies() -> void:
	if _ground_layers != null:
		return
	_ground_layers = Vector2i(collision_layer, collision_mask)
	collision_layer = 0
	collision_mask = 1


func _stand_firm() -> void:
	if _ground_layers == null:
		return
	collision_layer = _ground_layers.x
	collision_mask = _ground_layers.y
	_ground_layers = null


func can_be_targeted() -> bool:
	return not sunk and super()


func is_hidden_from_towers() -> bool:
	return sunk or super()


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	return 0 if sunk else super(damage_input, p_damage_type)


func lose_current_hp_share(share: float) -> int:
	return 0 if sunk else super(share)
#endregion


#region Endings
## Its armour is gone, or it is at its last: the fight turns.
func _on_stage(new_stage: int) -> void:
	super(new_stage)
	feel(&"stage")
	_voice.cue(&"roar_short", 0.85)
	UmbraWave.roll(get_parent(), feet(), 6.0, look_of_fx(), 0.7, 0.5)


## It rears and falls, light breaks out of its skin, and it comes apart from the tail to the head into the shadow it was made of,
## which closes over the place.
func _play_death_anim() -> void:
	if _body == null or not is_inside_tree():
		super()
		return
	visible = true
	lift = 0.0
	_voice.cue(&"death_cry")
	feel(&"killed", true)
	_body.fall(FALL_TIME)
	for part: String in ["Ridge", "Veins", "Maw"]:
		_body.light_up(part, 1.0)
	var end := create_tween()
	end.tween_method(_body.crack, 0.0, 1.0, FALL_TIME)
	# Shadow bursts out of it, wound after wound.
	var wounds: Array[String] = ["Back", "WingL", "Neck", "Tail", "WingR"]
	for i in wounds.size():
		get_tree().create_timer(FALL_TIME * (0.08 + 0.15 * i), false).timeout.connect(_break_open.bind(wounds[i]))
	get_tree().create_timer(FALL_TIME * 0.78, false).timeout.connect(_hit_the_ground)
	end.tween_interval(0.35)
	end.tween_callback(_begin_to_go)
	end.tween_method(_go, 0.0, 1.0, GO_TIME)
	end.tween_callback(_close_over)
	# As long as the last shake of it takes.
	end.tween_interval(1.3)
	end.tween_callback(queue_free)


func _break_open(at: String) -> void:
	if not is_inside_tree():
		return
	var spot := _body.mark(at).global_position
	AbyssFlash.light(get_parent(), spot, look_of_fx(), 7.0, 3.0, 0.22)
	UmbraSmoke.puff(get_parent(), spot, 8, 0.6, 1.8, look_of_fx(), Vector3.UP * 3.0, 1.1, 2.6, 0.9)
	var spots: Array[Vector3] = []
	for i in 7:
		spots.append(spot + Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.6), randf_range(-0.6, 0.6)))
	UmbraScraps.scatter(get_parent(), spots, 5.0, 4.0, 0.5, 0.8)


func _hit_the_ground() -> void:
	if not is_inside_tree():
		return
	_voice.cue(&"death_fall")
	feel(&"death_fall")
	var middle := feet() + _facing() * 1.5
	UmbraWave.roll(get_parent(), middle, 7.0, look_of_fx(), 0.8, 0.5)
	UmbraSmoke.puff(get_parent(), middle, 14, 3.4, 2.4, look_of_fx(), Vector3.UP * 1.6, 1.3, 3.6)


## The ground under it opens for it.
func _begin_to_go() -> void:
	_voice.cue(&"death_unmake")
	felt.rumble(&"unmaking")
	_grave = STAIN.instantiate() as ShadowStain
	get_parent().add_child(_grave)
	_grave.global_position = _heart()
	_grave.spread(4.2, GO_TIME + 0.2 + ShadowStain.SPREAD_TIME)
	_grave.lie_along(_facing(), 1.7)
	ShaderParams.set_param(_grave, &"rim_width", 0.11)
	_wisps = 0.0


func _heart() -> Vector3:
	return feet() + _facing() * 1.0


## share of it that is gone. What comes off it at that place runs into the ground under its heart.
func _go(share: float) -> void:
	_body.unmake(share)
	if share - _wisps < 0.055:
		return
	_wisps = share
	var at := _body.unmade_at(share)
	var spots: Array[Vector3] = []
	for i in 5:
		spots.append(at + Vector3(randf_range(-0.9, 0.9), randf_range(-0.3, 1.2), randf_range(-0.9, 0.9)))
	UmbraScraps.melt(get_parent(), spots, _heart(), 0.8, 0.7)
	UmbraSmoke.puff(get_parent(), at, 4, 0.8, 1.7, look_of_fx(), Vector3.UP * 1.7, 0.95, 0.9, 0.6)


## All of it runs together into one point, and that goes out.
func _close_over() -> void:
	_body.visible = false
	_voice.cue(&"death_end")
	felt.calm()
	var heart := _heart()
	UmbraSmoke.pull_in(get_parent(), heart + Vector3.UP * 0.8, 6.0, 0.4, 20, 2.0, look_of_fx(), 0.7)
	UmbraScraps.pull_in(get_parent(), heart, 6.5, 0.4, 20, 0.5)
	get_tree().create_timer(0.38, false).timeout.connect(_go_out.bind(get_parent(), heart, look_of_fx()))
	get_tree().create_timer(0.38, false).timeout.connect(feel.bind(&"death_end"))


static func _go_out(parent: Node, heart: Vector3, look: DemonFxLook) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	AbyssFlash.light(parent, heart + Vector3.UP * 1.5, look, 13.0, 5.0, 0.4)
	UmbraTear.stand(parent, heart, 5.5, 1.3, look, 0.12)
	UmbraWave.roll(parent, heart, 9.0, look, 0.9, 0.6)
	UmbraSmoke.puff(parent, heart, 12, 1.2, 2.2, look, Vector3.UP * 6.0, 1.3, 2.0, 0.8)


## The copies are of it: they go in smoke as it falls.
func _on_died() -> void:
	if not is_dead:
		for copy in copies():
			copy.puff_away()
	super()


func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead:
		return
	_tick_trail(delta * TimeManager.arena_scale_for(self))
	if eclipse_left <= 0.0:
		return
	eclipse_left -= delta * TimeManager.arena_scale_for(self)
	if eclipse_left <= 0.0:
		_voice.eclipse(false)
	var rule := DarknessRule.find(get_tree())
	if rule != null:
		rule.dim_commander(own().eclipse_light, ECLIPSE_TICK)


## Shadow takes hold of the feet of whoever walks into the trail of its dash.
func _tick_trail(delta: float) -> void:
	if _trail_left <= 0.0:
		return
	_trail_left -= delta
	var who := hero()
	if who != null and _trail.touches(who.global_position, 0.4):
		_cling_on(CLING_TIME)


func take_pose(pose_name: StringName, windup: float) -> void:
	super(pose_name, windup)
	# A breath goes on for as long as its move says.
	var goes_on := move.duration if move != null and pose_name in [&"breath", RAIN_POSE] else 0.0
	_body.act(pose_name, windup, SUSTAINS.get(pose_name, goes_on))


func show_blow() -> void:
	super()
	_body.strike()


func _forget_move() -> void:
	super()
	_stop_leak()
	_body.lights_out()


func _after_move(done: DemonBossMove) -> void:
	_lent.clear()
	if done.id == &"split" or done.id == &"swap":
		_rest = own().quick_rest


func _on_cut(cut: DemonBossMove) -> void:
	_come_up()
	_body.stand_whole()
	_voice.hush()
	felt.hush()
	_trail_left = 0.0
	if cut.id == &"eclipse":
		eclipse_left = 0.0
		_voice.eclipse(false)
	for thing: Variant in _lent:
		_remove(thing)
	_lent.clear()
#endregion
