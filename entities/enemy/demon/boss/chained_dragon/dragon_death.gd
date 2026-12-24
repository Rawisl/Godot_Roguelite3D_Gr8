extends Node
## How the Chained Dragon dies. It rears against the last of its irons and they go: collar, chains, whatever still holds its
## wings. Free of everything it has nothing left to stand on; it comes down front first, the neck after it, the ball on its
## tail last. Then the fire that was in it eats it from the tail to the head, and only coal and embers are left. Hung on the
## dragon, which it frees at the end. Runs on arena time.

## Game seconds of its last motion, and into the death: the irons go, the body, the head and the ball hit the ground, it
## begins to burn, to crumble, and is gone.
const MOTION := 2.6
const IRONS_GO := 0.78
const BODY_FALLS := 1.45
const HEAD_FALLS := 1.98
const BALL_FALLS := 2.24
const BURNS := 2.45
const CRUMBLES := 3.0
const CRUMBLED := 4.5
const OVER := 5.1
## Game seconds from one handful of coal that falls off it to the next, and the pieces in each.
const FLAKES_EVERY := 0.09
const FLAKES := 7

var _dragon: ChainedDragon
var _body: ChainedDragonModel
var _age := 0.0
## [second, what happens], in order.
var _beats: Array[Array] = []
var _next_flakes := 0.0


func begin(dragon: ChainedDragon) -> void:
	name = "Death"
	_dragon = dragon
	_body = dragon.body()
	_body.fall(MOTION)
	_beats = [[0.0, _flare], [IRONS_GO, _lose_irons], [IRONS_GO + 0.09, _lose_wing_chain], [1.12, _knees], [BODY_FALLS, _body_falls],
			[HEAD_FALLS, _head_falls], [BALL_FALLS, _ball_falls], [BURNS, _breathe_last], [CRUMBLED - 0.12, _let_out], [OVER, dragon.queue_free]]


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(_dragon)
	while not _beats.is_empty() and _age >= _beats[0][0]:
		(_beats.pop_front()[1] as Callable).call()
	if _age < BURNS:
		return
	var gone := clampf((_age - CRUMBLES) / (CRUMBLED - CRUMBLES), 0.0, 1.0)
	_body.burn_away(smoothstep(BURNS, CRUMBLES, _age), gone)
	if gone > 0.0 and gone < 1.0:
		_crumble(gone)


func _look() -> DemonFxLook:
	return _dragon.look_of_fx()


func _level() -> Node:
	return _dragon.get_parent()


## All that is in it comes up into its cracks and its collar at once.
func _flare() -> void:
	for crack: String in ["CracksFace", "CracksBody"]:
		_body.light_up(crack, 1.8)
	_body.light_up("HornGlow", 1.0)
	for iron in ChainedDragonModel.IRONS:
		_body.heat(iron, 1.0)
	_body.chains.heat_up(1.0)
	_body.chains.tremble(0.16)
	_dragon.lift = 0.0
	IronWave.flash_at(_level(), _dragon.spot("Back"), _look(), 2.4)
	AbyssSparks.gather(_level(), _dragon.spot("Back"), 4.0, IRONS_GO, 18, _look())


## The collar bursts and takes the two chains with it.
func _lose_irons() -> void:
	var neck := (_dragon.spot("ChainL") + _dragon.spot("ChainR")) * 0.5
	var shards: Array[Vector3] = []
	for i in 10:
		shards.append(neck + Vector3.UP.rotated(_dragon.global_basis.z.normalized(), TAU * i / 10.0) * 0.9)
	for side in 2:
		_dragon.fling_links(_body.chains.rope(side).pieces(12), Vector3.UP * 5.5, 8.5, ChainedDragonBase.LINK_LOOK, 1.35, 4)
	IronDebris.fling(_level(), shards, IronShapes.shard(), ChainedDragonBase.LINK_LOOK, Vector3.UP * 5.0, 9.5, 1.5, 2, 0.03).clattered.connect(_dragon._clatter)
	_body.lose("Collar")
	_body.lose("Chains")
	IronWave.flash_at(_level(), neck, _look(), 3.4)
	IronWave.roll(_level(), neck, 6.0, _look(), 0.6, 0.34, 0.0)
	AbyssFlash.light(_level(), neck, _look(), 13.0, 6.0, 0.45)
	_dragon.weigh(&"death_irons")


func _lose_wing_chain() -> void:
	if _dragon.wings_free:
		return
	_body.lose("WingChain")
	var spots: Array[Vector3] = []
	for i in 16:
		spots.append(_dragon._on_strap(i / 16.0, i % 2))
	_dragon.fling_links(spots, Vector3.UP * 4.0, 8.0, ChainedDragonBase.LINK_LOOK, 1.5, 5)
	IronWave.flash_at(_level(), _dragon.spot("Back"), _look(), 3.0)


func _knees() -> void:
	for at: String in ["ArmL", "ArmR"]:
		var ground := _dragon.spot(at) * Vector3(1.0, 0.0, 1.0)
		IronDust.burst(_level(), ground, 1.0, 0.6, _look())
	_dragon.weigh(&"death_knees")


func _body_falls() -> void:
	var middle := _dragon.feet() + _dragon._facing() * 0.8
	IronImpact.strike(_level(), DemonArea.circle(middle, 6.5), _look(), 1.45).stones(14, 22).spikes(10, 1.1).light(4.0)
	_dragon.weigh(&"death_body")
	_body.go_out(1.6)


func _head_falls() -> void:
	var at := _dragon.spot("Mouth") * Vector3(1.0, 0.0, 1.0)
	IronImpact.strike(_level(), DemonArea.circle(at, 2.2), _look(), 0.7).stones(3, 7)
	_dragon.weigh(&"death_head")


func _ball_falls() -> void:
	var at := _dragon.spot("Tail") * Vector3(1.0, 0.0, 1.0)
	IronImpact.strike(_level(), DemonArea.circle(at, 1.8), _look(), 0.7).stones(4, 6).sparks(12, at + Vector3.UP * 0.3)
	_body.heat("Mace", 0.0)
	_dragon.weigh(&"death_ball")


func _breathe_last() -> void:
	var out := (_dragon._facing() + Vector3.UP * 0.3).normalized()
	AbyssSparks.throw(_level(), AbyssSparks.Kind.SMOKE, _dragon.spot("Mouth"), out, 7, _look(), 2.4, 24.0, 0.3)
	AbyssSparks.throw(_level(), AbyssSparks.Kind.MOTE, _dragon.spot("Mouth"), out, 6, _look(), 2.2, 30.0, 0.2)
	for iron: String in ["CuffL", "CuffR"]:
		_body.heat(iron, 0.0)


## Coal falls off it where it crumbles, embers and dust go up.
func _crumble(gone: float) -> void:
	if _age < _next_flakes:
		return
	_next_flakes = _age + FLAKES_EVERY
	var at := _body.crumbling_at(gone)
	var aside := _dragon.global_basis.x.normalized()
	var spots: Array[Vector3] = []
	for i in FLAKES:
		spots.append(at + aside * randf_range(-1.5, 1.5) + _dragon._facing() * randf_range(-0.7, 0.7) + Vector3.UP * randf_range(-0.4, 0.5))
	IronDebris.fling(_level(), spots, IronShapes.shard(), IronImpact.STONE, Vector3.UP * 1.2, 1.8, 0.75, 1, 0.0, 0.9)
	AbyssSparks.throw(_level(), AbyssSparks.Kind.MOTE, at, Vector3.UP, 6, _look(), 3.6, 40.0, 1.3)
	if randf() < 0.5:
		IronDust.puff(_level(), IronDust.Kind.RISING, at * Vector3(1.0, 0.0, 1.0), 1.3, 5, _look(), 1.6)


## What was shut in there is free: it goes up out of the last of the coal, and nothing holds it.
func _let_out() -> void:
	var at := _dragon.spot("Head")
	for iron: String in ["CuffL", "CuffR", "Mace"]:
		var spots: Array[Vector3] = []
		var from := _dragon.spot("Tail") if iron == "Mace" else _dragon.spot("CuffEyeL" if iron == "CuffL" else "CuffEyeR")
		for i in 5:
			spots.append(from + Vector3(randf_range(-0.4, 0.4), 0.1, randf_range(-0.4, 0.4)))
		IronDebris.fling(_level(), spots, IronShapes.shard(), ChainedDragonBase.LINK_LOOK, Vector3.UP * 2.0, 2.2, 0.9, 1, 0.0, 0.0).clattered.connect(_dragon._clatter)
		_body.lose(iron)
	IronWave.flash_at(_level(), at, _look(), 2.0)
	IronWave.roll(_level(), at * Vector3(1.0, 0.0, 1.0) + Vector3.UP * 0.05, 7.0, _dragon._wind_look(), 0.3, 0.6, 0.0).cold()
	AbyssFlash.light(_level(), at + Vector3.UP, _look(), 11.0, 4.0, 0.6)
	for high: float in [4.0, 7.5, 11.0]:
		AbyssSparks.throw(_level(), AbyssSparks.Kind.MOTE, at, Vector3.UP, 16, _look(), high, 14.0, 0.5)
