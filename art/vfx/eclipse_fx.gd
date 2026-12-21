class_name EclipseFx
extends Node3D
## Eclipse, drawn and heard from a live EclipseSkill so the picture can never drift from the logic: the skill's
## own EclipseSkill.ring_radius_at gives the radius at its time. Its picture is one thing from start to end: a
## black heart that swallows the light, presses it into a small sun and lets it go as a white gold blast.
##
## Closing: a flat quad on the ground draws the ring, its corona and the dark inside, a low curtain stands on
## it, hoops of light hang at three heights and fall in late one after another, dust and pieces slide in on
## spirals, streaks curve into the middle and the ground round the fox bends (skill_eclipse_warp.gdshader).
## Shut: the small eclipse lies under the feet, the hoops tip into it, energy streams as long streaks from every
## marked enemy into the charge ball over the fox (more orbits, brighter and a corona ring when full), a dark
## sun hangs over each of them, and in the last moment everything holds still and the light draws into the heart.
## Burst: a flash and, at once, straight sharp spikes of uneven length thrown out in lopsided clusters
## (skill_eclipse_blade.gdshader), a shockwave broken into arcs that ends exactly on the radius with two thin
## rings behind it, triangular pieces flying out, the ground bending for a moment, a white then orange flash on
## each enemy, and the only shake, light and hit stop of the cast. The closing ring and curtain are gone once it
## starts out, so the blast is what is seen.
## After: broken arcs on the ground, embers coming back to the fox and the rim's flames going out one by one.
## The ward (skill_eclipse_shield.gdshader with a tilted broken arc) stands round the fox as long as it holds,
## lagging a little behind it, rippling where a blow lands with the crack of a mirror and breaking into pieces
## when it ends. A bar over the fox's head shows the points it has left.
##
## Time is game time, so it holds on Pause; flicker 0 (Reduce flashing) keeps the light still, lowers the core
## and leaves the ground unbent. A cast cut short takes the picture away at once. Frees itself once everything
## has gone.

const SKILL_ID := &"eclipse"
## Most streaks and marks drawn at once.
const STREAKS := 160
const MARKS := 24
const BLADES := 120
## Seconds at the end of the hold in which nothing moves.
const STILL_TIME := 0.1

@export var ring_material: ShaderMaterial = preload("res://art/materials/skill_eclipse.tres")
@export var curtain_material: ShaderMaterial = preload("res://art/materials/skill_eclipse_curtain.tres")
@export var wave_material: ShaderMaterial = preload("res://art/materials/skill_eclipse_wave.tres")
@export var shield_material: ShaderMaterial = preload("res://art/materials/skill_eclipse_shield.tres")
@export var hoop_material: ShaderMaterial = preload("res://art/materials/skill_eclipse_hoop.tres")
@export var orb_material: ShaderMaterial = preload("res://art/materials/skill_eclipse_orb.tres")
@export var mark_material: ShaderMaterial = preload("res://art/materials/skill_eclipse_mark.tres")
@export var streak_material: ShaderMaterial = preload("res://art/materials/skill_eclipse_streak.tres")
@export var warp_material: ShaderMaterial = preload("res://art/materials/skill_eclipse_warp.tres")
@export var blade_material: ShaderMaterial = preload("res://art/materials/skill_eclipse_blade.tres")
@export_group("Ground")
## Metres the ground quad reaches past the radius, and its lift off the ground (under the 0.05 of enemy markers).
@export var ground_margin := 0.5
@export var ground_lift := 0.03
## The darkest the ground inside the ring gets, as a share of its brightness lost.
@export_range(0.0, 0.25) var dim_max := 0.25
## Seconds the dark disc takes to come in at the cast.
@export var dim_in_time := 0.12
## The small eclipse under the feet: its radius in metres, and the seconds it takes to grow before the ring shuts
## and to go out after it opens.
@export var eclipse_radius := 1.1
@export var eclipse_grow_time := 0.25
@export var eclipse_out_time := 0.08
## Metres across the radius of the bent ground.
@export var warp_radius := 3.5
@export_group("Curtain")
## Height of the curtain in metres and the share of its light.
@export var curtain_height := 0.6
@export_range(0.0, 1.0) var curtain_strength := 0.5
@export_group("Falling in")
## The hoops: the height of each, its tilt in degrees, its turning speed and the seconds it lags behind the ring.
@export var hoop_heights: Array[float] = [0.45, 1.1, 1.8]
@export var hoop_tilts: Array[float] = [6.0, -11.0, 16.0]
@export var hoop_speeds: Array[float] = [2.0, -3.1, 4.2]
@export var hoop_lags: Array[float] = [0.05, 0.14, 0.24]
## Seconds between two lots of dust and streaks falling in, and how many of each.
@export var fall_gap := 0.05
@export var fall_dust := 5
@export var fall_streaks := 2
@export_group("Charge")
## The charge ball: its height over the fox and its radius empty and full.
@export var charge_height := 2.4
@export var charge_min := 0.2
@export var charge_max := 0.62
## Streaks of energy from a marked enemy, and the seconds they take to reach the ball.
@export var energy_streaks := 4
@export var energy_time := 0.3
## The dark sun over a marked enemy: metres across and its height.
@export var mark_size := 0.55
@export var mark_height := 2.1
@export_group("Ward")
## The ward's radius, the height of its middle, how quickly it catches up with the fox (a larger number lags
## more) and the seconds a ripple lasts.
@export var shield_radius := 0.9
@export var shield_height := 0.85
@export var shield_lag := 0.07
@export var ripple_time := 0.45
## The bar of points left over the fox's head: its size in pixels, its height in metres and its colours
## (see art/palette.md).
@export var ward_bar_size := Vector2(56.0, 8.0)
@export var ward_bar_height := 2.3
@export var ward_bar_fill := Color("#5AB8FF")
@export var ward_bar_back := Color(0.05, 0.08, 0.14, 0.75)
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## The burst: height of the core flash above the ground, its size and life, and how much dimmer its light is when
## flashing is reduced.
@export var burst_height := 0.9
@export var core_size := 3.4
@export var core_life := 0.3
@export_range(0.0, 1.0) var reduced_core := 0.7
## Seconds the streaks of light lie on the ground after the blast.
@export var aftermath_time := 0.25
## The blast's spikes: how many very long ones and how many short, the width of a long one at its root, and the
## pieces thrown out.
@export var long_spikes := 7
@export var short_spikes := 30
@export var spike_width := 0.42
@export var pieces := 40
## Flames of the corona that go out round the rim at the end, and the seconds over which they do.
@export var flame_count := 28
@export var flame_size := 0.6
@export var flame_life := 0.45
@export var flame_rise := 1.4
@export var flame_spread_time := 0.6
## Embers that come back to the fox after the blast.
@export var ember_count := 26
## The flash on an enemy the ring crossed: height, size, life and the most there are in one pass.
@export var hit_height := 0.9
@export var hit_size := 0.7
@export var hit_life := 0.18
@export var hit_sparks_max := 10

var _skill: EclipseSkill
var _feel: SkillFeelFx
var _tier := 0
var _radius := 8.0
var _time := 0.0
var _flicker := 1.0
var _sprites: SkillSprites
var _ground: MeshInstance3D
var _curtain: MeshInstance3D
var _wave: MeshInstance3D
var _warp: MeshInstance3D
var _shield: MeshInstance3D
var _arc: MeshInstance3D
var _orb: MeshInstance3D
var _orbits: Array[MeshInstance3D] = []
var _hoops: Array[MeshInstance3D] = []
var _streaks: MultiMesh
var _marks: MultiMesh
var _blades: MultiMesh
## Spikes and pieces of the blast: {dir, reach, width, age, life, kink, at, piece}; age below 0 waits.
var _thrown: Array[Dictionary] = []
var _burst_point := Vector3.ZERO
## Streaks in the air: {from, ctrl, to, age, life, width, length}; age below 0 waits.
var _flying: Array[Dictionary] = []
## Enemies wearing the mark.
var _marked: Array = []
## Flames waiting to go out: {at, in}.
var _flames_due: Array[Dictionary] = []
var _ring_color := Color.WHITE
var _core_color := Color.WHITE
var _fox: Node3D
## Where the caster stood and how far the skill had got when it was last seen, for what plays after it goes.
var _centre := Vector3.ZERO
var _seen := 0.0
var _ended := false
var _end_clock := 0.0
var _sparks := [0, 0]
## Seconds since the ring started back out; -1 before.
var _wave_age := -1.0
var _fall_left := 0.0
var _charged := false
var _charge_share := 0.0
var _charged_at := 0.0
var _ward_was := 0
var _ward_at := Vector3.ZERO
var _ward_up := false
var _hit_age := 1.0
var _ward_bar: ProgressBar
var _voice: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


## skill is the live EclipseSkill; feel plays the main beat; radius is the ring's start radius; flicker is 1, or 0
## to keep the light still.
func setup(skill: EclipseSkill, feel: SkillFeelFx, tier: int, radius: float, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_radius = radius
	_flicker = flicker
	_fox = skill.caster
	_rng.randomize()
	ring_material = ring_material.duplicate() as ShaderMaterial
	curtain_material = curtain_material.duplicate() as ShaderMaterial
	wave_material = wave_material.duplicate() as ShaderMaterial
	shield_material = shield_material.duplicate() as ShaderMaterial
	orb_material = orb_material.duplicate() as ShaderMaterial
	mark_material = mark_material.duplicate() as ShaderMaterial
	streak_material = streak_material.duplicate() as ShaderMaterial
	warp_material = warp_material.duplicate() as ShaderMaterial
	_ring_color = ring_material.get_shader_parameter(&"ring_color")
	_core_color = ring_material.get_shader_parameter(&"core_color")
	if flicker <= 0.0:
		_core_color = _core_color * reduced_core
		_core_color.a = 1.0
	for material: ShaderMaterial in [ring_material, curtain_material, wave_material, streak_material]:
		material.set_shader_parameter(&"flicker", flicker)
	curtain_material.set_shader_parameter(&"curtain_height", curtain_height)
	curtain_material.set_shader_parameter(&"strength", curtain_strength)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build()
	_build_ward_bar()
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"SFX"
	add_child(_voice)
	skill.burst.connect(_on_burst)
	skill.hold.connect(_on_hold)
	skill.charged.connect(_on_charged)
	skill.swept.connect(_on_swept)
	_remember()
	InstantCastRing.play(_sprites, _centre, cast_ring_size, cast_ring_life, _ring_color)
	InstantCastRing.play(_sprites, _centre, radius * 2.0 / 0.95, 0.3, _ring_color)
	_update()


## The bar of the ward's points, drawn on its own canvas layer and moved over the fox's head each frame.
func _build_ward_bar() -> void:
	var layer := CanvasLayer.new()
	layer.name = "WardBar"
	add_child(layer)
	_ward_bar = ProgressBar.new()
	_ward_bar.show_percentage = false
	_ward_bar.custom_minimum_size = ward_bar_size
	_ward_bar.size = ward_bar_size
	_ward_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ward_bar.max_value = 1.0
	_ward_bar.step = 0.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = ward_bar_fill
	var back := StyleBoxFlat.new()
	back.bg_color = ward_bar_back
	_ward_bar.add_theme_stylebox_override(&"fill", fill)
	_ward_bar.add_theme_stylebox_override(&"background", back)
	_ward_bar.visible = false
	layer.add_child(_ward_bar)


func _build() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.orientation = PlaneMesh.FACE_Y
	_ground = _node("Ground", quad, ring_material)
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 1.0
	cylinder.bottom_radius = 1.0
	cylinder.height = curtain_height
	cylinder.radial_segments = 64
	cylinder.rings = 1
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	_curtain = _node("Curtain", cylinder, curtain_material)
	var blast := QuadMesh.new()
	blast.size = Vector2(_radius * 2.0, _radius * 2.0)
	blast.orientation = PlaneMesh.FACE_Y
	_wave = _node("Wave", blast, wave_material)
	var bent := QuadMesh.new()
	bent.size = Vector2(warp_radius * 2.0, warp_radius * 2.0)
	bent.orientation = PlaneMesh.FACE_Y
	_warp = _node("Warp", bent, warp_material)
	var ward := SphereMesh.new()
	ward.radius = shield_radius
	ward.height = shield_radius * 2.0
	_shield = _node("Ward", ward, shield_material)
	_arc = _node("WardArc", _torus(shield_radius * 1.22, 0.035), _hoop(5.0))
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	_orb = _node("Charge", ball, orb_material)
	for i in 3:
		_orbits.append(_node("Orbit%d" % i, _torus(1.0, 0.05), _hoop(3.0 if i < 2 else 0.0)))
	for i in hoop_heights.size():
		_hoops.append(_node("Hoop%d" % i, _torus(1.0, 0.012), _hoop(float(3 + i))))
	for hidden: MeshInstance3D in [_wave, _warp, _shield, _arc, _orb] + _orbits:
		hidden.visible = false
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	_streaks = _multimesh("Streaks", card, streak_material, STREAKS)
	_marks = _multimesh("Marks", card, mark_material, MARKS)
	var blade := QuadMesh.new()
	blade.size = Vector2.ONE
	blade.subdivide_width = 8
	_blades = _multimesh("Blades", blade, blade_material, BLADES)


func _node(node_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	return node


static func _torus(radius: float, thickness: float) -> TorusMesh:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - thickness
	torus.outer_radius = radius + thickness
	torus.rings = 64
	torus.ring_segments = 8
	return torus


func _hoop(gaps: float) -> ShaderMaterial:
	var material := hoop_material.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"gaps", gaps)
	return material


func _multimesh(node_name: String, mesh: Mesh, material: Material, count: int) -> MultiMesh:
	var multi := SkillMultiMesh.make(mesh, count, AABB(Vector3(-400.0, -20.0, -400.0), Vector3(800.0, 60.0, 800.0)), true)
	multi.visible_instance_count = 0
	var node := SkillMultiMesh.attach(self, node_name, multi, material)
	return multi


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	_advance_wave(delta)
	_step_streaks(delta)
	_step_blades(delta)
	_step_flames(delta)
	_update_marks()
	_update_ward(delta)
	if _ended:
		_run_out(delta)
		return
	if _skill == null or not is_instance_valid(_skill):
		_finish()
		return
	# A skill freed this frame is read one last time: how far it got says whether it ran its course.
	_remember()
	if _skill.is_queued_for_deletion():
		_finish()
		return
	_update()
	_update_falling(delta)
	_update_charge()
	if _skill.is_done():
		_finish()


func _remember() -> void:
	_seen = _skill.elapsed
	if _skill.burst_centre().is_finite():
		_centre = _skill.burst_centre()
		return
	if _skill.caster != null and is_instance_valid(_skill.caster):
		_centre = _skill.caster.global_position


## The skill is over or was cut: the rim's flames go out one by one and the embers come back if it ran its
## course, and the light goes out.
func _finish() -> void:
	_ended = true
	_end_clock = 0.0
	_marked.clear()
	_orb.visible = false
	for part: MeshInstance3D in _orbits + _hoops:
		part.visible = false
	_warp.visible = false
	if _seen < EclipseSkill.total_time() - 0.001:
		_flying.clear()
		return
	for i in flame_count:
		var angle := TAU * float(i) / float(flame_count)
		_flames_due.append({"at": _centre + Vector3(cos(angle), 0.0, sin(angle)) * _radius * 0.98 + Vector3.UP * ground_lift * 2.0,
				"in": _rng.randf() * flame_spread_time})
	_embers_back()


func _run_out(delta: float) -> void:
	_end_clock += delta
	_update()
	if _end_clock >= 0.15:
		_ground.visible = false
		_curtain.visible = false
		if not _sprites.busy() and not _wave.visible and not _shield.visible and _flying.is_empty() and _flames_due.is_empty() \
				and _thrown.is_empty() and not _voice.playing:
			queue_free()


## Puts the ground, the curtain and their light where the skill's ring is now.
func _update() -> void:
	var t := _seen if _ended else _skill.elapsed
	var ring := EclipseSkill.ring_radius_at(t, _radius)
	var half := _radius + ground_margin
	var fade := clampf(_time / 0.06, 0.0, 1.0)
	if _ended:
		fade *= 1.0 - clampf(_end_clock / 0.15, 0.0, 1.0)
	var open_at := EclipseSkill.CLOSE_TIME + EclipseSkill.HOLD_TIME
	var dim := clampf(t / maxf(dim_in_time, 0.001), 0.0, 1.0)
	dim *= 1.0 - clampf((t - open_at) / EclipseSkill.OPEN_TIME, 0.0, 1.0)
	var eclipse := clampf((t - EclipseSkill.CLOSE_TIME + eclipse_grow_time) / maxf(eclipse_grow_time, 0.001), 0.0, 1.0)
	eclipse *= 1.0 - clampf((t - open_at) / maxf(eclipse_out_time, 0.001), 0.0, 1.0)
	# The heart twitches as the last light goes into it.
	var twitch := 0.0
	if t > open_at - STILL_TIME * 2.0 and t < open_at - STILL_TIME:
		twitch = sin(t * 120.0) * 0.08 * _flicker
	_ground.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(half, 1.0, half)),
			Vector3(_centre.x, _centre.y + ground_lift, _centre.z))
	# Once the blast starts the closing ring gives the stage to the shockwave.
	var gathering := t < open_at
	ShaderParams.set_param(_ground, &"edge", ring / half if gathering else 0.0)
	ShaderParams.set_param(_ground, &"dim", dim_max * dim)
	ShaderParams.set_param(_ground, &"eclipse", eclipse)
	ShaderParams.set_param(_ground, &"eclipse_size", eclipse_radius * (1.0 + twitch) / half)
	ShaderParams.set_param(_ground, &"fade", fade)
	ShaderParams.set_param(_ground, &"game_time", _time)
	var closing := pow(clampf(t / EclipseSkill.CLOSE_TIME, 0.0, 1.0), 1.5) if t < open_at else 0.0
	ShaderParams.set_param(_ground, &"closing", closing)
	var span := maxf(ring, 0.001)
	_curtain.visible = gathering and ring > 0.05
	_curtain.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(span, 1.0, span)),
			Vector3(_centre.x, _centre.y + ground_lift + curtain_height * 0.5, _centre.z))
	ShaderParams.set_param(_curtain, &"fade", fade)
	ShaderParams.set_param(_curtain, &"game_time", _time)


## True in the last moment of the hold, when nothing moves.
func _still() -> bool:
	var open_at := EclipseSkill.CLOSE_TIME + EclipseSkill.HOLD_TIME
	return _skill.elapsed >= open_at - STILL_TIME and _skill.elapsed < open_at


## The hoops, the bent ground and what slides into the middle while the space falls in.
func _update_falling(delta: float) -> void:
	var t := _skill.elapsed
	var open_at := EclipseSkill.CLOSE_TIME + EclipseSkill.HOLD_TIME
	var tipping := clampf((t - EclipseSkill.CLOSE_TIME) / maxf(EclipseSkill.HOLD_TIME - STILL_TIME, 0.001), 0.0, 1.0)
	for i in _hoops.size():
		var hoop := _hoops[i]
		hoop.visible = t < open_at
		if not hoop.visible:
			continue
		# Each lags behind the ring and is then sucked in; with the ring shut they tip into the heart and go.
		var late := EclipseSkill.ring_radius_at(clampf(t - float(hoop_lags[i]), 0.0, EclipseSkill.CLOSE_TIME), _radius)
		var snap := smoothstep(EclipseSkill.CLOSE_TIME - 0.2, EclipseSkill.CLOSE_TIME, t)
		var radius := maxf(lerpf(late * (0.9 - 0.1 * float(i)), 1.5 - 0.3 * float(i), snap) * (1.0 - tipping), 0.001)
		var turn := float(hoop_speeds[i]) * minf(t, open_at - STILL_TIME)
		var tilt := deg_to_rad(float(hoop_tilts[i])) * (1.0 + 2.5 * tipping)
		var basis := Basis(Vector3.UP, turn * 0.4) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(Vector3(radius, 1.0, radius))
		hoop.global_transform = Transform3D(basis, _centre + Vector3.UP * lerpf(float(hoop_heights[i]), 0.1, tipping))
		ShaderParams.set_param(hoop, &"spin", turn * 2.0)
		ShaderParams.set_param(hoop, &"fade", clampf(t / 0.15, 0.0, 1.0) * (1.0 - tipping * 0.5))
	var bend := 0.0
	if t < open_at:
		bend = clampf(t / EclipseSkill.CLOSE_TIME, 0.0, 1.0) * _flicker
	_warp.visible = bend > 0.0
	_warp.global_position = _centre + Vector3.UP * (ground_lift * 0.5)
	warp_material.set_shader_parameter(&"strength", bend)
	if t >= EclipseSkill.CLOSE_TIME:
		return
	_fall_left -= delta
	if _fall_left > 0.0:
		return
	_fall_left = fall_gap
	var ring := EclipseSkill.ring_radius_at(t, _radius)
	for i in fall_dust:
		var far := maxf(ring * _rng.randf_range(0.5, 1.0), 1.0)
		_sprites.spawn_spiral(SkillSprites.KIND_FRAGMENT if i % 2 == 0 else SkillSprites.KIND_SPARK, _centre, null, far,
				_rng.randf() * TAU, 2.5, -far * 1.6, -far * 2.0, _rng.randf_range(0.05, 0.4), 0.3, hit_size * 0.28, 0.45,
				_ring_color, 0.3)
	for i in fall_streaks:
		var angle := _rng.randf() * TAU
		var from := _centre + Vector3(cos(angle), 0.0, sin(angle)) * maxf(ring, 1.5) + Vector3.UP * _rng.randf_range(0.1, 1.2)
		var ctrl := _centre + Vector3(cos(angle + 1.1), 0.0, sin(angle + 1.1)) * maxf(ring, 1.5) * 0.55 + Vector3.UP * 0.5
		_streak(from, ctrl, _centre + Vector3.UP * 0.2, 0.3, 0.09, 1.1)
	# Tongues of the corona drawn back off the rim.
	for i in 2:
		var angle := _rng.randf() * TAU
		var out := Vector3(cos(angle), 0.0, sin(angle))
		_streak(_centre + out * ring * 1.08 + Vector3.UP * 0.1, _centre + out * ring * 1.02 + Vector3.UP * 0.8,
				_centre + out * ring * 0.7 + Vector3.UP * 0.2, 0.25, 0.22, 0.9)


## A streak of light flying from `from` to `to` over life seconds, bent toward ctrl.
func _streak(from: Vector3, ctrl: Vector3, to: Vector3, life: float, width: float, length: float, wait := 0.0) -> void:
	if _flying.size() >= STREAKS:
		return
	_flying.append({"from": from, "ctrl": ctrl, "to": to, "age": -wait, "life": life, "width": width, "length": length})


func _step_streaks(delta: float) -> void:
	for streak in _flying:
		streak.age += delta
	_flying = _flying.filter(func(streak: Dictionary) -> bool: return streak.age < streak.life)
	var count := 0
	for streak in _flying:
		if float(streak.age) < 0.0:
			continue
		var share := float(streak.age) / float(streak.life)
		var u := share * share * 0.4 + share * 0.6
		var from: Vector3 = streak.from
		var ctrl: Vector3 = streak.ctrl
		var to: Vector3 = streak.to
		var at := from.lerp(ctrl, u).lerp(ctrl.lerp(to, u), u)
		var way := (ctrl - from).lerp(to - ctrl, u)
		way = way.normalized() if not way.is_zero_approx() else Vector3.UP
		var side := way.cross(Vector3.UP)
		side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
		var long := float(streak.length) * clampf(share * 4.0, 0.15, 1.0)
		var width := float(streak.width) * (1.0 - 0.6 * share * share)
		_streaks.set_instance_transform(count, Transform3D(Basis(way * long, side * width, way.cross(side).normalized()), at))
		_streaks.set_instance_custom_data(count, Color(fmod(float(count) * 0.618, 1.0), 1.0 - share * share * share, 0.0, 0.0))
		count += 1
	_streaks.visible_instance_count = count
	streak_material.set_shader_parameter(&"game_time", _time)


## The ring is shut: the last rays run into the heart.
func _on_hold(point: Vector3) -> void:
	for i in 18:
		var angle := TAU * float(i) / 18.0
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var bend := Vector3(cos(angle + 0.9), 0.0, sin(angle + 0.9))
		_streak(point + out * 3.2 + Vector3.UP * 0.4, point + bend * 1.6 + Vector3.UP * 0.6, point + Vector3.UP * 0.1,
				EclipseSkill.HOLD_TIME - STILL_TIME, 0.11, 1.3)


## The closing hit is in: energy streams from the marked enemies into the ball and each is marked.
func _on_charged(marked_points: PackedVector3Array, share: float) -> void:
	_charged = true
	_charged_at = _time
	_charge_share = share
	var heart := _fox.global_position + Vector3.UP * charge_height
	for point in marked_points:
		var from := point + Vector3.UP * hit_height
		for i in energy_streaks:
			var ctrl := from.lerp(heart, 0.4) + Vector3(_rng.randf_range(-1.2, 1.2), _rng.randf_range(0.5, 2.0), _rng.randf_range(-1.2, 1.2))
			_streak(from, ctrl, heart, energy_time, 0.14, 1.5, 0.025 * float(i))
	_marked.clear()
	if is_inside_tree():
		for enemy: Node in get_tree().get_nodes_in_group(&"enemy"):
			if enemy is Node3D and _skill.is_marked(enemy as Node3D) and _marked.size() < MARKS:
				_marked.append(enemy)
	EventBus.skill_moment.emit(SKILL_ID, &"charged", _centre)


## The dark suns over the marked enemies, until the blast is done with them.
func _update_marks() -> void:
	var count := 0
	for i in range(_marked.size() - 1, -1, -1):
		var enemy: Variant = _marked[i]
		if not is_instance_valid(enemy) or enemy.get(&"is_dead") == true:
			_marked.remove_at(i)
			continue
		var pop := clampf((_time - _charged_at) / 0.15, 0.0, 1.0)
		_marks.set_instance_transform(count, Transform3D(Basis.from_scale(Vector3.ONE * mark_size * (2.0 - pop)),
				(enemy as Node3D).global_position + Vector3.UP * mark_height))
		_marks.set_instance_custom_data(count, Color(pop, float(i) * 0.37, 0.0, 0.0))
		count += 1
	_marks.visible_instance_count = count
	mark_material.set_shader_parameter(&"game_time", _time)


## The charge ball and its orbits, from the closing hit until the blast lets it all go.
func _update_charge() -> void:
	var on := _charged and _wave_age < 0.0
	_orb.visible = on and _charge_share > 0.0
	for orbit in _orbits:
		orbit.visible = false
	if not _orb.visible:
		return
	var open_at := EclipseSkill.CLOSE_TIME + EclipseSkill.HOLD_TIME
	var squeeze := clampf((_skill.elapsed - (open_at - STILL_TIME)) / STILL_TIME, 0.0, 1.0)
	var grow := clampf((_time - _charged_at) / maxf(energy_time, 0.001), 0.0, 1.0)
	var radius := lerpf(charge_min, charge_max, _charge_share) * lerpf(0.3, 1.0, grow) * (1.0 - 0.35 * squeeze)
	var heart := _fox.global_position + Vector3.UP * charge_height
	_orb.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * radius), heart)
	orb_material.set_shader_parameter(&"charge", _charge_share)
	orb_material.set_shader_parameter(&"squeeze", squeeze)
	orb_material.set_shader_parameter(&"game_time", _time)
	# One orbit for a little charge, two for half, and the corona ring when it is full, pulsing as if about to give.
	var shown := 1 + int(_charge_share >= 0.45) + int(_charge_share >= 0.999)
	var turn := minf(_skill.elapsed, open_at - STILL_TIME) * 9.0
	for i in shown:
		var orbit := _orbits[i]
		orbit.visible = true
		var size := radius * (1.5 + 0.35 * float(i))
		if i == 2:
			size *= 1.0 + 0.18 * sin(_time * 24.0) * _flicker
		var basis := Basis(Vector3.UP, turn * (0.5 if i % 2 == 0 else -0.7)) * Basis(Vector3.RIGHT, 0.5 + 0.9 * float(i)) \
				* Basis.from_scale(Vector3.ONE * size)
		orbit.global_transform = Transform3D(basis, heart)
		ShaderParams.set_param(orbit, &"spin", turn * (1.0 + float(i)))


func _advance_wave(delta: float) -> void:
	if _wave_age < 0.0:
		return
	_wave_age += delta
	var jolt := clampf(1.0 - _wave_age / 0.2, 0.0, 1.0) * _flicker
	_warp.visible = jolt > 0.0
	_warp.global_position = _wave.global_position
	warp_material.set_shader_parameter(&"strength", jolt)
	var share := clampf(_wave_age / EclipseSkill.OPEN_TIME, 0.0, 1.0)
	var after := clampf((_wave_age - EclipseSkill.OPEN_TIME) / maxf(aftermath_time, 0.001), 0.0, 1.0)
	# The same curve as the ring that hits (EclipseSkill.ring_radius_at).
	wave_material.set_shader_parameter(&"run", 1.0 - (1.0 - share) * (1.0 - share))
	wave_material.set_shader_parameter(&"after", after)
	wave_material.set_shader_parameter(&"game_time", _time)
	_wave.visible = after < 1.0


## The ring starts out: the flash, the shockwave, the spikes, the pieces and the main beat.
func _on_burst(point: Vector3, radius: float) -> void:
	var at := point + Vector3.UP * burst_height
	var power := 1.0 + 0.6 * _charge_share
	_burst_point = point
	_wave_age = 0.0
	_wave.global_position = point + Vector3.UP * (ground_lift * 2.0)
	_wave.visible = true
	_advance_wave(0.0)
	_sprites.spawn(SkillSprites.KIND_GLOW, at, Vector3.ZERO, core_size * 0.9 * power, 0.14, _core_color)
	_sprites.spawn(SkillSprites.KIND_GLOW, at, Vector3.ZERO, core_size * 1.8 * power, 0.07, _core_color)
	_throw_spikes(radius, power)
	_step_blades(0.0)
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, at, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## Spikes in lopsided clusters, a few very long among many short, and triangular pieces flying out. The first
## ones are there at once; the others follow within a twentieth of a second.
func _throw_spikes(radius: float, power: float) -> void:
	_thrown.clear()
	# Uneven gaps round the circle: the long spikes crowd to one side and leave the other thin.
	var angle := _rng.randf() * TAU
	for i in long_spikes:
		angle += _rng.randf_range(0.25, 1.5)
		_spike(angle, radius * _rng.randf_range(0.68, 1.0), spike_width * _rng.randf_range(0.7, 1.35) * power,
				0.0 if i < 3 else _rng.randf_range(0.0, 0.05), _rng.randf_range(0.28, 0.36), _rng.randf_range(0.0, 0.5))
		# Two or three thinner ones hugging it.
		for k in _rng.randi_range(1, 3):
			_spike(angle + _rng.randf_range(-0.22, 0.22), radius * _rng.randf_range(0.3, 0.6), spike_width * 0.45 * power,
					_rng.randf_range(0.0, 0.05), _rng.randf_range(0.18, 0.28), _rng.randf_range(0.0, 0.3))
	for i in short_spikes:
		_spike(_rng.randf() * TAU, radius * _rng.randf_range(0.12, 0.38), spike_width * _rng.randf_range(0.2, 0.55) * power,
				_rng.randf_range(0.0, 0.05), _rng.randf_range(0.12, 0.26), _rng.randf_range(0.3, 1.4))
	for i in pieces:
		_spike(_rng.randf() * TAU, radius * _rng.randf_range(0.35, 1.05), _rng.randf_range(0.08, 0.24),
				_rng.randf_range(0.0, 0.1), _rng.randf_range(0.2, 0.5), _rng.randf_range(0.1, 1.2), true)


func _spike(angle: float, reach: float, width: float, wait: float, life: float, rise: float, piece := false) -> void:
	if _thrown.size() >= BLADES:
		return
	var dir := Vector3(cos(angle), 0.0, sin(angle))
	# A third break once at an angle; the rest are straight.
	var kink := _rng.randf_range(-0.9, 0.9) if _rng.randf() < 0.33 else 0.0
	_thrown.append({"dir": (dir + Vector3.UP * rise * 0.35).normalized(), "reach": reach, "width": width, "age": -wait,
			"life": life, "kink": kink, "at": _rng.randf_range(0.3, 0.65), "piece": piece,
			"tumble": _rng.randf_range(-14.0, 14.0), "size": _rng.randf_range(0.25, 0.7)})


## A spike shoots out along its line, then its root runs after its tip and it thins away. A piece is a short
## triangle tumbling outward.
func _step_blades(delta: float) -> void:
	for thrown in _thrown:
		thrown.age += delta
	_thrown = _thrown.filter(func(thrown: Dictionary) -> bool: return thrown.age < thrown.life)
	var count := 0
	var centre := _burst_point + Vector3.UP * (burst_height * 0.6)
	for thrown in _thrown:
		if float(thrown.age) < 0.0:
			continue
		var share := float(thrown.age) / float(thrown.life)
		var dir: Vector3 = thrown.dir
		var out := 1.0 - pow(1.0 - minf(share / 0.45, 1.0), 3.0)
		var tip := float(thrown.reach) * lerpf(0.3, 1.0, out)
		var root := lerpf(0.35, tip * 0.85, smoothstep(0.35, 1.0, share))
		var width := float(thrown.width) * (1.0 - share * share)
		var from := centre + dir * root
		var axis := dir * maxf(tip - root, 0.05)
		var alpha := 1.0 - smoothstep(0.65, 1.0, share)
		if thrown.piece:
			var travel := float(thrown.reach) * (1.0 - (1.0 - share) * (1.0 - share))
			from = centre + dir * travel + Vector3.DOWN * share * share * 0.5
			axis = dir.rotated(Vector3.UP, float(thrown.tumble) * float(thrown.age)) * float(thrown["size"]) * (1.0 - share * 0.6)
			width = float(thrown.width)
		var side := axis.cross(Vector3.UP)
		side = side.normalized() if side.length() > 0.001 else Vector3.RIGHT
		_blades.set_instance_transform(count, Transform3D(Basis(axis, side * maxf(width, 0.01), axis.cross(side).normalized()), from))
		_blades.set_instance_custom_data(count, Color(alpha, float(thrown.kink), float(thrown.at), 0.0))
		count += 1
	_blades.visible_instance_count = count


## A flash on an enemy the cast hit, white gold then orange on the way out; at most hit_sparks_max a pass.
func _on_swept(point: Vector3, opening: bool) -> void:
	var pass_index := 1 if opening else 0
	if _sparks[pass_index] >= hit_sparks_max:
		return
	_sparks[pass_index] += 1
	EventBus.skill_moment.emit(SKILL_ID, &"hit", point)
	var at := point + Vector3.UP * hit_height
	_sprites.spawn(SkillSprites.KIND_SPARK, at, Vector3.ZERO, hit_size, hit_life, _core_color)
	if opening:
		_sprites.spawn(SkillSprites.KIND_GLOW, at, Vector3.ZERO, hit_size * 2.4, 0.09, _core_color)
		_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, hit_size * 2.0, hit_life * 1.8, _ring_color)


## The embers of the blast drawn back to the fox.
func _embers_back() -> void:
	if _fox == null or not is_instance_valid(_fox):
		return
	var home := _fox.global_position + Vector3.UP * shield_height
	for i in ember_count:
		var angle := _rng.randf() * TAU
		var from := _centre + Vector3(cos(angle), 0.0, sin(angle)) * _radius * _rng.randf_range(0.35, 0.9) + Vector3.UP * 0.2
		var time := _rng.randf_range(0.45, 0.8)
		_sprites.spawn(SkillSprites.KIND_SPARK, from, (home - from) / time, hit_size * 0.3, time, _ring_color)


## The rim's flames going out, one after another.
func _step_flames(delta: float) -> void:
	for i in range(_flames_due.size() - 1, -1, -1):
		var flame := _flames_due[i]
		flame["in"] = float(flame["in"]) - delta
		if float(flame["in"]) > 0.0:
			continue
		var lick := Vector3(0.0, flame_rise * _rng.randf_range(0.6, 1.0), 0.0)
		_sprites.spawn(SkillSprites.KIND_SPARK, flame.at, lick, flame_size * _rng.randf_range(0.7, 1.2),
				flame_life * _rng.randf_range(0.7, 1.0), _ring_color, 1.5)
		_flames_due.remove_at(i)


## The ward as long as the fox holds it: it lags a little behind, ripples where a blow lands, dims in its last
## moments and breaks into pieces when it is gone.
func _update_ward(delta: float) -> void:
	var fox_there := _fox != null and is_instance_valid(_fox)
	var points := 0
	if _charged and fox_there and _fox.has_method(&"ward_left"):
		points = _fox.call(&"ward_left")
	if points <= 0:
		if _ward_up:
			_break_ward()
		_ward_up = false
		_shield.visible = false
		_arc.visible = false
		_ward_bar.visible = false
		return
	var home := _fox.global_position + Vector3.UP * shield_height
	if not _ward_up:
		_ward_up = true
		_ward_at = home
		_ward_was = points
	if points < _ward_was:
		_on_ward_hit()
	_ward_was = points
	_ward_at = _ward_at.lerp(home, 1.0 - exp(-delta / maxf(shield_lag, 0.001)))
	_hit_age = minf(_hit_age + delta / maxf(ripple_time, 0.001), 1.0)
	var fade := clampf(float(_fox.call(&"ward_time_left")) / 0.4, 0.0, 1.0)
	_shield.visible = true
	_shield.global_position = _ward_at
	shield_material.set_shader_parameter(&"charge", _charge_share)
	shield_material.set_shader_parameter(&"fade", fade)
	shield_material.set_shader_parameter(&"hit_age", _hit_age)
	shield_material.set_shader_parameter(&"game_time", _time)
	_arc.visible = true
	_arc.global_transform = Transform3D(Basis(Vector3.UP, _time * 1.8) * Basis(Vector3.RIGHT, 0.55), _ward_at)
	ShaderParams.set_param(_arc, &"spin", _time * 5.0)
	ShaderParams.set_param(_arc, &"fade", fade)
	_place_ward_bar(points)


## Moves the bar over the fox's head and fills it with the share of the ward's points left.
func _place_ward_bar(points: int) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var top := _fox.global_position + Vector3.UP * ward_bar_height
	if cam == null or cam.is_position_behind(top):
		_ward_bar.visible = false
		return
	var most := maxi(int(_fox.call(&"ward_max")) if _fox.has_method(&"ward_max") else points, 1)
	_ward_bar.value = clampf(float(points) / float(most), 0.0, 1.0)
	_ward_bar.position = cam.unproject_position(top) - ward_bar_size * 0.5
	_ward_bar.visible = true


## A blow on the ward: a ripple from the side it came from and a few sparks there.
func _on_ward_hit() -> void:
	_hit_age = 0.0
	var side := Vector3.FORWARD
	var nearest := INF
	if is_inside_tree():
		for enemy: Node in get_tree().get_nodes_in_group(&"enemy"):
			if not enemy is Node3D:
				continue
			var offset := (enemy as Node3D).global_position - _fox.global_position
			offset.y = 0.0
			if offset.length() < nearest and not offset.is_zero_approx():
				nearest = offset.length()
				side = offset.normalized()
	shield_material.set_shader_parameter(&"hit_dir", side)
	for i in 6:
		var kick := side * 2.0 + Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.5, 1.5), _rng.randf_range(-1.0, 1.0))
		_sprites.spawn(SkillSprites.KIND_SPARK, _ward_at + side * shield_radius, kick, hit_size * 0.35, 0.25, _core_color, 3.0)
	_play("mirror_crack", -10.0)


## The ward ends: its pieces fall away.
func _break_ward() -> void:
	for i in 22:
		var out := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.6, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, _ward_at + out * shield_radius, out * 1.8, hit_size * 0.22,
				_rng.randf_range(0.3, 0.5), _ring_color if i % 2 == 0 else _core_color, 2.0, 3.0)
	_play("eclipse_ward_end", -12.0)


func _play(file: String, volume_db: float) -> void:
	var stream := load("res://audio/sfx/skills/%s.ogg" % file) as AudioStream
	if stream == null or _voice == null or not _voice.is_inside_tree():
		return
	_voice.stream = stream
	_voice.volume_db = volume_db
	_voice.play()
