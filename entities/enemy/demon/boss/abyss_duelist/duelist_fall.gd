class_name DuelistFall
extends Node3D
## The end of the Abyss Duelist, beat by beat: the last blow throws it back and its second sword out of its hand, it
## raises the other for one more cut, its strength goes and it sinks down on the blade it drives into the ground. Light
## tears out through its cracks and lifts it, it flies to pieces that burn as they fall, and the sword is left standing
## for a moment before it burns too. It outlives the boss, which it frees as the body breaks. Runs on arena time.

const FIRE := preload("res://art/materials/abyss_fire.tres")
const ASH := preload("res://art/materials/abyss_duelist_ash.tres")
const STEEL_GLOW := preload("res://art/materials/abyss_aura_blade.tres")
## Second each beat comes at, in order.
const BEATS: Array[Array] = [[0.0, &"_throw_back"], [0.42, &"_raise_sword"], [0.98, &"_sink"], [1.2, &"_drive_in"], [1.8, &"_tear"],
		[2.5, &"_fly_apart"], [5.2, &"queue_free"]]
## Fire that breaks out of its body: [part, way out in the space of the model, metres long]. One after the other from
## LEAKS_FROM on, LEAK_GAP seconds apart.
const LEAKS: Array[Array] = [["Body", Vector3(0.5, 0.5, 0.9), 2.0], ["ArmL", Vector3(-1.0, 0.7, 0.1), 1.8], ["Hips", Vector3(0.7, -0.1, 0.9), 1.6],
		["Head", Vector3(-0.3, 1.0, 0.2), 2.2], ["ArmR", Vector3(1.0, 0.8, -0.2), 2.0], ["Body", Vector3(-0.8, 0.3, 0.8), 2.4],
		["ForeL", Vector3(-0.8, -0.3, 0.6), 1.5], ["Body", Vector3(0.2, 1.0, -0.8), 2.6], ["ForeR", Vector3(0.9, 0.2, 0.6), 1.7]]
const LEAKS_FROM := 1.42
const LEAK_GAP := 0.11
const LEAK_GROWS := 0.16
const LEAK_LENGTH := 1.7
const LEAK_GIRTH := 0.5
## The pillar it goes up in: tongues, metres and seconds.
const PILLAR := 34
const PILLAR_HEIGHT := 7.5
const PILLAR_RADIUS := 1.2
const PILLAR_TIME := 1.1
## Pieces of its body: how fast they fall, what a bounce leaves of their pace, and the seconds one takes to burn away.
const PULL := 17.0
const BOUNCE := 0.32
const BURN_TIME := 0.8
## Metres over the ground a piece comes to lie.
const LIES := 0.16
## Seconds after the body the sword it leaves stands before it burns.
const SWORD_STANDS := 1.35
const SWORD_BURNS := 1.1


class Piece:
	var body: MeshInstance3D
	var pace := Vector3.ZERO
	var axis := Vector3.RIGHT
	var spin := 0.0
	var falls := true
	## Second of the whole it catches fire at, and for how long.
	var burn_at := 0.0
	var burn_time := BURN_TIME
	var alight := false


var _boss: DemonBoss
var _model: AbyssDuelistModel
var _look: DemonFxLook
var _numbers: AbyssDuelistData
var _age := 0.0
var _next := 0
var _ground := 0.0
var _middle := Vector3.ZERO
var _pieces: Array[Piece] = []
var _leaks: MultiMeshInstance3D
var _leaks_out := 0
var _pillar: MultiMeshInstance3D
var _broke_at := -1.0
var _glow: MeshInstance3D


## In the tree beside the boss already.
func begin(boss: DemonBoss, model: AbyssDuelistModel, look: DemonFxLook, numbers: AbyssDuelistData) -> void:
	name = "DuelistFall"
	_boss = boss
	_model = model
	_look = look
	_numbers = numbers
	_middle = boss.feet()
	_ground = _middle.y
	_play_beats()


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	# The level took the boss away before it was done.
	if _broke_at < 0.0 and not is_instance_valid(_model):
		queue_free()
		return
	_play_beats()
	_show_leaks()
	_show_fire()
	for piece in _pieces:
		_move(piece, delta)
		_burn(piece)
	_pieces = _pieces.filter(func(piece: Piece) -> bool: return not piece.body.is_queued_for_deletion())


func _play_beats() -> void:
	while _next < BEATS.size() and _age >= BEATS[_next][0]:
		_next += 1
		call(BEATS[_next - 1][1])


#region Beats
func _throw_back() -> void:
	_model.fall()
	HeavyBlow.strike(_boss, _numbers.break_shake, _numbers.death_stop)
	var chest := _model.breast()
	var back := -_model.global_basis.z
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, chest, back + Vector3.UP * 0.7, 26, _look, 10.0, 50.0, 0.6)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, chest, back + Vector3.UP * 0.4, 18, _look, 9.0, 45.0, 0.4)
	AbyssFlash.light(get_parent(), chest, _look, 9.0, 4.0, 0.25)
	var second := _model.find_child("SecondSword") as MeshInstance3D
	if second == null or not second.is_visible_in_tree():
		return
	var lost := _copy(second)
	lost.pace = back * 2.5 - _model.global_basis.x * 4.0 + Vector3.UP * 8.0
	lost.axis = _model.global_basis.z
	lost.spin = 11.0
	lost.burn_at = BEATS[5][0] + 0.3
	_model.show_part("SecondSword", false)


func _raise_sword() -> void:
	_model.act_out(&"defiant")
	AbyssSparks.gather(get_parent(), _model.breast() + Vector3.UP * 1.6, 2.6, 0.5, 18, _look)


func _sink() -> void:
	_model.act_out(&"down")


func _drive_in() -> void:
	_model.stick_sword(_ground)
	var at := _model.sword_foot(_ground)
	var around := PackedVector3Array()
	for i in 5:
		around.append(at + Vector3.BACK.rotated(Vector3.UP, TAU * i / 5.0) * 0.5)
	AbyssRupture.loose(get_parent(), around, Vector3.UP, _look, 0.7).with_stones(4, 8)
	AbyssShock.roll(get_parent(), at + Vector3.UP * 0.05, 3.2, _look, 0.6, 0.35)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, at, Vector3.UP, 16, _look, 8.0, 60.0, 0.2)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, at, Vector3.UP, 5, _look, 2.0, 80.0, 0.8)
	AbyssFlash.light(get_parent(), at + Vector3.UP, _look, 7.0, 3.0, 0.25)
	HeavyBlow.strike(_boss, _numbers.ender_shake)


## The light lifts it off its sword, and draws in all round before it breaks.
func _tear() -> void:
	_model.act_out(&"torn")
	AbyssSparks.gather(get_parent(), _model.breast() + Vector3.UP * 0.6, 4.5, 0.6, 44, _look)


func _fly_apart() -> void:
	_broke_at = _age
	var chest := _model.breast()
	_leave_sword()
	_break_body(chest)
	_model.hide()
	if _leaks != null:
		_leaks.queue_free()
		_leaks = null
	_light_fire()
	var level := get_parent()
	AbyssShock.roll(level, _middle + Vector3.UP * 0.05, 7.0, _look, 1.1, 0.45)
	AbyssFlash.light(level, chest, _look, 17.0, 8.0, 0.6)
	AbyssScar.arc(level, _middle, Vector3.BACK, 1.3, 360.0, _look, 2.2, 0.1).smoulder(1.6)
	AbyssSparks.throw(level, AbyssSparks.Kind.CHIP, chest, Vector3.UP, 30, _look, 13.0, 75.0, 0.8)
	AbyssSparks.throw(level, AbyssSparks.Kind.EMBER, chest, Vector3.UP, 26, _look, 14.0, 90.0, 0.6)
	AbyssSparks.throw(level, AbyssSparks.Kind.SMOKE, chest, Vector3.UP, 8, _look, 4.0, 60.0, 1.4)
	HeavyBlow.strike(_boss, _numbers.apart_shake, _numbers.apart_stop)
	if is_instance_valid(_boss):
		_boss.queue_free()
#endregion


#region Pieces
func _copy(part: MeshInstance3D) -> Piece:
	var piece := Piece.new()
	piece.body = MeshInstance3D.new()
	piece.body.name = "Piece"
	piece.body.mesh = part.mesh
	piece.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece.body)
	piece.body.global_transform = part.global_transform
	_pieces.append(piece)
	return piece


## Every part of it goes its own way, away from the heart and up.
func _break_body(chest: Vector3) -> void:
	for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if part.name == &"Weapon" or not part.is_visible_in_tree() or not HitReactionManager.is_body(part):
			continue
		var piece := _copy(part)
		var out := (part.to_global(part.mesh.get_aabb().get_center()) - chest) * Vector3(1.0, 0.0, 1.0)
		var way := (out + Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5))).normalized()
		piece.pace = way * randf_range(2.5, 6.0) + Vector3.UP * randf_range(2.5, 7.5)
		piece.axis = Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4), randf_range(-1.0, 1.0)).normalized()
		piece.spin = randf_range(4.0, 12.0)
		piece.burn_at = _age + randf_range(0.25, 0.85)
		if part.name == &"Head":
			# Its helm goes highest and is the last to burn.
			piece.pace = way * 1.5 + Vector3.UP * 9.0
			piece.burn_at = _age + 1.35


## The sword stands where it was driven in, its glow going out.
func _leave_sword() -> void:
	var part := _model.find_child("Weapon") as MeshInstance3D
	if part == null:
		return
	var sword := _copy(part)
	sword.falls = false
	sword.burn_at = _age + SWORD_STANDS
	sword.burn_time = SWORD_BURNS
	_glow = MeshInstance3D.new()
	_glow.mesh = part.mesh
	_glow.material_override = STEEL_GLOW
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sword.body.add_child(_glow)
	_look.paint(_glow)


func _move(piece: Piece, delta: float) -> void:
	if not piece.falls:
		return
	var body := piece.body
	piece.pace.y -= PULL * delta
	body.global_position += piece.pace * delta
	body.global_basis = Basis(piece.axis, piece.spin * delta) * body.global_basis
	# It is turned round its own middle, not round the joint it hung on.
	var middle := body.to_global(body.mesh.get_aabb().get_center())
	if middle.y > _ground + LIES or piece.pace.y > 0.0:
		return
	body.global_position.y += _ground + LIES - middle.y
	piece.pace = Vector3(piece.pace.x * 0.5, -piece.pace.y * BOUNCE, piece.pace.z * 0.5)
	piece.spin *= 0.4
	if piece.pace.y < 1.0:
		piece.falls = false


func _burn(piece: Piece) -> void:
	if _age < piece.burn_at:
		return
	var body := piece.body
	if not piece.alight:
		piece.alight = true
		body.material_override = ASH
		_shed(piece)
	var gone := (_age - piece.burn_at) / piece.burn_time
	if gone >= 1.0:
		body.queue_free()
		return
	ShaderParams.set_param(body, &"fade", 1.0 - gone)


## Embers go up off a piece as it catches.
func _shed(piece: Piece) -> void:
	var box := piece.body.mesh.get_aabb()
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	var count := 5 if piece.burn_time <= BURN_TIME else 16
	for i in count:
		var share := (i + 0.5) / count
		var at := box.position + box.size * Vector3(0.5, lerpf(1.0, 0.0, share), share)
		points.append(piece.body.to_global(at))
		ways.append(Vector3.UP)
	AbyssSparks.throw_from(get_parent(), AbyssSparks.Kind.MOTE, points, ways, count, _look, 2.0, 35.0)
#endregion


#region Fire
func _bed(count: int) -> MultiMeshInstance3D:
	var bed := AbyssFire.bed(count, FIRE)
	add_child(bed)
	_look.paint(bed)
	return bed


## Fire out of its cracks, one place after another.
func _show_leaks() -> void:
	if _broke_at >= 0.0 or _age < LEAKS_FROM:
		return
	if _leaks == null:
		_leaks = _bed(LEAKS.size())
	_model.burn(lerpf(0.7, 2.2, clampf((_age - LEAKS_FROM) / (BEATS[5][0] - LEAKS_FROM), 0.0, 1.0)))
	for i in LEAKS.size():
		var since := _age - LEAKS_FROM - LEAK_GAP * i
		var part := _model.find_child(LEAKS[i][0]) as MeshInstance3D
		var at := part.to_global(part.mesh.get_aabb().get_center())
		var way := (_model.global_basis * (LEAKS[i][1] as Vector3)).normalized()
		var grown := maxf(smoothstep(0.0, LEAK_GROWS, since), 0.001)
		AbyssFire.set_tongue(_leaks, i, at, way, _model.global_basis.y, LEAKS[i][2] * LEAK_LENGTH * grown, LEAK_GIRTH * grown, 1.0)
		if since >= 0.0 and i >= _leaks_out:
			_leaks_out = i + 1
			AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, at, way, 7, _look, 9.0, 20.0, 0.1)
			AbyssFlash.light(get_parent(), at, _look, 6.0, 2.0, 0.16)
	ShaderParams.set_param(_leaks, &"clock", _age)


func _light_fire() -> void:
	_pillar = _bed(PILLAR)
	for i in PILLAR:
		var share := (i + 0.5) / PILLAR
		var out := Vector3.BACK.rotated(Vector3.UP, i * 2.4)
		var up := (Vector3.UP + out * 0.22 * share).normalized()
		AbyssFire.set_tongue(_pillar, i, _middle + out * PILLAR_RADIUS * sqrt(share), up, out, PILLAR_HEIGHT * lerpf(1.0, 0.25, share) * randf_range(0.65, 1.1),
				lerpf(1.3, 0.8, share), 1.0 - share)
	_show_fire()


func _show_fire() -> void:
	if _broke_at < 0.0:
		return
	var since := _age - _broke_at
	_flare(_pillar, since / PILLAR_TIME)
	if is_instance_valid(_glow):
		ShaderParams.set_param(_glow, &"power", 2.0 * (1.0 - clampf(since / SWORD_STANDS, 0.0, 1.0)))
		ShaderParams.set_param(_glow, &"clock", _age)


func _flare(bed: MultiMeshInstance3D, share: float) -> void:
	bed.visible = share < 1.0
	var risen := 1.0 - pow(1.0 - minf(share / 0.16, 1.0), 3.0)
	ShaderParams.set_param(bed, &"power", maxf(risen, 0.01) * (1.0 - smoothstep(0.5, 1.0, share)))
	ShaderParams.set_param(bed, &"clock", _age)
#endregion
