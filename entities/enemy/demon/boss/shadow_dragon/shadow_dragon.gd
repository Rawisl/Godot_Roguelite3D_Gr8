class_name ShadowDragon
extends DemonBoss
## The Shadow Dragon: it slips through the ground, splits into false copies and takes the light away. The player has
## to find the true one: it keeps its red eyes, in the dark too.
## From the second stage it splits and changes places with a copy; in the last one it eclipses the commander's light.
## Each notch adds a copy. What a move puts down goes through lend() and is gone when the move is cut short.

## Loaded at run time: its model's script knows this one.
const DOUBLE_PATH := "res://entities/enemy/demon/boss/shadow_dragon/shadow_double.tscn"
const STAIN := preload("res://entities/enemy/demon/boss/shadow_dragon/shadow_stain.tscn")
const NIGHT := preload("res://entities/enemy/demon/boss/shadow_dragon/night_veil.tscn")
const ECLIPSE_RING := preload("res://entities/enemy/demon/boss/shadow_dragon/eclipse_ring.tscn")
const HAND := preload("res://entities/enemy/demon/boss/shadow_dragon/shadow_hand.tscn")
const RIFT := preload("res://entities/enemy/demon/boss/shadow_dragon/shadow_rift.tscn")
const MIST := preload("res://art/vfx/demon_mist.gd")
const SHARDS := preload("res://art/vfx/dragon_shards.gd")
const SHROUD := preload("res://entities/enemy/demon/boss/shadow_dragon/shadow_shroud.gd")
const SHARD_LOOK := preload("res://art/materials/shadow_dragon_rim.tres")
## What a copy shows, dimmer than its own.
const DOUBLE_LOOK := preload("res://entities/enemy/demon/boss/shadow_dragon/shadow_double_look.tres")
const DOUBLE_SPIKES := preload("res://art/materials/shadow_dragon_double_spine.tres")
## Where energy gathers on the jaw and on a front foot, in the part's own space.
const MOUTH := Vector3(0.0, 0.2, 1.4)
const PAW := Vector3(0.0, -2.5, 1.0)
## Its body from the end of the tail to the head, and the scraps that come off each part as it melts.
const SPINE: Array[String] = ["Coil3", "Coil2", "Coil1", "Tail", "Body", "Neck", "Head"]
const SCRAPS := 4
## Parts a blow that runs along a strip is hit in.
const STRIP_PARTS := 5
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

## What the running move has put down.
var _lent: Array[Node] = []
var _night: NightVeil
## The breath that still pours.
var _mist: MIST
## Its collision layer and mask while it passes through bodies, null when it stands.
var _ground_layers: Variant = null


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


func _far_copies() -> Array[ShadowDouble]:
	return copies().filter(func(copy: ShadowDouble) -> bool: return _flat_distance_to(copy) >= own().swap_least)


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
		&"void_breath": strike(0.0, m, func() -> DemonArea: return _breath_strip(m, target))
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
		take_pose(&"melt", own().melt_time)
		_crumble(own().melt_time)
		lift = -own().melt_depth
		stain(feet(), own().stain_radius, own().melt_time + ShadowStain.SPREAD_TIME))
	beat(own().melt_time, func() -> void:
		var who := hero()
		spot.append(spots_round(who.global_position if who != null else feet(), own().rise_ring, 1)[0])
		var from := feet()
		_go_under()
		_stand_at(spot[0])
		stain(spot[0], own().stain_radius, m.duration + ShadowStain.SPREAD_TIME)
		var run := m.duration * 0.4
		stain(from, own().stain_radius * 0.6, run + ShadowStain.SPREAD_TIME).run_to(spot[0], run))
	beat(up_at, _come_up)
	strike(up_at - m.windup, m, func() -> DemonArea: return DemonArea.circle(spot[0], m.size))


## A stain opens on every spot; then the dragon stands on one of them and a copy on each of the others.
func _split(m: DemonBossMove, target: Node3D) -> void:
	var number := m.count + mini(notches, own().most_notches)
	var spots := spots_round(aim_point(target), own().double_ring, number + 1)
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		_crumble(m.windup)
		stain(feet(), own().stain_radius, m.windup)
		for spot in spots:
			stain(spot, own().stain_radius, m.windup + ShadowStain.SPREAD_TIME))
	beat(m.windup, func() -> void:
		show_blow()
		_drop_night()
		_puff(feet())
		_stand_at(spots.pop_at(mini(int(_ai_roll() * spots.size()), spots.size() - 1)))
		_puff(feet())
		for spot in spots:
			_add_copy(spot))
	hold(m.windup + m.recover)


func _add_copy(spot: Vector3) -> void:
	var copy := (load(DOUBLE_PATH) as PackedScene).instantiate() as ShadowDouble
	copy.layer = self
	copy.life = own().double_life
	copy.wait = 0.6 + _ai_roll() * 1.2
	lend(copy, spot)
	var who := hero()
	copy.rotation.y = atan2(who.global_position.x - spot.x, who.global_position.z - spot.z) if who != null else rotation.y
	_puff_dim(spot)


func _breath_strip(m: DemonBossMove, target: Node3D) -> DemonArea:
	var area := ground_of(m, target)
	if _is_hero(target):
		area.reach = maxf(clear_way(area.way, m.size), 1.5)
	return area


func _spread_night(_area: DemonArea, _bled: bool, m: DemonBossMove) -> void:
	_drop_night()
	_night = NIGHT.instantiate() as NightVeil
	_night.follows = self
	_night.slow = own().night_slow
	_night.linger = own().night_linger
	lend(_night, feet())
	_night.spread(m.size, m.duration)


func _drop_night() -> void:
	if _is_night():
		_night.queue_free()
	_night = null


## The first hand under the commander, the others round it. The one that catches the commander holds on.
func _hands(m: DemonBossMove, target: Node3D) -> void:
	var middle := aim_point(target)
	var turned := _ai_roll() * TAU
	var blow: Array[DemonStrike] = []
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		charge_on("ArmL", m.windup, 1.0, PAW)
		charge_on("ArmR", m.windup, 1.0, PAW))
	for i in m.count:
		var out := Vector3.ZERO if i == 0 else Vector3.FORWARD.rotated(Vector3.UP, turned + TAU * i / (m.count - 1)) * own().hand_ring
		var area := DemonArea.circle(floor_spot(middle + out), m.size)
		beat(m.gap * i, func() -> void:
			mark(area, m.windup)
			# Small: the red round it has to stay in sight.
			stain(area.origin, area.reach * 0.45, m.windup + ShadowStain.SPREAD_TIME))
		beat(m.gap * i + m.windup, func() -> void:
			_marks.erase(area)
			if blow.is_empty():
				blow.append(strike_of(m.power))
				show_blow()
				_sound_blow()
			var hand := HAND.instantiate() as ShadowHand
			hand.look = look_of_fx()
			lend(hand, area.origin)
			if hit_once(area, m, blow[0]):
				hand.grip(hero().get(&"status") as StatusComponent, own().grip_slow, own().grip_time)
				_bind_feet(own().grip_time))
	hold(m.gap * (m.count - 1) + m.windup + m.recover)


## Violet lines that cross where the commander stands; one after the other they burst from end to end.
func _rend(m: DemonBossMove, target: Node3D) -> void:
	var middle := aim_point(target)
	var first := _way_to(target)
	var blow: Array[DemonStrike] = [strike_of(m.power)]
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		charge_on("ArmR", m.windup, 1.3, PAW))
	beat(m.windup, func() -> void:
		show_blow()
		_sound_blow()
		DemonSweep.cut(get_parent(), feet() + _facing() * 3.0 + Vector3.UP * 0.4, _facing(), 3.5, 2.2, look_of_fx(), 0.12, 3))
	for i in m.count:
		var way := first.rotated(Vector3.UP, PI * i / m.count)
		var back := open_run(middle, -way, m.size * 0.5)
		var line := DemonArea.line(middle - way * back, way, maxf(back + open_run(middle, way, m.size * 0.5), 1.0), m.width)
		var start := m.gap * i
		var rift: Array[Node3D] = []
		beat(start, func() -> void:
			mark(line, m.windup)
			rift.append(_lay_rift(line)))
		beat(start + m.windup, func() -> void:
			DemonSweep.cut(get_parent(), line.origin + Vector3.UP * 0.12, line.way, line.reach, line.width, look_of_fx(), m.duration))
		run_strip(start + m.windup, m.duration, m, line, blow, _stand_cut)
		beat(start + m.windup + m.duration, func() -> void: _remove(rift[0]))
	hold(m.gap * (m.count - 1) + m.windup + m.duration + m.recover)


func _lay_rift(line: DemonArea) -> Node3D:
	var rift := RIFT.instantiate() as Node3D
	lend(rift, line.origin + line.way * line.reach * 0.5)
	rift.rotation.y = atan2(line.way.x, line.way.z)
	rift.scale = Vector3(1.0, 1.0, line.reach)
	return rift


## A stain under both, then each stands where the other stood.
func _swap(m: DemonBossMove) -> void:
	var far := _far_copies()
	if far.is_empty():
		hold(m.recover)
		return
	# In an array: the copy may break before the beat comes.
	var picked: Array[ShadowDouble] = [far[mini(int(_ai_roll() * far.size()), far.size() - 1)]]
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		_crumble(m.windup)
		stain(feet(), own().stain_radius, m.windup + ShadowStain.SPREAD_TIME)
		var under := stain(picked[0].global_position, own().stain_radius, m.windup + ShadowStain.SPREAD_TIME)
		under.follows = picked[0])
	beat(m.windup, func() -> void:
		show_blow()
		if not is_instance_valid(picked[0]) or picked[0].is_dead:
			return
		var other := picked[0]
		_drop_night()
		var here := feet()
		_stand_at(other.global_position)
		other.carry_to(here)
		_puff_dim(here)
		_puff(feet())
		DemonBeam.link(get_parent(), self, other, look_of_fx(), 0.35, 0.7))
	hold(m.windup + m.recover)


## Right through the commander, leaving a trail that slows.
func _dash(m: DemonBossMove, target: Node3D) -> void:
	face(aim_point(target))
	var line := DemonArea.line(feet(), _facing(), maxf(clear_way(_facing(), m.size), 1.0), m.width)
	var blow: Array[DemonStrike] = [strike_of(m.power)]
	beat(0.0, func() -> void:
		mark(line, m.windup)
		take_pose(m.pose, m.windup)
		charge_on("Head", m.windup, 1.2, MOUTH)
		# Its shadow slips ahead, narrower than the red strip.
		stain(line.origin, line.width * 0.32, m.windup).run_to(line.origin + line.way * line.reach, m.windup))
	beat(m.windup, func() -> void:
		_pass_bodies()
		show_blow()
		_sound_blow()
		DemonSweep.cut(get_parent(), line.origin + Vector3.UP * 1.3, line.way, line.reach, line.width, look_of_fx(), m.duration).linger(0.45))
	slide(m.windup, m.duration, func() -> Vector3: return floor_spot(line.origin + line.way * line.reach))
	run_strip(m.windup, m.duration, m, line, blow)
	beat(m.windup + m.duration, func() -> void:
		_stand_firm()
		lay_pool(line, m))
	hold(m.windup + m.duration + m.recover)


## A ring as wide as the light that will be left closes round the commander, then the light draws in to it.
func _eclipse(m: DemonBossMove) -> void:
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		charge_on("Jaw", m.windup, 1.4, MOUTH)
		var who := hero()
		if who == null or not _can_eclipse():
			return
		var ring := ECLIPSE_RING.instantiate() as ShadowStain
		ring.follows = who
		lend(ring, who.global_position)
		ring.spread(own().eclipse_light, m.windup + ShadowStain.SPREAD_TIME)
		ring.close_from(own().eclipse_light * 1.9, m.windup))
	beat(m.windup, func() -> void:
		show_blow()
		_sound_blow()
		if _can_eclipse():
			eclipse_left = m.duration)
	hold(m.windup + m.recover)
#endregion


#region What the moves show
func show_windup(m: DemonBossMove, area: DemonArea) -> void:
	match m.id:
		&"shadow_bite":
			charge_on("Jaw", m.windup, 1.1, MOUTH)
		&"void_breath":
			charge_on("Jaw", m.windup, 1.9, MOUTH)
		&"night_veil":
			charge_on("Jaw", m.windup, 1.4, MOUTH)
		&"shadow_sink":
			var ring := ECLIPSE_RING.instantiate() as ShadowStain
			lend(ring, area.origin)
			ring.spread(0.7, m.windup + ShadowStain.SPREAD_TIME)
			ring.close_from(area.reach * 1.25, m.windup)


func show_hit(m: DemonBossMove, area: DemonArea) -> void:
	match m.id:
		&"shadow_bite":
			DemonSweep.arc(get_parent(), area.origin + Vector3.UP * 1.4, area.way, area.reach, area.arc_deg * 0.7, look_of_fx(), 0.1, 1.8)
		&"void_breath":
			_mist = MIST.new()
			get_parent().add_child(_mist)
			_mist.pour(find_child("Jaw", true, false) as Node3D, MOUTH, area, look_of_fx())
		&"shadow_sink":
			var spots: Array[Vector3] = []
			for i in 12:
				spots.append(area.point_at(randf() * 0.5, randf_range(-1.0, 1.0)))
			_scatter(spots, Vector3.UP * 5.0, 2.5, 0.0)


## Its body comes apart into scraps of shadow, the tail first.
func _crumble(seconds: float) -> void:
	var spots: Array[Vector3] = []
	for part_name in SPINE:
		var part := find_child(part_name, true, false) as Node3D
		if part == null:
			continue
		for i in SCRAPS:
			spots.append(part.global_position + Vector3(randf_range(-0.8, 0.8), randf_range(-0.6, 0.8), randf_range(-0.8, 0.8)))
	_scatter(spots, Vector3.UP * 1.5, 1.4, seconds)


func _scatter(spots: Array[Vector3], push: Vector3, spray: float, lag: float) -> void:
	var scrap := PrismMesh.new()
	scrap.size = Vector3(0.34, 0.6, 0.12)
	var scraps := SHARDS.new()
	lend(scraps, feet())
	scraps.fling(spots, scrap, SHARD_LOOK, push, spray, lag)


## A gash that stands over a point a rift bursts at, turned to the camera.
func _stand_cut(piece: DemonArea) -> void:
	var at := piece.origin + piece.way * piece.reach * 0.5
	var eye := get_viewport().get_camera_3d()
	var way := (eye.global_position - at) * Vector3(1.0, 0.0, 1.0) if eye != null else Vector3.BACK
	var gash := DemonSweep.cut(get_parent(), at + Vector3.UP * 0.05, way, 2.6, 0.7, look_of_fx(), 0.08)
	gash.rotation.x = -PI * 0.5


## The skills are locked: shadow clings to the commander for as long.
func lock_skills(seconds: float) -> void:
	super(seconds)
	var who := hero()
	if who == null:
		return
	var shroud := SHROUD.new()
	shroud.lock = get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	get_parent().add_child(shroud)
	shroud.wrap(who, seconds, 0.75, 1.9, look_of_fx())


func _bind_feet(seconds: float) -> void:
	var shroud := SHROUD.new()
	lend(shroud, feet())
	shroud.wrap(hero(), seconds, 0.7, 0.5, look_of_fx())
#endregion


#region Helpers for the moves
func _way_to(target: Node3D) -> Vector3:
	var way := (target.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	return way.normalized() if way.length_squared() > 0.01 else _facing()


## Hits the parts of a strip one after the other over some seconds. blow holds the one strike, so nobody is hit twice.
## after(piece) runs with each part.
func run_strip(start: float, seconds: float, m: DemonBossMove, line: DemonArea, blow: Array[DemonStrike], after := Callable()) -> void:
	var part := line.reach / STRIP_PARTS
	beat(start, func() -> void: _marks.erase(line))
	for i in STRIP_PARTS:
		var piece := DemonArea.line(line.origin + line.way * part * i, line.way, part, line.width)
		beat(start + seconds * (i + 0.5) / STRIP_PARTS, func() -> void:
			hit_once(piece, m, blow[0])
			if after.is_valid():
				after.call(piece))


## One part of a blow that lasts: hits whoever it has not hit yet. True when the commander bled.
func hit_once(area: DemonArea, m: DemonBossMove, blow: DemonStrike) -> bool:
	var who := hero()
	var before := _hero_hp(who)
	blow.spared.append_array(blow.land_in(get_tree(), area))
	burst(area)
	var bled := who != null and _hero_hp(who) < before
	if bled:
		_afflict(who, m)
	return bled


## Metres open ground runs from a point before a rock, a pillar or the barrier.
func open_run(from: Vector3, way: Vector3, length: float) -> float:
	var eye := from * Vector3(1.0, 0.0, 1.0) + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + way * length, Tower.SHOT_BLOCKER_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var free := length if hit.is_empty() else eye.distance_to(hit.position)
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	if fortress == null:
		return free
	var ring := _ring_radius(fortress) + 1.4
	var step := 0.0
	while step < free and _flat_length(from + way * step - fortress.global_position) >= ring:
		step += 0.5
	return minf(free, step)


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


func stain(at: Vector3, radius: float, seconds: float) -> ShadowStain:
	var patch := STAIN.instantiate() as ShadowStain
	lend(patch, at)
	patch.spread(radius, seconds)
	return patch


func _puff(at: Vector3) -> void:
	burst(DemonArea.circle(at * Vector3(1.0, 0.0, 1.0), 1.4))


## Where a copy comes to stand: duller than where it stands itself.
func _puff_dim(at: Vector3) -> void:
	var spikes := BURST.instantiate() as DemonBurst
	get_parent().add_child(spikes)
	spikes.burst(DemonArea.circle(at * Vector3(1.0, 0.0, 1.0), 1.4), DOUBLE_SPIKES, DOUBLE_LOOK, 0.4)


## Puts something down that goes when the running move is cut short.
func lend(thing: Node3D, at: Vector3) -> void:
	place(thing, at)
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
#endregion


#region Under the ground
func _go_under() -> void:
	sunk = true
	visible = false
	_drop_night()
	_pass_bodies()
	_set_hurt_shapes(false)


func _come_up() -> void:
	lift = 0.0
	_stand_firm()
	if not sunk:
		return
	sunk = false
	visible = true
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
func _physics_process(delta: float) -> void:
	super(delta)
	if eclipse_left <= 0.0 or is_dead:
		return
	eclipse_left -= delta * TimeManager.arena_scale_for(self)
	var rule := DarknessRule.find(get_tree())
	if rule != null:
		rule.dim_commander(own().eclipse_light, ECLIPSE_TICK)


func _forget_move() -> void:
	super()
	if is_instance_valid(_mist):
		_mist.stop()


func _after_move(done: DemonBossMove) -> void:
	_lent.clear()
	if done.id == &"split" or done.id == &"swap":
		_rest = own().quick_rest


func _on_cut(cut: DemonBossMove) -> void:
	_come_up()
	if cut.id == &"eclipse":
		eclipse_left = 0.0
	for thing: Variant in _lent:
		_remove(thing)
	_lent.clear()
#endregion
