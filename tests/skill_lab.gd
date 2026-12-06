extends Node3D
## Skill VFX lab. Run with F6, then use the editor's 3D camera override to look around. Each
## station casts its skill on its own pad: the visuals and the fox playing the commander's clips,
## with no skill logic and no damage. Skills with logic (Whirlwind, Sword
## Wave, Firebomb, Blade Tempest) take their sizes and cooldowns from data/skills/; the visual-only
## ones use the numbers below. The panel swaps each station's skill and tier, casts by hand, and
## switches auto cast, no cooldown, level, game speed, pause, reduced flashing and sword colours.

const SKILLS: Array[StringName] = [&"whirlwind", &"sword_wave", &"firebomb", &"blade_tempest",
	&"ground_pound", &"vortex_pull", &"gravity_well", &"sky_blade", &"triple_dash", &"blade_rain"]
const DATA_DIR := "res://data/skills/%s.tres"
## Fox standing on each pad (no logic, idle loop). Turned off in the panel it is hidden and the
## skills get no caster. Triple Dash slides it along the dashes and back.
const FOX_SCENE := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
const FOX_IDLE := &"general/Idle_A"
const FOX_SPIN := &"melee/Melee_2H_Attack_Spinning"
## Skill clips and the second, in each clip, of the moment the effect goes off (the blade passing in
## front, the bomb leaving the paw, the sword hitting the floor), played from "from" at "speed"; the
## Blender-made Skill_* clips are built three times slow. Sword Wave and Firebomb play as the
## commander plays them (its SKILL_CLIPS): effect at the cast, the hit 0.1 s later, the high-tier
## chop wave_cross_delay after that. Skills with no logic yet have their effect wait for the hit.
const FOX_SKILL := {
	&"sword_wave": {"clip": &"skill/Skill_SwordWave_C", "hit": 0.93, "speed": 4.3, "from": 0.5},
	&"sword_wave_high": {"clip": &"skill/Skill_SwordWave_B", "hit": 0.93, "speed": 4.0, "from": 0.53},
	&"firebomb": {"clip": &"skill/Skill_Throw_Left", "hit": 0.75, "speed": 3.0, "from": 0.45},
	&"ground_pound": {"clip": &"skill/Melee_2H_Attack_Chop", "hit": 0.87, "speed": 2.0, "from": 0.2},
}
## Triple Dash: one clip per dash, the blade passing in front at hit; the last lunges in its first
## spin_from seconds and turns its 390 degrees by spin_to.
const FOX_DASHES: Array[StringName] = [&"skill/Skill_TripleDash_Right", &"skill/Skill_TripleDash_Left", &"skill/Skill_TripleDash_Spin"]
const FOX_DASH_HIT := 1.13
const FOX_DASH_SPIN_FROM := 1.0
const FOX_DASH_SPIN_TO := 2.25
## Blade Rain's high-tier finish: the sword driven into the floor at plunge, as the great sword lands.
## High-tier finish: the raise (sword up, then point turned down) as the finish starts, held until
## the great sword starts down, then the stab, played FOX_RAIN_SPEED times as fast so its point is
## straight down well within 0.2 s and the sword is in the floor as the great sword lands.
const FOX_RAIN_RAISE := &"skill/Skill_BladeRain_Raise"
const FOX_RAIN_RAISE_TIME := 0.5
## The raise waits for this small sword (counting from 1) to start stabbing down.
const FOX_RAIN_RAISE_AFTER := 10
const FOX_RAIN_FINALE := &"skill/Skill_BladeRain_Finale"
const FOX_RAIN_SPEED := 3.0
## Blade Rain's other clips: the summon (played over the swords' rise and lift), the point held while
## they chase, and the swing out when a click cuts the low tier short.
const FOX_RAIN_SUMMON := &"skill/Skill_BladeRain_Summon"
const FOX_RAIN_POINT := &"skill/Skill_BladeRain_Point"
const FOX_RAIN_LAUNCH := &"skill/Skill_BladeRain_Launch"
const FOX_RAIN_LAUNCH_SPEED := 3.0
## Gathering casts, played as the commander plays them (read from its CAST_SKILLS).
const CAST_SKILLS: Dictionary = preload("res://entities/commander/commander.gd").CAST_SKILLS
const CAST_RETURN_BLEND: float = preload("res://entities/commander/commander.gd").CAST_RETURN_BLEND
## Visual-only skills: radius per tier, cooldown, how long the cast keeps the station busy.
const VFX_ONLY := {
	&"ground_pound": {"radius": [4.5, 6.75], "cooldown": 6.0, "busy": 0.5},
	&"vortex_pull": {"radius": [6.5, 13.0], "cooldown": 8.0, "busy": 3.2},
	&"gravity_well": {"radius": [10.0, 13.0], "cooldown": 12.0, "busy": 3.0},
	&"sky_blade": {"radius": [3.0, 4.0], "cooldown": 4.0, "busy": 1.6},
	&"triple_dash": {"radius": [2.0, 2.0], "cooldown": 5.0, "busy": 2.0},
	&"blade_rain": {"radius": [4.0, 4.0], "cooldown": 16.0, "busy": 13.5},
}
## Rarity tiers of the visual-only skills: the low one, then the high one.
const TIERS := {
	&"whirlwind": ["C", "B"],
	&"sword_wave": ["C", "B"],
	&"firebomb": ["C", "B"],
	&"blade_tempest": ["B", "A"],
	&"ground_pound": ["C", "B"],
	&"vortex_pull": ["B", "A"],
	&"gravity_well": ["A", "S"],
	&"sky_blade": ["C", "B"],
	&"triple_dash": ["B", "A"],
	&"blade_rain": ["A", "S"],
}
## How long a plain cast keeps the station busy.
const CAST_TIME := 0.5
## Gap between two casts with no cooldown, so one effect can be told from the next.
const NO_COOLDOWN_GAP := 0.4
## Firebomb lands and Gravity Well opens this far in front of the station (towards the camera).
const AHEAD := 3.0
const SWORDS: Array[StringName] = [&"sword_base", &"frost", &"chain_lightning", &"burn", &"rampage", &"swift"]
## Floors to try the colours on: the dark lab floor, then the level's grass and dirt. On grass and
## dirt the pads take the floor material too, so Ground Pound's blocks pick up that colour.
const FLOORS: Array[String] = ["dark", "grass", "dirt"]
const FLOOR_MATERIALS := {
	"grass": preload("res://art/materials/env_grass.tres"),
	"dirt": preload("res://art/materials/env_dirt.tres"),
}
const DEFAULT_SKILLS: Array[StringName] = [&"whirlwind", &"sword_wave", &"firebomb", &"blade_tempest",
	&"ground_pound", &"vortex_pull", &"gravity_well", &"gravity_well"]

@onready var _fx: SkillFxManager = $SkillFxManager
@onready var _stations_root: Node3D = $Stations
@onready var _rows: VBoxContainer = %Rows
@onready var _globals: HFlowContainer = %Globals
@onready var _ground: MeshInstance3D = $Ground
@onready var _panel: PanelContainer = $UI/Panel

var _stations: Array[Dictionary] = []
var _data: Dictionary = {}
var _auto := true
var _no_cooldown := false
var _level := 1
var _sword := 0
var _reduce_flash := false
var _time := 0.0
var _toggles: Dictionary = {}
var _floor := 0
var _show_fox := true
var _dark_ground: Material
var _dark_pad: Material
## The station the panel edits, and its controls.
var _selected := 0
var _station_pick: OptionButton
var _skill_pick: OptionButton
var _tier_button: Button
var _state_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the panel works under Pause; stations hold
	_fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	var i := 0
	for station: Node3D in _stations_root.get_children():
		_stations.append(_make_station(station, DEFAULT_SKILLS[i % DEFAULT_SKILLS.size()], i >= 7))
		i += 1
	_build_globals()
	_build_editor()
	_build_panel_toggle()
	EventBus.weapon_equipped.emit(SWORDS[_sword])


func _make_station(node: Node3D, skill: StringName, high: bool) -> Dictionary:
	# Holder > Model > fox, so afterimages find the "Model" node as they do on the commander.
	var holder := Node3D.new()
	holder.name = "FoxHolder"
	node.add_child(holder)
	var model := Node3D.new()
	model.name = "Model"
	holder.add_child(model)
	model.add_child(FOX_SCENE.instantiate())
	holder.look_at(holder.global_position + Vector3.BACK, Vector3.UP, true)
	# The player with the fox clips (skill library included), not the glb's own.
	var anim := model.find_child("FoxAnimationPlayer", true, false) as AnimationPlayer
	_play_fox(anim, FOX_IDLE, 0.0)
	return {"node": node, "label": node.get_node("Label") as Label3D, "skill": skill, "high": high,
		"ready_at": 0.0, "busy_until": 0.0, "spin_until": -1.0, "waves": -1, "wave_start": 0.0,
		"fox": holder, "anim": anim}


## Plays clip on the fox from the from seconds to to (its end when below 0), squeezed into time
## seconds (0 keeps its speed, looping idle); with to given it stops and holds there.
func _play_fox(anim: AnimationPlayer, clip: StringName, time: float, from := 0.0, to := -1.0) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	var end := to if to > 0.0 else anim.get_animation(clip).length
	var speed := (end - from) / time if time > 0.0 else 1.0
	anim.play(clip, 0.05, speed)
	if from > 0.0:
		anim.seek(from, true)
	if to > 0.0 and time > 0.0:
		get_tree().create_timer(time, false).timeout.connect(func() -> void:
			if anim.assigned_animation == clip:
				anim.seek(to, true)
				anim.pause())


## Plays the skill's clip from FOX_SKILL on the fox and returns the seconds until its hit, when the
## effect should go off (0 with the fox hidden).
func _strike_fox(s: Dictionary, key: StringName) -> float:
	if not _show_fox:
		return 0.0
	var spec: Dictionary = FOX_SKILL[key]
	var anim: AnimationPlayer = s.anim
	var from := float(spec.get("from", 0.0))
	var speed := float(spec.speed)
	var length := anim.get_animation(spec.clip).length if anim.has_animation(spec.clip) else 0.0
	_play_fox(anim, spec.clip, (length - from) / speed, from)
	get_tree().create_timer((length - from) / speed, false).timeout.connect(_idle_after.bind(anim, spec.clip))
	return (float(spec.hit) - from) / speed


## Back to idle, unless a later cast already plays something else.
func _idle_after(anim: AnimationPlayer, clip: StringName) -> void:
	if anim.assigned_animation == clip:
		_play_fox(anim, FOX_IDLE, 0.0)


## Calls fx after delay seconds (at once for 0).
func _after(delay: float, fx: Callable) -> void:
	if delay <= 0.0:
		fx.call()
	else:
		get_tree().create_timer(delay, false).timeout.connect(fx)


func _caster(s: Dictionary) -> Node3D:
	return s.fox if _show_fox else null


## The commander's gathering cast of skill on the fox, length seconds: its clip held on the last
## frame, then each stage (the high tier's too when high) as CAST_SKILLS times it, then idle.
func _cast_fox(s: Dictionary, skill: StringName, length: float, high: bool) -> void:
	if not _show_fox:
		return
	var cast: Dictionary = CAST_SKILLS[skill]
	_play_fox(s.anim, cast.clip, float(cast.get("clip_time", 0.0)), 0.0, float(cast.get("clip_to", -1.0)))
	var stages: Array = (cast.get("stages", []) as Array).duplicate()
	if high:
		stages.append_array(cast.get("high_stages", []))
	stages.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var tween := create_tween()
	var at := 0.0
	var end := length
	for stage: Array in stages:
		tween.tween_interval(float(stage[0]) - at)
		at = float(stage[0])
		var from := float(stage[2]) if stage.size() > 2 else 0.0
		var time := float(stage[3]) if stage.size() > 3 else length - at
		tween.tween_callback(_play_fox.bind(s.anim, stage[1], time, from))
		if stage.size() > 4 and bool(stage[4]):
			# The cast is over once this clip has played.
			end = minf(end, at + time)
	tween.tween_interval(end - at)
	tween.tween_callback(func() -> void: (s.anim as AnimationPlayer).play(FOX_IDLE, CAST_RETURN_BLEND))


## The fox's spinning swing squeezed into time seconds, then back to idle.
func _spin_fox(s: Dictionary, time: float) -> void:
	if not _show_fox:
		return
	_play_fox(s.anim, FOX_SPIN, time)
	get_tree().create_timer(time, false).timeout.connect(_play_fox.bind(s.anim, FOX_IDLE, 0.0))


## Blade Rain on the fox: the summon over the swords' rise and lift, the sword pointed ahead while
## they chase, then (low tier) idle as they fade, or (high tier) the finish.
func _rain_fox(s: Dictionary, area: SkillAreaFx) -> void:
	if not _show_fox:
		return
	var anim: AnimationPlayer = s.anim
	_play_fox(anim, FOX_RAIN_SUMMON, area.rain_lift_end)
	var tween := create_tween()
	s["rain_tween"] = tween
	tween.tween_interval(area.rain_lift_end)
	tween.tween_callback(func() -> void:
		_play_fox(anim, FOX_RAIN_POINT, 0.0)
		s["face_rain"] = true)
	var end := area.rain_lift_end + (area.rain_high_chase_time if s.high else area.rain_chase_time)
	tween.tween_interval(end - area.rain_lift_end)
	if s.high:
		tween.tween_callback(_rain_finale_fox.bind(s, area))
	else:
		tween.tween_callback(_rain_done_fox.bind(s, CAST_RETURN_BLEND))


## Turns the fox (no clip) towards the middle of its Blade Rain's small swords.
func _face_rain(s: Dictionary) -> void:
	var fox: Node3D = s.fox
	var centre := _fx.area_fx().blade_rain_centre(fox)
	if centre == Vector3.INF:
		return
	var flat := Vector3(centre.x - fox.global_position.x, 0.0, centre.z - fox.global_position.z)
	if flat.length() > 0.2:
		fox.look_at(fox.global_position + flat, Vector3.UP, true)


## Blade Rain over for the fox: back to idle, facing its pad's way again.
func _rain_done_fox(s: Dictionary, blend: float) -> void:
	s["face_rain"] = false
	var fox: Node3D = s.fox
	fox.look_at(fox.global_position + Vector3.BACK, Vector3.UP, true)
	(s.anim as AnimationPlayer).play(FOX_IDLE, blend)


## A click cut the chase short: the low tier swings its sword out after the swords, the high tier
## goes into its finish now.
func _rain_released(s: Dictionary, area: SkillAreaFx) -> void:
	if not _show_fox:
		return
	var tween: Tween = s.get("rain_tween")
	if tween != null and tween.is_valid():
		tween.kill()
	if s.high:
		_rain_finale_fox(s, area)
		return
	var anim: AnimationPlayer = s.anim
	s["face_rain"] = false
	var length := anim.get_animation(FOX_RAIN_LAUNCH).length
	_play_fox(anim, FOX_RAIN_LAUNCH, length / FOX_RAIN_LAUNCH_SPEED)
	get_tree().create_timer(length / FOX_RAIN_LAUNCH_SPEED, false).timeout.connect(_rain_done_fox.bind(s, 0.05))


## High-tier Blade Rain's finish, from the end of the chase (now): the fox keeps facing the small
## swords and holds its point until the tenth of them stabs down, then raises its sword and turns
## the point down, stabs it straight down into the floor as the great sword starts down, holds the
## kneel until the finish ends, then stands.
func _rain_finale_fox(s: Dictionary, area: SkillAreaFx) -> void:
	var count := maxi(area.rain_count, 1)
	var drop := area.rain_finale_rise + float(count) * area.rain_finale_gap
	drop += area.rain_small_fall_time + area.rain_big_pause
	var raise_at := area.rain_finale_rise + float(mini(FOX_RAIN_RAISE_AFTER, count) - 1) * area.rain_finale_gap
	var anim: AnimationPlayer = s.anim
	var length := anim.get_animation(FOX_RAIN_FINALE).length
	var tween := create_tween()
	s["rain_tween"] = tween
	tween.tween_interval(raise_at)
	tween.tween_callback(func() -> void:
		s["face_rain"] = false
		_play_fox(anim, FOX_RAIN_RAISE, minf(FOX_RAIN_RAISE_TIME, drop - raise_at)))
	tween.tween_interval(drop - raise_at)
	tween.tween_callback(_play_fox.bind(anim, FOX_RAIN_FINALE, length / FOX_RAIN_SPEED))
	tween.tween_interval(area.rain_big_fall_time + area.rain_big_hold)
	tween.tween_callback(_rain_done_fox.bind(s, CAST_RETURN_BLEND))


## Sky Blade on the fox: it leaps along SkyLeap towards target and back (the holder moves, as the
## commander's model does), and the blades set off from its sword as the first cut comes down.
func _sky_leap_fox(s: Dictionary, target: Vector3, radius: float) -> void:
	var fox: Node3D = s.fox
	var anim: AnimationPlayer = s.anim
	var sky: Dictionary = CAST_SKILLS[&"sky_blade"]
	var clip_time := float(sky.clip_time)
	var length := anim.get_animation(sky.clip).length
	var from := fox.global_position
	fox.look_at(Vector3(target.x, from.y, target.z), Vector3.UP, true)
	_cast_fox(s, &"sky_blade", float(sky.time), false)
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		fox.global_position = from + SkyLeap.model_offset(from, target, t), 0.0, length, clip_time)
	tween.tween_callback(func() -> void:
		fox.position = Vector3.ZERO
		fox.look_at(fox.global_position + Vector3.BACK, Vector3.UP, true))
	var high: bool = s.high
	get_tree().create_timer(SkyLeap.CUT * clip_time / length, false).timeout.connect(func() -> void:
		_fx.area_fx().play_sky_blade(target, radius, _fx.current_palette(), high, from, _blade_middle(fox)))


## Middle of the fox's sword blade, in the world.
func _blade_middle(fox: Node3D) -> Vector3:
	var sword := fox.find_child("FoxSword", true, false) as MeshInstance3D
	if sword == null:
		return fox.global_position + Vector3.UP
	return sword.global_transform * sword.get_aabb().get_center()


## Slides the station's fox through the dashes, each towards the cursor as it starts (like the
## effect), then back onto its pad.
func _fake_dashes(s: Dictionary, aim: Callable) -> void:
	var fox: Node3D = s.fox
	var area := _fx.area_fx()
	var tween := create_tween()
	var leg := {"from": Vector3.ZERO, "dir": Vector3.BACK}
	for i in area.dash_count:
		tween.tween_callback(func() -> void:
			leg.from = fox.global_position
			var to: Vector3 = aim.call()
			var flat := Vector3(to.x - leg.from.x, 0.0, to.z - leg.from.z)
			leg.dir = flat.normalized() if flat.length_squared() > 0.01 else Vector3.BACK
			fox.look_at(fox.global_position + leg.dir, Vector3.UP, true)
			_dash_fox(s, i, area))
		# The last dash is a long lunge that slows into the spin.
		var last := i == area.dash_count - 1
		var distance := area.dash_distance(i)
		tween.tween_method(func(k: float) -> void:
			var eased := 1.0 - (1.0 - k) * (1.0 - k) if last else k
			fox.global_position = (leg.from as Vector3) + (leg.dir as Vector3) * distance * eased,
			0.0, 1.0, area.dash_duration(i))
		if not last:
			tween.tween_interval(maxf(area.dash_gap - area.dash_time, 0.0))
	# The last clip spins as the ring sweeps (see _dash_fox).
	tween.tween_interval(area.dash_ring_life + 0.3)
	tween.tween_callback(func() -> void:
		fox.position = Vector3.ZERO
		fox.look_at(fox.global_position + Vector3.BACK, Vector3.UP, true)
		_play_fox(s.anim, FOX_IDLE, 0.0))


## Dash i's clip: the first two step, lunge and slash as their sweep starts (dash_time in); the last
## steps into its lunge over its long dash, comes to the spin as the dash ends and spins through
## the ring in dash_ring_sweep_time, with no stop between.
func _dash_fox(s: Dictionary, i: int, area: SkillAreaFx) -> void:
	var anim: AnimationPlayer = s.anim
	var clip: StringName = FOX_DASHES[mini(i, FOX_DASHES.size() - 1)]
	if not anim.has_animation(clip):
		return
	var length := anim.get_animation(clip).length
	if i < area.dash_count - 1:
		_play_fox(anim, clip, length * area.dash_time / FOX_DASH_HIT)
		return
	var to_ring := area.dash_duration(i)
	_play_fox(anim, clip, to_ring, 0.0, FOX_DASH_SPIN_FROM)
	var spin_speed := (FOX_DASH_SPIN_TO - FOX_DASH_SPIN_FROM) / area.dash_ring_sweep_time
	get_tree().create_timer(to_ring, false).timeout.connect(
		_play_fox.bind(anim, clip, (length - FOX_DASH_SPIN_FROM) / spin_speed, FOX_DASH_SPIN_FROM))


#region Panel
func _build_globals() -> void:
	_toggle("Auto cast", _auto, func(on: bool) -> void: _auto = on)
	_toggle("No cooldown", _no_cooldown, func(on: bool) -> void:
		_no_cooldown = on
		if on:
			for s in _stations:
				s.ready_at = 0.0)
	_button("Cast all", func() -> void:
		for s in _stations:
			_cast(s))
	_button("Level 1", _cycle_level, &"level")
	_button("Speed x1", _cycle_speed, &"speed")
	_button("Pause", _toggle_pause, &"pause")
	_toggle("Fox", _show_fox, func(on: bool) -> void:
		_show_fox = on
		for s in _stations:
			(s.fox as Node3D).visible = on)
	# Starts from the saved setting: the game keeps it (and this toggle changes it) on close.
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	_toggle("Reduce flashing", _reduce_flash, func(on: bool) -> void:
		_reduce_flash = on
		EventBus.settings_changed.emit(&"settings", &"reduce_flash", on))
	_button("Sword: sword_base", _cycle_sword, &"sword")
	_button("Clear VFX", func() -> void: _fx.clear())
	_button("Floor: dark", _cycle_floor, &"floor")


func _toggle(text: String, on: bool, cb: Callable) -> void:
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = on
	c.toggled.connect(cb)
	_globals.add_child(c)


func _button(text: String, cb: Callable, key: StringName = &"") -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	_globals.add_child(b)
	if key != &"":
		_toggles[key] = b


## One row for the station picked in the first list: its skill list, tier, Cast and state.
func _build_editor() -> void:
	var row := HBoxContainer.new()
	_station_pick = OptionButton.new()
	_station_pick.custom_minimum_size.x = 210
	for i in _stations.size():
		_station_pick.add_item("")
	_station_pick.item_selected.connect(func(index: int) -> void:
		_selected = index
		_refresh_editor())
	row.add_child(_station_pick)
	_skill_pick = OptionButton.new()
	_skill_pick.custom_minimum_size.x = 140
	for skill in SKILLS:
		_skill_pick.add_item(String(skill))
	_skill_pick.item_selected.connect(func(index: int) -> void:
		var s := _stations[_selected]
		s.skill = SKILLS[index]
		s.ready_at = 0.0
		_refresh_editor())
	row.add_child(_skill_pick)
	_tier_button = Button.new()
	_tier_button.custom_minimum_size.x = 64
	_tier_button.pressed.connect(func() -> void:
		var s := _stations[_selected]
		s.high = not s.high
		_refresh_editor())
	row.add_child(_tier_button)
	var cast := Button.new()
	cast.text = "Cast"
	cast.pressed.connect(func() -> void: _cast(_stations[_selected]))
	row.add_child(cast)
	_state_label = Label.new()
	_state_label.custom_minimum_size.x = 64
	row.add_child(_state_label)
	_rows.add_child(row)
	_refresh_editor()


func _refresh_editor() -> void:
	if _station_pick == null:
		return
	for i in _stations.size():
		_station_pick.set_item_text(i, "Trạm %d: %s %s" % [i + 1, _stations[i].skill, _tier_text(_stations[i])])
	_station_pick.select(_selected)
	var s := _stations[_selected]
	_skill_pick.select(SKILLS.find(s.skill))
	_tier_button.text = "Bậc %s" % _tier_text(s) if TIERS.has(s.skill) else _tier_text(s)
	_tier_button.disabled = not TIERS.has(s.skill)


## The station's rarity tier letter, or its level for skills that have real data.
func _tier_text(s: Dictionary) -> String:
	if TIERS.has(s.skill):
		return TIERS[s.skill][1 if s.high else 0]
	return "L%d" % _level


## A button outside the panel that hides and shows it; H does the same.
func _build_panel_toggle() -> void:
	var toggle := Button.new()
	toggle.text = "Ẩn panel (H)"
	toggle.position = Vector2(12, 12)
	_panel.get_parent().add_child(toggle)
	_panel.position.y += 40.0
	toggle.pressed.connect(_toggle_panel)
	_toggles[&"panel"] = toggle


func _toggle_panel() -> void:
	_panel.visible = not _panel.visible
	(_toggles[&"panel"] as Button).text = "Ẩn panel (H)" if _panel.visible else "Hiện panel (H)"


func _unhandled_input(event: InputEvent) -> void:
	# A left click off the panel cuts every Blade Rain short, as the skill will.
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var left := _fx.area_fx().release_blade_rain()
		if left > 0.0:
			# The click frees the stations casting it at once; the cut-short finish plays on.
			for s in _stations:
				if s.skill == &"blade_rain" and _time < s.busy_until:
					_rain_released(s, _fx.area_fx())
					s.busy_until = _time
					var spec: Dictionary = VFX_ONLY[s.skill]
					var rest := maxf(float(spec.cooldown) - float(spec.busy), 0.0)  # the same rest as a full cast
					s.ready_at = s.busy_until + (NO_COOLDOWN_GAP if _no_cooldown else rest)
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_H:
		_toggle_panel()


func _cycle_level() -> void:
	_level = _level % 3 + 1
	(_toggles[&"level"] as Button).text = "Level %d" % _level
	_refresh_editor()


func _cycle_speed() -> void:
	var next := 1 if TimeManager.get_time_scale() == 3 else TimeManager.get_time_scale() + 1
	TimeManager.set_time_scale(next)
	(_toggles[&"speed"] as Button).text = "Speed x%d" % next


func _toggle_pause() -> void:
	if TimeManager.is_paused:
		TimeManager.release_pause(TimeManager.REASON_USER)
	else:
		TimeManager.request_pause(TimeManager.REASON_USER)
	(_toggles[&"pause"] as Button).text = "Resume" if TimeManager.is_paused else "Pause"


func _cycle_floor() -> void:
	if _dark_ground == null:
		_dark_ground = _ground.get_surface_override_material(0)
		_dark_pad = (_stations[0].node.get_node("Pad") as MeshInstance3D).get_surface_override_material(0)
	_floor = wrapi(_floor + 1, 0, FLOORS.size())
	var name := FLOORS[_floor]
	var ground_mat: Material = FLOOR_MATERIALS.get(name, _dark_ground)
	var pad_mat: Material = FLOOR_MATERIALS.get(name, _dark_pad)
	_ground.set_surface_override_material(0, ground_mat)
	for s in _stations:
		(s.node.get_node("Pad") as MeshInstance3D).set_surface_override_material(0, pad_mat)
	(_toggles[&"floor"] as Button).text = "Floor: %s" % name


func _cycle_sword() -> void:
	_sword = wrapi(_sword + 1, 0, SWORDS.size())
	EventBus.weapon_equipped.emit(SWORDS[_sword])
	(_toggles[&"sword"] as Button).text = "Sword: %s" % SWORDS[_sword]
#endregion


#region Stations
func _process(delta: float) -> void:
	for s in _stations:
		if s.get("face_rain", false):
			# Steering the small swords: the fox turns to face their middle.
			_face_rain(s)
		var left := maxf(s.ready_at - _time, 0.0)
		var busy: bool = _time < s.busy_until
		var state := "busy" if busy else ("ready" if left <= 0.0 else "%.1f s" % left)
		if s == _stations[_selected]:
			_state_label.text = state
		(s.label as Label3D).text = "%d. %s %s\n%s" % [_stations.find(s) + 1, s.skill, _tier_text(s), state]
	if get_tree().paused:
		return
	_time += delta
	for s in _stations:
		if _auto and _time >= s.ready_at and _time >= s.busy_until:
			_cast(s)


func _cast(s: Dictionary) -> void:
	if _time < s.busy_until:
		return
	var origin: Vector3 = (s.node as Node3D).global_position
	var ahead := Vector3.BACK
	var area := _fx.area_fx()
	var busy := CAST_TIME
	var cooldown := 0.0
	match s.skill:
		&"whirlwind":
			_fx.play_whirlwind(origin, _value(s.skill, &"radius", 3.0), ahead, s.high)
			_spin_fox(s, _fx.whirlwind_swing_time)
		&"sword_wave":
			# The high tier's upright blade leaves wave_cross_delay later, as the overhead chop lands.
			_strike_fox(s, &"sword_wave_high" if s.high else &"sword_wave")
			_fx.play_sword_wave(origin, ahead, _value(s.skill, &"width", 3.0),
				_fx.wave_distance(_value(s.skill, &"range", 4.0), s.high), _wave_speed(), _fx.wave_start_offset, s.high)
		&"firebomb":
			_strike_fox(s, &"firebomb")
			_fx.play_firebomb(origin, origin + ahead * AHEAD, _value(s.skill, &"radius", 2.5),
				_value(s.skill, &"duration", 4.0), s.high)
		&"blade_tempest":
			# The tiered remake: one or two turns throwing its own waves, no channel.
			_fx.play_tempest_blade(origin, ahead, _level, s.high)
			busy = _fx.tempest_blade_time(s.high)
			_spin_fox(s, busy - _fx.whirlwind_fade_time)
		_:
			var spec: Dictionary = VFX_ONLY[s.skill]
			var radius: float = spec.radius[1 if s.high else 0]
			busy = spec.busy
			cooldown = spec.cooldown
			if s.skill == &"blade_rain":
				# Each tier lasts its own time; the cooldown keeps the same rest after it.
				busy = area.blade_rain_length(s.high)
				cooldown = busy + float(spec.cooldown) - float(spec.busy)
			match s.skill:
				&"ground_pound":
					_after(_strike_fox(s, &"ground_pound"), area.play_ground_pound.bind(origin, radius,
						_fx.current_palette(), s.high))
				&"vortex_pull":
					area.play_vortex_pull(origin, radius, _fx.current_palette(), s.high)
					_cast_fox(s, &"vortex_pull", area.pull_time, s.high)
				&"gravity_well":
					# At the cursor, pulled in to the well's cast range from the pad.
					area.play_gravity_well(area.well_point(origin, _fx._cursor_on_floor(origin.y)), radius,
						_fx.current_palette(), _caster(s), s.high)
					_cast_fox(s, &"gravity_well", area.well_time, false)
				&"sky_blade":
					# At the cursor, pulled into the leap's reach.
					var target := SkyLeap.clamp_target(origin, _fx._cursor_on_floor(origin.y), ahead)
					if _show_fox:
						_sky_leap_fox(s, target, radius)
					else:
						area.play_sky_blade(target, radius, _fx.current_palette(), s.high, origin)
				&"triple_dash":
					# Each dash heads for the mouse on the floor as it starts.
					var aim := _fx._cursor_on_floor.bind(origin.y)
					if _show_fox:
						var fox: Node3D = s.fox
						area.play_triple_dash(fox.global_position, ahead, _fx.current_palette(), fox, s.high, aim)
						_fake_dashes(s, aim)
					else:
						area.play_triple_dash(origin, ahead, _fx.current_palette(), null, s.high, aim)
				&"blade_rain":
					# Chases the mouse on the floor; with the mouse off the window it stays on the pad.
					area.play_blade_rain(origin, radius, _fx.current_palette(), _fx._cursor_on_floor.bind(origin.y),
						_caster(s), s.high)
					_rain_fox(s, area)
	if not VFX_ONLY.has(s.skill):
		cooldown = _value(s.skill, &"cooldown", 5.0)
	s.busy_until = _time + busy
	s.ready_at = _time + (NO_COOLDOWN_GAP + busy if _no_cooldown else cooldown)


func _value(skill: StringName, key: StringName, fallback: float) -> float:
	if not _data.has(skill):
		var path := DATA_DIR % skill
		_data[skill] = load(path) as SkillData if ResourceLoader.exists(path) else null
	var data: SkillData = _data[skill]
	if data == null or not data.values.has(key):
		return fallback
	return data.get_value(key, _level)


func _wave_speed() -> float:
	var speed: Variant = GameConfig.get(&"skill_sword_wave_speed")
	return float(speed) if speed != null else 20.0
#endregion
