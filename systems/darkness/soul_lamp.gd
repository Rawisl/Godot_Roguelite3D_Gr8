class_name SoulLamp
extends Node3D
## A lamp of the dark point beside a lane. Its twin stands across that lane and shares its fire: what one is given or
## loses the other is too, and they burst together. A little flame always stands in it. Fed, the flame and the ground it
## lights grow with the fire it holds and shrink as that burns down, and its light burns the dark shells off
## (LightZone.burns_shells). SoulLamps feeds it and burns it down.
## Without fire a ring on the ground calls for it, louder while the commander has spots to give.
## Its light slows them too. The commander beside it can burst it: all its fire goes at once, and whatever stands in its
## light loses its shields, is stunned and burns with blue fire.

## Metres a second its light spreads at when it is fed.
const SPREAD_SPEED := 30.0
## Metres its light may be off before it is drawn anew while the fire burns down.
const LIGHT_STEP := 0.1
## How fast the flame follows the fire.
const FLAME_SPEED := 5.0
const ACTION := &"interact"
## Name of its slow on an enemy.
const SLOW := &"soul_lamp"
const PROMPT_HEIGHT := 4.8
## Pixels round the lamp a tap on a phone counts in.
const TAP_RADIUS := 110.0
const BURST_SHAKE := 0.25
## Seconds the wave of light of a burst takes to the edge of what it struck.
const WAVE_SECONDS := 0.6
## Metres up to the bowl its fire stands in.
const BOWL := 1.5

## Name of the lane curve it stands by, whose units burn it down.
@export var lane: StringName = &""
## Size of the little flame it always has, and of the flame with all the fire it holds.
@export var flame_rest: float = 0.32
@export var flame_most: float = 1.5
## Colours of its embers and of its burst.
@export var fire_look: DemonFxLook
## How loud it calls for fire, 0 to 1: while the commander has nothing to give, and while there are spots to feed.
@export var call_idle: float = 0.35
@export var call_ready: float = 1.0
## How much bigger its flame flares for a moment as a soul lands in it, and how fast that is over.
@export var flare: float = 0.35
@export var flare_fade: float = 1.6
## Height in metres of the fire its burst throws up, with the least fire and with all it holds.
@export var burst_fire_least: float = 3.5
@export var burst_fire_most: float = 7.0

## The lamp across the lane. Set by SoulLamps.
var twin: SoulLamp
## Game seconds of fire left, the same in both.
var fuel := 0.0
## The commander stands close enough to feed or burst it. Kept by SoulLamps.
var hero_near := false
## The commander has spots to feed, and no lamp burns any more (WAVE ???). Kept by SoulLamps.
var hero_carries := false
var resting := false
var _data: DarknessData
var _zone: LightZone
var _prompt: Label3D
var _motes: AbyssSparks
var _calling := 0.0
## Co-op server: the player whose burst it is.
var burst_by: Node = null
var _flared := 0.0
var _flame_size := 0.0
## Enemies a burst set alight that its wave has not reached yet, and the seconds until it does. Only the picture waits.
var _to_light: Dictionary[int, float] = {}

@onready var _flame: MeshInstance3D = %Flame
@onready var _call: MeshInstance3D = %Call


func _ready() -> void:
	# Each flame has a height and a falter of its own.
	_flame.material_override = _flame.material_override.duplicate()
	_flame_size = flame_rest
	_flame.scale = Vector3.ONE * flame_rest
	_call.material_override = _call.material_override.duplicate()
	if GameState.get_setting(&"reduced_motion", false) == true:
		(_call.material_override as ShaderMaterial).set_shader_parameter(&"pace", 0.0)
	_motes = AbyssSparks.stream(self, AbyssSparks.Kind.MOTE, 6, fire_look)
	_motes.position.y = BOWL + 0.1
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = 0.45
	_prompt = Label3D.new()
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.font_size = 64
	_prompt.pixel_size = 0.006
	_prompt.outline_size = 16
	_prompt.position.y = PROMPT_HEIGHT
	_prompt.visible = false
	add_child(_prompt)


func setup(data: DarknessData) -> void:
	_data = data


func is_burning() -> bool:
	return fuel > 0.0


## True when one more spot goes in without any of it going to waste.
func has_room() -> bool:
	return fuel + _data.spot_burn <= _data.lamp_most + 0.001


## How far it has grown, 0 with no fire to 1 with all it holds.
func grown() -> float:
	return pow(clampf(fuel / _data.lamp_most, 0.0, 1.0), _data.lamp_growth)


## Metres it lights with the fire it has.
func light_reach() -> float:
	return _reach_with(fuel / _data.lamp_most)


## Metres it lights with that share of all the fire it holds.
func _reach_with(share: float) -> float:
	return lerpf(_data.lamp_rest, _data.lamp_light, pow(clampf(share, 0.0, 1.0), _data.lamp_growth))


func pair() -> Array[SoulLamp]:
	var both: Array[SoulLamp] = [self]
	if twin != null:
		both.append(twin)
	return both


func add_fire(seconds: float) -> void:
	for lamp in pair():
		lamp._gain(seconds)


func take_fire(seconds: float) -> void:
	for lamp in pair():
		lamp._lose(seconds)


func _gain(seconds: float) -> void:
	if seconds <= 0.0:
		return
	if not is_burning():
		_catch_fire()
	fuel = minf(fuel + seconds, _data.lamp_most)


func _lose(seconds: float) -> void:
	if not is_burning():
		return
	fuel = maxf(fuel - seconds, 0.0)
	if not is_burning() and is_instance_valid(_zone):
		_zone.burns_shells = false


## The living enemies in its light.
func lit() -> Array[Enemy]:
	return _zone.enemies() if is_instance_valid(_zone) else ([] as Array[Enemy])


## Slows what stands in the light of its fire for some game seconds. Renewed by SoulLamps.
func slow_lit(seconds: float) -> void:
	if not is_burning():
		return
	for enemy in lit():
		enemy.apply_slow(_data.lamp_slow, seconds, -1, SLOW)


func _catch_fire() -> void:
	if is_instance_valid(_zone):
		_zone.start_burning()
	EventBus.sfx_requested.emit(&"fire_burst", global_position, -1)


## A soul lands in the bowl.
func take_soul() -> void:
	if GameState.get_setting(&"reduced_motion", false) != true:
		_flared = flare


## Where a soul flies to.
func bowl() -> Vector3:
	return global_position + Vector3.UP * (BOWL + 0.4)


## Brings the light to the reach of the fire: out as it is fed, in as it burns down or goes all at once.
func _tend_light(delta: float) -> void:
	if resting:
		return
	if not is_instance_valid(_zone):
		var rule := DarknessRule.find(get_tree())
		_zone = rule.light_lamp(self) if rule != null else null
		if _zone == null:
			return
		if is_burning():
			_zone.start_burning()
	var reach := light_reach()
	var gap := reach - _zone.radius
	if is_zero_approx(gap) or (is_burning() and gap < 0.0 and gap > -LIGHT_STEP):
		return
	var speed := SPREAD_SPEED if gap > 0.0 else _data.lamp_light / maxf(_data.lamp_fade, 0.01)
	_zone.resize(move_toward(_zone.radius, reach, speed * delta))


## The motes and the ring on the ground that say it wants fire.
func _call_for_fire(delta: float) -> void:
	var wanted := 0.0
	if not is_burning() and not resting:
		wanted = call_ready if hero_carries else call_idle
	_calling = move_toward(_calling, wanted, delta * 2.0)
	_call.visible = _calling > 0.0
	_motes.flow(wanted > 0.0)
	if _call.visible:
		(_call.material_override as ShaderMaterial).set_shader_parameter(&"wanted", _calling)


func _process(delta: float) -> void:
	_tend_light(delta)
	_tend_flame(delta)
	_call_for_fire(delta)
	_run_wave(delta)
	_prompt.visible = can_burst()
	if _prompt.visible:
		_prompt.text = _prompt_text()


#region The burst
## Co-op client: the fire the server says it has.
func follow(fire: float) -> void:
	if fire > fuel + 0.01:
		take_soul()
	fuel = fire


## The picture of a burst alone, on a player's machine. As far as the fire it spent lit: the word that the lamp is out
## may have come first, and the light gone back in.
func show_burst(strength: float) -> void:
	if is_instance_valid(_zone):
		_show_burst(strength, _reach_with(strength))


## Only with an enemy in the light of either, so that no fire is thrown away by a stray key.
func can_burst() -> bool:
	return hero_near and fuel >= _data.burst_least and pair().any(func(lamp: SoulLamp) -> bool: return not lamp.lit().is_empty())


## Spends all the fire of both at once. False when it cannot burst now. What stands in both lights is struck once.
func burst() -> bool:
	if not can_burst():
		return false
	if CoopMode.is_client():
		CoopMode.ask(CoopProtocol.Ask.LAMP, SoulLamps.find(get_tree()).number_of(self))
		return true
	var strength := fuel / _data.lamp_most
	var struck: Array[Enemy] = []
	for lamp in pair():
		for enemy in lamp.lit():
			if not struck.has(enemy):
				struck.append(enemy)
				lamp._strike(enemy, strength)
		# A server has no eyes, and every player's machine draws its own (show_burst).
		if not CoopMode.is_server():
			lamp._show_burst(strength, lamp._zone.radius)
	EventBus.sfx_requested.emit(&"enemy_explode", global_position, -1)
	EventBus.screen_shake_requested.emit(BURST_SHAKE, &"soul_lamp")
	take_fire(fuel)
	return true


## A pillar of fire out of the bowl, embers thrown over the ground, and two waves: a quick low one and the wall of
## light that runs to the edge of what it struck, reach metres out.
func _show_burst(strength: float, reach: float) -> void:
	var level := get_parent()
	var bowl := global_position + Vector3.UP * BOWL
	AbyssFlash.light(level, bowl + Vector3.UP, fire_look, reach * 0.8, lerpf(3.0, 6.0, strength), 0.45)
	AbyssFire.rise(level, bowl, lerpf(burst_fire_least, burst_fire_most, strength), 1.2, fire_look, 0.8)
	AbyssShock.roll(level, global_position, reach * 0.45, fire_look, 1.6, 0.3)
	AbyssShock.roll(level, global_position, reach, fire_look, 1.0, WAVE_SECONDS)
	AbyssSparks.throw(level, AbyssSparks.Kind.EMBER, bowl, Vector3.UP, roundi(lerpf(14.0, 30.0, strength)), fire_look, 14.0, 70.0, 0.5)
	AbyssSparks.throw(level, AbyssSparks.Kind.MOTE, bowl, Vector3.UP, 12, fire_look, 5.0, 80.0, 1.0)


## The lamp is the source, so the demons do not all turn on the commander; the kill still counts as the commander's.
## The hit on a boss is not typeless: that is a tower's, and a boss takes only a part of those.
func _strike(enemy: Enemy, strength: float) -> void:
	if enemy.is_boss():
		var info := DamageInfo.new(maxi(1, roundi(enemy.health.max_hp * _data.burst_boss_share * strength)), Enums.DamageType.MAGIC, self, 0.0, Vector3.ZERO, true)
		info.is_area = true
		enemy.take_damage(info)
		return
	enemy.health.break_shell()
	enemy.break_guard(_data.burst_stun)
	enemy.apply_long_stun(_data.burst_stun)
	var burnt := enemy.health.max_hp * _data.burst_burn_share * strength
	var hero: Node = burst_by if is_instance_valid(burst_by) else get_tree().get_first_node_in_group(&"commander")
	if enemy.apply_burn(burnt, _data.burst_burn_seconds, Enums.DamageType.MAGIC, hero):
		var gap := (enemy.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
		_to_light[enemy.get_instance_id()] = gap.length() / maxf(_zone.radius, 1.0) * WAVE_SECONDS * 0.5


## The enemies catch fire as the wave runs over them, a few each frame and not all in one.
func _run_wave(delta: float) -> void:
	if _to_light.is_empty():
		return
	for id: int in _to_light.keys():
		_to_light[id] -= delta
		if _to_light[id] > 0.0:
			continue
		_to_light.erase(id)
		var enemy := instance_from_id(id) as Enemy
		if enemy != null and not enemy.is_dead and enemy.burn_timer > 0.0:
			SoulBurn.set_on(enemy, enemy.burn_timer)


func _unhandled_input(event: InputEvent) -> void:
	if not _prompt.visible:
		return
	if event.is_action_pressed(ACTION) and not event.is_echo():
		if burst():
			get_viewport().set_input_as_handled()
		return
	var touch := event as InputEventScreenTouch
	if touch != null and touch.pressed and _is_tapped(touch.position):
		burst()


func _is_tapped(at: Vector2) -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and camera.unproject_position(global_position + Vector3.UP).distance_to(at) <= TAP_RADIUS


func _prompt_text() -> String:
	var strength := fuel / _data.lamp_most
	var line := tr(&"hud.soul_lamp.burst").format({
		"percent": roundi(_data.burst_burn_share * strength * 100.0),
		"seconds": String.num(_data.burst_stun, 1),
	})
	return line if PhoneInput.enabled else "[%s]  %s" % [TownStallPanel.key_text(ACTION), line]
#endregion


func _tend_flame(delta: float) -> void:
	_flame.visible = not resting
	_flame_size = lerpf(_flame_size, lerpf(flame_rest, flame_most, grown()), 1.0 - exp(-FLAME_SPEED * delta))
	_flared = move_toward(_flared, 0.0, delta * flare_fade)
	_flame.scale = Vector3.ONE * _flame_size * (1.0 + _flared)
	var falters: bool = is_burning() and fuel < _data.lamp_low and GameState.get_setting(&"reduced_motion", false) != true
	(_flame.material_override as ShaderMaterial).set_shader_parameter(&"falter", 1.0 if falters else 0.0)
