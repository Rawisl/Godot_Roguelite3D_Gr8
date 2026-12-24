class_name ChainedDragonBase
extends DemonBoss
## What the moves of the Chained Dragon are made with: chains drawn for the running move, things it lays for longer,
## blows that last, and running through the commander. The dragon itself is ChainedDragon.

const LINKS := preload("res://entities/enemy/demon/boss/chained_dragon/dragon_links.tscn")
const MARK := preload("res://entities/enemy/demon/boss/chained_dragon/dragon_mark.gd")
const CHARGE := preload("res://art/materials/iron_charge.tres")
const LINK_LOOK := preload("res://art/materials/chained_dragon_links.tres")
const SMOULDER := preload("res://entities/enemy/demon/boss/chained_dragon/dragon_smoulder.gd")
const VOICE := preload("res://audio/chained_dragon_sfx.gd")
## What a blow does to the ground, by its move: spikes and how tall they are, slabs and stones. None: only its dust.
const GROUND: Dictionary[StringName, Array] = {
	&"chain_lunge": [3, 0.8, 4, 6], &"chain_sweep": [8, 0.9, 6, 10], &"chain_stakes": [0, 0.0, 3, 5], &"chain_hook": [0, 0.0, 2, 3],
	&"hook_bite": [5, 0.9, 5, 8], &"break_leg_chain": [22, 1.5, 14, 22], &"rush": [7, 1.35, 3, 5], &"rush_lash": [0, 0.0, 6, 9],
	&"break_wing_chain": [8, 1.1, 8, 14], &"dive": [24, 1.7, 16, 26], &"roar_slam": [6, 1.1, 5, 8], &"roar_bite": [2, 0.7, 3, 5], &"roar_sweep": [4, 0.8, 4, 8],
}
## Trauma of a blow on the ground from which on it lights up the ground too.
const LIT_FROM := 0.35
## Metres left between its middle and the commander when it stops before it, or hauls it in.
const JAW_ROOM := 3.9

## Called every tick of the running move, with its game seconds.
var _each_tick := Callable()
## Pictures of the running move, gone with it; and what it laid for longer, which goes only when it is cut short.
var _lent: Array[Node] = []
var _laid: Array[Node] = []
## Its collision layer and mask while it runs through the commander, null otherwise.
var _solid: Variant = null
var _voice: VOICE
var _body: ChainedDragonModel
## The blow that lands right now: a move may strike with the numbers of another.
var _landing: DemonBossMove


## The numbers of its own; plain defaults for one built without them.
func own() -> ChainedDragonData:
	var mine := data as ChainedDragonData
	return mine if mine != null else ChainedDragonData.new()


## Its body, null for a dragon built without one.
func body() -> ChainedDragonModel:
	if not is_instance_valid(_body):
		_body = null
		for model in find_children("*", "Node3D", true, false):
			if model is ChainedDragonModel:
				_body = model
				break
	return _body


## A place on its body as it stands this moment: see ChainedDragonModel.MARKS.
func spot(at: String) -> Vector3:
	var model := body()
	return model.mark(at).global_position if model != null else global_position + Vector3.UP * 2.5


## Plays one of its own sounds.
func sound(cue: StringName, pitch: float = 1.0) -> void:
	if not is_instance_valid(_voice):
		if not is_inside_tree():
			return
		_voice = VOICE.new()
		_voice.setup(self)
		get_parent().add_child(_voice)
	_voice.play_cue(cue, pitch)


func _tick_move(delta: float) -> void:
	super(delta)
	if move != null and _each_tick.is_valid():
		_each_tick.call(delta)


func land(area: DemonArea, m: DemonBossMove, power: float = 1.0) -> bool:
	_landing = m
	var bled := super(area, m, power)
	_landing = null
	return bled


## The later rounds of a move come harder than its first.
func _feel_blow(m: DemonBossMove, area: DemonArea, bled: bool) -> void:
	feel(m.id, bled, middle_of(area), m.strength / move.strength if move != null and move.id == m.id else 1.0)


## Part of a blow that lasts: hits whoever the blow has not hit yet.
func hit_once(area: DemonArea, m: DemonBossMove, blow: DemonStrike) -> void:
	var who := hero()
	var before := _hero_hp(who)
	blow.spared.append_array(blow.land_in(get_tree(), area))
	burst(area)
	if who != null and _hero_hp(who) < before:
		feel(m.id, true)
		_afflict(who, m)


func _way_to(who: Node3D) -> Vector3:
	var way := (who.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	return way.normalized() if way.length_squared() > 0.01 else _facing()


## Its hook stops the commander before its jaws instead of dragging it through.
func _afflict(who: Node3D, m: DemonBossMove) -> void:
	if m.pull <= 0.0:
		super(who, m)
		return
	var way := minf(m.pull, _flat_distance_to(who) - JAW_ROOM)
	if way > 0.0:
		who.call(&"apply_pull", global_position, way * 2.0 / PULL_TIME, PULL_TIME)


## Hits the commander where it stands and nothing else. True when it bled.
func hit_hero(who: Node3D, power: float) -> bool:
	var blow := strike_of(power)
	for node in get_tree().get_nodes_in_group(&"tower") + get_tree().get_nodes_in_group(&"fortress"):
		blow.spared.append(node as Node3D)
	var before := _hero_hp(who)
	blow.land(get_tree(), who.global_position * Vector3(1.0, 0.0, 1.0), 0.3)
	return _hero_hp(who) < before


## The blow that lands now, or the running move.
func _blow_now() -> DemonBossMove:
	return _landing if _landing != null else move


func burst(area: DemonArea) -> void:
	var m := _blow_now()
	if m == null:
		IronImpact.strike(get_parent(), area, look_of_fx(), 0.7).stones(3, 5)
		return
	if m.pool_seconds > 0.0:
		return
	var ground: Array = GROUND.get(m.id, [])
	if ground.is_empty():
		IronDust.burst(get_parent(), area.origin, minf(area.reach, 3.0), 0.7, look_of_fx())
		return
	var impact := IronImpact.strike(get_parent(), area, look_of_fx(), m.strength).stones(ground[2], ground[3])
	if ground[0] > 0:
		impact.spikes(ground[0], ground[1])
	var cue := own().feel.find_cue(m.id) if own().feel != null else null
	if cue != null and cue.strength(false) >= LIT_FROM:
		impact.light()


## Only the sound: how hard it is felt depends on whether it hit (_feel_blow).
func _sound_blow() -> void:
	EventBus.sfx_requested.emit(&"enemy_siege", global_position, -1)


## Its fire stops short of the barrier, goes out with a breath cut short, and dies with the dragon.
func lay_pool(area: DemonArea, m: DemonBossMove, seconds: float = -1.0) -> DemonPool:
	var ground := area
	if area.shape == DemonArea.Shape.LINE:
		ground = DemonArea.line(area.origin, area.way, minf(area.reach, maxf(1.0, clear_way(area.way, area.reach))), area.width)
	var pool := super(ground, m, seconds)
	_smoulder(pool, ground, seconds if seconds >= 0.0 else m.pool_seconds)
	_things.append(pool)
	_laid.append(pool)
	return pool


## Embers off scorched ground while it burns, and dust out of it as it goes cold.
func _smoulder(pool: DemonPool, ground: DemonArea, seconds: float) -> void:
	var smoke := SMOULDER.new()
	pool.add_child(smoke)
	smoke.burn(ground, seconds, look_of_fx())


func _lay(thing: Node3D, at: Vector3) -> void:
	place(thing, at)
	_laid.append(thing)


func _lend_links(look: Material = null) -> DragonLinks:
	var links := LINKS.instantiate() as DragonLinks
	if look != null:
		links.material_override = look
	place(links, feet())
	_lent.append(links)
	return links


## A flat sign on the ground, gone with the running move.
func _lend_mark(look: Material, at: Vector3, radius: float, seconds: float) -> MARK:
	var spot := MARK.new()
	place(spot, at)
	_lent.append(spot)
	spot.lay(look, radius, seconds)
	return spot


## Links of a broken chain fly off, every cluster of them another way, and clatter to the ground. They go by themselves,
## whatever becomes of the dragon.
func fling_links(spots: Array[Vector3], push: Vector3, spray: float, look: Material = LINK_LOOK, size: float = 1.0, clusters: int = 3) -> void:
	var hot := 1.0 if look == LINK_LOOK else 0.0
	var links := IronDebris.fling(get_parent(), spots, IronShapes.link(), look, push, spray, size, clusters, 0.06, hot)
	links.clattered.connect(_clatter)
	var splinters: Array[Vector3] = []
	for i in mini(spots.size(), 12):
		splinters.append(spots[i])
	IronDebris.fling(get_parent(), splinters, IronShapes.shard(), look, push * 1.2, spray * 1.3, size * 0.45, clusters, 0.05, hot)


func _clatter(at: Vector3, speed: float) -> void:
	if speed < 4.0:
		return
	sound(&"chain_impact", randf_range(0.85, 1.2))
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, at, Vector3.UP, 3, look_of_fx(), 4.0, 70.0)


## Sparks where iron scrapes over the ground.
func scrape(at: Vector3, way: Vector3) -> void:
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, at, (way + Vector3.UP * 0.45).normalized(), 5, look_of_fx(), 9.0, 22.0)
	IronDust.puff(get_parent(), IronDust.Kind.HIGH, at, 0.2, 3, look_of_fx(), 2.5, way)


func _take_back() -> void:
	_each_tick = Callable()
	_free_all(_lent)


static func _free_all(things: Array[Node]) -> void:
	for thing: Variant in things:
		if not is_instance_valid(thing) or (thing as Node).is_queued_for_deletion():
			continue
		if thing is DragonCage:
			(thing as DragonCage).open()
		else:
			(thing as Node).queue_free()
	things.clear()


## It runs through the commander without shoving it along; the sword still reaches it.
func _pass_through() -> void:
	if _solid != null:
		return
	_solid = Vector2i(collision_layer, collision_mask)
	collision_layer = 0
	collision_mask = 1


func _stand_firm() -> void:
	if _solid == null:
		return
	collision_layer = _solid.x
	collision_mask = _solid.y
	_solid = null


## Its own fire in place of the ball every demon has.
func charge_on(part_name: String, seconds: float, size: float = 1.0, offset := Vector3.ZERO) -> void:
	var before := _charges.size()
	super(part_name, seconds, size, offset)
	if _charges.size() > before or not _charges.is_empty():
		var charge := _charges[-1]
		charge.material_override = CHARGE
		charge.remove_meta(ShaderParams.OWNED_META)
		look_of_fx().paint(charge)


func take_pose(pose_name: StringName, windup: float) -> void:
	super(pose_name, windup)
	if body() != null:
		body().act(pose_name, windup)


func show_blow() -> void:
	super()
	if body() != null:
		body().strike()


func _forget_move() -> void:
	super()
	if body() != null:
		body().let_go()
		body().cool_down()
		body().chains.rest()
	_stand_firm()
	_take_back()


func _after_move(_done: DemonBossMove) -> void:
	_laid.clear()


func _on_cut(_cut: DemonBossMove) -> void:
	_free_all(_laid)
