class_name AbyssBladeFire
extends Node3D
## The fire of an abyssal sword. It clings to the blade while a cut is prepared: uneven flame, embers sliding toward the
## point and left behind as the sword moves, thin black smoke off its back. In the last moment it is drawn into the
## steel, which cracks open with light, and it bursts out again with the cut. Hangs on the part that is the sword.

const LOOK := preload("res://art/materials/abyss_blade_fire.tres")
const SOFT := preload("res://art/materials/abyss_soft_blade_fire.tres")
const STEEL := preload("res://art/materials/abyss_aura_blade.tres")
## Share of a wind-up the fire grows for; for the rest of it, it is drawn in.
const DRAW_IN := 0.62
## How far it is drawn in, and how far and how long it bursts out.
const DRAWN := 0.25
const BURST := 1.25
const BURST_TIME := 0.16
const FADE_TIME := 0.14
## Seconds its trail is drawn for from the blow on, and how far up the blade it reaches toward the hilt.
const TRAIL_TIME := 0.24
const TRAIL_FROM := 0.42
## Tongues along it, and how wide each is in metres.
const TONGUES := 24
const GIRTH := 0.8

var _length := 1.0
var _look: DemonFxLook
var _flame: MultiMeshInstance3D
var _steel: Array[MeshInstance3D] = []
var _embers: AbyssSparks
var _slides: AbyssSparks
var _smoke: AbyssSparks
var _seconds := 0.0
var _age := 0.0
var _strength := 1.0
var _clock := 0.0
## True while it runs up from the hilt instead of catching everywhere at once.
var _runs_up := false
## See hang_on().
var _alone := false
## Where along it the fire starts: 0 at the hilt, 0.5 in the middle.
var _starts_at := 0.0
## Kept burning low for as long as this is above 0.
var _low := 0.0
## Seconds since it was let go, below 0 while it is held.
var _loose := 0.0
var _trails_on := false
var _bursts := false
var _power := 0.0
var _trail: AbyssTrail
var _hilt := Vector3.ZERO
var _point := Vector3.ZERO


## hilt and tip are in the space of part. With alone only the part itself lights up, not what hangs on it: a fist and
## not the sword it holds.
static func hang_on(part: Node3D, hilt: Vector3, tip: Vector3, look: DemonFxLook, alone: bool = false) -> AbyssBladeFire:
	var fire := AbyssBladeFire.new()
	fire.name = "BladeFire"
	fire._look = look
	fire._alone = alone
	part.add_child(fire)
	fire._build(part, hilt, tip)
	return fire


func _build(part: Node3D, hilt: Vector3, tip: Vector3) -> void:
	add_to_group(DarkVeil.SHOWN_GROUP)
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	var meshes: Array[Node] = []
	if not _alone:
		meshes = part.find_children("*", "MeshInstance3D", true, false)
	if part is MeshInstance3D:
		meshes.append(part)
	for mesh: MeshInstance3D in meshes:
		if mesh.is_in_group(HitReactionManager.NO_FLASH_GROUP) or mesh.is_in_group(DarkVeil.SHOWN_GROUP) or mesh.get_parent() is AbyssBladeFire:
			continue
		_steel.append(_shell(mesh, mesh.mesh, STEEL))
	_length = (tip - hilt).length() * part.global_basis.get_scale().y
	var up := (tip - hilt).normalized()
	var right := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	transform = Transform3D(Basis(right, up, right.cross(up)).scaled(Vector3.ONE / part.global_basis.get_scale()), hilt)
	_hilt = hilt.lerp(tip, TRAIL_FROM)
	_point = tip
	_trail = AbyssTrail.new()
	_trail.add_to_group(DarkVeil.SHOWN_GROUP)
	_trail.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	add_child(_trail)
	_trail.wear(_look)
	_flame = _light_tongues()
	_embers = _stream(AbyssSparks.Kind.EMBER, 22)
	_embers.initial_velocity_min = 0.3
	_embers.initial_velocity_max = 1.6
	_embers.gravity = Vector3(0.0, 2.5, 0.0)
	_slides = _stream(AbyssSparks.Kind.MOTE, 8)
	_slides.local_coords = true
	_slides.particle_flag_align_y = true
	_slides.gravity = Vector3.ZERO
	_slides.direction = Vector3.UP
	_slides.spread = 3.0
	_slides.lifetime = 0.45
	_slides.initial_velocity_min = _length
	_slides.initial_velocity_max = _length * 2.0
	_smoke = _stream(AbyssSparks.Kind.SMOKE, 6)
	_smoke.scale_amount_min = 0.5
	_smoke.scale_amount_max = 1.0
	_smoke.initial_velocity_max = 0.5
	_show()


## Tongues out of the blade all along it, swept toward its point, the longest in the middle.
func _light_tongues() -> MultiMeshInstance3D:
	var flame := AbyssFire.bed(TONGUES, SOFT if _look.soft else LOOK, _look.soft)
	flame.name = "FireShell"
	flame.add_to_group(DarkVeil.SHOWN_GROUP)
	flame.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	flame.visible = false
	add_child(flame)
	_look.paint(flame)
	for i in TONGUES:
		var share := (i + 0.5) / TONGUES
		var out := Vector3.BACK.rotated(Vector3.UP, i * 2.4)
		var tall := _length * lerpf(0.26, 0.42, sin(PI * share)) * randf_range(0.8, 1.2)
		AbyssFire.set_tongue(flame, i, Vector3.UP * _length * share * 0.92 + out * 0.05, (Vector3.UP + out * 0.38).normalized(), out, tall,
				GIRTH * randf_range(0.75, 1.15), 1.0 - share * 0.5, share)
	return flame


func _shell(on: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var shell := MeshInstance3D.new()
	shell.name = "FireShell"
	shell.mesh = mesh
	shell.material_override = material
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.add_to_group(DarkVeil.SHOWN_GROUP)
	shell.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	shell.visible = false
	on.add_child(shell)
	_look.paint(shell)
	return shell


func _stream(kind: AbyssSparks.Kind, count: int) -> AbyssSparks:
	var sparks := AbyssSparks.stream(self, kind, count, _look)
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(0.08, _length * 0.42, 0.08)
	sparks.position = Vector3.UP * _length * 0.55
	sparks.add_to_group(DarkVeil.SHOWN_GROUP)
	return sparks


## Burns for the seconds of a wind-up and bursts at its end. strength is how high it burns, about 0.6 for a light cut and
## 1.4 for the heaviest. runs_up lights it from the hilt to the point.
func charge(seconds: float, strength: float = 1.0, runs_up: bool = false) -> void:
	_seconds = maxf(seconds, 0.05)
	_age = 0.0
	_strength = strength
	_runs_up = runs_up
	_loose = -1.0
	_bursts = false


## With runs_up it catches from this place along the blade toward both ends: 0 the hilt, 0.5 the middle.
func catching_from(place: float) -> AbyssBladeFire:
	if is_equal_approx(place, _starts_at):
		return self
	_starts_at = place
	for i in TONGUES:
		var share := (i + 0.5) / TONGUES
		var far := absf(share - place) / maxf(place, 1.0 - place)
		_flame.multimesh.set_instance_custom_data(i, Color(1.0 - share * 0.5, far, 0.0, 0.0))
	return self


## Burns in other colours from now on, as soft or as solid as before.
func wear(look: DemonFxLook) -> void:
	if look == _look:
		return
	_look = look
	_trail.wear(look)
	look.paint(_flame)
	for shell in _steel:
		look.paint(shell)


## Burns low and steady until told 0: a guard, a channel.
func burn_low(strength: float) -> void:
	_low = strength


## Leaves its trail for as long as this is on: a whirl.
func trail_on(on: bool) -> void:
	_trails_on = on


## Goes out without a burst: the wind-up was cut short.
func put_out() -> void:
	_low = 0.0
	_trails_on = false
	if _loose < 0.0:
		_loose = 0.0
		_bursts = false


func is_burning() -> bool:
	return _power > 0.0


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_clock += delta
	if _loose < 0.0:
		_age += delta
		if _age >= _seconds:
			_loose = 0.0
			_bursts = true
	else:
		_loose += delta
	_trail.draw(_trails_on or (_loose >= 0.0 and _bursts and _loose < TRAIL_TIME))
	var sword := get_parent() as Node3D
	_trail.follow(sword.to_global(_hilt), sword.to_global(_point), delta)
	_show()


func _show() -> void:
	var share := clampf(_age / _seconds, 0.0, 1.0) if _seconds > 0.0 else 0.0
	var steel := 0.0
	if _loose < 0.0:
		# It grows, then is pressed into the blade, which takes up the light.
		_power = smoothstep(0.0, DRAW_IN * 0.7, share)
		var pressed := smoothstep(DRAW_IN, 0.95, share)
		_power = lerpf(_power, DRAWN, pressed)
		steel = lerpf(0.25 * share, 1.6, pressed)
	elif _bursts and _loose < BURST_TIME + FADE_TIME:
		_power = lerpf(BURST, 0.0, smoothstep(BURST_TIME * 0.4, BURST_TIME + FADE_TIME, _loose))
		steel = 1.6 * (1.0 - smoothstep(0.0, BURST_TIME + FADE_TIME, _loose))
	else:
		_power = move_toward(_power, 0.0, 0.12)
	_power = maxf(_power, _low)
	steel = maxf(steel, _low * 0.9)
	var burns := _power > 0.01
	_flame.visible = burns
	for shell in _steel:
		shell.visible = steel > 0.01
		if shell.visible:
			ShaderParams.set_param(shell, &"power", steel)
			ShaderParams.set_param(shell, &"clock", _clock)
	_embers.flow(_power > 0.35)
	_slides.flow(_loose < 0.0 or _low > 0.0)
	_smoke.flow(_power > 0.5)
	if not burns:
		return
	var height := clampf(_power, 0.0, BURST) * (0.6 + 0.4 * _strength)
	var lit := smoothstep(0.0, DRAW_IN, share) if _runs_up and _loose < 0.0 else 1.0
	ShaderParams.set_param(_flame, &"power", height)
	ShaderParams.set_param(_flame, &"lit", lit)
	ShaderParams.set_param(_flame, &"clock", _clock)
