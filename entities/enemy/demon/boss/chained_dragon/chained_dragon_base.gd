class_name ChainedDragonBase
extends DemonBoss
## What the moves of the Chained Dragon are made with: chains drawn for the running move, things it lays for longer,
## blows that last, and running through the commander. The dragon itself is ChainedDragon.

const LINKS := preload("res://entities/enemy/demon/boss/chained_dragon/dragon_links.tscn")
const MARK := preload("res://entities/enemy/demon/boss/chained_dragon/dragon_mark.gd")
const MIST := preload("res://art/vfx/demon_mist.gd")
const SHARDS := preload("res://art/vfx/dragon_shards.gd")
const LINK_LOOK := preload("res://art/materials/chained_dragon_links.tres")
const SPARK_LOOK := preload("res://art/materials/demon_ember.tres")
## Hot chains that show under the fire of its breath.
const FIRE_CHAINS := preload("res://art/materials/chained_dragon_fire_chains.tres")
## Metres left between its middle and the commander when it stops before it, or hauls it in.
const JAW_ROOM := 4.8

## Called every tick of the running move, with its game seconds.
var _each_tick := Callable()
## Pictures of the running move, gone with it; and what it laid for longer, which goes only when it is cut short.
var _lent: Array[Node] = []
var _laid: Array[Node] = []
## Its collision layer and mask while it runs through the commander, null otherwise.
var _solid: Variant = null
## The blow that lands right now: a move may strike with the numbers of another.
var _landing: DemonBossMove


## The numbers of its own; plain defaults for one built without them.
func own() -> ChainedDragonData:
	var mine := data as ChainedDragonData
	return mine if mine != null else ChainedDragonData.new()


## A point of its own space on the field, up where its model floats.
func joint(local: Vector3) -> Vector3:
	return global_transform * local + Vector3.UP * lift


func _tick_move(delta: float) -> void:
	super(delta)
	if move != null and _each_tick.is_valid():
		_each_tick.call(delta)


func land(area: DemonArea, m: DemonBossMove, power: float = 1.0) -> bool:
	_landing = m
	var bled := super(area, m, power)
	_landing = null
	return bled


## Part of a blow that lasts: hits whoever the blow has not hit yet.
func hit_once(area: DemonArea, m: DemonBossMove, blow: DemonStrike) -> void:
	var who := hero()
	var before := _hero_hp(who)
	blow.spared.append_array(blow.land_in(get_tree(), area))
	burst(area)
	if who != null and _hero_hp(who) < before:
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


func burst(area: DemonArea) -> void:
	var m := _landing if _landing != null else move
	var spikes := BURST.instantiate() as DemonBurst
	get_parent().add_child(spikes)
	var burning := m != null and m.pool_seconds > 0.0 and own().fire_material != null
	spikes.burst(area, own().fire_material if burning else boss().blow_material, look_of_fx(), m.strength if m != null else 1.0)


## The shake is that of the blow, not of the move it belongs to.
func _sound_blow() -> void:
	if _landing == null or _landing == move:
		super()
		return
	EventBus.sfx_requested.emit(&"enemy_siege", global_position, -1)
	if _landing.shake > 0.0:
		EventBus.screen_shake_requested.emit(_landing.shake, &"boss")


## Its fire stops short of the barrier, goes out with a breath cut short, and dies with the dragon.
func lay_pool(area: DemonArea, m: DemonBossMove, seconds: float = -1.0) -> DemonPool:
	var ground := area
	if area.shape == DemonArea.Shape.LINE:
		ground = DemonArea.line(area.origin, area.way, minf(area.reach, maxf(1.0, clear_way(area.way, area.reach))), area.width)
	var pool := super(ground, m, seconds)
	pool.material_overlay = FIRE_CHAINS
	_things.append(pool)
	_laid.append(pool)
	return pool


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


## Links of a broken chain fly off and clatter to the ground. They go by themselves, whatever becomes of the dragon.
func fling_links(spots: Array[Vector3], push: Vector3, spray: float, look: Material = LINK_LOOK) -> void:
	var link := BoxMesh.new()
	link.size = Vector3(0.36, 0.12, 0.6)
	var wreck := SHARDS.new()
	get_parent().add_child(wreck)
	wreck.fling(spots, link, look, push, spray)
	wreck.raise_dust(look_of_fx())


## A few sparks where iron scrapes over the ground.
func _spark(at: Vector3) -> void:
	var spark := BoxMesh.new()
	spark.size = Vector3(0.09, 0.09, 0.28)
	var spots: Array[Vector3] = [at, at, at, at]
	var sparks := SHARDS.new()
	sparks.life = 0.45
	get_parent().add_child(sparks)
	sparks.fling(spots, spark, SPARK_LOOK, Vector3.UP * 2.5, 2.5)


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


func _forget_move() -> void:
	super()
	_stand_firm()
	_take_back()


func _after_move(_done: DemonBossMove) -> void:
	_laid.clear()


func _on_cut(_cut: DemonBossMove) -> void:
	_free_all(_laid)
