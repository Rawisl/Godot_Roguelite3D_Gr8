extends DemonScene
## The Chained Dragon is let down out of the sky on four chains, fights them, and falls as they give; it gets up and bellows at
## whoever let it loose. Its fight turns: it hauls its hind legs out of the irons that held it all along.

const LINKS := preload("res://entities/enemy/demon/boss/chained_dragon/dragon_links.tscn")
const ENTER_SHOT := {"from": -44.0, "to": -20.0, "drift": 8.0, "pitch": [-4.0, -6.0, -5.0], "shown": [18.0, 14.6, 12.8],
		"focus": [7.0, 4.6, 4.2], "kicks": [0.16, 0.34, 0.52, 0.68], "again": [0.62], "clear": 5.0, "shade": 0.4}
const TURN_SHOT := {"from": -96.0, "to": -34.0, "drift": 10.0, "pitch": [6.0, 0.0, -7.0], "shown": [12.0, 9.6, 13.6],
		"focus": 2.8, "rise": 0.7, "lean": 5.0, "build": 0.95, "crawl": 0.34, "snap": 1.5, "after": 0.75,
		"hitstop": 0.16, "hold": 1.5, "kicks": [0.28, 0.4, 0.52, 0.66, 0.8, 0.92], "again": [0.18], "clear": 4.5, "shade": 0.4}
const HEIGHT := 4.0
## When its chains give, one pair after the other, and from when it falls.
const GIVES := [0.4, 0.5]
const FALLS_AT := 0.52
## Mark on its body -> where its chain comes from, across, up and ahead of it.
const HELD: Dictionary[String, Vector3] = {
	"ChainL": Vector3(7.0, 22.0, 5.0), "ChainR": Vector3(-7.0, 22.0, 5.0), "CuffEyeL": Vector3(5.0, 22.0, -6.0), "CuffEyeR": Vector3(-5.0, 22.0, -6.0),
}

var _dragon: ChainedDragon
var _model: ChainedDragonModel
var _chains: Dictionary[String, DragonLinks] = {}


#region It comes
func _enter() -> void:
	_dragon = demon as ChainedDragon
	_model = _dragon.body()
	hang(HEIGHT + 3.0)
	_model.act(&"tear_wings", 0.8)
	settle(3)
	for at in HELD:
		var links := LINKS.instantiate() as DragonLinks
		links.stout = 1.5
		add_child(links)
		_chains[at] = links
	for iron in ChainedDragonModel.IRONS:
		_model.heat(iron, 0.8)
	_model.light_up("CracksBody", 0.8)
	_dragon.sound(&"chain_tension")
	_dragon.sound(&"charge_growl")
	for i in 3:
		cue(0.1 + 0.13 * i, func() -> void:
			_dragon.sound(&"chain_impact")
			var at := _dragon.spot("ChainL" if i % 2 == 0 else "ChainR")
			AbyssSparks.throw(field, AbyssSparks.Kind.EMBER, at, Vector3.UP, some(9), paint, 7.0, 65.0, 0.3))
	cue(GIVES[0], func() -> void:
		_give("CuffEyeL")
		_give("CuffEyeR"))
	cue(GIVES[1], func() -> void:
		_give("ChainL")
		_give("ChainR")
		_model.act(&"slam_both", LAND - GIVES[1]))
	cue(LAND + 0.26, func() -> void: _model.act(&"breath", 0.36))
	cue(LAND + 0.62, _bellow)
	cue(LAND + 1.2, _model.cool_down)


func _each(t: float) -> void:
	if not is_entering:
		# Its leg chain is hauled at until it goes.
		if _dragon.tether() != null:
			_dragon.tether().wrench = clampf(t / DemonBoss.TURN_AT, 0.0, 1.0)
		return
	if t < FALLS_AT:
		hang(HEIGHT + 3.0 * pow(1.0 - t / FALLS_AT, 2.0) + 0.25 * sin(t * 34.0) * smoothstep(0.1, 0.3, t))
	elif t < LAND:
		hang(HEIGHT * (1.0 - pow((t - FALLS_AT) / (LAND - FALLS_AT), 1.6)))
	for at: String in _chains:
		var links := _chains[at]
		if is_instance_valid(links):
			links.span(feet() + demon.global_basis * HELD[at], _dragon.spot(at), 0.0, 0.16 * smoothstep(0.0, 0.3, t), t)
			links.glow(clampf(t / GIVES[0], 0.0, 1.0))


## One chain breaks: its links fly.
func _give(at: String) -> void:
	var links := _chains[at]
	_dragon.fling_links(links.pieces(10), Vector3.UP * 2.0, 7.0, ChainedDragonBase.LINK_LOOK, 1.5, 3)
	IronWave.flash_at(field, _dragon.spot(at), paint, 1.8)
	_dragon.sound(&"chain_break")
	links.queue_free()
	_chains.erase(at)


func _arrive() -> void:
	_model.strike()
	_dragon.sound(&"dive_impact")
	var at := feet()
	IronImpact.strike(field, DemonArea.circle(at, 6.0), paint, 1.3).stones(some(10), some(12)).sparks(some(20), at + Vector3.UP * 0.4)
	IronDust.burst(field, at, 3.4, 1.4, paint)
	IronWave.roll(field, at + Vector3.UP * 0.05, 9.0, paint, 1.0, 0.45, 3.0)


func _bellow() -> void:
	_model.strike()
	_dragon.sound(&"roar")
	_model.light_up("CracksFace", 1.4)
	_model.light_up("CracksBody", 1.4)
	_model.light_up("HornGlow", 1.0)
	IronDust.puff(field, IronDust.Kind.FIRE, _dragon.spot("Mouth"), 0.6, some(10), paint, 9.0, ahead())
	IronWave.roll(field, feet() + Vector3.UP * 0.05, 7.0, paint, 0.6, 0.5, 0.0)
#endregion


#region Its fight turns
func _turn() -> void:
	_dragon = demon as ChainedDragon
	_model = _dragon.body()
	_dragon.sound(&"chain_break")
	AbyssSparks.throw(field, AbyssSparks.Kind.CHIP, _dragon.spot("Back"), Vector3.UP, some(18), paint, 10.0, 75.0, 1.0)
	IronWave.flash_at(field, _dragon.spot("Back"), paint, 2.4)
	# After its armour has thrown it back by itself: ChainedDragonModel._reel().
	cue(0.03, func() -> void:
		_model.act(&"tear_legs", DemonBoss.TURN_AT - 0.03)
		_model.heat("CuffL", 1.0)
		_model.heat("CuffR", 1.0)
		_model.light_up("CracksBody", 1.4)
		_model.light_up("CracksFace", 1.0)
		_dragon.sound(&"chain_tension", 0.8)
		_dragon.sound(&"chain_heat"))
	for i in 4:
		cue(0.36 + 0.24 * i, func() -> void:
			var foot := "LegL" if i % 2 == 0 else "LegR"
			_dragon.sound(&"chain_impact", 0.9 + 0.08 * i)
			IronDust.puff(field, IronDust.Kind.RISING, _dragon.spot(foot), 1.2, some(8), paint, 2.4)
			AbyssSparks.throw(field, AbyssSparks.Kind.EMBER, _dragon.spot("Cuff" + ("EyeL" if i % 2 == 0 else "EyeR")), Vector3.UP, some(10), paint, 8.0, 60.0, 0.3))
	if _dragon.tether() != null:
		_dragon.tether().process_mode = Node.PROCESS_MODE_ALWAYS


func _break_out() -> void:
	_model.strike()
	_dragon.sound(&"leg_break")
	_dragon.sound(&"roar")
	for at: String in ["CuffEyeL", "CuffEyeR"]:
		IronWave.flash_at(field, _dragon.spot(at), paint, 2.6)
		var spots: Array[Vector3] = []
		for i in 8:
			spots.append(_dragon.spot(at) + Vector3(randf_range(-0.4, 0.4), randf_range(-0.2, 0.6), randf_range(-0.4, 0.4)))
		_dragon.fling_links(spots, Vector3.UP * 5.0, 9.0, ChainedDragonBase.LINK_LOOK, 1.6, 4)
	_dragon.shed_leg_chain()
	var at := feet()
	IronImpact.strike(field, DemonArea.circle(at, 6.4), paint, 1.2).stones(some(8), some(12)).spikes(some(8), 1.4)
	IronDust.burst(field, at - ahead() * 1.5, 3.0, 1.3, paint)
	IronWave.roll(field, at + Vector3.UP * 0.05, 10.0, paint, 1.2, 0.5, 3.0)
	_model.light_up("CracksFace", 1.8)
	_model.light_up("CracksBody", 1.8)
	_model.light_up("HornGlow", 1.2)
	cue(DemonBoss.TURN_AT + 1.0, _model.cool_down)
#endregion
