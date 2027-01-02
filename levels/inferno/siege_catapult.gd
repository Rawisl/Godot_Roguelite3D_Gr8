extends Node3D
## A dwarven stone thrower that stands on the field for the whole run, fought over.
## READY: the interact key near it takes the arm. OURS: the commander aims it and the attack key
## looses a stone, the arc and the landing mark showing where it will come down; the interact key (or
## walking off) lets go, the stones left staying in it; out of stones it breaks. BROKEN: it is mended
## again some waves later. Demon sappers (the director's) may work at any that is not theirs, and
## throw the commander off it; if they finish it is THEIRS and throws at the Fortress until its hull
## is broken.
## In a co-op run the server has it (CoopField): a player's machine asks for the arm and for each stone, lays the aim
## and judges the stones loosed by hand; stage, stones and who has the arm come from the server (follow).

const InfernoFx := preload("res://levels/inferno/enemies/inferno_fx.gd")

enum Stage { READY, OURS, BROKEN, THEIRS }

const InfernoKit := preload("res://levels/inferno/inferno_kit.gd")
const Fx := preload("res://levels/inferno/siege_fx.gd")
const Stones := preload("res://levels/inferno/siege_stones.gd")
const Sight := preload("res://levels/inferno/sight/siege_sight.gd")
const Bolt := preload("res://levels/inferno/sight/siege_bolt.gd")

const MODEL_SIZE := 2.8
## The solid footprint: round, so it stays right however the machine turns. The model's frame is
## 4.9 by 3.4; nothing walks into it, and the tip of its tail overhangs.
const BODY_RADIUS := 2.1
const BODY_HEIGHT := 1.6
## Whole waves it stands broken after its stones run out or the demons' one is destroyed.
const REPAIR_WAVES := 2
## The waves the two are first mended by: they never come back together, so one is always scarce.
const FIRST_READY_WAVES := [3, 8]
## Waves between one coming back and the other.
const APART_WAVES := 2
## Game seconds three sappers need; fewer work slower.
const REPAIR_SECONDS := 20.0
## Sappers killed past this share of the work leave a broken engine mended for us.
const KEEP_FROM := 0.25
## How near the commander must be to take the arm, and to keep it.
const USE_RADIUS := 4.5
const INTERACT := &"interact"
## Stones one of our throwers is mended with: a full load only for the last waves, so the earlier ones are spent with care.
const OUR_STONES := 3
const EARLY_STONES := 2
const FULL_LOAD_FROM := 13
## Game seconds between two stones of ours.
const RELOAD := 1.6
## Seconds between two looks for the thickest knot of the enemy, a phone's aim: the search weighs
## every demon against every other.
const RETARGET := 0.2
## How near and how far our stones can be laid.
const MIN_RANGE := 6.0
const MAX_RANGE := 24.0
## The part of the field there is anything to shoot at: from the gate to the spawns, edge to edge.
const FIELD := Rect2(-18.0, -25.0, 63.0, 50.0)
## Spare screen round the reach in the top-down view, and its glide there and back.
const VIEW_MARGIN := 1.06
const VIEW_GLIDE := 0.45
## Taller than this the orthographic view would start below the ground at the bottom of the screen.
const VIEW_MAX := 44.0
## Stones drawn along the arc that shows the flight.
const DOTS := 16
const AIM_COLOUR := Color(1.0, 0.82, 0.22)
const RELOAD_COLOUR := Color(0.55, 0.52, 0.5)
## One of our stones takes OUR_DAMAGE (before the wave's HP scaling) and a share of the target's full
## health on top, so it stays as hard a blow late in a run: DIRECT_SHARE within DIRECT_RADIUS of where
## it lands, SPLASH_SHARE out to OUR_BLAST. A boss gives up only BOSS_SHARE.
const OUR_DAMAGE := 90.0
const OUR_BLAST := 3.4
const DIRECT_RADIUS := 1.7
const DIRECT_SHARE := 0.75
const SPLASH_SHARE := 0.45
const BOSS_SHARE := 0.05
## A force f slides a demon about 4f - 0.8 metres.
const OUR_PUSH := 0.6
const THEIR_INTERVAL := 6.0
## Damage of one of their stones on the Fortress, out of its 1000.
const THEIR_DAMAGE := 22
## Game seconds of the arm's swing before a stone leaves; theirs turns first, for TURN.
const SWING := 0.16
const TURN := 0.35
## Seconds their stones fly, and how high they arc; ours go by the distance.
const FLIGHT := 1.5
const LOB := 9.0
## Where their stones strike the gate.
const WALL := Vector3(-18.0, 2.2, 0.0)
## The bar under the words: the sappers' work.
const BAR := Vector2(3.2, 0.34)
## Co-op: seconds an answer of the server takes at most, and a stone loosed by hand stays unaccounted for.
const ANSWER_TIME := 0.8
const BOLT_LOST := 8.0
const CLOCK_SLACK := 0.3

var stage := Stage.BROKEN
## The wave a broken one is whole again.
var ready_wave: int = FIRST_READY_WAVES[0]
var wave := 1
## The sappers' work, 0 to 1.
var progress := 0.0
var stones := 0
## Stones it was last mended with.
var load_size := OUR_STONES
## Stones loosed by hand that have not come down yet.
var _in_air := 0
## The commander has the arm and is aiming.
var manned := false
## Co-op: the player who has the arm, as the server knows them, and the slot of that player as everybody does.
var crew: Node3D
var crew_slot := -1
## Co-op client: seconds for which the server may not have heard yet that the arm was let go here.
var _left_for := 0.0
## Co-op server: ages of the stones players loosed by hand, whose machines still have to say where they came down.
var _bolts: Array[float] = []
## Where our next stone would land.
var aim := Vector3.ZERO
## The wave's HP multiplier, for our stones.
var hp_mult := 1.0
## What shots hit while it is theirs.
var hull: Enemy

var _clock := 0.0
var _reload := 0.0
var _march := 0.0
## The knot last found, and the seconds before looking again.
var _knot := Vector3.INF
var _knot_wait := 0.0
var _input: CommanderInput
## A boss fight mends wrecks by a clock of its own (show_mending): the seconds left of it and in all.
var _mend_left := 0.0
var _mend_whole := 0.0
## The first-person aim, open while there is a target in the sky.
var _sight: Sight
var _dots: MultiMeshInstance3D
var _mark: MeshInstance3D
var _reach: MeshInstance3D
## True while the top-down camera is pulled out over our reach.
var _framing := false
var _aim_paint: StandardMaterial3D
var _ring_paint: StandardMaterial3D
## Seconds left in which the sappers count as at it.
var _contested := 0.0
var _spark_clock := 0.0
var _label: Label3D
var _bar_back: MeshInstance3D
var _bar: MeshInstance3D
var _ring: MeshInstance3D
var _broken: Node3D
var _whole: Node3D
var _arm: Node3D
var _loaded: MeshInstance3D
var _flag: MeshInstance3D
var _smoke: CPUParticles3D
var _theirs: Material
var _ours: Material


func _ready() -> void:
	add_to_group(&"interact_prompt")
	add_to_group(&"siege_catapult")
	_make_engine()
	_make_body()
	_label = _make_label(4.6)
	_label.add_to_group(&"overhead_text")
	_bar_back = _make_bar(Color(0.06, 0.04, 0.04), 0)
	_bar = _make_bar(Color.WHITE, 1)
	_ring = _make_ring()
	_smoke = _make_smoke()
	_make_preview()
	_show()


## A new wave has started. True when this is the one that sees it mended.
func begin_wave(number: int) -> bool:
	wave = number
	if stage != Stage.BROKEN or number < ready_wave:
		return false
	mend()
	return true


## The sappers' work of this tick, by how many of them are at the engine.
func work(delta: float, sappers: int) -> void:
	if stage == Stage.THEIRS or sappers <= 0:
		return
	_contested = 0.3
	if stage == Stage.OURS:
		_let_go()
	progress = minf(progress + delta * mini(sappers, 3) / 3.0 / REPAIR_SECONDS, 1.0)
	_hammer(delta)
	if progress >= 1.0:
		stage = Stage.THEIRS
		progress = 0.0
		_clock = 0.0


## A blow of the sappers' hammers every so often, with its sparks.
func _hammer(delta: float) -> void:
	_spark_clock += delta
	if _spark_clock < 0.45:
		return
	_spark_clock = 0.0
	_sound(&"siege_hammer")
	Fx.burst(get_parent(), global_position + Vector3(randf_range(-1.2, 1.2), 1.6, randf_range(-1.2, 1.2)),
			Color(1.0, 0.75, 0.25), 10, 4.0, 0.1, 0.5)


## The sappers are all gone with the work undone.
func give_up() -> void:
	var done := progress
	progress = 0.0
	if stage == Stage.BROKEN and done >= KEEP_FROM:
		mend()
		EventBus.alert_requested.emit(int(Enums.AlertTier.T1), &"inferno.event.catapult_ready", {})


func mend() -> void:
	_sound(&"siege_mended")
	stage = Stage.READY
	load_size = OUR_STONES if wave >= FULL_LOAD_FROM else EARLY_STONES
	stones = load_size
	# Work on the wreck is not work towards taking the whole engine.
	progress = 0.0
	_mend_left = 0.0
	_loaded.visible = true
	_flash_mended()


func _flash_mended() -> void:
	Fx.burst(get_parent(), global_position + Vector3.UP * 1.5, Color(0.55, 0.8, 1.0), 30, 5.0, 0.16)


func _exit_tree() -> void:
	_leave()


func wreck() -> void:
	_sound(&"siege_break")
	_leave()
	stage = Stage.BROKEN
	progress = 0.0
	stones = 0
	hull = null
	ready_wave = wave + REPAIR_WAVES + 1
	for other: Node in get_tree().get_nodes_in_group(&"siege_catapult"):
		if other != self and other.stage == Stage.BROKEN and absi(other.ready_wave - ready_wave) < APART_WAVES:
			ready_wave = other.ready_wave + APART_WAVES
	_fall_apart()


func _fall_apart() -> void:
	var at := global_position + Vector3.UP * 1.4
	Fx.burst(get_parent(), at, Color(0.45, 0.3, 0.18), 40, 6.0, 0.22)
	Fx.burst(get_parent(), at, Color(0.2, 0.16, 0.15), 24, 2.5, 0.6, 1.6, -0.5)


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale
	_contested = maxf(0.0, _contested - delta)
	var loading := _reload > 0.0
	_reload = maxf(0.0, _reload - delta)
	_left_for = maxf(0.0, _left_for - delta)
	if loading and _reload <= 0.0 and has_crew() and stones > 0:
		_sound(&"siege_ready")
	if CoopMode.is_client():
		if manned:
			_crew_it(delta)
		if _contested > 0.0:
			_hammer(delta)
		_show()
		return
	_lose_bolts(delta)
	match stage:
		Stage.THEIRS:
			if not is_instance_valid(hull) or hull.is_dead:
				wreck()
			else:
				_clock += delta
				if _clock >= THEIR_INTERVAL:
					_clock = 0.0
					_throw(WALL + Vector3(0.0, 0.0, randf_range(-5.0, 5.0)))
		Stage.OURS:
			_crew_it(delta)
	if has_crew() and stage != Stage.OURS:
		_leave()
	_show()


## Somebody has the arm, here or on another player's machine.
func has_crew() -> bool:
	return manned or is_instance_valid(crew)


## The commander, when alive and near enough to have the arm.
func _hero_at_it() -> Node3D:
	return _at_it(get_tree().get_first_node_in_group(&"commander") as Node3D)


func _at_it(hero: Node3D) -> Node3D:
	if hero == null or bool(hero.get(&"is_dead")) or (hero is CoopHeroProxy and (hero as CoopHeroProxy).is_away()):
		return null
	var away := Vector2(hero.global_position.x - global_position.x, hero.global_position.z - global_position.z)
	return hero if away.length() <= USE_RADIUS else null


## True when a press of the interact key would take the arm or give it up: the phone's button asks.
func can_interact() -> bool:
	if manned:
		return true
	return stage == Stage.READY and _contested <= 0.0 and _hero_at_it() != null


## The phone.interact.* label of the interact button.
func interact_label() -> StringName:
	return &"phone.interact.leave_thrower" if manned else &"phone.interact.thrower"


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(INTERACT) or event.is_echo() or ScreenManager.has_dialog() or not can_interact():
		return
	get_viewport().set_input_as_handled()
	if manned:
		_let_go()
		return
	if CoopMode.is_client():
		_ask(CoopField.TAKE)
		return
	var first := stones == load_size
	stage = Stage.OURS
	_sound(&"siege_take")
	_man(_hero_at_it())
	_knot_wait = 0.0
	aim = _aim_spot(_hero_at_it())
	if first:
		EventBus.alert_requested.emit(int(Enums.AlertTier.T1), &"inferno.event.catapult_manned", {})


## Gives up the arm: the thrower stands ready again with the stones left in it.
func _let_go() -> void:
	if CoopMode.is_client():
		_ask(CoopField.LEAVE)
		_leave()
		return
	if has_crew():
		_sound(&"siege_leave")
	_leave()
	if stage == Stage.OURS and stones > 0:
		stage = Stage.READY


func _crew_it(delta: float) -> void:
	# Out of stones it breaks in a moment (_spent); a sight stays on until then, to see the last one come down.
	if stones <= 0 and _sight == null and not is_instance_valid(crew):
		_leave()
		return
	if is_instance_valid(crew):
		if _at_it(crew) == null:
			_let_go()
			return
		var to := aim - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-to.z, to.x), minf(1.0, 12.0 * delta))
		return
	var hero := _hero_at_it()
	if hero == null:
		_let_go()
		return
	if _sight == null and _input != null:
		var target := Sight.target_for(get_tree())
		if target != null:
			_open_sight(hero, target)
	if _sight != null:
		var look := _sight.facing()
		rotation.y = lerp_angle(rotation.y, atan2(-look.z, look.x), minf(1.0, 12.0 * delta))
		return
	_knot_wait -= delta
	aim = _aim_spot(hero)
	var way := aim - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-way.z, way.x), minf(1.0, 12.0 * delta))
	_march += delta
	draw_preview()
	_frame_view()


func _man(hero: Node3D) -> void:
	manned = true
	for child in hero.get_children():
		if child is CommanderInput:
			_input = child
			_input.attack_override = fire


func _leave() -> void:
	manned = false
	crew = null
	crew_slot = -1
	if _sight != null:
		var sight := _sight
		_sight = null
		sight.close()
	_frame_view()
	_hide_preview()
	if is_instance_valid(_input) and _input.attack_override == fire:
		_input.attack_override = Callable()
	_input = null


func _hide_preview() -> void:
	if _dots != null:
		_dots.visible = false
		_mark.visible = false
		_reach.visible = false


## Trades the laid aim for a first-person one.
func _open_sight(hero: Node3D, target: Node) -> void:
	_hide_preview()
	_sight = Sight.new()
	add_child(_sight)
	_sight.quit.connect(_let_go)
	_sight.open(self, hero, _input, target)
	_frame_view()


## Counts a wreck's wait down over it, for whoever mends it by seconds and not by waves; 0 left ends it.
func show_mending(left: float, whole: float) -> void:
	_mend_left = left
	_mend_whole = whole


## The first-person sight is up.
func sighted() -> bool:
	return _sight != null


func ready_to_loose() -> bool:
	return _reload <= 0.0 and stones > 0


## A stone loosed by hand from the sight: it flies its own way (siege_bolt.gd) and hurts what it meets.
func loose(from: Vector3, velocity: Vector3, shot: Sight.Settings, target: Node) -> void:
	if stage != Stage.OURS or not manned or not ready_to_loose():
		return
	if CoopMode.is_client():
		_ask(CoopField.LOOSE, CoopField.pack_place(velocity))
	stones -= 1
	_in_air += 1
	_reload = RELOAD
	_swing_loose()
	var bolt := _make_bolt(from, velocity, shot.gravity, shot.hit_scale)
	bolt.target = target
	bolt.struck.connect(_on_bolt_struck.bind(target))
	bolt.landed.connect(_on_bolt_landed)
	get_parent().add_child(bolt)


func _swing_loose() -> void:
	_loaded.visible = false
	_sound(&"siege_launch")
	_recoil()
	var swing := create_tween()
	swing.tween_property(_arm, "rotation:z", -1.35, SWING).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	swing.tween_callback(_sound.bind(&"siege_wind")).set_delay(0.25)
	swing.tween_property(_arm, "rotation:z", 0.0, 0.9)
	swing.tween_callback(func() -> void: _loaded.visible = true)


func _make_bolt(from: Vector3, velocity: Vector3, pull: float, hit_scale: float) -> Bolt:
	var bolt := Bolt.new()
	bolt.top_level = true
	bolt.position = from
	bolt.velocity = velocity
	bolt.gravity = pull
	bolt.hit_scale = hit_scale
	bolt.add_child(Stones.flying_stone())
	return bolt


func _on_bolt_struck(at: Vector3, head: bool, target: Node) -> void:
	_show_strike(at)
	_sound(&"siege_impact")
	if _sight != null:
		_sight.mark_hit()
	if CoopMode.is_client():
		_ask(CoopField.HEAD if head else CoopField.HIT)
	elif is_instance_valid(target):
		target.take_stone(self, head)
	_spend_the_last()


## A stone breaking on what it met in the sky.
func _show_strike(at: Vector3) -> void:
	Fx.burst(get_parent(), at, Color(1.0, 0.55, 0.12), 36, 8.0, 0.24)
	Fx.burst(get_parent(), at, Color(0.3, 0.23, 0.2), 24, 5.0, 0.4, 1.0, 6.0)


## A miss: it still breaks on the ground and hurts what stands there, but nothing in the air above it.
func _on_bolt_landed(at: Vector3) -> void:
	if CoopMode.is_client():
		_ask(CoopField.MISS, CoopField.pack_place(at))
	_impact(at, true, true)
	_spend_the_last()


## The thrower is only done for once the last of its stones is down, whichever of them that is.
func _spend_the_last() -> void:
	_in_air -= 1
	if stones <= 0 and _in_air <= 0:
		get_tree().create_timer(1.0, false).timeout.connect(_spent)


## While the arm is held in the top-down view, the camera pulls out so the whole reach is on screen
## and the cursor can lay a stone anywhere in it. The third-person view looks for itself.
func _frame_view() -> void:
	if not is_inside_tree():
		return
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	var wanted := manned and rig != null and rig.bounds != null and not rig.is_third_person()
	if wanted == _framing:
		return
	_framing = wanted
	if rig == null:
		return
	if not wanted:
		rig.release_spot(VIEW_GLIDE)
		return
	var view := reach_view(get_viewport().get_camera_3d())
	var usual := rig.bounds.camera_size_frontline * (CameraRig.PHONE_ZOOM if PhoneInput.enabled else 1.0)
	rig.show_spot(view.focus, view.size / usual, VIEW_GLIDE)


## Ground points round the edge of where our stones can land, blast and all.
func reach_edge(count := 48) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for i in count:
		var around := Vector2.from_angle(TAU * i / count) * (MAX_RANGE + OUR_BLAST)
		found.append(Vector3(clampf(global_position.x + around.x, FIELD.position.x, FIELD.end.x), 0.0,
				clampf(global_position.z + around.y, FIELD.position.y, FIELD.end.y)))
	return found


## Where on the ground the orthographic camera must look, and how tall its view must be, for the
## whole reach to be on screen: {focus, size}.
func reach_view(camera: Camera3D) -> Dictionary:
	var right := camera.global_basis.x
	var up := camera.global_basis.y
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point in reach_edge():
		var seen := Vector2(point.dot(right), point.dot(up))
		low = low.min(seen)
		high = high.max(seen)
	var mid := (low + high) / 2.0
	var turn := right.x * up.z - right.z * up.x
	var focus := Vector3((mid.x * up.z - right.z * mid.y) / turn, 0.0, (right.x * mid.y - mid.x * up.x) / turn)
	var screen := get_viewport().get_visible_rect().size
	var size := minf(maxf(high.y - low.y, (high.x - low.x) * screen.y / screen.x) * VIEW_MARGIN, VIEW_MAX)
	return {"focus": focus, "size": size}


## The ground the commander points at (the cursor, or the crosshair in third person), held within
## the thrower's reach. A phone has no point to give, so it lays on the thickest knot of the enemy.
func _aim_spot(hero: Node3D) -> Vector3:
	var point: Vector3 = hero.get(&"aim_point")
	if PhoneInput.enabled:
		if _knot_wait <= 0.0:
			_knot_wait = RETARGET
			_knot = best_target()
		point = _knot
	if not point.is_finite():
		var toward: Vector3 = hero.get(&"aim_dir")
		point = global_position + toward * MAX_RANGE
	var way := point - global_position
	way.y = 0.0
	if way.length_squared() < 0.01:
		way = global_basis.x
	var spot := global_position + way.normalized() * clampf(way.length(), MIN_RANGE, MAX_RANGE)
	spot.y = 0.0
	return spot


## Whether the arm is still being wound after our last stone.
func is_loading() -> bool:
	return _reload > 0.0


## Looses a stone at the mark; the attack key's, while the commander is at it.
func fire() -> void:
	if stage != Stage.OURS or not has_crew() or stones <= 0 or _reload > 0.0:
		return
	stones -= 1
	_reload = RELOAD
	if CoopMode.is_client():
		_ask(CoopField.THROW, CoopField.pack_place(aim))
		return
	CoopMode.tell(["thrower", CoopField.number_of(self), CoopField.THROW, aim])
	_swing_ours(aim)


## The arm swings and lets go of a stone of ours for a place.
func _swing_ours(at: Vector3) -> void:
	var swing := create_tween()
	swing.tween_property(_arm, "rotation:z", -1.35, SWING).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	swing.tween_callback(_release.bind(at, Stage.OURS))
	swing.tween_callback(_sound.bind(&"siege_wind")).set_delay(0.25)
	swing.tween_property(_arm, "rotation:z", 0.0, 0.9)
	swing.tween_callback(func() -> void: _loaded.visible = true)


## Where a stone leaves the arm on its way to at.
func release_point(at: Vector3) -> Vector3:
	var way := at - global_position
	way.y = 0.0
	return global_position + way.normalized() * 0.8 + Vector3.UP * 4.0


## Seconds our stone flies to at, and how high it arcs.
func flight_to(at: Vector3) -> Vector2:
	var far := clampf(Vector2(at.x - global_position.x, at.z - global_position.z).length() / MAX_RANGE, 0.0, 1.0)
	return Vector2(lerpf(0.8, 1.6, far), lerpf(3.0, 9.0, far))


static func arc(from: Vector3, to: Vector3, height: float, t: float) -> Vector3:
	return from.lerp(to, t) + Vector3.UP * sin(t * PI) * height


## Where the most of the enemy will be when a stone thrown now lands, INF with none in the field.
func best_target() -> Vector3:
	var foes: Array[Vector3] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy != null and not enemy.is_dead and not enemy.in_hazard_room and enemy.can_be_targeted():
			var ahead := enemy.velocity * (SWING + FLIGHT)
			ahead.y = 0.0
			foes.append(enemy.global_position + ahead)
	var best := Vector3.INF
	var most := 0
	for at in foes:
		var crowd := 0
		for other in foes:
			if at.distance_squared_to(other) <= OUR_BLAST * OUR_BLAST:
				crowd += 1
		if crowd > most:
			most = crowd
			best = at
	return best


## Their stone: turns to face at, swings the arm and lets go.
func _throw(at: Vector3) -> void:
	CoopMode.tell(["thrower", CoopField.number_of(self), CoopField.THEIRS, at])
	var way := at - global_position
	var swing := create_tween()
	swing.tween_property(self, "rotation:y", rotation.y + angle_difference(rotation.y, atan2(-way.z, way.x)), TURN)
	swing.tween_property(_arm, "rotation:z", -1.35, SWING).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	swing.tween_callback(_release.bind(at, Stage.THEIRS))
	swing.tween_property(_arm, "rotation:z", 0.0, 0.9).set_delay(0.25)
	swing.tween_callback(func() -> void: _loaded.visible = true)


func _release(at: Vector3, by: Stage) -> void:
	# Broken while it wound up: nothing flies. Letting go of our arm does not call the stone back,
	# it is already counted out.
	if stage == Stage.BROKEN or (by == Stage.THEIRS and stage != Stage.THEIRS):
		return
	var ours := by == Stage.OURS
	_loaded.visible = false
	_sound(&"siege_launch")
	_recoil()

	var seconds := FLIGHT
	var height := LOB
	# The mark stays where ours was laid, closing in as the stone comes down.
	var mark: MeshInstance3D = null
	if ours:
		var flying := flight_to(at)
		seconds = flying.x
		height = flying.y
		mark = Stones.mark(Stones.paint(Color(1.0, 0.45, 0.1)), OUR_BLAST)
		get_parent().add_child(mark)
		mark.global_position = Vector3(at.x, 0.1, at.z)
		mark.create_tween().tween_property(mark, "scale", Vector3(0.45, 1.0, 0.45), seconds)

	var rock := Stones.flying_stone()
	get_parent().add_child(rock)
	var from := release_point(at)
	rock.global_position = from

	# Bound to the stone, so one in the air still lands.
	var flight := rock.create_tween()
	flight.tween_method(func(t: float) -> void:
		rock.global_position = arc(from, at + Vector3.UP * 0.4, height, t)
		rock.rotate_x(0.2), 0.0, 1.0, seconds)
	flight.tween_callback(func() -> void:
		if mark != null:
			mark.queue_free()
		rock.queue_free()
		_impact(at, ours))

	if ours and stones <= 0:
		get_tree().create_timer(0.9, false).timeout.connect(_spent)


## A stone coming down at a point on the ground: ours scorches and hurts the demons, theirs the wall.
func _impact(at: Vector3, ours: bool, grounded_only := false) -> void:
	_show_impact(at, ours)
	_sound(&"siege_impact")
	if ours:
		_strike_enemies(at, grounded_only)
	else:
		_strike_wall()


func _show_impact(at: Vector3, ours: bool) -> void:
	Fx.burst(get_parent(), at + Vector3.UP * 0.4, Color(1.0, 0.55, 0.12), 36, 8.0, 0.24)
	Fx.burst(get_parent(), at + Vector3.UP * 0.4, Color(0.3, 0.23, 0.2), 30, 4.0, 0.5, 1.2, 3.0)
	if ours:
		Stones.scorch(get_parent(), at, OUR_BLAST)


func _sound(id: StringName) -> void:
	# The server's own is heard on every machine.
	if CoopMode.is_client():
		return
	EventBus.sfx_requested.emit(id, global_position, -1)


## The frame kicks back as the arm hits its stop, and throws up dust.
func _recoil() -> void:
	var kick := create_tween()
	kick.tween_property(_whole, "position", Vector3(-0.22, 0.0, 0.0), 0.05)
	kick.tween_property(_whole, "position", Vector3.ZERO, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Fx.burst(get_parent(), global_position + Vector3.UP * 0.15, Color(0.36, 0.28, 0.24), 14, 3.5, 0.3, 0.8, -0.2)


func _spent() -> void:
	if CoopMode.is_client():
		return
	if stage == Stage.OURS and stones <= 0:
		wreck()


func _strike_wall() -> void:
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
	if fortress != null:
		# A stone still in the air when the hull falls has no thrower left to name.
		fortress.take_damage(DamageInfo.new(THEIR_DAMAGE, Enums.DamageType.PHYSICAL, hull if is_instance_valid(hull) else null))
	_shake()


## What one of our stones does to enemy, off metres from where it lands.
func stone_damage(enemy: Enemy, off: float) -> int:
	var share := BOSS_SHARE if enemy.is_boss() else (DIRECT_SHARE if off <= DIRECT_RADIUS else SPLASH_SHARE)
	return roundi(OUR_DAMAGE * hp_mult + enemy.health.max_hp * share)


## grounded_only leaves alone what flies: a stone on the ground does not reach up to it.
func _strike_enemies(at: Vector3, grounded_only := false) -> void:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy.is_dead or enemy.in_hazard_room or not enemy.can_be_targeted():
			continue
		if grounded_only and enemy.get(&"flying") == true:
			continue
		# By the nearest part of its body, so a stone on the end of a wagon counts.
		var near := enemy.get_flat_hit_point(at) - at
		near.y = 0.0
		if near.length() > OUR_BLAST:
			continue
		var away := enemy.global_position - at
		away.y = 0.0
		enemy.take_damage(DamageInfo.new(stone_damage(enemy, near.length()), Enums.DamageType.PHYSICAL, self,
				OUR_PUSH, away.normalized()))
	_shake()


## A stone has come down. A co-op client's shake is the server's, told to it.
func _shake() -> void:
	if not CoopMode.is_client():
		EventBus.screen_shake_requested.emit(0.2, &"inferno_siege")


#region Co-op
## Client: asks the server for something to do with this thrower.
func _ask(verb: StringName, other := &"") -> void:
	_left_for = ANSWER_TIME if verb == CoopField.LEAVE else 0.0
	CoopMode.ask(CoopProtocol.Ask.THROWER, CoopField.number_of(self), verb, other)


## Server: a player asks. slot is who that is to the others.
func take_ask(hero: Node3D, slot: int, verb: StringName, at: Vector3) -> void:
	# The player's own clock is a trip ahead or behind.
	if _reload < CLOCK_SLACK:
		_reload = 0.0
	match verb:
		CoopField.TAKE:
			if stage == Stage.READY and _contested <= 0.0 and not has_crew() and _at_it(hero) != null:
				stage = Stage.OURS
				crew = hero
				crew_slot = slot
				_sound(&"siege_take")
				aim = global_position + global_basis.x * MIN_RANGE
		CoopField.LEAVE:
			if crew == hero:
				_let_go()
		CoopField.THROW:
			if crew == hero:
				var way := (at - global_position) * Vector3(1.0, 0.0, 1.0)
				if way.length_squared() > 0.01:
					# As _aim_spot: within reach. A lock on something in the sky keeps its height.
					aim = global_position * Vector3(1.0, 0.0, 1.0) + way.normalized() * clampf(way.length(), MIN_RANGE, MAX_RANGE) + Vector3.UP * at.y
					fire()
		CoopField.LOOSE:
			if crew == hero and stage == Stage.OURS and ready_to_loose():
				stones -= 1
				_in_air += 1
				_reload = RELOAD
				_bolts.append(0.0)
				aim = global_position + at * Vector3(1.0, 0.0, 1.0)
				_swing_loose()
				CoopMode.tell(["thrower", CoopField.number_of(self), CoopField.LOOSE, at, slot])
		CoopField.HIT, CoopField.HEAD, CoopField.MISS:
			if _bolts.is_empty():
				return
			_bolts.pop_front()
			var target := Sight.target_for(get_tree())
			if verb == CoopField.MISS:
				_impact(at * Vector3(1.0, 0.0, 1.0), true, true)
			else:
				_sound(&"siege_impact")
				if target != null:
					target.take_stone(self, verb == CoopField.HEAD)
			_spend_the_last()


## Server: a player who has gone never says where the stone came down.
func _lose_bolts(delta: float) -> void:
	for i in range(_bolts.size() - 1, -1, -1):
		_bolts[i] += delta
		if _bolts[i] > BOLT_LOST:
			_bolts.remove_at(i)
			_spend_the_last()


## Client: something to see that the server did with it.
func show_ask(verb: StringName, at: Vector3, slot := -1) -> void:
	match verb:
		CoopField.THROW:
			_swing_ours(at)
		CoopField.THEIRS:
			_throw(at)
		CoopField.LOOSE:
			# Whoever loosed it has seen it fly already.
			if slot != CoopMode.seat:
				_swing_loose()
				var shot := preload("res://levels/inferno/sight/siege_sight.tres") as Sight.Settings
				var bolt := _make_bolt(global_position + Vector3.UP * shot.eye_height, at, shot.gravity, shot.hit_scale)
				# Only a picture here: the machine of the one who loosed it says what it meets.
				bolt.target = Sight.target_for(get_tree())
				bolt.struck.connect(_show_strike.unbind(1))
				bolt.landed.connect(_show_impact.bind(true))
				get_parent().add_child(bolt)


## Server: what every player has to know of it, for follow().
func pack() -> Array:
	return [stage, stones, load_size, progress, ready_wave - wave, _mend_left, _mend_whole, crew_slot, rotation.y, _contested > 0.0]


## Client: as the server has it. is_first: nothing was said of it before, so what it is now did not happen just now.
func follow(state: Array, is_first := false) -> void:
	var was := stage
	stage = state[0]
	if _reload <= 0.0:
		stones = state[1]
	load_size = state[2]
	progress = state[3]
	ready_wave = wave + int(state[4])
	_mend_left = state[5]
	_mend_whole = state[6]
	crew_slot = state[7]
	_contested = 0.6 if state[9] else 0.0
	if stage == Stage.BROKEN and was != Stage.BROKEN:
		if not is_first:
			_fall_apart()
	elif was == Stage.BROKEN and stage == Stage.READY:
		_loaded.visible = true
		if not is_first:
			_flash_mended()
	if not manned:
		rotation.y = lerp_angle(rotation.y, state[8], 0.5)
	if crew_slot == CoopMode.seat and stage == Stage.OURS and not manned:
		if stones <= 0 or _left_for > 0.0:
			return
		var hero := _hero_at_it()
		if hero == null:
			_let_go()
			return
		_man(hero)
		_knot_wait = 0.0
		aim = _aim_spot(hero)
		if stones == load_size:
			EventBus.alert_requested.emit(int(Enums.AlertTier.T1), &"inferno.event.catapult_manned", {})
	elif crew_slot != CoopMode.seat and manned:
		_leave()
#endregion


## The wreck while broken (until the sappers have it most of the way up), the whole engine otherwise;
## the flag says whose it is, the words what can be done with it.
func _show() -> void:
	var standing := stage != Stage.BROKEN or progress > 0.6
	_whole.visible = standing
	_broken.visible = not standing
	_smoke.emitting = stage == Stage.BROKEN
	# Seen from the seat the words and the ring would fill the sight.
	_label.visible = _sight == null
	_ring.visible = _sight == null and ((stage == Stage.READY and _contested <= 0.0) or manned)
	_ring_paint.albedo_color = AIM_COLOUR if manned else Color(0.35, 0.7, 1.0)
	_flag.visible = standing
	_flag.material_override = _theirs if stage == Stage.THEIRS else _ours
	var working := (stage == Stage.READY or stage == Stage.BROKEN) and (_contested > 0.0 or progress > 0.0)
	if working:
		_say(tr(&"inferno.catapult.seize" if stage == Stage.READY else &"inferno.catapult.repair")
				% floori(progress * 100.0), Color(1.0, 0.45, 0.3))
		_fill_bar(progress, Color(1.0, 0.4, 0.15))
		return
	_fill_bar(-1.0, Color.WHITE)
	match stage:
		Stage.READY:
			if _hero_at_it() == null:
				_say(tr(&"inferno.catapult.idle") % stones, Color(0.6, 0.85, 1.0))
			else:
				var prompt := TownMarkers.interact_text(INTERACT, tr(&"inferno.catapult.use"), &"phone.interact.thrower")
				_say("%s\n%s" % [prompt, tr(&"inferno.catapult.idle") % stones], AIM_COLOUR)
		Stage.OURS:
			var keys := "" if PhoneInput.enabled else TownMarkers.interact_text(INTERACT, tr(&"inferno.catapult.leave"), &"")
			_say("%s\n%s" % [tr(&"inferno.catapult.ours") % stones, keys], AIM_COLOUR)
		Stage.BROKEN:
			if _mend_left > 0.0:
				_say(tr(&"inferno.catapult.mending") % ceili(_mend_left), Color(0.7, 0.64, 0.6))
				_fill_bar(1.0 - _mend_left / _mend_whole, Color(0.55, 0.8, 1.0))
			else:
				_say(tr(&"inferno.catapult.broken") % maxi(1, ready_wave - wave), Color(0.7, 0.64, 0.6))
		Stage.THEIRS:
			_say(tr(&"inferno.catapult.theirs"), Color(1.0, 0.35, 0.25))


func _say(text: String, colour: Color) -> void:
	_label.text = text
	_label.modulate = colour


func _make_label(height: float) -> Label3D:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 48
	label.outline_size = 16
	label.pixel_size = 0.01
	label.position.y = height
	add_child(label)
	return label


func _make_bar(colour: Color, order: int) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = BAR
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.no_depth_test = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.render_priority = order
	material.albedo_color = colour
	var bar := MeshInstance3D.new()
	bar.mesh = quad
	bar.material_override = material
	bar.position.y = 3.9
	add_child(bar)
	return bar


## Fills the bar from its left end; a negative share hides it.
func _fill_bar(share: float, colour: Color) -> void:
	_bar_back.visible = share >= 0.0
	_bar.visible = share > 0.0
	if share <= 0.0:
		return
	var quad := _bar.mesh as QuadMesh
	quad.size = Vector2(BAR.x * minf(share, 1.0), BAR.y * 0.7)
	quad.center_offset.x = (quad.size.x - BAR.x) / 2.0
	(_bar.material_override as StandardMaterial3D).albedo_color = colour


## The ground to stand in to take it.
func _make_ring() -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = USE_RADIUS - 0.16
	torus.outer_radius = USE_RADIUS
	torus.rings = 48
	torus.ring_segments = 3
	_ring_paint = Stones.paint(Color(0.35, 0.7, 1.0))
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = _ring_paint
	ring.scale.y = 0.2
	ring.position.y = 0.06
	add_child(ring)
	return ring


## The arc of the flight as a row of stones and the landing mark under it. Both stay put on the
## field while the machine turns.
func _make_preview() -> void:
	_aim_paint = Stones.paint(AIM_COLOUR)
	var bead := SphereMesh.new()
	bead.radius = 0.13
	bead.height = 0.26
	bead.radial_segments = 6
	bead.rings = 3
	var beads := MultiMesh.new()
	beads.transform_format = MultiMesh.TRANSFORM_3D
	beads.mesh = bead
	beads.instance_count = DOTS
	_dots = MultiMeshInstance3D.new()
	_dots.multimesh = beads
	_dots.material_override = _aim_paint
	_dots.top_level = true
	_dots.visible = false
	add_child(_dots)
	_mark = Stones.mark(_aim_paint, OUR_BLAST)
	_mark.top_level = true
	_mark.visible = false
	add_child(_mark)
	_reach = _make_reach()
	_reach.top_level = true
	_reach.visible = false
	add_child(_reach)


## A dashed line on the ground at the farthest a stone goes, only where it crosses the field.
func _make_reach() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dashes := 72
	for i in dashes:
		var from := Vector2.from_angle(TAU * i / dashes)
		var to := Vector2.from_angle(TAU * (i + 0.55) / dashes)
		var middle := Vector2(global_position.x, global_position.z) + from.lerp(to, 0.5) * MAX_RANGE
		if not FIELD.has_point(middle):
			continue
		var corners: Array[Vector2] = [from * (MAX_RANGE - 0.16), from * (MAX_RANGE + 0.16),
				to * (MAX_RANGE + 0.16), to * (MAX_RANGE - 0.16)]
		for k in [0, 1, 2, 0, 2, 3]:
			tool.add_vertex(Vector3(corners[k].x, 0.0, corners[k].y))
	var reach := MeshInstance3D.new()
	reach.mesh = tool.commit()
	reach.material_override = Stones.paint(AIM_COLOUR)
	return reach


func draw_preview() -> void:
	var from := release_point(aim)
	var height := flight_to(aim).y
	_reach.visible = true
	_reach.global_position = Vector3(global_position.x, 0.08, global_position.z)
	_dots.global_transform = Transform3D.IDENTITY
	_dots.visible = true
	for i in DOTS:
		# The beads run along the arc, so it reads as a flight and which way it goes.
		var t := (i + fposmod(_march * 3.0, 1.0)) / DOTS
		_dots.multimesh.set_instance_transform(i, Transform3D(Basis(), arc(from, aim + Vector3.UP * 0.3, height, t)))
	_mark.visible = true
	_mark.global_transform = Transform3D(Basis(Vector3.UP, _march * 0.8), aim + Vector3.UP * 0.1)
	_aim_paint.albedo_color = AIM_COLOUR if _reload <= 0.0 else RELOAD_COLOUR


func _make_smoke() -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.albedo_color = Color(0.17, 0.14, 0.14, 0.85)
	material.albedo_texture = InfernoFx.dot()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = material
	smoke.mesh = quad
	smoke.amount = 14
	smoke.lifetime = 2.4
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.6
	smoke.direction = Vector3.UP
	smoke.spread = 18.0
	smoke.gravity = Vector3.ZERO
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 1.3
	var swell := Curve.new()
	swell.add_point(Vector2(0.0, 0.3))
	swell.add_point(Vector2(0.5, 1.0))
	swell.add_point(Vector2(1.0, 0.0))
	smoke.scale_amount_curve = swell
	smoke.position.y = 1.0
	add_child(smoke)
	return smoke


func _make_body() -> void:
	var form := CylinderShape3D.new()
	form.radius = BODY_RADIUS
	form.height = BODY_HEIGHT
	var shape := CollisionShape3D.new()
	shape.shape = form
	var body := StaticBody3D.new()
	body.collision_mask = 0
	body.position.y = BODY_HEIGHT / 2.0
	body.add_child(shape)
	add_child(body)


func _make_engine() -> void:
	var kit := InfernoKit.new()
	add_child(kit)
	_broken = kit.model("castle/siege-catapult-demolished", Vector3.ZERO, MODEL_SIZE)
	_whole = kit.model("castle/siege-catapult", Vector3.ZERO, MODEL_SIZE)
	_arm = _whole.find_child("catapult", true, false) as Node3D
	# The stone in the cup, at the far end of the arm.
	_loaded = Stones.stone(0.16)
	_loaded.position = Vector3(-1.25, 0.14, 0.0)
	_arm.add_child(_loaded)
	_theirs = kit.shine(Color(1.0, 0.18, 0.06), 1.2)
	_ours = kit.shine(Color(0.35, 0.7, 1.0), 1.2)
	kit.rod(Vector3(-1.4, 0.0, 1.7), Vector3(-1.4, 3.4, 1.7), 0.09, 0.07, kit.toon(Color(0.2, 0.15, 0.16), 0.4))
	_flag = kit.box(Vector3(1.0, 0.7, 0.06), Vector3(-0.9, 3.0, 1.7), _ours)
