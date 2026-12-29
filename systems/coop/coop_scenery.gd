class_name CoopScenery
extends Node
## What units leave in the world besides themselves, shown on the clients too: thrown bombs, rains of arrows,
## guards, bursts over the ground. The server's own objects do the harm; the copies only play.
## On the server the objects are ticked from here with the relay muted, because a copy makes its own
## warnings and sounds.

## Objects that run by themselves once set up: all their plain fields travel.
const PROPS: Array[String] = ["res://entities/enemy/skills/arrow_rain.gd", "res://entities/enemy/skills/thrown_bomb.gd",
	"res://entities/enemy/skills/fire_pool.gd", "res://entities/enemy/skills/rider_phantom.gd",
	"res://entities/enemy/skills/shot_tracer.gd"]
## Things a unit wears while it uses a skill, made with build(size).
const WORN: Array[String] = ["res://entities/enemy/skills/guard_shield.gd", "res://entities/enemy/skills/holy_ground.gd"]
## Scripts whose static functions draw one effect each, by the name they give themselves (CoopMode.echo). They travel as
## their place in this list.
const ECHOED: Dictionary[StringName, String] = {
	&"demon_beam": "res://art/vfx/demon/demon_beam.gd",
	&"demon_charge": "res://art/vfx/demon/demon_charge.gd",
	&"demon_dust": "res://art/vfx/demon/demon_dust.gd",
	&"demon_impact": "res://art/vfx/demon/demon_impact.gd",
	&"demon_sweep": "res://art/vfx/demon/demon_sweep.gd",
	&"abyss_blade": "res://art/vfx/abyss/abyss_blade.gd",
	&"abyss_blaze": "res://art/vfx/abyss/abyss_blaze.gd",
	&"abyss_fire": "res://art/vfx/abyss/abyss_fire.gd",
	&"abyss_flash": "res://art/vfx/abyss/abyss_flash.gd",
	&"abyss_rupture": "res://art/vfx/abyss/abyss_rupture.gd",
	&"abyss_scar": "res://art/vfx/abyss/abyss_scar.gd",
	&"abyss_shock": "res://art/vfx/abyss/abyss_shock.gd",
	&"abyss_sparks": "res://art/vfx/abyss/abyss_sparks.gd",
	&"dragon_blaze": "res://art/vfx/dragon/dragon_blaze.gd",
	&"dragon_breath": "res://art/vfx/dragon/dragon_breath.gd",
	&"dragon_flame": "res://art/vfx/dragon/dragon_flame.gd",
	&"dragon_gust": "res://art/vfx/dragon/dragon_gust.gd",
	&"dragon_halo": "res://art/vfx/dragon/dragon_halo.gd",
	&"dragon_haze": "res://art/vfx/dragon/dragon_haze.gd",
	&"dragon_omen": "res://art/vfx/dragon/dragon_omen.gd",
	&"dragon_portal": "res://art/vfx/dragon/dragon_portal.gd",
	&"dragon_rift": "res://art/vfx/dragon/dragon_rift.gd",
	&"dragon_ring": "res://art/vfx/dragon/dragon_ring.gd",
	&"dragon_slash": "res://art/vfx/dragon/dragon_slash.gd",
	&"dragon_smoke": "res://art/vfx/dragon/dragon_smoke.gd",
	&"dragon_streams": "res://art/vfx/dragon/dragon_streams.gd",
	&"iron_debris": "res://art/vfx/iron/iron_debris.gd",
	&"iron_dust": "res://art/vfx/iron/iron_dust.gd",
	&"iron_impact": "res://art/vfx/iron/iron_impact.gd",
	&"iron_spikes": "res://art/vfx/iron/iron_spikes.gd",
	&"iron_vents": "res://art/vfx/iron/iron_vents.gd",
	&"iron_wave": "res://art/vfx/iron/iron_wave.gd",
	&"umbra_fall": "res://art/vfx/umbra/umbra_fall.gd",
	&"umbra_rush": "res://art/vfx/umbra/umbra_rush.gd",
	&"umbra_scraps": "res://art/vfx/umbra/umbra_scraps.gd",
	&"umbra_shade": "res://art/vfx/umbra/umbra_shade.gd",
	&"umbra_slash": "res://art/vfx/umbra/umbra_slash.gd",
	&"umbra_smoke": "res://art/vfx/umbra/umbra_smoke.gd",
	&"umbra_spikes": "res://art/vfx/umbra/umbra_spikes.gd",
	&"umbra_tear": "res://art/vfx/umbra/umbra_tear.gd",
	&"umbra_thread": "res://art/vfx/umbra/umbra_thread.gd",
	&"umbra_wave": "res://art/vfx/umbra/umbra_wave.gd",
	&"blood_cloud": "res://art/vfx/blood/blood_cloud.gd",
	&"blood_column": "res://art/vfx/blood/blood_column.gd",
	&"blood_portal": "res://art/vfx/blood/blood_portal.gd",
	&"blood_puddle": "res://art/vfx/blood/blood_puddle.gd",
	&"blood_slash": "res://art/vfx/blood/blood_slash.gd",
	&"blood_spikes": "res://art/vfx/blood/blood_spikes.gd",
	&"blood_splash": "res://art/vfx/blood/blood_splash.gd",
	&"blood_spray": "res://art/vfx/blood/blood_spray.gd",
	&"blood_wave": "res://art/vfx/blood/blood_wave.gd",
	&"brood_breath": "res://art/vfx/brood/brood_breath.gd",
	&"brood_fire": "res://art/vfx/brood/brood_fire.gd",
	&"brood_glow": "res://art/vfx/brood/brood_glow.gd",
	&"brood_orb": "res://art/vfx/brood/brood_orb.gd",
	&"brood_ribbon": "res://art/vfx/brood/brood_ribbon.gd",
	&"egg_shards": "res://art/vfx/brood/egg_shards.gd",
	&"enemy_move_fx": "res://art/vfx/enemy_move_fx.gd",
	&"cave_fx": "res://levels/cave/enemies/cave_fx.gd",
	&"ice_rubble": "res://levels/cave/enemies/ice_rubble.gd",
	&"inferno_fx": "res://levels/inferno/enemies/inferno_fx.gd",
	&"blow_fx": "res://levels/inferno/enemies/blow_fx.gd",
	&"demon_mark": "res://entities/enemy/demon/demon_mark.gd",
	&"soul_wisp": "res://systems/darkness/soul_wisp.gd",
	&"centipede_flair": "res://art/vfx/centipede_flair.gd"
}
## What draws with the scripts above and is shown on the clients in its own way, or runs there as well.
const DRAWN_THERE: Array[String] = ["res://entities/enemy/demon/demon_burst.gd", "res://entities/enemy/demon/demon_pool.gd",
	"res://entities/enemy/demon/boss/brood_queen/brood_queen_death.gd", "res://entities/enemy/demon/boss/chained_dragon/dragon_death.gd",
	"res://entities/enemy/demon/boss/abyss_duelist/duelist_fall.gd", "res://entities/enemy/demon/boss/demon_lord/lord_death.gd",
	"res://entities/enemy/demon/boss/sacrifice_hierophant/fallen_scythe.gd",
	"res://levels/inferno/bosses/boss_stage.gd", "res://levels/inferno/bosses/boss_moves.gd", "res://levels/inferno/bosses/moves_hoa_son.gd",
	"res://levels/inferno/bosses/moves_tan_ky.gd", "res://levels/inferno/bosses/moves_thiet_quyen.gd",
	"res://levels/inferno/bosses/moves_vac_lua.gd", "res://levels/inferno/bosses/moves_xich_kiem.gd",
	"res://levels/inferno/bosses/dragon_fight_moves.gd"]
## What a boss's model, its chains or itself is told to do by a call (CoopMode.act_out), and those of it that come anew
## each tick.
const LIMB_CALLS: Array[StringName] = [&"act", &"strike", &"let_go", &"flinch", &"light_up", &"paint_light", &"set_rim", &"aim", &"cover",
	&"uncover", &"open_brood", &"throw_egg", &"fidget", &"gallop", &"strain", &"heat", &"cool_down", &"breathe_out", &"dive", &"emerge",
	&"shatter", &"gather", &"lights_out", &"stagger", &"jolt", &"heat_up", &"rest", &"tremble", &"whirl", &"throw_back", &"drag", &"lash",
	&"draw_back", &"throw_at", &"sound", &"melt", &"take_shape", &"say", &"hear", &"_leave_ghost", &"_glow_blade"]
const EACH_TICK: Array[StringName] = [&"aim", &"strain", &"heat", &"tremble"]
const LIMB_EVERY := 4
## A unit falls with this function on both sides.
const FALL := "_play_death_anim"
const HIT_FUNCTIONS: Array[String] = ["_landed", "_strike"]
## Frames of the stack before whoever asked for an effect: two of this script, CoopMode and the maker.
const MAKER_FRAMES := 4
## Seconds the stand-in for a body that only exists on the server stays (the mouth a breath comes from).
const SPOT_SECONDS := 10.0
## Seconds a tear of the Shadow Dragon stands open and takes to shut, and seconds its breath pours.
const TEAR_SECONDS := 1.4
const TEAR_SHUTS := 0.3
const FALL_SECONDS := 2.0
const GroundSign := preload("res://entities/enemy/demon/demon_ground_sign.gd")
const POOL := preload("res://entities/enemy/poison_pool.tscn")
const LOST := ["@lost"]
## Metres a second a crack runs on a client, as BossData.split_speed.
const SPLIT_SPEED := 42.0
const WardBubble := preload("res://entities/enemy/skills/ward_bubble.gd")

## Server: something to show, as plain values for CoopProtocol.show.
signal shown(what: Array)

var relay: CoopRelay
var id_of: Callable
var unit_of: Callable
## Client: the commander or the ally that is player slot here, null without one.
var hero_of: Callable
## Client: where the copies go.
var holder: Node3D
var _running: Array[Node] = []
## Server: the demon bosses on the field. One that has fallen shows its own end on every machine.
var _bosses: Array[DemonBoss] = []
var _things := CoopThings.new()
## Calls that come each tick: [limb, method, first argument if it is a name] -> the message, and the one last sent.
var _due := {}
var _sent := {}


func _init() -> void:
	_things.scenery = self
	add_child(_things)


#region Server
func watch() -> void:
	get_tree().node_added.connect(_on_node_added)


## A boss's own: a pool of poison and a crack running over the ground.
func _show_pool(node: Variant) -> void:
	if not is_instance_valid(node):
		return
	var pool := node as PoisonPool
	shown.emit(["pool", _id(pool._source) if is_instance_valid(pool._source) else 0, pool.global_position, pool.rotation.y,
			pool._data.pool_radius, pool._life_left, pool.trail])


func _show_split(node: Variant) -> void:
	if not is_instance_valid(node):
		return
	var split := node as GroundSplit
	shown.emit(["split", split.global_position, split.rotation.y, split.size])


func echo(maker: StringName, method: StringName, args: Array) -> void:
	if relay.muted or _is_drawn_there():
		return
	var plain := args.map(pack)
	if not plain.any(func(value: Variant) -> bool: return value is Array and value == LOST):
		shown.emit(["fx", ECHOED.keys().find(maker), method, plain])


## The same for a thing that runs by itself. A function that begins with the one it stands in for says so once.
func repeat(thing: Node3D, method: StringName, args: Array) -> void:
	if relay.muted or _is_drawn_there() or get_stack().slice(MAKER_FRAMES - 1).any(func(frame: Dictionary) -> bool: return frame["function"] == method):
		return
	_things.repeat(thing, method, args)


func act_out(limb: Node, method: StringName, args: Array) -> void:
	if relay.muted or not limb.is_inside_tree():
		return
	# One such call makes others, and what a copy says by itself is not said twice.
	for frame: Dictionary in get_stack().slice(MAKER_FRAMES - 1):
		var source: String = frame["source"]
		if frame["function"] in LIMB_CALLS or source.ends_with("_model.gd") or source in CoopThings.BY_CALLS or source in CoopThings.BY_FIELDS:
			return
	var unit := limb
	while unit != null and not unit is Enemy:
		unit = unit.get_parent()
	# Its end is played on every machine.
	if unit == null or (unit as Enemy).is_dead or _id(unit) == 0:
		return
	var plain := args.map(func(value: Variant) -> Variant: return value if value is float else pack(value))
	if plain.any(func(value: Variant) -> bool: return value is Array and value == LOST):
		return
	var message := ["limb", _pack_node(limb), method, plain]
	if method in EACH_TICK:
		_due[[limb, method, args[0] if args[0] is String else ""]] = message
		return
	shown.emit(message)


func _tell_due() -> void:
	for key: Array in _due:
		if _sent.get(key) != _due[key]:
			_sent[key] = _due[key]
			shown.emit(_due[key])
	_due.clear()


## Somebody new has come.
func tell_anew() -> void:
	_things.tell_anew()


func take_swing(hero: Node3D, direction: Vector3) -> void:
	_things.take_swing(hero, direction)


## Whether something asks for this effect that runs on the clients too: another effect, the model of a boss, or the end of
## a unit.
func _is_drawn_there() -> bool:
	_bosses = _bosses.filter(func(boss: Variant) -> bool: return is_instance_valid(boss))
	var fallen := _bosses.filter(func(boss: DemonBoss) -> bool: return boss.is_dead).map(script_of)
	var stack := get_stack()
	for i in range(MAKER_FRAMES, stack.size()):
		var source: String = stack[i]["source"]
		if source.begins_with("res://art/vfx/") or source.ends_with("_model.gd") or stack[i]["function"] == FALL:
			return true
		if (source in CoopThings.BY_FIELDS or source in CoopThings.BY_CALLS) and not _is_hit(stack):
			return true
		if source in DRAWN_THERE or source in fallen or source in PROPS or source in ECHOED.values():
			return true
	return false


## Whether a thing that runs by itself has met somebody, which its copies never do.
static func _is_hit(stack: Array) -> bool:
	return stack.any(func(frame: Dictionary) -> bool: return frame["function"] in HIT_FUNCTIONS)


## 0 for what the clients do not know.
func _id(unit: Node) -> int:
	return id_of.call(unit) if id_of.is_valid() else 0


static func script_of(node: Node) -> String:
	return (node.get_script() as Script).resource_path


func _on_node_added(node: Node) -> void:
	var script := node.get_script() as Script
	if script == null:
		return
	if node is DemonBoss:
		_bosses.append(node)
	if node is PoisonPool:
		_show_pool.call_deferred(node)
		return
	if node is GroundSplit:
		_show_split.call_deferred(node)
		return
	_things.meet(node)
	if script.resource_path in PROPS:
		# One made by another (the seeds and the fire of a bomb) is made by its copy as well.
		var on_its_own := not relay.muted
		var was_muted := relay.muted
		relay.muted = true
		node.ready.connect(func() -> void: relay.muted = was_muted, CONNECT_ONE_SHOT)
		_running.append(node)
		_start.call_deferred(node, on_its_own)
	elif script.resource_path in WORN and node.get_parent() is Enemy:
		_wear.call_deferred(node)


func _start(node: Variant, on_its_own: bool) -> void:
	if not is_instance_valid(node):
		return
	(node as Node).set_physics_process(false)
	if on_its_own:
		shown.emit(["prop", PROPS.find((node.get_script() as Script).resource_path), _fields_of(node), (node as Node3D).global_position])


func _wear(node: Variant) -> void:
	if not is_instance_valid(node) or not (node as Node).is_inside_tree():
		return
	var which := WORN.find((node.get_script() as Script).resource_path)
	var id: int = _id((node as Node).get_parent())
	shown.emit(["wear", which, id, node.get(&"size")])
	(node as Node).tree_exiting.connect(func() -> void: shown.emit(["shed", which, id]), CONNECT_ONE_SHOT)


func _physics_process(delta: float) -> void:
	if not _due.is_empty() and Engine.get_physics_frames() % LIMB_EVERY == 0:
		_tell_due()
	for i in range(_running.size() - 1, -1, -1):
		var node: Variant = _running[i]
		if not is_instance_valid(node):
			_running.remove_at(i)
			continue
		if (node as Node).is_physics_processing():
			continue
		relay.muted = true
		(node as Node).call(&"tick", delta)
		relay.muted = false


static func _fields_of(node: Node) -> Dictionary:
	var fields := {}
	for property in node.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var value: Variant = node.get(property["name"])
		if value is Object or value is Callable or value is Signal or value == null or value is Dictionary:
			continue
		fields[property["name"]] = value
	return fields


## An argument of an effect as plain values, LOST when it cannot be told.
func pack(value: Variant) -> Variant:
	if value is DemonArea:
		return ["@area", (value as DemonArea).pack()]
	if value is DemonStrike:
		var maker: Variant = (value as DemonStrike)._source.get_ref()
		return ["@strike", _id(maker)] if maker != null else LOST
	if value is DemonBossMove:
		return _pack_move(value)
	if value is DemonFxLook:
		return ["@look", (value as DemonFxLook).pack()]
	if value is DemonBossData:
		for boss: Variant in _bosses:
			if is_instance_valid(boss) and (boss as DemonBoss).data == value:
				return ["@data", _id(boss)]
	if value is Resource:
		return ["@res", (value as Resource).resource_path] if not (value as Resource).resource_path.is_empty() else LOST
	if value is CoopHeroProxy:
		return ["@hero", (value as CoopHeroProxy).slot]
	if value is Node:
		return _pack_node(value)
	if value is Callable:
		return ["@nothing"]
	if value is Object or value is float and is_inf(value):
		return LOST
	if value is Array and (value as Array).is_typed():
		var list := value as Array
		var items := list.map(pack)
		return LOST if items.has(LOST) else ["@list", list.get_typed_builtin(), list.get_typed_class_name(), items]
	return value


func _pack_move(move: DemonBossMove) -> Array:
	for boss: Variant in _bosses:
		if is_instance_valid(boss) and (boss as DemonBoss).boss().find_move(move.id) == move:
			return ["@move", _id(boss), move.id]
	return LOST


## A unit, a named part of one, a spot of the field, or the field itself.
func _pack_node(node: Node) -> Array:
	var unit := node
	while unit != null and not unit is Enemy:
		unit = unit.get_parent()
	if unit == null:
		var body := node as Node3D
		return ["@spot", body.global_position] if body != null and body.is_inside_tree() and body.global_position != Vector3.ZERO else ["@here"]
	var id: int = _id(unit)
	if id == 0:
		return ["@spot", (unit as Node3D).global_position]
	# Parts made in code without a name have another one there.
	while String(unit.get_path_to(node)).contains("@"):
		node = node.get_parent()
	return ["@unit", id, String(unit.get_path_to(node))]
#endregion


#region Client
## unit: the copy of the unit named in what, when it names one.
func show(what: Array) -> void:
	match what[0]:
		"fx":
			_play(what[1], what[2], what[3])
		"limb":
			var limb: Variant = unpack(what[1])
			if limb is Node and what[2] in LIMB_CALLS and (limb as Node).has_method(what[2]):
				var here := (what[3] as Array).map(unpack)
				if not here.any(func(value: Variant) -> bool: return value is Array and value == LOST):
					(limb as Node).callv(what[2], here)
		"thing", "thing_made", "thing_call", "thing_state", "thing_gone":
			_things.show(what)
		"necro":
			_make_necro_burst(what[1], what[2], what[3])
		"sign":
			_lay_sign(what[1], what[2], what[3], what[4])
		"prop":
			_make_prop(what[1], what[2], what[3])
		"wear":
			_put_on(what[1], what[2], what[3])
		"pool":
			_make_pool(what[1], what[2], what[3], what[4], what[5], what[6])
		"split":
			_make_split(what[1], what[2], what[3])
		"burst":
			_make_burst(what[1], what[2], what[3])
		"demon_pool":
			_make_demon_pool(what[1], what[2], what[3])
		"act":
			var actor: Node = unit_of.call(what[1])
			if actor is Enemy and (actor as Enemy).net_link != null:
				(actor as Enemy).net_link.act(what[2], what[3], what[4])
		"state":
			var unit_of_state: Node = unit_of.call(what[1])
			if unit_of_state is Enemy and (unit_of_state as Enemy).net_link != null:
				(unit_of_state as Enemy).net_link.follow(what[2])
		"body", "chains", "pieces":
			var bearer: Node = unit_of.call(what[1])
			if bearer is Enemy and (bearer as Enemy).net_link != null:
				if what[0] == "body":
					(bearer as Enemy).net_link.pose(what[2], what[3], what[4])
				elif what[0] == "pieces":
					(bearer as Enemy).net_link.set_up(what[2])
				else:
					(bearer as Enemy).net_link.chain(what[2])
		"thrower", "lamp":
			CoopField.show(get_tree(), what)
		"shed":
			var unit: Node = unit_of.call(what[2])
			var worn := unit.get_node_or_null(NodePath("CoopWorn%d" % what[1])) if unit != null else null
			if worn != null:
				worn.queue_free()


func _make_pool(id: int, at: Vector3, yaw: float, radius: float, seconds: float, trail: bool) -> void:
	var boss := unit_of.call(id) as SkeletalCentipede
	if boss == null:
		return
	var pool := POOL.instantiate() as PoisonPool
	pool.trail = trail
	pool.setup(boss, 0, boss._small_pool(radius, seconds))
	pool.position = holder.to_local(at)
	pool.rotation.y = yaw
	holder.add_child(pool)


func _make_split(at: Vector3, yaw: float, size: Vector2) -> void:
	var split := GroundSplit.new()
	holder.add_child(split)
	split.global_position = at
	split.rotation.y = yaw
	split.setup(size.x, size.y)
	var tween := split.create_tween()
	tween.tween_method(split.reach, 0.0, size.x, size.x / SPLIT_SPEED)
	tween.tween_callback(split.finish)


static func _look_at(path: String) -> Material:
	return load(path) as Material if path.begins_with("res://") and ResourceLoader.exists(path) else null


func _make_burst(area: Array, look: String, strength: float) -> void:
	var material := _look_at(look)
	if material == null:
		return
	var spikes := DemonBoss.BURST.instantiate() as DemonBurst
	holder.add_child(spikes)
	spikes.burst(DemonArea.unpack(area), material, null, strength)


func _make_demon_pool(area: Array, seconds: float, look: String) -> void:
	var pool := DemonPool.create()
	holder.add_child(pool)
	pool.show_ground(DemonArea.unpack(area), seconds, _look_at(look))


func _play(which: int, method: StringName, args: Array) -> void:
	if which < 0 or which >= ECHOED.size() or method.begins_with("_"):
		return
	var maker := load(ECHOED.values()[which]) as GDScript
	var here := args.map(unpack)
	if here.any(func(value: Variant) -> bool: return value is Array and value == LOST) or not _is_static(maker, method, here.size()):
		return
	_end_in_time(maker.callv(method, here))


## These stay until their boss lets go of them, which is not told.
func _end_in_time(made: Variant) -> void:
	if made is UmbraTear:
		var tear := made as UmbraTear
		tear.create_tween().tween_callback(tear.burst.bind(TEAR_SHUTS)).set_delay(TEAR_SECONDS)
	elif made is UmbraFall:
		var fall := made as UmbraFall
		fall.create_tween().tween_callback(fall.stop).set_delay(FALL_SECONDS)


static func _is_static(maker: GDScript, method: StringName, count: int) -> bool:
	return maker.get_script_method_list().any(func(known: Dictionary) -> bool:
		return known["name"] == method and known["flags"] & METHOD_FLAG_STATIC != 0 and (known["args"] as Array).size() == count)


func _make_necro_burst(recipe: Array, at: Vector3, yaw: float) -> void:
	if recipe.size() != 2 or String(recipe[0]).begins_with("_") or not _is_static(NecroBurst, recipe[0], (recipe[1] as Array).size()):
		return
	var burst := (NecroBurst as GDScript).callv(recipe[0], recipe[1]) as NecroBurst
	if burst == null:
		return
	burst.self_timed = true
	holder.add_child(burst)
	burst.global_position = at
	burst.rotation.y = yaw


func _lay_sign(area: Array, look: String, colours: Array, seconds: float) -> void:
	var material := _look_at(look)
	var fx_look := DemonFxLook.unpack(colours)
	if material == null or fx_look == null:
		return
	var sign := GroundSign.new()
	holder.add_child(sign)
	sign.lay(DemonArea.unpack(area), material, fx_look, seconds)


## The other way round from pack; LOST for what is not here.
func unpack(value: Variant) -> Variant:
	if not value is Array or value.is_empty() or not value[0] is String:
		return value
	match value[0]:
		"@here":
			return holder
		"@res":
			var path: String = value[1]
			return load(path) if path.begins_with("res://") and ResourceLoader.exists(path) else LOST
		"@area":
			return DemonArea.unpack(value[1])
		"@data":
			var whose := unit_of.call(value[1]) as Enemy
			return whose.data if whose != null else LOST
		"@look":
			var look := DemonFxLook.unpack(value[1])
			return look if look != null else LOST
		"@hero":
			var hero: Node = hero_of.call(value[1]) if hero_of.is_valid() else null
			return hero if hero != null else LOST
		"@unit":
			var unit: Node = unit_of.call(value[1])
			var part := unit.get_node_or_null(NodePath(value[2])) if unit != null else null
			return part if part != null else LOST
		"@strike":
			var maker := unit_of.call(value[1]) as Enemy
			return DemonStrike.new(maker, 0) if maker != null and maker.data != null else LOST
		"@move":
			var boss := unit_of.call(value[1]) as DemonBoss
			var move: Variant = boss.boss().find_move(value[2]) if boss != null else null
			return move if move != null else LOST
		"@spot":
			return _make_spot(value[1])
		"@nothing":
			return Callable()
		"@list":
			var items: Array = (value[3] as Array).map(unpack)
			return LOST if items.has(LOST) else Array(items, value[1], value[2], null)
	return value


func _make_spot(at: Vector3) -> Marker3D:
	var spot := Marker3D.new()
	holder.add_child(spot)
	spot.global_position = at
	spot.create_tween().tween_callback(spot.queue_free).set_delay(SPOT_SECONDS)
	return spot


func _make_prop(which: int, fields: Dictionary, at: Vector3) -> void:
	if which < 0 or which >= PROPS.size():
		return
	var node: Node3D = (load(PROPS[which]) as GDScript).new()
	for field: String in fields:
		# The server's object hurts; this one must not.
		if not "damage" in field or field == "damage_type":
			node.set(field, fields[field])
		elif fields[field] is int or fields[field] is float:
			node.set(field, 0)
	holder.add_child(node)
	node.global_position = at


func _put_on(which: int, id: int, size: float) -> void:
	var unit: Node = unit_of.call(id)
	if unit == null or which < 0 or which >= WORN.size():
		return
	var node: Node = (load(WORN[which]) as GDScript).new()
	node.name = "CoopWorn%d" % which
	unit.add_child(node)
	node.call(&"build", size)
#endregion
