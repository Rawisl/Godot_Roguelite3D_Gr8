class_name ThunderBody
extends SwordFxPart
## How far the lightning sword is charged, shown on the body of whoever holds it (DragonSwings). Charged in part, bolts jump over them now and
## then (crackle). As the sword turns into a greatsword a violet blaze bursts up round them and is out again after a second, and for as long as it
## stays one lightning is wound round them (blaze), which breaks off more and more towards the end (falter). Once that is over the blaze flares up
## again, tears off upward and the lightning leaves the body on all sides (burn_out).
## The bolts are one draw call, the blaze another.
## "Reduce flashing" keeps the bolts few and steady and the blaze low.

enum Phase { REST, CRACKLE, BLAZE, GO_OUT }

## Where a bolt may touch them: a bone, how far over it and how far round.
const PLACES: Dictionary[StringName, Vector2] = {&"head": Vector2(0.34, 0.62), &"spine": Vector2(0.1, 0.42), &"hips": Vector2(0.0, 0.42), &"forearm.L": Vector2(0.0, 0.2),
		&"hand.R": Vector2(0.0, 0.2), &"tail.2": Vector2(0.0, 0.2), &"foot.L": Vector2(0.02, 0.2), &"foot.R": Vector2(0.02, 0.2)}
## Bolts there are at once, at most.
const MOST := 32
## The hips stand this high over the ground in every step and swing, at most; above that they have leapt.
const HIPS_HIGH := 0.5

@export_group("Charged in part")
## Seconds between two spells of bolts, fewer with each further charge, and the bolts of one.
@export var pause := Vector2(0.55, 1.25)
@export var spell := 4
@export_group("Greatsword")
## Lines of lightning wound round them, the pieces of each, how often it goes round and how fast it turns, in turns a second.
@export var strands := 2
@export var pieces := 8
@export var windings := 1.25
@export var turn_rate := 0.75
## Metres they are off the middle of the body, at the feet and at the head.
@export var off_body := Vector2(0.62, 0.80)
## Bolts that jump over the body beside them.
@export var bolts := 2
@export var bolt_life := Vector2(0.12, 0.26)
## Seconds the blaze is out after, and how much larger it is than the one at the end.
@export var burst_time := 1.0
@export var burst_size := 1.55
## How often the lines break off a second as the time runs out.
@export var flicker_rate := 7.0
@export_group("Going out")
@export var out_time := 0.95
## Metres the bolts leap away from the body, and how many do.
@export var leap := Vector2(1.5, 2.8)
@export var leaps := 12

## Who wears it.
var holder: Node3D
var _phase := Phase.REST
var _age := 0.0
var _until_next := 0.0
var _falter := 0.0
var _charges := 1
var _bursts := false
var _wound := 0.0
var _fox: Node3D
var _skeleton: Skeleton3D
var _bones: Array[int] = []
## The bolts: where each begins, as seen from this node, where it goes, its age (below 0 it waits) and its life.
var _from: Array[Vector3] = []
var _way: Array[Vector3] = []
var _old: Array[float] = []
var _life: Array[float] = []
var _calm := false

@onready var _arcs := $Arcs as MultiMeshInstance3D
@onready var _aura := $Aura as MeshInstance3D
@onready var _sparks := $Sparks as GPUParticles3D
@onready var _audio := $Sound as AudioStreamPlayer


func _ready() -> void:
	super()
	var band := MeshRows.new()
	band.quad([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Vector3.ONE], [Vector2(0, -1), Vector2(1, -1), Vector2(0, 1), Vector2(1, 1)], Vector2.ZERO)
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	all.mesh = band.done()
	all.instance_count = MOST
	all.visible_instance_count = 0
	_arcs.multimesh = all
	var sheets := MeshRows.new()
	for kind in 3:
		var low := -1.0 if kind == 2 else 0.0
		sheets.quad([Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.ONE], [Vector2(-1, low), Vector2(1, low), Vector2(-1, 1), Vector2(1, 1)], Vector2(kind, 0.0))
	_aura.mesh = sheets.done()
	rest()


## fox is the model it is shown on.
func wear(fox: Node3D) -> void:
	_fox = fox
	var found := fox.find_children("*", "Skeleton3D", true, false)
	_skeleton = found[0] as Skeleton3D if not found.is_empty() else null
	_bones.clear()
	if _skeleton != null:
		for bone in PLACES:
			_bones.append(_skeleton.find_bone(bone))


## Nothing to show.
func rest() -> void:
	_enter(Phase.REST)


## So many charges are gathered.
func crackle(charges: int) -> void:
	if charges <= 0:
		if _phase == Phase.CRACKLE or _phase == Phase.BLAZE:
			rest()
		return
	_charges = charges
	_enter(Phase.CRACKLE)
	_until_next = 0.1


## The sword is a greatsword. bursts: it has just turned.
func blaze(bursts: bool) -> void:
	_bursts = bursts
	_falter = 0.0
	if bursts or _phase != Phase.BLAZE:
		_enter(Phase.BLAZE)


## It runs out: 0 is not yet, 1 is now.
func falter(share: float) -> void:
	_falter = clampf(share, 0.0, 1.0)


func burn_out() -> void:
	if _phase != Phase.BLAZE:
		return
	_enter(Phase.GO_OUT)
	for i in leaps:
		var turn := TAU * i / leaps + randf_range(-0.2, 0.2)
		var out := Vector3(cos(turn), randf_range(-0.15, 0.55), sin(turn))
		_add(Vector3.UP * randf_range(0.5, 1.1) + out * 0.3, out * randf_range(leap.x, leap.y), randf_range(0.0, 0.16), randf_range(0.2, 0.36))
	if not _calm:
		_burst(_sparks)
	if SkillActor.is_heard(holder):
		_audio.play()


func is_blazing() -> bool:
	return _phase == Phase.BLAZE


func is_crackling() -> bool:
	return _phase == Phase.CRACKLE


func _enter(phase: Phase) -> void:
	_phase = phase
	_age = 0.0
	_calm = GameState.get_setting(&"reduce_flash", false) == true
	_clear()
	_aura.visible = (phase == Phase.BLAZE and _bursts) or phase == Phase.GO_OUT
	ShaderParams.set_param(_arcs, &"calm", _calm)
	visible = phase != Phase.REST
	set_process(visible)
	if visible:
		_follow()
		_show_aura()


func _process(delta: float) -> void:
	super(delta)
	_age += delta
	_follow()
	if _phase == Phase.GO_OUT and _age >= out_time:
		rest()
		return
	_until_next -= delta
	if _phase == Phase.CRACKLE and _until_next <= 0.0:
		_until_next = randf_range(pause.x, pause.y) * (2.0 if _calm else 1.0) / _charges
		for i in (1 if _calm else spell):
			_jump(i * randf_range(0.04, 0.11))
	for i in range(_old.size() - 1, -1, -1):
		_old[i] += delta
		if _old[i] >= _life[i]:
			_drop(i)
	if _phase == Phase.BLAZE:
		_wound += delta * turn_rate * (0.4 if _calm else 1.0)
		var many := 0 if _calm else bolts
		while _old.size() < many:
			_jump(randf_range(0.0, 0.09))
	if _aura.visible:
		if _phase == Phase.BLAZE and _age >= burst_time:
			_aura.hide()
		_show_aura()
	_show_arcs()


## Stays with them, off the ground too.
func _follow() -> void:
	if not is_instance_valid(_fox):
		return
	var at := _fox.global_position
	var lift := 0.0
	if _skeleton != null:
		var hips := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[2]).origin
		lift = maxf(0.0, hips.y - at.y - HIPS_HIGH)
		at = Vector3(hips.x, at.y + lift, hips.z)
	global_position = at
	ShaderParams.set_param(_aura, &"lift", lift)


func _show_aura() -> void:
	var power := 1.0
	var gone := 0.0
	var flare := 0.0
	var swell := 1.0
	if _phase == Phase.BLAZE:
		# Up at once, fierce, and put out as fast.
		var share := clampf(_age / burst_time, 0.0, 1.0)
		power = smoothstep(0.0, 0.07, share) * (1.0 - smoothstep(0.72, 1.0, share))
		flare = maxf(0.0, 1.0 - share * 2.6)
		swell = 1.0 if _calm else lerpf(0.5, burst_size, 1.0 - pow(1.0 - minf(share / 0.22, 1.0), 3.0)) * (1.0 - 0.7 * smoothstep(0.6, 1.0, share))
	else:
		var share := clampf(_age / out_time, 0.0, 1.0)
		flare = maxf(0.0, 1.0 - share * 3.6)
		gone = smoothstep(0.28, 1.0, share)
	ShaderParams.set_param(_aura, &"power", power)
	ShaderParams.set_param(_aura, &"gone", gone)
	ShaderParams.set_param(_aura, &"swell", swell)
	ShaderParams.set_param(_aura, &"flare", flare * (0.3 if _calm else 1.0))


## The lines wound round the body, from the feet to over the head, end to end.
func _wind(shown: int) -> int:
	if _skeleton == null:
		return shown
	var hips := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[2]).origin - global_position
	var head := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[0]).origin - global_position
	var low := hips + Vector3.DOWN * 0.22
	var high := head + Vector3.UP * 0.5
	for strand in strands:
		if not _calm and _falter > 0.0 and sin(clock * TAU * flicker_rate * (0.6 + 0.5 * _falter) + strand * 2.1) > 0.9 - _falter * 1.3:
			continue
		var last := Vector3.ZERO
		for i in pieces + 1:
			var share := float(i) / pieces
			var turn := TAU * (_wound + float(strand) / strands + share * windings)
			var at := low.lerp(high, share) + Vector3(cos(turn), 0.0, sin(turn)) * lerpf(off_body.x, off_body.y, share)
			if i > 0:
				_put(shown, last, at - last, 0.1)
				shown += 1
			last = at
	return shown


## A bolt from one place on the body to another, or from it into the ground beside.
func _jump(wait: float) -> void:
	if _skeleton == null:
		return
	var first := randi() % _bones.size()
	var second := (first + 1 + randi() % (_bones.size() - 1)) % _bones.size()
	var from := _place(first)
	var to := _place(second)
	if randf() < 0.2:
		var turn := randf() * TAU
		to = Vector3(cos(turn), 0.0, sin(turn)) * randf_range(0.7, 1.15) + Vector3.UP * 0.05
	_add(from, to - from, wait, randf_range(bolt_life.x, bolt_life.y))


## Somewhere on the skin round one of the bones, as seen from this node.
func _place(index: int) -> Vector3:
	var room: Vector2 = PLACES[PLACES.keys()[index]]
	var at := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[index]).origin + Vector3.UP * room.x
	var turn := randf() * TAU
	return at - global_position + Vector3(cos(turn), randf_range(-0.6, 0.8), sin(turn)) * room.y


func _add(from: Vector3, way: Vector3, wait: float, life: float) -> void:
	if _old.size() >= MOST:
		return
	_from.append(from)
	_way.append(way)
	_old.append(-wait)
	_life.append(life)


func _drop(index: int) -> void:
	_from.remove_at(index)
	_way.remove_at(index)
	_old.remove_at(index)
	_life.remove_at(index)


func _clear() -> void:
	_from.clear()
	_way.clear()
	_old.clear()
	_life.clear()
	_show_arcs()


func _show_arcs() -> void:
	var shown := 0
	for i in _old.size():
		if _old[i] < 0.0:
			continue
		_put(shown, _from[i], _way[i], _old[i] / _life[i])
		shown += 1
	if _phase == Phase.BLAZE:
		shown = _wind(shown)
	_arcs.multimesh.visible_instance_count = shown
	_arcs.visible = shown > 0


func _put(index: int, from: Vector3, way: Vector3, age: float) -> void:
	_arcs.multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, from))
	_arcs.multimesh.set_instance_custom_data(index, Color(way.x, way.y, way.z, age))
