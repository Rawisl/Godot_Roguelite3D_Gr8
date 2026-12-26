class_name TownSack
extends Node3D
## A town falling to the enemy, played with the bodies already there: the enemies of the frozen
## battle march through the gate, the garrison meets them and is struck down, the townsfolk each
## react from where they stand. Nothing is moved by a jump and nothing appears where the camera
## can see it.
##
## Any map can use it. It needs the Fortress model (gate at its origin, +X to the enemy) and reads
## the rest if it is there: a TownArea (outline and obstacles to path round) and Townsfolk (the
## people; a soldier is one of group &"soldier"). The film drives it: setup, alarm, breach, advance.

const UNITS := "res://contents/assets/characters/enemy and boss/%s_model.tscn"
const RESERVES: Array[String] = ["grunt", "brute", "grunt", "captain", "assassin"]
## Raiders made up to this many when fewer enemies are on the field.
const LEAST := 14
## Metres out along the gate's way where those are first put, and pushed further while seen.
const RESERVE_FROM := 24.0
const MARCH := 7.0
const RUSH := 4.2
const FLEE := 3.8
## The fastest one body is moved aside by another.
const SHOVE := 5.0
const HURRY_STEP := 0.25
## The gateway: just outside the doors and well inside them, and its half width.
const MOUTH_OUT := 2.5
const MOUTH_IN := -5.4
const LANE := 1.1
## Where soldiers make their stand, from the gate: along its way, then across it.
const STANDS: Array[Vector2] = [Vector2(-8.6, -2.2), Vector2(-8.6, 2.2), Vector2(-10.4, 0.0), Vector2(-11.0, -4.6),
		Vector2(-11.0, 4.0), Vector2(-13.0, -2.0)]
## How far into the quarter raiders with nobody to fight go, from the gate.
const DEEP: Array[Vector2] = [Vector2(-19.0, 2.2), Vector2(-15.0, -2.2), Vector2(-10.0, -5.0), Vector2(-11.0, 5.0),
		Vector2(-16.0, 6.0), Vector2(-9.0, -6.5), Vector2(-18.0, -6.0), Vector2(-21.0, 4.0), Vector2(-12.0, 7.0),
		Vector2(-20.0, -1.0), Vector2(-14.0, 2.0), Vector2(-14.5, -6.8)]
## Raiders who go to stand over somebody, and how near.
const LOOMERS := 4
const LOOM_AT := 1.8

const RUN := [&"move/Running_A", &"Running_A"]
const CHOP := [&"melee/Melee_1H_Attack_Chop", &"melee/Melee_2H_Attack_Chop", &"Melee_1H_Attack_Chop"]
const HEAVY := [&"melee/Melee_2H_Attack_Chop", &"melee/Melee_1H_Attack_Chop", &"melee/Melee_1H_Attack_Slice_Diagonal"]
const FLINCH := [&"general/Hit_A", &"Hit_A", &"general/Hit_B", &"Hit"]
const LOOM := [&"melee/Melee_2H_Idle", &"melee/Melee_Unarmed_Idle", &"general/Idle_A", &"Idle_A"]
const IDLE := [&"Idle_A", &"general/Idle_A"]
const GUARD_UP := [&"Melee_Block", &"Idle_A"]
const PARRY := [&"Melee_Block_Hit", &"Hit_A"]
const SWING := [&"Melee_1H_Attack_Slice_Diagonal", &"Melee_Unarmed_Attack_Punch_A"]
const CRIES: Array[String] = ["Face", "Pray", "Head"]

var raiders: Array[SackActor] = []
var defenders: Array[SackActor] = []
var civilians: Array[SackActor] = []
## Where the soldiers are met, in the order it happens.
var clashes: Array[Vector3] = []
## Where each civilian ends up, the children first.
var huddles: Array[Vector3] = []

var _model: Node3D
var _area: TownArea
var _folk: Townsfolk
var _paths: TownPaths
var _commander := Vector3.INF
## Callable(point) -> bool: true while the camera can see the point.
var _seen := Callable()
var _random := RandomNumberGenerator.new()
var _dust: Array[CPUParticles3D] = []


## model: the Fortress model. area and folk may be null. enemies: the frozen battle's units.
## commander: where it kneels, INF for none. seen: see _seen.
func setup(model: Node3D, area: TownArea, folk: Townsfolk, enemies: Array[Node], commander := Vector3.INF,
		seen := Callable()) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_model = model
	_area = area
	_folk = folk
	_commander = commander
	_seen = seen
	_random.seed = 312
	if _area != null and _area.boundary.size() >= 3:
		var obstacles: Array[CollisionShape3D] = []
		var solid := _area.get_node_or_null(^"Obstacles")
		if solid != null:
			for shape in solid.get_children():
				if shape is CollisionShape3D:
					obstacles.append(shape)
		# The raiders' own grid: unlike the townsfolk they come through the gate passage.
		_paths = TownPaths.new(_area.boundary, obstacles, INF)
	for node in enemies:
		_take_enemy(node as Node3D)
	for raider in raiders:
		raider.loop(LOOM)
	var gate := at_gate(MOUTH_OUT, 0.0)
	raiders.sort_custom(func(a: SackActor, b: SackActor) -> bool:
		return a.node.global_position.distance_squared_to(gate) < b.node.global_position.distance_squared_to(gate))
	if _folk == null:
		return
	for person in _folk.people:
		var actor := SackActor.new(person, person.anim)
		actor.child = person.child
		actor.soldier = person.group == &"soldier"
		# Whatever they were walking to, they stop: something is at the gate.
		actor.loop(IDLE)
		if actor.soldier:
			defenders.append(actor)
		else:
			civilians.append(actor)


## The first blow on the gate: the enemy crowds it, the garrison runs to it, people look up.
func alarm() -> void:
	_call_up_reserves()
	for i in raiders.size():
		var raider := raiders[i]
		var lane := _lane(i)
		# Ranks before the doors, the first of them swinging at the timber.
		var spot := at_gate(MOUTH_OUT + (i % 3) * 1.1, lane * 1.5)
		var way: Array[Vector3] = []
		var from := _local(raider.node.global_position)
		# Whoever is off to a side lines up first, so nobody cuts through the gate's towers.
		if absf(from.z) > 3.0 and from.x > MOUTH_OUT:
			way.append(at_gate(MOUTH_OUT + 4.0, lane))
		way.append(spot)
		raider.go(way, MARCH, raider.run_clips)
		raider.face(at_gate(0.0, lane))
		raider.loop(raider.strike_clips if i % 3 == 0 else LOOM)
	_stand_to()
	for i in civilians.size():
		var actor := civilians[i]
		actor.drop_everything()
		actor.wait(0.1 + _spread(actor.node.global_position))
		var person := actor.node as Townsperson
		if person != null and actor.anim.current_animation == &"Sit_Floor_Idle":
			actor.act([&"Sit_Floor_StandUp"], 0.9)
		actor.loop(IDLE)
		actor.face(at_gate(0.0, 0.0))


## The doors are down: the fight at the gate, the flight and the sack of the quarter.
func breach() -> void:
	var loose := _plan_civilians()
	var duels := mini(defenders.size(), raiders.size())
	for i in raiders.size():
		var raider := raiders[i]
		raider.drop_everything()
		raider.wait(i * 0.09)
		var lane := _lane(i)
		var through: Array[Vector3] = []
		if _local(raider.node.global_position).x > MOUTH_OUT:
			through.append(at_gate(MOUTH_OUT, lane))
		through.append(at_gate(MOUTH_IN, lane))
		if i < duels:
			_send_to_fight(raider, defenders[i], through)
		else:
			_send_on(raider, i - duels, through, loose)


func advance(delta: float, apart := true) -> void:
	for actor in raiders:
		actor.advance(delta)
		if apart:
			_keep_off(actor, delta)
	for actor in defenders:
		actor.advance(delta)
	for actor in civilians:
		actor.advance(delta)
	if _folk != null:
		_folk.update_shadows()


## Jumps `seconds` on, for a skipped film: coarse steps, and nobody is pushed apart, since none of
## it is watched.
func hurry(seconds: float) -> void:
	while seconds > 0.0:
		advance(minf(seconds, HURRY_STEP), false)
		seconds -= HURRY_STEP


## A point of the gate's own frame in the world: out toward the enemy, and across.
func at_gate(out: float, across: float) -> Vector3:
	return _model.global_transform * Vector3(out, 0.0, across)


## The yaw and clearness of the best view of a point, out of `yaws` (degrees from the model's):
## the one whose line to the camera meets the least wall, building and obstacle.
func best_view(at: Vector3, pitch: float, yaws: Array) -> float:
	var best: float = yaws[0]
	var clear := -1.0
	for yaw: float in yaws:
		var turned := _model.global_rotation.y + deg_to_rad(yaw)
		var toward := Vector3(sin(turned), 0.0, cos(turned))
		var far := 0.0
		while far < 9.0:
			far += 0.4
			var height := 0.9 + far * tan(deg_to_rad(-pitch))
			if height < 4.5 and _walled(at + toward * far):
				break
		if far > clear + 0.5:
			clear = far
			best = yaw
	return deg_to_rad(best) + _model.global_rotation.y


func _walled(point: Vector3) -> bool:
	if _local(point).x > -2.0 and _local(point).x < 1.5:
		return true
	return _paths != null and not _paths.is_open(Vector2(point.x, point.z))


func _take_enemy(enemy: Node3D) -> void:
	if enemy == null or not enemy.is_visible_in_tree() or enemy.get(&"is_dead") == true:
		return
	if enemy.has_method(&"is_boss") and enemy.call(&"is_boss"):
		return
	var player := enemy.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null:
		return
	enemy.set_physics_process(false)
	for agent: NavigationAgent3D in enemy.find_children("*", "NavigationAgent3D", true, false):
		agent.avoidance_enabled = false
	for markers in enemy.find_children("UnitMarkers", "Node3D", true, false):
		(markers as Node3D).hide()
	raiders.append(_raider(enemy, player))


## A creature with clips of its own, a spider or a troll, moves and strikes as it does in battle.
func _raider(body: Node3D, player: AnimationPlayer) -> SackActor:
	var actor := SackActor.new(body, player)
	actor.run_clips = RUN.duplicate()
	actor.strike_clips = CHOP.duplicate()
	var data := body.get(&"data") as EnemyData
	if data != null:
		actor.run_clips.append(data.anim_walk)
		actor.strike_clips.append(data.anim_attack)
	actor.run_clips.append(&"move/Walking_A")
	actor.strike_clips.append(&"general/Throw")
	return actor


## Too few on the field: more march up from where the camera is not looking.
func _call_up_reserves() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var made := 0
	while raiders.size() < LEAST:
		var across := random.randf_range(-4.0, 4.0)
		var out := RESERVE_FROM + made % 4 * 1.4
		while _seen.is_valid() and out < 90.0 and _seen.call(at_gate(out, across) + Vector3.UP):
			out += 4.0
		var body := (load(UNITS % RESERVES[made % RESERVES.size()]) as PackedScene).instantiate() as Node3D
		add_child(body)
		body.global_position = at_gate(out, across)
		body.global_rotation.y = _model.global_rotation.y - PI / 2.0
		raiders.append(_raider(body, body.find_child("AnimationPlayer", true, false) as AnimationPlayer))
		made += 1


## Each soldier takes the free stand nearest to it and runs there.
func _stand_to() -> void:
	var free: Array[Vector3] = []
	for stand in STANDS:
		free.append(_open_near(at_gate(stand.x, stand.y)))
	for actor in defenders:
		var here := actor.node.global_position
		var best := 0
		for i in free.size():
			if here.distance_squared_to(free[i]) < here.distance_squared_to(free[best]):
				best = i
		var stand: Vector3 = free.pop_at(best) if free.size() > 1 else free[best]
		actor.drop_everything()
		actor.wait(0.15)
		actor.go(_way(here, stand), RUSH, [&"Running_A"])
		actor.face(at_gate(0.0, 0.0))
		actor.loop(GUARD_UP)
		actor.set_meta(&"stand", stand)
	# Those nearest the gate are met first.
	var gate := at_gate(0.0, 0.0)
	defenders.sort_custom(func(a: SackActor, b: SackActor) -> bool:
		return (a.get_meta(&"stand") as Vector3).distance_squared_to(gate) \
				< (b.get_meta(&"stand") as Vector3).distance_squared_to(gate))


## The raider runs up to the soldier; they trade blows once it arrives.
func _send_to_fight(raider: SackActor, soldier: SackActor, through: Array[Vector3]) -> void:
	var stand: Vector3 = soldier.get_meta(&"stand")
	var from_gate := (through.back() - stand) as Vector3
	from_gate.y = 0.0
	var toward := from_gate.normalized() if from_gate.length() > 0.1 else _model.global_basis.x
	var close := stand + toward * 1.35
	var way := through.duplicate()
	way.append_array(_way(through.back(), close))
	raider.go(way, MARCH, raider.run_clips)
	clashes.append(stand)
	raider.then(_clash.bind(raider, soldier))


## Blow, parry, counter, and the blow that puts the soldier on the ground. Both timelines run on
## the same clock from the moment they meet.
func _clash(raider: SackActor, soldier: SackActor) -> void:
	soldier.drop_everything()
	var push := (soldier.node.global_position - raider.node.global_position)
	push.y = 0.0
	push = push.normalized()

	raider.face(soldier.node.global_position)
	raider.act(raider.strike_clips, 0.9)
	raider.wait(0.25)
	raider.act(FLINCH, 0.45)
	raider.act(HEAVY + raider.strike_clips, 0.8)
	raider.wait(0.3)

	soldier.face(raider.node.global_position)
	soldier.wait(0.15)
	soldier.act(PARRY, 0.55, push * 0.3)
	soldier.act(SWING, 0.75)
	soldier.wait(0.35)
	soldier.then(func() -> void:
		soldier.down = true
		_puff(soldier.node.global_position + push * 0.8))
	var fall: StringName = &"Death_A" if _random.randf() < 0.6 else &"Death_B"
	soldier.act([fall, &"Hit_B"], 0.7, push * 0.8)

	var next := raiders.find(raider)
	raider.then(func() -> void: _march_deep(raider, next))


func _march_deep(raider: SackActor, index: int) -> void:
	var deep := DEEP[index % DEEP.size()]
	var target := _open_near(at_gate(deep.x, deep.y))
	raider.go(_way(raider.node.global_position, target), MARCH * 0.7, raider.run_clips)
	raider.loop(raider.strike_clips)


## Raiders with nobody to fight: some go to stand over the townsfolk, the rest wreck the quarter.
func _send_on(raider: SackActor, index: int, through: Array[Vector3], cornered: Array[Vector3]) -> void:
	var way := through.duplicate()
	var last: Vector3 = through.back()
	if index % 2 == 0 and index / 2 < mini(LOOMERS, cornered.size()):
		var prey: Vector3 = cornered[index / 2]
		var from_gate := last - prey
		from_gate.y = 0.0
		var stop := _open_near(prey + from_gate.normalized() * LOOM_AT)
		way.append_array(_way(last, stop))
		raider.go(way, MARCH, raider.run_clips)
		raider.face(prey)
		raider.loop(LOOM)
		return
	var deep := DEEP[index % DEEP.size()]
	way.append_array(_way(last, _open_near(at_gate(deep.x, deep.y))))
	raider.go(way, MARCH, raider.run_clips)
	raider.loop(raider.strike_clips)


## Gives every civilian something to do from where it stands. Returns where they end up.
func _plan_civilians() -> Array[Vector3]:
	huddles.clear()
	var grown := civilians.filter(func(a: SackActor) -> bool: return not a.child)
	var young := civilians.filter(func(a: SackActor) -> bool: return a.child)
	var spots := {}
	var taken: Array[Vector3] = []
	var gate := at_gate(MOUTH_IN, 0.0)
	grown.sort_custom(func(a: SackActor, b: SackActor) -> bool:
		return a.node.global_position.distance_squared_to(gate) < b.node.global_position.distance_squared_to(gate))
	for i in grown.size():
		var actor: SackActor = grown[i]
		var here := actor.node.global_position
		var away := here - gate
		away.y = 0.0
		away = away.normalized() if away.length() > 0.1 else -_model.global_basis.x
		var near := here.distance_to(gate) < 12.0
		var spot := here
		var backwards := false
		if near:
			# Too close: run for the lee of something solid, or just away.
			spot = _cover(here, taken)
		elif i % 3 != 1:
			# Gives ground, still facing what is coming.
			spot = _open_near(here + away * 1.6)
			backwards = true
		if spot != here:
			actor.go(_way(here, spot), 1.3 if backwards else FLEE,
					[&"Walking_Backwards"] if backwards else [&"Running_A"], backwards)
		actor.face(gate)
		_cry(actor, CRIES[i % CRIES.size()])
		spots[actor] = spot
		taken.append(spot)
	for i in young.size():
		var actor: SackActor = young[i]
		var here := actor.node.global_position
		var friend: SackActor = null
		for other: SackActor in grown:
			var spot: Vector3 = spots[other]
			if here.distance_to(spot) < 14.0 and (friend == null
					or here.distance_to(spot) < here.distance_to(spots[friend])):
				friend = other
		var spot: Vector3
		if friend != null:
			# Runs to the nearest grown up and clings beside them.
			var side := Vector3(0.0, 0.0, 0.9 if i % 2 == 0 else -0.9).rotated(Vector3.UP, _model.global_rotation.y)
			spot = _open_near(spots[friend] + side)
		else:
			spot = _cover(here, taken)
		actor.go(_way(here, spot), FLEE, [&"Running_A"])
		actor.face(spots[friend] if friend != null else gate)
		_cry(actor, "Child")
		spots[actor] = spot
		taken.append(spot)
		huddles.append(spot)
	for actor: SackActor in grown:
		huddles.append(spots[actor])
	return huddles.duplicate()


func _cry(actor: SackActor, kind: String) -> void:
	actor.then(func() -> void:
		var person := actor.node as Townsperson
		if person != null and person.model != null:
			TownLooks.set_weeping(person.model, person.look))
	actor.act([StringName("Grieve_%s_Down" % kind)], 1.0)
	actor.loop([StringName("Grieve_%s" % kind)])
	actor.then(_weep.bind(actor))


## A place behind something solid, seen from the gate; failing that, further from it.
func _cover(from: Vector3, taken: Array[Vector3]) -> Vector3:
	var gate := at_gate(MOUTH_IN, 0.0)
	var best := Vector3.INF
	var solid := _area.get_node_or_null(^"Obstacles") if _area != null else null
	if solid != null:
		for shape in solid.get_children():
			var box := (shape as CollisionShape3D).shape as BoxShape3D if shape is CollisionShape3D else null
			if box == null:
				continue
			var centre := (shape as Node3D).global_position
			var away := centre - gate
			away.y = 0.0
			var spot := centre + away.normalized() * (maxf(box.size.x, box.size.z) * 0.5 + 0.7)
			spot.y = from.y
			var clear := taken.all(func(other: Vector3) -> bool: return other.distance_to(spot) > 1.8)
			if clear and spot.distance_to(from) < 12.0 and spot.distance_to(gate) > from.distance_to(gate) \
					and _paths != null and _paths.is_open(Vector2(spot.x, spot.z)) \
					and (best == Vector3.INF or spot.distance_to(from) < best.distance_to(from)):
				best = spot
	if best != Vector3.INF:
		return best
	var away := from - gate
	away.y = 0.0
	return _open_near(from + away.normalized() * 4.0)


## The point itself if there is room to stand, else the nearest that has.
func _open_near(point: Vector3) -> Vector3:
	if _paths == null or _paths.is_open(Vector2(point.x, point.z)):
		return point
	for radius: float in [0.6, 1.2, 2.0, 3.0, 4.5]:
		for turn in 8:
			var near := point + Vector3(radius, 0.0, 0.0).rotated(Vector3.UP, turn * TAU / 8.0)
			if _paths.is_open(Vector2(near.x, near.z)):
				return near
	return point


func _way(from: Vector3, to: Vector3) -> Array[Vector3]:
	var way: Array[Vector3] = []
	if _paths != null:
		for point in _paths.path(Vector2(from.x, from.z), Vector2(to.x, to.z), true):
			way.append(Vector3(point.x, to.y, point.y))
	if way.is_empty():
		way.append(to)
	return way


## Raiders go round the kneeling commander, the townsfolk and one another.
func _keep_off(raider: SackActor, delta: float) -> void:
	if raider.steps.is_empty() or raider.steps[0].do != &"go":
		return
	var here := raider.node.global_position
	if _commander != Vector3.INF:
		here = _pushed(here, _commander, 1.3, 1.0)
	for other in civilians:
		here = _pushed(here, other.node.global_position, 1.2, 1.0)
	for other in defenders:
		if other.down:
			here = _pushed(here, other.node.global_position, 0.9, 1.0)
	for other in raiders:
		if other != raider:
			here = _pushed(here, other.node.global_position, 0.8, minf(delta * 4.0, 1.0))
	# Nobody is shoved into a building.
	var from := raider.node.global_position
	if _paths == null or _paths.is_free(Vector2(here.x, here.z)) or not _paths.is_free(Vector2(from.x, from.z)):
		# Eased out: somebody already inside another's room must not jump out of it.
		raider.node.global_position = from.move_toward(here, SHOVE * delta)


static func _pushed(here: Vector3, from: Vector3, room: float, share: float) -> Vector3:
	var off := Vector3(here.x - from.x, 0.0, here.z - from.z)
	var gap := off.length()
	if gap >= room or gap < 0.01:
		return here
	return here + off / gap * (room - gap) * share


func _local(point: Vector3) -> Vector3:
	return _model.global_transform.affine_inverse() * point


## Raiders file through the gate in three lines.
func _lane(index: int) -> float:
	return (index % 3 - 1) * LANE


## The noise reaches the far side of the town a little later.
func _spread(point: Vector3) -> float:
	return point.distance_to(at_gate(0.0, 0.0)) / 40.0


func _puff(at: Vector3) -> void:
	var dust := CPUParticles3D.new()
	dust.one_shot = true
	dust.explosiveness = 0.9
	dust.amount = 14
	dust.lifetime = 0.7
	dust.mesh = FortressFxParts.puff(0.2, FortressFxParts.GATE_DUST)
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.4
	dust.direction = Vector3.UP
	dust.spread = 80.0
	dust.initial_velocity_min = 0.4
	dust.initial_velocity_max = 1.4
	dust.gravity = Vector3(0, -1.5, 0)
	add_child(dust)
	dust.global_position = at + Vector3.UP * 0.2
	dust.emitting = true
	_dust.append(dust)


## Two thin falls of drops from the eyes, which ride on the head.
func _weep(actor: SackActor) -> void:
	var skeleton := actor.node.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null or skeleton.find_bone("head") < 0:
		return
	var person := actor.node as Townsperson
	var size: float = person.look.get("head_size", 1.0) if person != null else 1.0
	var on_head := BoneAttachment3D.new()
	skeleton.add_child(on_head)
	on_head.bone_name = "head"
	var drop := SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.1
	drop.radial_segments = 6
	drop.rings = 3
	var water := StandardMaterial3D.new()
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.albedo_color = Color(0.62, 0.86, 1.0)
	drop.material = water
	var tears := CPUParticles3D.new()
	tears.name = "Tears"
	tears.amount = 8
	tears.lifetime = 0.55
	tears.mesh = drop
	tears.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Fallen drops stay where they fell from, not with the head.
	tears.local_coords = false
	tears.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	tears.emission_points = PackedVector3Array([Vector3(-0.2, 0.34, 0.5) * size, Vector3(0.2, 0.34, 0.5) * size])
	tears.direction = Vector3(0, 0, 1)
	tears.spread = 25.0
	tears.initial_velocity_min = 0.2
	tears.initial_velocity_max = 0.45
	tears.gravity = Vector3(0, -4.0, 0)
	on_head.add_child(tears)
