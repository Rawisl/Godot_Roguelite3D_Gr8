class_name IntroFilm
extends Node3D
## The film a new player sees before the main menu, once: a soul walks through the dark past the people of
## the quarter, the army that comes for them, and the foxes of earlier loops, to the way out into its
## own loop. show_at() draws any moment of it from IntroFilmTimeline; playing is only calling it with
## the time that has passed.

signal finished

const SEEN_KEY := RunLoader.INTRO_FILM_SEEN
## Seconds a key, button or finger is held to skip the film, and to leave it in black then.
const SKIP_HOLD := 1.0
const SKIP_FADE := 0.4
## How long the word about skipping stays after a press.
const SKIP_HINT := 2.5
## Longest step of one frame, in seconds: after a stall the film goes on from where it was.
const MAX_STEP := 0.1
## Seconds the colour of the boot screen takes to go out at the start.
const ARRIVAL := 0.8

const Timeline := preload("res://levels/intro_film/intro_film_timeline.gd")
## Figures that stand still, frozen by tools/intro_film/bake_cast.gd.
const STILL := "res://art/intro_film/%s.res"
const SHADOW := preload("res://art/materials/intro_film_shadow.tres")
const HEART := preload("res://art/materials/intro_film_heart.tres")
const SPIRIT := preload("res://art/materials/intro_film_spirit.tres")
## Metres a ripple spreads in a second.
const RIPPLE_SPEED := 6.2

@export_group("Colours")
@export var people_color := Color(0.875, 0.910, 1.0)
@export var enemy_color := Color(1.0, 0.102, 0.078)
@export var guard_color := Color(0.208, 0.847, 0.384)
@export var family_color := Color(0.655, 0.671, 0.702)
## The foxes of earlier loops, from the one that fell to the one ready to go on.
@export var fox_colors: Array[Color] = [Color(0.847, 0.345, 0.110), Color(0.941, 0.416, 0.118), Color(1.0, 0.498, 0.149), Color(1.0, 0.604, 0.227)]
@export_group("Glitch")
## Above 1.2 the picture also tears into false colours.
@export var necromancer_glitch := 2.2
@export var figure_glitch := 1.0
@export var fox_glitch := 0.45
## Share of every glitch left when the player asked for less flashing.
@export_range(0.0, 1.0) var calm_share := 0.25
@export_group("People")
## Strength of the flame in the parents' chests.
@export var parent_fire := 0.62
@export var children_ring := Vector2(1.35, 1.5)

var time := 0.0
var playing := false
var skipped := false
## Share of SKIP_HOLD held so far, and how long the word about it still shows.
var skip_held := 0.0
var skip_hint_left := 0.0
## Every key, button and finger held now, so letting one go does not end the hold of another.
var _held: Dictionary[String, bool] = {}
## The player is in another window; the film waits.
var _away := false
var _leaving := 0.0
var _calm := false
var _still := false
var _groups: Array[Dictionary] = []
var _children: Array[IntroFilmFigure] = []
var _hearts: Array[ShaderMaterial] = []
var _figure: IntroFilmFigure
var _figure_material: ShaderMaterial
var _spirit: IntroFilmFigure
var _speakers: Dictionary[StringName, Node3D] = {}
## How bright the fire lights the ground, whatever the flame itself looks like.
var _firelight := 0.0

@onready var _camera: Camera3D = %Camera
@onready var _soul: MeshInstance3D = %Soul
@onready var _sparks: MultiMeshInstance3D = %Sparks
@onready var _ground: MeshInstance3D = %Ground
@onready var _dial: MeshInstance3D = %Dial
@onready var _clock: MeshInstance3D = %Clock
@onready var _portal: MeshInstance3D = %Portal
@onready var _glow: MeshInstance3D = %Glow
@onready var _screen: ColorRect = %Screen
@onready var _overlay: IntroFilmOverlay = %Overlay
@onready var _cover: ColorRect = %Cover


func _ready() -> void:
	_calm = GameState.get_setting(&"reduce_flash", false) == true
	_still = GameState.get_setting(&"reduced_motion", false) == true
	_camera.fov = Timeline.FOV
	_cast_people()
	_cast_enemies()
	_cast_foxes()
	_cast_figure()
	_spirit = IntroFilmFigure.create(IntroFilmFigure.FOX, IntroFilmFigure.FOX_SIZE, "Fox_Walk", 1.0, SPIRIT, ["FoxSword"])
	add_child(_spirit)
	var origins := PackedVector3Array()
	for index in range(Timeline.RIPPLES.size()):
		origins.append(Vector3(0.0, 0.0, Timeline.ripple_z(index)))
	_shader(_ground).set_shader_parameter(&"ring_origins", origins)
	_portal.position = Vector3(0.0, 2.45, Timeline.portal_z())
	_overlay.film = self
	show_at(0.0)
	# Opened as the screen itself, rather than inside another one.
	if get_tree().current_scene == self:
		play()


func _process(delta: float) -> void:
	if not playing or _away:
		return
	delta = minf(delta, MAX_STEP)
	_watch_skip(delta)
	if _leaving > 0.0:
		_leaving -= delta
		_cover.color = Color(Color.BLACK, 1.0 - maxf(_leaving, 0.0) / SKIP_FADE)
		if _leaving <= 0.0:
			_finish()
		return
	var from := time
	show_at(time + delta)
	IntroFilmSound.advance(from, time)
	_cover.color.a = 1.0 - smoothstep(0.0, ARRIVAL, time)
	if time >= Timeline.DARK:
		_finish()


func _input(event: InputEvent) -> void:
	if not playing:
		return
	var source := _source_of(event)
	if source.is_empty():
		return
	if event.is_pressed():
		_held[source] = true
		_away = false
		skip_hint_left = SKIP_HINT
	else:
		_held.erase(source)
	get_viewport().set_input_as_handled()


## Names the key, button or finger of an event; empty for anything that cannot be held.
func _source_of(event: InputEvent) -> String:
	if event is InputEventKey:
		return "key %d" % (event as InputEventKey).physical_keycode
	if event is InputEventMouseButton:
		return "mouse %d" % (event as InputEventMouseButton).button_index
	if event is InputEventJoypadButton:
		return "joypad %d %d" % [event.device, (event as InputEventJoypadButton).button_index]
	if event is InputEventScreenTouch:
		return "finger %d" % (event as InputEventScreenTouch).index
	return ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# A key let go in another window is never heard of.
		_held.clear()
		_away = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_away = false


## Plays from a moment on. Everything is drawn once first, under the cover, so no figure makes the
## film stop when it comes.
func play(from := 0.0) -> void:
	show_at(from)
	_cover.color.a = 1.0
	await _warm_up()
	show_at(from)
	playing = true


func _watch_skip(delta: float) -> void:
	var pressing := not _held.is_empty()
	skip_hint_left = SKIP_HINT if pressing else maxf(0.0, skip_hint_left - delta)
	skip_held = minf(skip_held + delta / SKIP_HOLD, 1.0) if pressing else 0.0
	if skip_held >= 1.0 and _leaving <= 0.0:
		skipped = true
		_leaving = SKIP_FADE


func _finish() -> void:
	playing = false
	SaveManager.mark_guide_page_seen(SEEN_KEY)
	finished.emit()


func _warm_up() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var drawn: Array[Node] = find_children("*", "GeometryInstance3D", true, false)
	for node: GeometryInstance3D in drawn:
		node.extra_cull_margin = 16384.0
	for group in _groups:
		group["root"].visible = true
	for node: Node3D in [_figure, _glow, _spirit, _dial, _clock, _portal, _sparks]:
		node.visible = true
	_screen.visible = true
	for frame in range(2):
		await RenderingServer.frame_post_draw
	for node: GeometryInstance3D in drawn:
		node.extra_cull_margin = 0.0


func show_at(moment: float) -> void:
	time = moment
	_show_soul()
	_show_ground()
	for group in _groups:
		_show_group(group)
	_show_children()
	_show_hearts()
	_show_figure()
	_show_spirit()
	_place_camera()
	_show_clocks()
	_show_portal()
	_show_screen()
	_overlay.queue_redraw()


## Where a speaker's bubble points, in pixels of the film's own 1280 x 720 picture.
func speaker_point(speaker: StringName, height: float) -> Vector2:
	var at := _camera.unproject_position(_speakers[speaker].global_position + Vector3.UP * height)
	var seen := _camera.get_viewport().get_visible_rect().size
	return (at - seen / 2.0) * 720.0 / seen.y + Vector2(640.0, 360.0)


func _cast_people() -> void:
	var fox := IntroFilmFigure.FOX
	var fox_size := IntroFilmFigure.FOX_SIZE
	var parents := _add_group(0, 5.5, Vector2(6.4, 7.2), 1.0)
	var white := _material(parents, people_color)
	_stand(parents, IntroFilmFigure.create(fox, fox_size * 1.15, "Cheering", 0.45, white, ["FoxSword"]), Vector3(-2.45, 0.0, 0.0), 0.45, &"father")
	_stand(parents, IntroFilmFigure.create(fox, fox_size * 0.95, "Idle_A", 0.8, white, ["FoxSword"]), Vector3(-1.0, 0.0, -0.7), 0.15, &"mother")
	_light_heart(parents, &"father", fox_size * 1.15)
	_light_heart(parents, &"mother", fox_size * 0.95)

	var children := _add_group(1, 5.5, Vector2(6.4, 7.2), 1.0)
	white = _material(children, people_color)
	var people := IntroFilmFigure.PEOPLE
	var run := "MovementBasic/Running_A"
	_children = [
		IntroFilmFigure.create(fox, fox_size * 0.6, "Running_A", 1.05, white, ["FoxSword"]),
		IntroFilmFigure.create(people + "rogue.scn", 0.48, run, 1.05, white, [], 0.13),
		IntroFilmFigure.create(people + "barbarian.scn", 0.47, run, 1.05, white, [], 0.26),
		IntroFilmFigure.create(people + "mage.scn", 0.45, run, 1.05, white, ["Cape"], 0.39),
	]
	for child in _children:
		_stand(children, child, Vector3.ZERO, 0.0)
	_speakers[&"child"] = _children[0]
	_speakers[&"other_child"] = _children[3]

	var village := _add_group(2, 5.5, Vector2(6.4, 7.2), 1.0)
	white = _material(village, people_color)
	_stand(village, IntroFilmFigure.create(people + "barbarian.scn", 0.75, "Tools/Hammering", 0.8, white), Vector3(-3.4, 0.0, 0.0), 0.9, &"smith")
	_stand(village, IntroFilmFigure.create(people + "mage.scn", 0.75, "Simulation/Waving", 0.7, white), Vector3(-2.0, 0.0, -2.2), 0.4)
	_stand(village, IntroFilmFigure.create(people + "ranger.scn", 0.75, "Tools/Holding_A", 0.6, white), Vector3(2.2, 0.0, -0.4), -0.5, &"hunter")
	_stand(village, IntroFilmFigure.create(people + "rogue.scn", 0.75, "General/Idle_B", 0.7, white), Vector3(3.5, 0.0, -0.9), -1.0)
	_stand(village, IntroFilmFigure.create(people + "rogue_hooded.scn", 0.75, "Tools/Holding_B", 0.6, white), Vector3(2.6, 0.0, -3.2), -0.3)


func _cast_enemies() -> void:
	var siege := _add_group(3, 5.2, Vector2(8.8, 9.6), 1.0)
	_add_still(siege, "siege", _material(siege, enemy_color), Vector3(-3.6, 0.0, 0.0))
	_add_still(siege, "siege_family", _material(siege, family_color), Vector3(-3.6, 0.0, 0.0))
	_mark(siege, &"family", Vector3(-3.45, 0.0, 0.0))
	var duel := _add_group(4, 5.2, Vector2(8.8, 9.6), 1.0)
	_add_still(duel, "duel_rider", _material(duel, enemy_color), Vector3(-3.2, 0.0, 0.0))
	_add_still(duel, "duel_guard", _material(duel, guard_color), Vector3(-3.2, 0.0, 0.0))
	_mark(duel, &"guard", Vector3(-2.25, 0.0, -0.35))
	var army := _add_group(Timeline.ARMY, 8.0, Vector2(7.2, 8.6), 1.6)
	_add_still(army, "army", _material(army, enemy_color))
	_add_still(army, "army_necromancer", _material(army, enemy_color, necromancer_glitch))
	_mark(army, &"necromancer", Vector3(0.0, 0.0, -13.2))


func _cast_foxes() -> void:
	for index in range(fox_colors.size()):
		var group := _add_group(6 + index, 5.0, Vector2(1.5, 2.1), 2.0)
		_add_still(group, "fox_%d" % (index + 1), _material(group, fox_colors[index], fox_glitch), Vector3(-4.2, 0.0, 0.0))


func _cast_figure() -> void:
	_figure_material = SHADOW.duplicate()
	_figure_material.set_shader_parameter(&"glitch", _calmed(figure_glitch))
	_figure_material.set_shader_parameter(&"glowing", true)
	_figure = IntroFilmFigure.create(IntroFilmFigure.PEOPLE + "mage.scn", 0.75, "General/Idle_A", 0.5, _figure_material)
	add_child(_figure)
	_figure.position = Vector3(-1.9, 0.0, -Timeline.STOP - 1.6)
	_speakers[&"figure"] = _figure
	_glow.position = _figure.position + Vector3.UP * 0.95


## Figures that come up with a ripple, some metres ahead of the soul, and crumble between the two
## ages in fade.
func _add_group(ripple: int, ahead: float, fade: Vector2, reveal: float) -> Dictionary:
	var root := Node3D.new()
	root.position.z = Timeline.ripple_z(ripple) - ahead
	root.visible = false
	add_child(root)
	var group := {"root": root, "ripple": ripple, "fade": fade, "reveal": reveal, "materials": [], "moving": []}
	_groups.append(group)
	return group


func _material(group: Dictionary, color: Color, glitch := 0.0) -> ShaderMaterial:
	var material := SHADOW.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"tint", color)
	material.set_shader_parameter(&"glitch", _calmed(glitch))
	material.set_shader_parameter(&"ripple_origin", Vector3(0.0, 0.0, Timeline.ripple_z(group["ripple"])))
	group["materials"].append(material)
	return material


func _add_still(group: Dictionary, file: String, material: ShaderMaterial, at := Vector3.ZERO) -> void:
	var still := MeshInstance3D.new()
	still.mesh = load(STILL % file)
	still.material_override = material
	still.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	still.position = at
	group["root"].add_child(still)


func _stand(group: Dictionary, figure: IntroFilmFigure, at: Vector3, turn: float, speaker := &"") -> void:
	figure.position = at
	figure.rotation.y = turn
	group["root"].add_child(figure)
	group["moving"].append(figure)
	if speaker != &"":
		_speakers[speaker] = figure


## A spot a bubble points at, for figures that are part of a frozen group.
func _mark(group: Dictionary, speaker: StringName, at: Vector3) -> void:
	var mark := Node3D.new()
	mark.position = at
	group["root"].add_child(mark)
	_speakers[speaker] = mark


func _light_heart(group: Dictionary, parent: StringName, size: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.25 * size
	var heart := MeshInstance3D.new()
	heart.mesh = quad
	heart.material_override = HEART.duplicate()
	heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	heart.position = _speakers[parent].position + Vector3.UP * 0.63 * size
	group["root"].add_child(heart)
	_hearts.append(_shader(heart))


func _show_soul() -> void:
	_firelight = smoothstep(4.0, 6.2, time) * (0.92 + 0.08 * sin(time * 13.0) * sin(time * 7.3))
	_firelight *= 1.0 - 0.4 * (smoothstep(71.4, 78.0, time) - smoothstep(79.4, 81.4, time))
	var formed := smoothstep(Timeline.FORM_FROM, Timeline.FORMED, time)
	var left := 1.0 - smoothstep(Timeline.TOUCH - 0.1, Timeline.TOUCH + 0.4, time)
	_soul.position = Vector3(Timeline.weave(time), 0.75 + sin(time * 1.4) * 0.06 + 0.15 * formed, Timeline.soul_z(time))
	# The flame fades into the fox it becomes.
	var flame := _firelight * (1.0 - 0.72 * formed) * left * (1.0 - 0.75 * smoothstep(Timeline.BEHIND, Timeline.BEHIND + 1.0, time))
	_shader(_soul).set_shader_parameter(&"strength", flame)
	_shader(_soul).set_shader_parameter(&"film_time", time)
	_show_sparks(_firelight * 0.6)


func _show_sparks(strength: float) -> void:
	_sparks.visible = strength > 0.01
	if not _sparks.visible:
		return
	(_sparks.material_override as StandardMaterial3D).albedo_color.a = strength
	var count := _sparks.multimesh.instance_count
	for index in range(count):
		var age := fposmod(time * 0.35 + float(index) / count, 1.0)
		var place := Vector3((_random(index, 12.9) - 0.5) * (0.2 + age * 0.9), 0.7 + age * 1.1 * _random(index, 3.7),
			Timeline.soul_z(maxf(0.0, time - age * 1.6)) + (_random(index, 5.1) - 0.5) * 0.3)
		_sparks.multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, place))


func _random(index: int, factor: float) -> float:
	return fposmod(sin(index * factor) * 43758.5, 1.0)


func _show_ground() -> void:
	var ages := PackedFloat32Array()
	for start in Timeline.RIPPLES:
		ages.append(time - start)
	var material := _shader(_ground)
	material.set_shader_parameter(&"ring_ages", ages)
	material.set_shader_parameter(&"soul", _soul.position)
	# A faint glow marks the spot before the fire is there.
	var waiting := 0.16 * smoothstep(0.3, 1.6, time) * (1.0 - smoothstep(5.0, 6.0, time))
	material.set_shader_parameter(&"soul_glow", maxf(_firelight, waiting))
	# The ground goes along, so it needs no end.
	_ground.position.z = _soul.position.z


func _show_group(group: Dictionary) -> void:
	var age := time - Timeline.RIPPLES[group["ripple"]]
	var fade: Vector2 = group["fade"]
	var root: Node3D = group["root"]
	root.visible = age > 0.0 and age < fade.y
	if not root.visible:
		return
	for material: ShaderMaterial in group["materials"]:
		material.set_shader_parameter(&"ripple_radius", age * RIPPLE_SPEED * float(group["reveal"]))
		material.set_shader_parameter(&"presence", 1.0 - smoothstep(fade.x, fade.y, age))
		material.set_shader_parameter(&"film_time", time)
	for figure: IntroFilmFigure in group["moving"]:
		figure.show_at(time)


## The children chase each other round a ring.
func _show_children() -> void:
	for index in range(_children.size()):
		var turn := index * TAU / _children.size() + time * 1.25
		_children[index].position = Vector3(2.3 + cos(turn) * children_ring.x, 0.0, -0.4 + sin(turn) * children_ring.y)
		_children[index].rotation.y = -turn


func _show_hearts() -> void:
	var age := time - Timeline.RIPPLES[0]
	var strength := parent_fire * smoothstep(0.8, 2.0, age) * (1.0 - smoothstep(6.2, 7.0, age)) * (0.94 + 0.06 * sin(time * 5.0) * sin(time * 3.1))
	for heart in _hearts:
		heart.set_shader_parameter(&"strength", strength)
		heart.set_shader_parameter(&"film_time", time)


func _show_figure() -> void:
	var presence := smoothstep(Timeline.FIGURE, Timeline.FIGURE + 1.2, time) * (1.0 - smoothstep(Timeline.BEHIND + 0.7, Timeline.BEHIND + 1.9, time))
	_figure.visible = presence > 0.0
	_glow.visible = _figure.visible
	if not _figure.visible:
		return
	_figure.show_at(time)
	# It stays where it is and only turns to follow the soul.
	_figure.rotation.y = atan2(-_figure.position.x, Timeline.soul_z(time) - _figure.position.z)
	_figure_material.set_shader_parameter(&"presence", presence)
	_figure_material.set_shader_parameter(&"film_time", time)
	_shader(_glow).set_shader_parameter(&"strength", presence)
	_shader(_glow).set_shader_parameter(&"film_time", time)


func _show_spirit() -> void:
	var presence := smoothstep(Timeline.FORM_FROM, Timeline.FORMED, time) * (1.0 - smoothstep(Timeline.TOUCH - 0.1, Timeline.TOUCH + 0.4, time))
	_spirit.visible = presence > 0.0
	if not _spirit.visible:
		return
	_spirit.position = Vector3(_soul.position.x, 0.0, _soul.position.z)
	_spirit.rotation.y = PI - atan2(Timeline.weave(time + 0.12) - Timeline.weave(time - 0.12), 0.3)
	_spirit.show_at(Timeline.gait(time))
	SPIRIT.set_shader_parameter(&"presence", presence)
	SPIRIT.set_shader_parameter(&"film_time", time)


func _place_camera() -> void:
	var shot := Timeline.view(time)
	var target := Vector3(shot[0], shot[1] + (0.0 if _still else Timeline.bob(time)), shot[2])
	var side := Vector3(sin(shot[3]) * cos(shot[4]), sin(shot[4]), cos(shot[3]) * cos(shot[4]))
	_camera.look_at_from_position(target + side * float(shot[5]), target)


## One clock lies on the ground where the number falls; the other hangs before the camera, at the
## very start and again for the twelve hours to the portal.
func _show_clocks() -> void:
	var falling := Timeline.falling(time)
	_dial.visible = falling >= 0
	if _dial.visible:
		var share := (time - Timeline.RIPPLES[falling]) / Timeline.FALL_TIME
		var turns := 1.1 if falling < 3 else 3.5 if falling < 6 else 6.0
		var turn := -turns * TAU * smoothstep(0.0, 1.0, share)
		_dial.position.z = Timeline.ripple_z(falling)
		_set_clock(_dial, turn / 12.0, turn, 0.34 * smoothstep(0.0, 0.12, share) * (1.0 - smoothstep(0.85, 1.0, share)))
	if time < 2.5:
		var struck := smoothstep(1.2, 1.26, time)
		var shake := sin((time - 1.26) * 50.0) * exp(-(time - 1.26) * 14.0) * 0.012 if time > 1.26 else 0.0
		_hang_clock(225.0, 0.0, 0.0, -PI / 30.0 * (1.0 - struck) + shake, smoothstep(0.05, 0.5, time) * (1.0 - smoothstep(1.95, 2.25, time)))
		return
	var hours := Timeline.hours_back(time)
	var struck_hours := float(Timeline.HOURS) if time >= Timeline.TWELVE - 0.12 else floorf(hours) + smoothstep(0.7, 0.98, fposmod(hours, 1.0))
	var middle := smoothstep(Timeline.BEHIND, Timeline.BEHIND + 1.0, time)
	var gone := smoothstep(Timeline.TWELVE, Timeline.TWELVE + 0.15, time)
	_hang_clock((104.0 + 162.0 * middle) * (1.0 - 0.25 * gone), 242.0 * (1.0 - middle), (1.0 - struck_hours / Timeline.HOURS) * PI / 6.0,
		-struck_hours * PI / 6.0, smoothstep(Timeline.CLOCK_FROM - 0.2, Timeline.CLOCK_FROM + 0.15, time) * (1.0 - gone) * (1.0 - 0.3 * middle))


## radius and height in pixels of the 1280 x 720 picture.
func _hang_clock(radius: float, height: float, hour: float, minute: float, opacity: float) -> void:
	_clock.visible = opacity > 0.0
	var pixel := 2.0 * absf(_clock.position.z) * tan(deg_to_rad(Timeline.FOV) / 2.0) / 720.0
	_clock.position.y = height * pixel
	_clock.scale = Vector3.ONE * 2.0 * radius * pixel
	_set_clock(_clock, hour, minute, opacity)


func _set_clock(clock: MeshInstance3D, hour: float, minute: float, opacity: float) -> void:
	_shader(clock).set_shader_parameter(&"hour_turn", hour)
	_shader(clock).set_shader_parameter(&"minute_turn", minute)
	_shader(clock).set_shader_parameter(&"opacity", opacity)


func _show_portal() -> void:
	var open := Timeline.portal_open(time)
	_portal.visible = open > 0.0
	_shader(_portal).set_shader_parameter(&"open", open)
	_shader(_portal).set_shader_parameter(&"film_time", time)
	var flicker := 0.9 if _calm else 0.9 + 0.1 * sin(time * 31.0) * sin(time * 17.0)
	_shader(_ground).set_shader_parameter(&"portal", Vector3(Timeline.portal_z(), open * flicker, open))


## The bad signal, and the round window of the opening and of the last steps.
func _show_screen() -> void:
	var glitch := _calmed(Timeline.glitch(time))
	var opening := smoothstep(5.4, 7.6, time)
	var focus := smoothstep(Timeline.BEHIND + 0.5, Timeline.BEHIND + 1.7, time)
	# The layer copies the whole picture, so it is there only when it has something to do.
	_screen.visible = glitch > 0.0 or opening < 1.0 or focus > 0.0
	if not _screen.visible:
		return
	var material := _screen.material as ShaderMaterial
	material.set_shader_parameter(&"film_time", time)
	material.set_shader_parameter(&"glitch", glitch)
	material.set_shader_parameter(&"dim", 0.62 * smoothstep(Timeline.TWELVE, Timeline.TWELVE + 0.2, time))
	if opening < 1.0:
		material.set_shader_parameter(&"window", (236.0 + 620.0 * opening * opening) / 720.0)
		material.set_shader_parameter(&"blur", 1.0 - 0.4 * opening)
		material.set_shader_parameter(&"shade", 0.3 * (1.0 - 0.4 * opening))
		return
	material.set_shader_parameter(&"window", (900.0 - 618.0 * focus) / 720.0)
	material.set_shader_parameter(&"blur", focus)
	material.set_shader_parameter(&"shade", 0.5 * focus)


func _calmed(glitch: float) -> float:
	return glitch * calm_share if _calm else glitch


func _shader(node: MeshInstance3D) -> ShaderMaterial:
	return node.material_override as ShaderMaterial
