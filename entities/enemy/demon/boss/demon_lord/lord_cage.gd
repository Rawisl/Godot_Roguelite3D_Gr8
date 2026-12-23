class_name LordCage
extends Node3D
## The cage of the Chained Dragon's shade: four chains run in from the corners and shut round a circle. The commander
## inside is held there: each time it is outside it is hit and dragged back. Cutting one chain opens the cage; so does
## getting far enough away, whatever that cost.

signal opened

const CHAIN := preload("res://entities/enemy/demon/boss/demon_lord/lord_chain.tscn")
const LINKS := preload("res://entities/enemy/demon/boss/demon_lord/lord_links.tscn")
const CORNERS := 4
## The light that joins the posts once it is shut, and how high on them.
const FX_LOOK := preload("res://art/vfx/demon/looks/chain.tres")
const EDGE_WIDTH := 0.22
## Metres past the cage and above the ground the chains come from.
const ANCHOR_REACH := 8.0
const ANCHOR_HEIGHT := 5.0
const POST_HEIGHT := 1.3
const PULL_SECONDS := 0.5
## Game seconds until it tries again on a commander its blow did not hurt.
const RETRY := 0.1

var shut := false

var _lord: DemonLord
var _move: DemonBossMove
var _age := 0.0
var _next_blow := 0.0
var _links: Array[LordLinks] = []

@onready var _ring := $Ring as Node3D


func setup(p_lord: DemonLord, m: DemonBossMove) -> void:
	_lord = p_lord
	_move = m


func _ready() -> void:
	_ring.scale = Vector3(_move.size * 2.0, 1.0, _move.size * 2.0)
	_ring.visible = false
	for i in CORNERS:
		var links := LINKS.instantiate() as LordLinks
		add_child(links)
		_links.append(links)
	_draw_links(0.0)


func post(index: int) -> Vector3:
	return global_position + _corner(index) * _move.size


func _corner(index: int) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, PI * 0.25 + TAU * index / CORNERS)


## The chains, from their corner to that share of the way in.
func _draw_links(share: float) -> void:
	for i in CORNERS:
		var anchor := post(i) + _corner(i) * ANCHOR_REACH + Vector3.UP * ANCHOR_HEIGHT
		_links[i].span(anchor, anchor.lerp(post(i) + Vector3.UP * POST_HEIGHT, maxf(share, 0.05)))


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if not shut:
		_draw_links(clampf(_age / _move.windup, 0.0, 1.0))
		if _age >= _move.windup:
			_shut()
		return
	_hold(delta)


func _shut() -> void:
	var who := _lord.hero()
	if who == null or _gap(who) > _move.size:
		open()
		return
	shut = true
	_ring.visible = true
	var posts: Array[Node3D] = []
	for i in CORNERS:
		var chain := CHAIN.instantiate() as DemonProp
		chain.hits_to_break = _lord.own().chain_hits
		_lord.lend(chain, post(i))
		chain.broken.connect(open)
		posts.append(chain)
	for i in CORNERS:
		var edge := DemonBeam.link(self, posts[i], posts[(i + 1) % CORNERS], FX_LOOK, _move.duration + 1.0, EDGE_WIDTH)
		edge.set_lifts(Vector3.UP * POST_HEIGHT, Vector3.UP * POST_HEIGHT)


func _hold(delta: float) -> void:
	var who := _lord.hero()
	if who == null:
		open()
		return
	_next_blow = maxf(0.0, _next_blow - delta)
	var out := _gap(who) - _move.size
	if out <= 0.0:
		return
	if out > _lord.own().cage_slack:
		open()
		return
	if _next_blow <= 0.0:
		_next_blow = _lord.own().cage_interval if _punish(who) else RETRY


## Hits only the commander. True when it bled.
func _punish(who: Node3D) -> bool:
	var blow := _lord.strike_of(_move.power)
	for node in get_tree().get_nodes_in_group(&"tower") + get_tree().get_nodes_in_group(&"fortress"):
		blow.spared.append(node as Node3D)
	var before := _lord._hero_hp(who)
	blow.land(get_tree(), who.global_position * Vector3(1.0, 0.0, 1.0), 0.3)
	if _lord._hero_hp(who) >= before:
		return false
	var back := _gap(who) - _move.size + 1.5
	who.call(&"apply_pull", global_position, back * 2.0 / PULL_SECONDS, PULL_SECONDS)
	return true


func _gap(who: Node3D) -> float:
	return DemonBoss._flat_length(who.global_position - global_position)


## Lets go. The lord takes back its chains.
func open() -> void:
	if is_queued_for_deletion():
		return
	queue_free()
	opened.emit()
