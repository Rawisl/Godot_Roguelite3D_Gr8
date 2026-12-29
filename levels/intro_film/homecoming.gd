class_name Homecoming
extends SubViewport
## The way home, in the dark of the intro film, for the end of a run that is won. The fox walks up a
## road, and on both sides it is seen beating each kind of monster. A fox of an earlier loop lies
## before each of the first four, where its loop ended; when the kind that stopped it is beaten it
## gets up and goes into the sword as a light. No fox lies before the last ones: none came that far.
## The four lights come down on the necromancer with the swords. Only then do those it protected come
## back: the family and the guard get up, the village is at work, the children play, the parents wait;
## all of them follow the fox home, and it stands and looks at them, glad on its own. The figure that
## saw the soul off stands there again at the end. show_at() draws any moment, in the seconds of the
## winning outro.

const YAW := PI / 4.0
const PITCH := 47.0 * PI / 180.0
const FOV := 24.0
## The first shot, which takes over from the battle: metres above the feet it looks at, and how far off
## it is. Seen this way the fox is as big in the picture as the battle's camera left it.
const OPENING_HEIGHT := 0.9
const OPENING_DISTANCE := 17.6
## Seconds in which the fox turns from the way it faced in the battle to the way up the road.
const TURN_FROM := 4.6
const TURN_TO := 5.3
## Metres a ripple spreads in a second.
const RIPPLE_SPEED := 9.0
## Seconds something red takes to crumble.
const CRUMBLE := 1.4

# The moments, in the seconds of the winning outro.
const STAGE_FROM := 3.2
const WALK := 5.0
const FIGHTS: Array[float] = [5.4, 7.9, 10.4, 12.9, 15.4]
## Seconds into a fight when the blows land.
const HIT := 1.0
## Fights before which a fox of an earlier loop lies.
const LOOPS := 4
## Seconds after the blows when it gets up, when it becomes a light, and when the light is in the sword.
const RISE := 0.7
const LIGHT := 1.6
const ARRIVE := 2.3
const FINALE := 17.9
const STRIKE := 20.4
const RED_GONE := 22.8
const FAMILY := 23.6
const VILLAGE := 26.2
const CHILDREN := 29.0
const PARENTS := 31.8
const GATHER := 35.2
## The crowd goes, a little at a time, and the fox is alone.
const FADE_FROM := 40.0
## Seconds one group takes to go.
const FADE_SECONDS := 1.8
## The dark opens after the number, and the figure comes into it.
const OPEN := 46.4
const FIGURE := OPEN + 0.4
## Seconds the figure takes to come.
const APPEAR := 1.8
## When the figure and the fox go, before the black.
const PARTING := 53.4
## Seconds between two moments at which it is worked out who steps aside for whom.
const STEP := 0.1
## Motes of light that rise from one who goes.
const MOTES := 16

## Where the fox walks: [moment, metres up the road]. It keeps to the middle.
const ROAD: Array[Array] = [
	[WALK, -0.8], [5.8, 0.6], [17.4, 19.8], [18.4, 21.0], [23.4, 21.0], [26.2, 24.4], [29.0, 26.8], [31.8, 29.2], [34.0, 31.0],
]
## Where it stops, short of those who wait for it, to look at them.
const HOME := 31.0
## Metres up the road to the first fight, between one and the next, and to the side.
const FIGHT_FIRST := 4.4
const FIGHT_STEP := 3.8
const FIGHT_SIDE := 3.6
const NECROMANCER := 26.0

## Camera shots: [from, seconds to come in, across, up the road, height, distance, yaw, pitch, up the road counted from the fox].
## Before the first the camera is where the battle's left the fox.
const SHOTS: Array[Array] = [
	[WALK + 0.2, 1.2, -1.2, 3.2, 0.6, 18.0, YAW, PITCH, true],
	[7.7, 0.9, 1.2, 3.4, 0.6, 18.0, YAW, PITCH, true],
	[10.2, 0.9, -1.2, 3.4, 0.6, 18.0, YAW, PITCH, true],
	[12.7, 0.9, 1.3, 3.2, 0.6, 19.0, YAW, PITCH, true],
	[15.2, 0.9, -1.6, 2.6, 0.8, 23.0, YAW, PITCH, true],
	[FINALE, 1.2, 0.0, 23.8, 1.1, 19.0, YAW, 0.70, false],
	[STRIKE - 0.4, 0.8, 0.0, 25.0, 1.0, 16.0, YAW + 0.2, 0.62, false],
	[STRIKE + 1.1, 1.2, 0.0, 13.6, 0.4, 41.0, YAW, 0.86, false],
	[FAMILY - 0.4, 1.3, 0.0, 4.0, 0.6, 21.0, YAW, PITCH, true],
	[VILLAGE - 0.2, 1.2, 2.2, 4.4, 0.6, 18.0, YAW, PITCH, true],
	[CHILDREN - 0.2, 1.2, -2.2, 3.6, 0.6, 18.0, YAW, PITCH, true],
	[PARENTS - 0.2, 1.2, 0.0, 33.2, 0.8, 16.0, YAW, PITCH, false],
	[GATHER - 0.2, 2.2, 0.0, 33.6, 0.8, 23.0, YAW - 0.18, 0.68, false],
	[GATHER + 2.4, 3.4, 0.0, 33.4, 0.8, 20.0, YAW + 0.12, 0.54, false],
	[FADE_FROM - 0.2, 4.0, 0.0, HOME + 0.2, 0.9, 13.0, YAW + 0.05, 0.52, false],
	[OPEN - 0.3, 0.0, -0.8, HOME - 0.5, 0.9, 19.0, YAW + 0.12, 0.47, false],
	[OPEN, 6.0, -0.9, HOME - 0.6, 0.9, 15.0, YAW + 0.02, 0.43, false],
]

const SHADOW := preload("res://art/materials/intro_film_shadow.tres")
const HEART := preload("res://art/materials/intro_film_heart.tres")
const SPIRIT := preload("res://art/materials/intro_film_spirit.tres")
const GROUND := preload("res://art/materials/intro_film_ground.tres")
const FLAME := preload("res://art/materials/intro_film_flame.tres")
const GLOW := preload("res://art/materials/intro_film_glow.tres")

const ENEMIES := "res://contents/assets/characters/enemy and boss/"
const NECROMANCER_MODEL := "res://entities/enemy/necromancer/necromancer_model.tscn"

## The colours of the intro film.
const PEOPLE_WHITE := Color(0.875, 0.910, 1.0)
const ENEMY_RED := Color(1.0, 0.102, 0.078)
const GUARD_GREEN := Color(0.208, 0.847, 0.384)
const GOLD := Color(1.0, 0.76, 0.34)
const FOX_COLORS: Array[Color] = [Color(0.847, 0.345, 0.110), Color(0.941, 0.416, 0.118), Color(1.0, 0.498, 0.149), Color(1.0, 0.604, 0.227)]

## Fewer flashes, and a camera that does not travel.
var calm := false
var still := false
## The pitch of the battle's camera, for the first shot.
var opening_pitch := PITCH
## The way the fox faces as the dark takes over from the battle; up the road when nothing says.
var opening_yaw := YAW + PI
var time := 0.0

var _camera: Camera3D
var _ground: MeshInstance3D
var _flame: MeshInstance3D
var _glow: MeshInstance3D
var _ball: MeshInstance3D
var _motes: MultiMeshInstance3D
var _thrower: HomecomingActor
var _catcher: HomecomingActor
## Every body of the stage with the group it is of.
var _bodies: Array[Dictionary] = []
## Where each body has stepped aside to, step by step through the film.
var _tracks: Array[PackedVector3Array] = []
## The same at the step _step_apart has come to.
var _apart := PackedVector3Array()
var _groups: Dictionary[StringName, Dictionary] = {}
var _speakers: Dictionary[StringName, HomecomingActor] = {}
var _hearts: Array[ShaderMaterial] = []
var _effects: Array[Dictionary] = []
## Where the ripples on the ground start: [moment, place].
var _rings: Array[Array] = []
## Moments that shake the camera.
var _shakes: Array[float] = []
var _hero: HomecomingActor
var _hero_sword: MeshInstance3D
## The lights of the earlier loops, one of each.
var _lights: Array[Dictionary] = []
var _spirit: ShaderMaterial


func _ready() -> void:
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_set_the_dark()
	_cast_hero()
	_cast_foxes()
	_cast_fights()
	_cast_lights()
	_cast_finale()
	_cast_family()
	_cast_village()
	_cast_children()
	_cast_parents()
	_cast_figure()
	var goes := {&"village": 0.0, &"guard": 0.4, &"family": 0.6, &"children": 1.0, &"parents": 1.8}
	for group_name: StringName in goes:
		_groups[group_name]["leaves"] = FADE_FROM + float(goes[group_name])
	_groups[&"figure"]["leaves"] = PARTING
	_groups[&"hero"]["leaves"] = PARTING + 0.3
	_rings.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_keep_apart()
	_set_motes()


## A place in the picture: across it to the right, and far up the road from the camera.
static func at(across: float, far: float) -> Vector3:
	var toward := Vector3(sin(YAW), 0.0, cos(YAW))
	return Vector3(cos(YAW), 0.0, -sin(YAW)) * across - toward * far


func show_at(moment: float) -> void:
	time = moment
	_step_aside()
	_show_hero()
	_show_ground()
	for group: Dictionary in _groups.values():
		_show_group(group)
	_show_hearts()
	_show_ball()
	_show_motes()
	_show_lights()
	_show_effects()
	_show_figure_light()
	_place_camera()


## Whether someone of the stage is there to be seen.
func seen(group: StringName) -> bool:
	var root: Node3D = _groups[group]["root"]
	return root.visible


## Whether everyone of a group of monsters is there and down.
func beaten(group: StringName) -> bool:
	return seen(group) and _groups[group]["actors"].all(func(actor: HomecomingActor) -> bool: return time >= actor.down_from)


## Where a speaker's bubble points, in pixels of the film's 1280 x 720 picture.
func speaker_point(speaker: StringName, height: float) -> Vector2:
	var point := _camera.unproject_position(_speakers[speaker].position + Vector3.UP * height)
	return (point - Vector2(size) / 2.0) * 720.0 / maxf(size.y, 1.0) + Vector2(640.0, 360.0)


func hero_place() -> Vector3:
	return _hero.position


## Lights of earlier loops that are in the sword at the moment shown.
func lights_carried() -> int:
	var carried := 0
	for index in range(LOOPS):
		if time >= FIGHTS[index] + HIT + ARRIVE and time < STRIKE - 0.55:
			carried += 1
	return carried


## Where those who can step aside are, of the ones there at the moment shown.
func walkers() -> Dictionary:
	var found := {}
	for index in _present(time):
		var actor: HomecomingActor = _bodies[index]["actor"]
		if actor.give > 0.0:
			found[_bodies[index]["name"]] = actor.position
	return found


## Pairs of bodies closer than this share of the room they need, at the moment shown.
func crowded(share: float) -> Array[String]:
	var found: Array[String] = []
	var here := _present(time)
	for first in range(here.size()):
		var one: HomecomingActor = _bodies[here[first]]["actor"]
		for second in range(first + 1, here.size()):
			var other: HomecomingActor = _bodies[here[second]]["actor"]
			var apart := Vector2(one.position.x - other.position.x, one.position.z - other.position.z).length()
			if apart < (one.radius + other.radius) * share:
				found.append("%s and %s, %.2f m at %.1f s" % [_bodies[here[first]]["name"], _bodies[here[second]]["name"], apart, time])
	return found


## Bodies that are there at a moment; one on its way out takes no room any more.
func _present(moment: float) -> Array[int]:
	var here: Array[int] = []
	for index in range(_bodies.size()):
		var group: Dictionary = _groups[_bodies[index]["group"]]
		var last: float = minf(float(group["gone"]), float(group.get("leaves", INF))) + 0.8
		if moment > float(group["from"]) and moment < last:
			here.append(index)
	return here


## Goes through the film once and notes where each who can give way has to step, so that no two
## stand in one another and nobody walks through anybody.
func _keep_apart() -> void:
	_begin_apart()
	_step_apart(0, _apart_steps())


func _apart_steps() -> int:
	return int((PARTING + 2.0 - STAGE_FROM) / STEP) + 2


func _begin_apart() -> void:
	_apart.resize(_bodies.size())
	_tracks.resize(_bodies.size())
	for index in range(_bodies.size()):
		var track := PackedVector3Array()
		track.resize(_apart_steps())
		_tracks[index] = track


## The steps from the first to before the last, which go on from those before them.
func _step_apart(first_step: int, last_step: int) -> void:
	var places := PackedVector3Array()
	places.resize(_bodies.size())
	for step in range(first_step, last_step):
		var moment := STAGE_FROM + step * STEP
		var here := _present(moment)
		for index in here:
			var actor: HomecomingActor = _bodies[index]["actor"]
			# Back to its own way as soon as there is room.
			places[index] = actor.position_at(moment) + _apart[index] * 0.85
		for pass_count in range(12):
			var moved := false
			for first in range(here.size()):
				var one: HomecomingActor = _bodies[here[first]]["actor"]
				for second in range(first + 1, here.size()):
					var other: HomecomingActor = _bodies[here[second]]["actor"]
					var give := one.give + other.give
					if give <= 0.0:
						continue
					var between := places[here[second]] - places[here[first]]
					between.y = 0.0
					var apart := between.length()
					var short := one.radius + other.radius - apart
					if short <= 0.005:
						continue
					var way := between / apart if apart > 0.001 else Vector3.RIGHT
					# A little to the side as well, so that two who meet head on pass each other.
					var push := (way + way.cross(Vector3.UP) * 0.35) * short
					places[here[first]] -= push * (one.give / give)
					places[here[second]] += push * (other.give / give)
					moved = true
			if not moved:
				break
		for index in here:
			var actor: HomecomingActor = _bodies[index]["actor"]
			_apart[index] = places[index] - actor.position_at(moment)
			_tracks[index][step] = _apart[index]


func _step_aside() -> void:
	for index in range(_bodies.size()):
		var track := _tracks[index]
		var at_step := clampf((time - STAGE_FROM) / STEP, 0.0, track.size() - 1.001)
		var step := int(at_step)
		(_bodies[index]["actor"] as HomecomingActor).aside = track[step].lerp(track[step + 1], at_step - step)


# The stage.

func _set_the_dark() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.03, 0.03, 0.045)
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.near = 1.0
	_camera.far = 200.0
	add_child(_camera)
	_camera.make_current()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400.0, 400.0)
	_ground = _sheet(plane, GROUND)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	_flame = _sheet(quad, FLAME)
	# Smaller and higher than in the intro: seen lower, the ground would cut it in a straight line.
	var halo := QuadMesh.new()
	halo.size = Vector2(3.4, 2.6)
	_glow = _sheet(halo, GLOW)
	var ball := SphereMesh.new()
	ball.radius = 0.14
	ball.height = 0.28
	_ball = _sheet(ball, SHADOW)
	(_ball.material_override as ShaderMaterial).set_shader_parameter(&"tint", PEOPLE_WHITE)


## A mesh with its own copy of a material.
func _sheet(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material.duplicate()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


## Those who come in together with a ripple from a place, and crumble together at gone.
func _add_group(group_name: StringName, from: float, gone: float, place: Vector3, ring := true) -> Dictionary:
	var root := Node3D.new()
	root.visible = false
	add_child(root)
	var group := {"root": root, "from": from, "gone": gone, "origin": place, "materials": [], "actors": []}
	_groups[group_name] = group
	if ring:
		_rings.append([from, place])
	return group


func _material(group: Dictionary, color: Color) -> ShaderMaterial:
	var material := SHADOW.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"tint", color)
	material.set_meta(&"tint", color)
	group["materials"].append(material)
	return material


func _add(group: Dictionary, actor: HomecomingActor, radius := 0.45) -> HomecomingActor:
	actor.radius = radius
	group["root"].add_child(actor)
	group["actors"].append(actor)
	var group_name: StringName = _groups.find_key(group)
	_bodies.append({"actor": actor, "group": group_name, "name": "%s %d" % [group_name, group["actors"].size()]})
	return actor


func _person(group: Dictionary, file: String, height: float, material: Material, place: Vector3) -> HomecomingActor:
	var actor := _add(group, HomecomingActor.create(IntroFilmFigure.PEOPLE + file + ".scn", height, material), maxf(0.3, height * 0.55))
	actor.give = 1.0
	return actor.stand(place)


func _fox(group: Dictionary, height: float, material: Material, place: Vector3, sword := false) -> HomecomingActor:
	var hidden: Array[String] = []
	if not sword:
		hidden.append("FoxSword")
	var actor := HomecomingActor.create(IntroFilmFigure.FOX, IntroFilmFigure.FOX_SIZE * height, material, hidden)
	return _add(group, actor, maxf(0.34, height * 0.5)).stand(place)


# The cast.

## The soul's own shape of the intro film, walking up the road; its sword is out only to fight.
func _cast_hero() -> void:
	_spirit = SPIRIT.duplicate()
	var group := _add_group(&"hero", STAGE_FROM, INF, at(0.0, -0.8), false)
	_hero = _fox(group, 1.0, _spirit, at(0.0, -0.8), true)
	_hero_sword = _hero.find_children("*FoxSword*", "MeshInstance3D", true, false)[0]
	for index in range(ROAD.size() - 1):
		if ROAD[index][1] != ROAD[index + 1][1]:
			_hero.go(ROAD[index][0], ROAD[index + 1][0], at(0.0, ROAD[index + 1][1]))
	_hero.play(0.0, "Idle_A")
	_hero.play(WALK, "Fox_Walk", 1.3)
	_hero.play(18.4, "Idle_A")
	_hero.play(FINALE + 0.7, "Skill_BladeRain_Summon", 1.5, false)
	_hero.play(STRIKE - 0.5, "Skill_BladeRain_Point", 1.0, false)
	_hero.play(STRIKE + 0.5, "Skill_BladeRain_Launch", 1.6, false)
	_hero.play(22.2, "Idle_A")
	_hero.play(23.4, "Fox_Walk", 1.0)
	_hero.play(34.0, "Idle_A")
	_hero.play(FIGURE, "Idle_A")
	# Up the road all the way, so that at home it looks at those who are glad; then to the figure.
	_hero.face(0.0, at(0.0, 100.0))
	_hero.face(OPEN - 0.3, _figure_place())


## Each lies where its loop ended, before a kind of monster; when that kind is beaten it gets up.
func _cast_foxes() -> void:
	for index in range(LOOPS):
		var hit := FIGHTS[index] + HIT
		var side := -1.0 if index % 2 == 0 else 1.0
		var far := FIGHT_FIRST + FIGHT_STEP * index - 1.9
		var place := at(side * 1.6, far)
		var group := _add_group(StringName("fox_%d" % (index + 1)), FIGHTS[index], INF, place, false)
		group["leaves"] = hit + LIGHT
		group["fade"] = 0.4
		# It goes as one light, not as motes.
		group["light"] = true
		group["wakes"] = hit + RISE
		var fox := _fox(group, 1.1, _material(group, FOX_COLORS[index]), place, true)
		# It faced what it fought, and fell back.
		fox.face(0.0, at(side * 1.6, far + 10.0))
		fox.play(0.0, "Death_A", 1.0, false, 0.79)
		fox.play_back(hit + RISE, "Death_A", 1.2)
		fox.play(hit + RISE + 0.7, "Idle_A")


## Each kind of monster of the intro's army, beaten on one side of the road and then the other.
func _cast_fights() -> void:
	for index in range(FIGHTS.size()):
		var from := FIGHTS[index]
		var hit := from + HIT
		var side := -1.0 if index % 2 == 0 else 1.0
		var far := FIGHT_FIRST + FIGHT_STEP * index
		var group := _add_group(StringName("fight_%d" % (index + 1)), from, RED_GONE + index * 0.1, at(side * FIGHT_SIDE, far))
		var red := _material(group, ENEMY_RED)
		group["beaten_at"] = hit + 0.5

		var memory := _add_group(StringName("memory_%d" % (index + 1)), from, from + 2.5, at(side * FIGHT_SIDE, far), false)
		var spirit := SPIRIT.duplicate() as ShaderMaterial
		memory["spirit"] = spirit
		var home := at(side * 2.1, far - 0.2)
		var fox := _fox(memory, 1.0, spirit, home, true)
		fox.play(0.0, "Idle_A")
		fox.face(0.0, at(side * 6.0, far))
		match index:
			0:
				# Skeletons on foot and a knife in the back: turns of the sword.
				fox.go(hit - 0.4, hit, at(side * 3.6, far), false)
				fox.play(hit - 0.45, "Melee_2H_Attack_Spinning", 1.3)
				fox.play(hit + 0.6, "Idle_A")
				_foe(group, red, "grunt_model", Vector2(side * 4.6, far + 0.9), home, hit, "deeds/Skeletons_Death")
				_foe(group, red, "grunt_model", Vector2(side * 4.9, far - 0.5), home, hit + 0.08, "deeds/Death_A")
				_foe(group, red, "assassin_model", Vector2(side * 3.6, far + 1.5), home, hit + 0.16, "deeds/Death_B")
				_slash(at(side * 3.6, far), hit - 0.15, 1.6, TAU)
				_slash(at(side * 3.6, far), hit + 0.1, 1.9, -TAU)
			1:
				# The bows: a dash through them before they let go.
				var past := at(side * 4.4, far - 1.8)
				fox.go(hit - 0.15, hit + 0.15, past, false)
				fox.play(hit - 0.4, "Skill_TripleDash_Right", 1.5, false, 0.55)
				fox.play(hit + 0.9, "Idle_A")
				_foe(group, red, "sniper_model", Vector2(side * 3.9, far + 0.4), home, hit - 0.05, "deeds/Death_A", "deeds/Ranged_Bow_Draw")
				_foe(group, red, "archer_model", Vector2(side * 5.4, far - 0.5), home, hit + 0.02, "deeds/Skeletons_Death", "deeds/Ranged_2H_Aiming")
				_foe(group, red, "sniper_model", Vector2(side * 5.1, far + 1.3), home, hit + 0.1, "deeds/Death_B", "deeds/Ranged_Bow_Draw")
				_streak(home, past, hit - 0.1)
			2:
				# The bombers: a wave of the sword reaches them first, and their own bombs do the rest.
				fox.play(hit - 0.4, "Skill_SwordWave_B", 1.2, false, 0.5)
				fox.play(hit + 1.0, "Idle_A")
				_foe(group, red, "captain_model", Vector2(side * 4.4, far + 0.2), home, hit + 0.2, "deeds/Death_B")
				_foe(group, red, "suicide_squad_model", Vector2(side * 4.9, far + 1.3), home, hit + 0.3, "deeds/Death_A", "deeds/Throw")
				_foe(group, red, "suicide_squad_model", Vector2(side * 5.0, far - 0.9), home, hit + 0.26, "deeds/Death_A", "deeds/Throw")
				_wave(home, at(side * 4.8, far + 0.2), hit - 0.1)
				_flash(at(side * 4.9, far + 1.3), hit + 0.35, 3.2)
				_flash(at(side * 5.0, far - 0.9), hit + 0.3, 3.2)
			3:
				# The heavy ones and the rider: the finishing blows of the sword.
				fox.go(hit - 0.5, hit - 0.1, at(side * 3.2, far), false)
				fox.play(hit - 0.6, "Melee_Combo_Finisher", 1.7, false, 0.4)
				fox.play(hit + 1.1, "Idle_A")
				_foe(group, red, "knight_model", Vector2(side * 4.4, far - 0.7), home, hit - 0.1, "deeds/Death_A")
				_foe(group, red, "brute_model", Vector2(side * 4.5, far + 0.7), home, hit + 0.15, "deeds/Death_B")
				_rider(group, red, Vector2(side * 6.3, far), home, hit + 0.35)
				_slash(at(side * 3.6, far), hit - 0.1, 1.7, PI)
				_slash(at(side * 3.6, far), hit + 0.2, 2.2, -PI * 1.4)
			4:
				# The generals: one great cut.
				fox.play(hit - 0.6, "Skill_SkyBlade", 2.0, false, 1.0)
				fox.play(hit + 1.0, "Idle_A")
				_golem(group, red, Vector2(side * 4.3, far + 0.8), home, hit + 0.15)
				_centipede(group, red, Vector2(side * 6.8, far - 2.3), home, hit + 0.25)
				_slash(at(side * 4.2, far), hit, 3.2, PI * 1.6)
				_flash(at(side * 4.4, far), hit + 0.1, 6.0)
				_shakes.append(hit + 0.6)


## One light for each earlier loop, with a soft glow round it and a short tail while it flies.
func _cast_lights() -> void:
	for index in range(LOOPS):
		var color := FOX_COLORS[index].lightened(0.25)
		var bead := SphereMesh.new()
		bead.radius = 0.11
		bead.height = 0.22
		bead.radial_segments = 8
		bead.rings = 4
		var quad := QuadMesh.new()
		quad.size = Vector2(0.9, 0.9)
		var halo := _sheet(quad, GLOW)
		(halo.material_override as ShaderMaterial).set_shader_parameter(&"color", color)
		var beads: Array[MeshInstance3D] = []
		for part in range(6):
			var node := _light(bead)
			(node.material_override as StandardMaterial3D).albedo_color = color
			node.scale = Vector3.ONE * (1.0 - part * 0.15)
			beads.append(node)
		var turns := FIGHTS[index] + HIT + LIGHT
		var fox: HomecomingActor = _groups[StringName("fox_%d" % (index + 1))]["actors"][0]
		_lights.append({"beads": beads, "halo": halo, "turns": turns, "start": fox.position_at(turns) + Vector3.UP * 0.9})
		_flash(fox.position_at(turns), turns, 1.6, color)
		_flash(at(0.0, _road_at(turns + ARRIVE - LIGHT)), turns + ARRIVE - LIGHT, 1.8, color)


## One monster of a kind: it comes on, strikes, is struck, is thrown back and stays down.
func _foe(group: Dictionary, material: Material, model: String, where: Vector2, fox: Vector3, hit: float, death: String, ready := "") -> void:
	var place := at(where.x, where.y)
	var away := (place - fox).normalized()
	var from: float = group["from"]
	# The assassin's knives reach further than the others.
	var foe := _add(group, HomecomingActor.create(ENEMIES + model + ".tscn", 1.0, material), 0.55 if model == "assassin_model" else 0.45)
	foe.face(0.0, fox)
	if ready.is_empty():
		foe.stand(place + away * 1.2)
		foe.play(0.0, "deeds/Walking_A", 1.4)
		foe.go(from, hit - 0.35, place)
		foe.play(hit - 0.45, "deeds/Melee_1H_Attack_Chop", 1.0, false)
	else:
		foe.stand(place)
		foe.play(0.0, ready, 1.0, false)
	foe.play(hit, "deeds/Hit_A", 1.4, false)
	foe.go(hit, hit + 0.35, place + away * 0.9, false)
	foe.play(hit + 0.22, death, 1.7 if death.ends_with("Death_B") or death.ends_with("Skeletons_Death") else 1.1, false)
	foe.down_from = hit + 0.3
	_flash(place, hit, 2.0)


func _rider(group: Dictionary, material: Material, where: Vector2, fox: Vector3, hit: float) -> void:
	var place := at(where.x, where.y)
	var away := (place - fox).normalized()
	var rider := _add(group, HomecomingActor.create(ENEMIES + "rider/rider_model.tscn", 1.0, material), 0.85)
	rider.stand(place + away * 1.6)
	rider.face(0.0, fox)
	rider.go(group["from"], hit - 0.2, place)
	rider.play(0.0, "deeds/Sit_Chair_Idle")
	rider.play(hit, "deeds/Hit_A", 1.2, false)
	rider.go(hit, hit + 0.4, place + away * 1.0, false)
	rider.topple(hit + 0.15)
	rider.down_from = hit + 0.4
	_flash(place, hit, 2.6)


func _golem(group: Dictionary, material: Material, where: Vector2, fox: Vector3, hit: float) -> void:
	var place := at(where.x, where.y)
	var golem := _add(group, HomecomingActor.create(ENEMIES + "boss_bulwark_model.tscn", 1.2, material), 1.6)
	golem.stand(place)
	golem.face(0.0, fox)
	golem.play(0.0, "melee/Melee_2H_Idle")
	golem.play(hit - 0.7, "melee/Melee_2H_Slam", 0.7, false)
	golem.play(hit, "general/Hit_A", 1.0, false)
	golem.play(hit + 0.3, "general/Death_A", 1.2, false)
	golem.go(hit, hit + 0.5, place + (place - fox).normalized() * 0.8, false)
	golem.down_from = hit + 0.5
	_flash(place, hit, 4.0)


## No clip of dying: it rears, and falls on its side.
func _centipede(group: Dictionary, material: Material, where: Vector2, fox: Vector3, hit: float) -> void:
	var place := at(where.x, where.y)
	var beast := _add(group, HomecomingActor.create(ENEMIES + "skeletal_centipede/skeletal_centipede_model.tscn", 2.6, material), 1.9)
	beast.stand(place)
	beast.face(0.0, fox)
	beast.play(0.0, "walk")
	beast.play(hit, "poison_spit", 1.4, false)
	beast.topple(hit + 0.35)
	beast.go(hit, hit + 0.6, place + (place - fox).normalized() * 0.8, false)
	beast.down_from = hit + 0.6
	_flash(place, hit, 4.0)


## The necromancer at the end of the road: it calls two up, and the swords come down on all three.
func _cast_finale() -> void:
	var place := at(0.0, NECROMANCER)
	var hero := at(0.0, 21.0)
	var group := _add_group(&"necromancer", FINALE, RED_GONE + 0.5, place)
	var red := _material(group, ENEMY_RED)
	group["beaten_at"] = STRIKE + 1.2
	var lord := _add(group, HomecomingActor.create(NECROMANCER_MODEL, 2.1, red), 1.6)
	lord.stand(place).face(0.0, hero)
	lord.play(0.0, "deeds/Ranged_Magic_Summon", 1.3, false)
	lord.play(STRIKE - 0.5, "deeds/Ranged_Magic_Raise", 1.0, false)
	lord.play(STRIKE, "deeds/Hit_A", 0.9, false)
	lord.play(STRIKE + 0.6, "deeds/Death_B", 1.3, false)
	lord.down_from = STRIKE + 0.7
	for side: float in [-1.0, 1.0]:
		var spot := at(side * 3.0, NECROMANCER - 1.4)
		var minion := _add(group, HomecomingActor.create(ENEMIES + "grunt_model.tscn", 1.0, red))
		minion.stand(spot).face(0.0, hero)
		minion.play(FINALE + 0.4, "deeds/Skeletons_Awaken_Floor", 1.5, false)
		minion.play(STRIKE + 0.05 + 0.1 * side, "deeds/Skeletons_Death", 1.8, false)
		minion.down_from = STRIKE + 0.4
		_flash(spot, STRIKE + 0.1 + 0.1 * side, 2.2)
	for index in range(18):
		var turn := index * 2.4
		var reach := 0.3 + 2.4 * sqrt(index / 18.0)
		# The swords come down in the colours of the four loops.
		_sword(place + Vector3(cos(turn), 0.0, sin(turn)) * reach, STRIKE - 0.1 + index * 0.045, FOX_COLORS[index % LOOPS].lightened(0.15))
	_flash(place, STRIKE, 7.0)
	_flash(place, STRIKE + 0.55, 5.0)
	_rings.append([STRIKE, place])
	_shakes.append_array([STRIKE, STRIKE + 0.5])


## Those the siege and the thrust were at: the two get up from the ground, the guard lowers the shield.
func _cast_family() -> void:
	var family := _add_group(&"family", FAMILY, INF, at(-3.0, 26.4))
	var white := _material(family, PEOPLE_WHITE)
	var mother := _person(family, "rogue", 0.75, white, at(-3.0, 26.4))
	mother.play(0.0, "deeds/Sit_Floor_Idle")
	mother.play(FAMILY + 0.7, "deeds/Sit_Floor_StandUp", 1.0, false)
	mother.play(FAMILY + 1.9, "deeds/Interact", 0.9)
	mother.face(0.0, at(-4.0, 24.0))
	mother.face(FAMILY + 1.7, at(-2.2, 26.2))
	_speakers[&"safe_mother"] = mother
	var child := _person(family, "mage", 0.45, white, at(-2.2, 26.2))
	child.play(0.0, "deeds/Sit_Floor_Idle")
	child.play(FAMILY + 0.9, "deeds/Sit_Floor_StandUp", 1.4, false)
	child.play(FAMILY + 1.8, "deeds/Jump_Full_Short", 1.2)
	child.face(0.0, at(-3.0, 26.4))
	_follow(mother, FAMILY + 3.6, GATHER + 1.6, Vector2(-2.9, 34.4), "deeds/Waving", 0.0)
	_follow(child, FAMILY + 3.8, GATHER + 1.4, Vector2(-3.2, 35.7), "deeds/Jump_Full_Short", 0.3)

	var post := _add_group(&"guard", FAMILY + 0.2, INF, at(3.0, 26.6))
	var guard := _person(post, "knight", 0.75, _material(post, GUARD_GREEN), at(3.0, 26.6))
	guard.hold(&"handslot.r", "sword").hold(&"handslot.l", "shield")
	guard.play(0.0, "deeds/Melee_Blocking")
	guard.play(FAMILY + 1.0, "deeds/Idle_A")
	guard.play(FAMILY + 1.9, "deeds/Cheering")
	guard.face(0.0, at(5.0, 30.0))
	guard.face(FAMILY + 1.2, at(0.0, 23.0))
	_follow(guard, FAMILY + 3.4, GATHER + 1.2, Vector2(3.4, 33.0), "deeds/Cheering", 0.2)


## The quarter at its work, until the fox comes by.
func _cast_village() -> void:
	var group := _add_group(&"village", VILLAGE, INF, at(4.0, 29.6))
	var white := _material(group, PEOPLE_WHITE)
	var road := at(0.0, 26.0)

	var smith := _person(group, "barbarian", 0.75, white, at(2.6, 29.2))
	smith.hold(&"handslot.r", "axe")
	smith.play(0.0, "deeds/Hammering", 1.4)
	smith.play(VILLAGE + 1.3, "deeds/Cheering")
	smith.face(0.0, at(4.0, 29.2))
	smith.face(VILLAGE + 1.3, road)
	_speakers[&"smith"] = smith
	_follow(smith, VILLAGE + 2.9, GATHER + 1.6, Vector2(3.6, 34.3), "deeds/Cheering", 0.5)

	var drinker := _person(group, "mage", 0.75, white, at(3.6, 28.1))
	drinker.hold(&"handslot.r", "mug")
	drinker.play(0.0, "deeds/Sit_Floor_Idle")
	drinker.play(VILLAGE + 1.5, "deeds/Sit_Floor_StandUp", 1.2, false)
	drinker.play(VILLAGE + 2.4, "deeds/Waving")
	drinker.face(0.0, at(1.0, 27.0))
	_follow(drinker, VILLAGE + 3.2, GATHER + 1.8, Vector2(0.2, 35.6), "deeds/Waving", 0.7)

	var chopper := _person(group, "ranger", 0.75, white, at(5.0, 30.0))
	chopper.hold(&"handslot.r", "axe")
	chopper.play(0.0, "deeds/Chopping", 1.3)
	chopper.play(VILLAGE + 1.7, "deeds/Waving", 1.1)
	chopper.face(0.0, at(6.5, 29.0))
	chopper.face(VILLAGE + 1.6, road)
	_follow(chopper, VILLAGE + 3.0, GATHER + 1.7, Vector2(4.3, 35.6), "deeds/Jump_Full_Long", 0.1)

	var carrier := _person(group, "rogue", 0.75, white, at(6.2, 31.2))
	carrier.play(0.0, "deeds/Walking_A")
	carrier.go(VILLAGE, VILLAGE + 2.0, at(3.4, 30.8))
	carrier.play(VILLAGE + 2.0, "deeds/PickUp", 1.0, false)
	carrier.play(VILLAGE + 2.9, "deeds/Waving")
	carrier.face(0.0, road)
	_follow(carrier, VILLAGE + 3.5, GATHER + 1.4, Vector2(2.5, 36.1), "deeds/Cheering", 0.9)

	var digger := _person(group, "rogue_hooded", 0.75, white, at(5.6, 27.9))
	digger.play(0.0, "deeds/Digging", 1.6)
	digger.play(VILLAGE + 2.0, "deeds/Interact")
	digger.face(0.0, at(7.0, 27.0))
	digger.face(VILLAGE + 2.0, road)
	_follow(digger, VILLAGE + 3.1, GATHER + 1.9, Vector2(2.2, 34.6), "deeds/Waving", 0.4)


## Children who chase, jump and throw a ball, then run after the fox.
func _cast_children() -> void:
	var group := _add_group(&"children", CHILDREN, INF, at(-4.0, 31.0))
	var white := _material(group, PEOPLE_WHITE)
	var centre := at(-4.6, 30.8)
	var until := CHILDREN + 2.7

	var cub := _fox(group, 0.6, white, centre).circle(centre, Vector2(1.2, 1.3), 0.0, 2.6, until)
	cub.play(0.0, "Running_A", 1.1)
	_speakers[&"child"] = cub
	_follow(cub, until, GATHER + 0.6, Vector2(-2.0, 33.2), "Cheering", 0.0)
	var chaser := _person(group, "rogue", 0.48, white, centre).circle(centre, Vector2(1.2, 1.3), PI, 2.6, until)
	chaser.play(0.0, "deeds/Running_B", 1.1)
	_follow(chaser, until, GATHER + 0.9, Vector2(2.1, 33.2), "deeds/Jump_Full_Short", 0.2)
	var jumper := _person(group, "barbarian", 0.47, white, at(-2.6, 30.0))
	jumper.play(0.0, "deeds/Jump_Full_Short", 1.3)
	jumper.face(0.0, at(-2.0, 27.0))
	_follow(jumper, until + 0.2, GATHER + 1.0, Vector2(-3.3, 33.0), "deeds/Jump_Full_Long", 0.6)
	var thrower := _person(group, "mage", 0.45, white, at(-3.6, 32.6))
	_thrower = thrower
	thrower.play(0.0, "deeds/Throw", 1.0)
	thrower.face(0.0, at(-2.0, 32.0))
	_follow(thrower, until + 0.3, GATHER + 1.1, Vector2(-1.8, 34.7), "deeds/Cheering", 0.3)
	var catcher := _person(group, "rogue_hooded", 0.45, white, at(-2.0, 32.0))
	_catcher = catcher
	catcher.play(0.0, "deeds/Interact", 0.93)
	catcher.face(0.0, at(-3.6, 32.6))
	_follow(catcher, until + 0.4, GATHER + 1.3, Vector2(-4.3, 34.0), "deeds/Waving", 0.5)


## The mother runs out to the fox, the father comes after her; their heart flames burn high.
func _cast_parents() -> void:
	var group := _add_group(&"parents", PARENTS, INF, at(0.0, 35.0))
	var white := _material(group, PEOPLE_WHITE)
	var father := _fox(group, 1.15, white, at(-1.3, 35.6))
	father.play(0.0, "Idle_A")
	father.play(PARENTS + 0.8, "Cheering", 0.8)
	father.play(PARENTS + 2.2, "Fox_Walk", 0.9)
	father.go(PARENTS + 2.2, PARENTS + 3.4, at(-0.85, 34.1))
	father.play(PARENTS + 3.4, "Idle_A")
	father.play(GATHER + 2.0, "Cheering", 0.7)
	father.face(0.0, at(0.0, 30.0))
	_speakers[&"father"] = father
	var mother := _fox(group, 0.95, white, at(1.2, 35.4))
	mother.play(0.0, "Idle_A")
	mother.play(PARENTS + 0.6, "Running_A", 0.9)
	mother.go(PARENTS + 0.6, PARENTS + 2.0, at(0.8, 33.5))
	mother.play(PARENTS + 2.0, "Idle_A")
	mother.play(GATHER + 2.3, "Cheering", 0.6)
	mother.face(0.0, at(0.0, 30.0))
	mother.face(PARENTS + 2.0, at(0.0, HOME))
	father.face(PARENTS + 2.2, at(0.0, HOME))
	_speakers[&"mother"] = mother
	father.give = 0.3
	mother.give = 0.3
	_light_heart(father, IntroFilmFigure.FOX_SIZE * 1.15)
	_light_heart(mother, IntroFilmFigure.FOX_SIZE * 0.95)


## Beside the fox, a little back down the road.
static func _figure_place() -> Vector3:
	return at(-2.3, HOME - 1.4)


func _cast_figure() -> void:
	var place := _figure_place()
	var group := _add_group(&"figure", FIGURE, INF, place)
	group["appear"] = APPEAR
	var material := _material(group, PEOPLE_WHITE)
	material.set_shader_parameter(&"glowing", true)
	material.set_meta(&"glitch", 1.0)
	var figure := _person(group, "mage", 0.75, material, place)
	figure.play(0.0, "deeds/Idle_A")
	figure.play(FIGURE + 1.4, "deeds/Waving", 0.7)
	figure.face(0.0, at(0.0, HOME))


## Leaves what it was doing, walks after the fox to its place around it, and is glad.
func _follow(actor: HomecomingActor, leave: float, arrive: float, spot: Vector2, cheer: String, offset: float) -> void:
	var fox_rig := not actor.clip_at(0.0).begins_with("deeds/")
	var run := "Running_A" if fox_rig else "deeds/Walking_A"
	var idle := "Idle_A" if fox_rig else "deeds/Idle_A"
	var way := actor.position_at(leave).distance_to(at(spot.x, spot.y))
	# The feet keep to the ground: the clip runs as fast as the way is long.
	actor.play(leave, run, clampf(way / (arrive - leave) * 0.8, 0.7, 1.4))
	actor.go(leave, arrive, at(spot.x, spot.y))
	actor.play(arrive, idle)
	actor.play(arrive + 0.2 + offset * 0.5, cheer, 0.9 + offset * 0.25, true, offset)
	actor.face(arrive, at(0.0, HOME))


func _light_heart(parent: HomecomingActor, height: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.25 * height
	var heart := MeshInstance3D.new()
	heart.mesh = quad
	heart.material_override = HEART.duplicate()
	heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	heart.position = Vector3.UP * 0.63 * height
	parent.add_child(heart)
	_hearts.append(heart.material_override as ShaderMaterial)


# The light of the blows.

func _add_effect(kind: StringName, node: MeshInstance3D, from: float, seconds: float) -> Dictionary:
	node.visible = false
	var effect := {"kind": kind, "node": node, "from": from, "seconds": seconds}
	_effects.append(effect)
	return effect


func _flash(place: Vector3, from: float, wide: float, color := GOLD) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, wide * 0.75)
	var node := _sheet(quad, GLOW)
	node.position = place + Vector3.UP * maxf(0.8, wide * 0.3)
	(node.material_override as ShaderMaterial).set_shader_parameter(&"color", color)
	_add_effect(&"flash", node, from, 0.45)


func _light_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = GOLD
	return material


func _light(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _light_material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## A flat crescent, bright at its leading end.
func _crescent(radius: float, sweep: float) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := 32
	for step in range(steps + 1):
		var share := float(step) / steps
		var turn := share * minf(absf(sweep), TAU * 0.8) * signf(sweep)
		var around := Vector3(cos(turn), 0.0, sin(turn))
		tool.set_color(Color(1.0, 1.0, 1.0, share * share))
		tool.add_vertex(around * radius * (1.0 - 0.45 * sin(share * PI)))
		tool.set_color(Color(1.0, 1.0, 1.0, share * share))
		tool.add_vertex(around * radius)
	return _light(tool.commit())


func _slash(place: Vector3, from: float, radius: float, sweep: float) -> void:
	var node := _crescent(radius, sweep)
	node.position = place + Vector3.UP * 0.7
	_add_effect(&"slash", node, from, 0.4)["spin"] = signf(sweep)


## The wave of the sword, flying from the fox.
func _wave(start: Vector3, end: Vector3, from: float) -> void:
	var node := _crescent(1.5, PI * 0.9)
	var way := end - start
	# The middle of the crescent leads.
	node.rotation.y = -atan2(way.z, way.x) + PI * 0.45
	var effect := _add_effect(&"wave", node, from, 0.45)
	effect["start"] = start + Vector3.UP * 0.7
	effect["end"] = end + Vector3.UP * 0.7


func _streak(start: Vector3, end: Vector3, from: float) -> void:
	var side := (end - start).cross(Vector3.UP).normalized() * 0.28
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Array in [[start, 0.0], [end + side, 1.0], [end - side, 1.0]]:
		tool.set_color(Color(1.0, 1.0, 1.0, corner[1]))
		tool.add_vertex((corner[0] as Vector3) + Vector3.UP * 0.6)
	_add_effect(&"streak", _light(tool.commit()), from, 0.6)


## A sword of the rain, point down, in the ground until what is red is gone.
func _sword(place: Vector3, lands: float, color: Color) -> void:
	var mesh: Mesh = load(IntroFilmFigure.PEOPLE + "blade.res")
	var node := _sheet(mesh, SHADOW)
	(node.material_override as ShaderMaterial).set_shader_parameter(&"tint", color)
	var tall := mesh.get_aabb().end.y * 0.9
	node.scale = Vector3.ONE * 0.9
	node.rotation = Vector3(PI + sin(lands * 91.0) * 0.18, lands * 37.0, sin(lands * 53.0) * 0.18)
	var effect := _add_effect(&"sword", node, lands - 0.3, 0.3)
	effect["rest"] = place + Vector3.UP * (tall - 0.25)
	_flash(place, lands, 1.4)


# Each moment.

func _show_hero() -> void:
	_hero.show_at(time)
	if time < TURN_TO:
		_hero.rotation.y = lerp_angle(opening_yaw, YAW + PI, smoothstep(TURN_FROM, TURN_TO, time))
	_hero_sword.visible = time < FAMILY
	var there := smoothstep(STAGE_FROM, STAGE_FROM + 0.8, time) * (1.0 - smoothstep(PARTING + 0.3, PARTING + 0.3 + FADE_SECONDS, time))
	_spirit.set_shader_parameter(&"presence", there)
	_spirit.set_shader_parameter(&"film_time", time)
	_flame.position = _hero.position + Vector3.UP * 0.75
	var flame := _flame.material_override as ShaderMaterial
	flame.set_shader_parameter(&"strength", 0.3 * there)
	flame.set_shader_parameter(&"film_time", time)


func _show_ground() -> void:
	# The ground draws ten ripples: the last ten to have started.
	var last := 0
	while last < _rings.size() and float(_rings[last][0]) <= time:
		last += 1
	var origins := PackedVector3Array()
	var ages := PackedFloat32Array()
	for index in range(10):
		var ring := last - 10 + index
		origins.append(_rings[ring][1] if ring >= 0 else Vector3.ZERO)
		ages.append(time - float(_rings[ring][0]) if ring >= 0 else -1.0)
	var material := _ground.material_override as ShaderMaterial
	material.set_shader_parameter(&"ring_origins", origins)
	material.set_shader_parameter(&"ring_ages", ages)
	material.set_shader_parameter(&"soul", _hero.position)
	# The fire grows when everyone is home.
	material.set_shader_parameter(&"soul_glow", 0.8 + 0.8 * smoothstep(PARENTS + 2.0, GATHER + 2.0, time))


func _show_group(group: Dictionary) -> void:
	var age := time - float(group["from"])
	var gone: float = group["gone"]
	var leaving := 0.0 if is_inf(gone) else smoothstep(gone, gone + CRUMBLE, time)
	# Those who are not beaten go quietly: no tearing, only light going up.
	var left := 0.0
	if group.has("leaves"):
		left = smoothstep(group["leaves"], float(group["leaves"]) + float(group.get("fade", FADE_SECONDS)), time)
	var appear := smoothstep(0.0, group["appear"], age) if group.has("appear") else 1.0
	var root: Node3D = group["root"]
	root.visible = age > 0.0 and leaving < 1.0 and left < 1.0
	# The fox is shown on its own, before the rest.
	if not root.visible or root == _hero.get_parent():
		return
	# What is beaten goes dark: it is no threat lying there.
	var dark := 0.0
	if group.has("beaten_at"):
		dark = 0.5 * smoothstep(group["beaten_at"], float(group["beaten_at"]) + 0.6, time)
	# One who lies is dim until it gets up.
	if group.has("wakes"):
		dark = 0.4 * (1.0 - smoothstep(group["wakes"], float(group["wakes"]) + 0.6, time))
	for material: ShaderMaterial in group["materials"]:
		var glitch: float = material.get_meta(&"glitch", 0.0)
		# What crumbles tears first.
		glitch = maxf(glitch, 1.6 * smoothstep(0.0, 0.4, leaving))
		material.set_shader_parameter(&"tint", (material.get_meta(&"tint") as Color).darkened(dark))
		material.set_shader_parameter(&"glitch", glitch * (0.25 if calm else 1.0))
		material.set_shader_parameter(&"ripple_origin", group["origin"])
		material.set_shader_parameter(&"ripple_radius", age * RIPPLE_SPEED)
		material.set_shader_parameter(&"presence", (1.0 - leaving) * (1.0 - left) * appear)
		material.set_shader_parameter(&"film_time", time)
	if group.has("spirit"):
		var spirit: ShaderMaterial = group["spirit"]
		spirit.set_shader_parameter(&"presence", smoothstep(0.0, 0.3, age) * (1.0 - leaving))
		spirit.set_shader_parameter(&"film_time", time)
	for actor: HomecomingActor in group["actors"]:
		actor.show_at(time)


func _show_hearts() -> void:
	var strength := smoothstep(PARENTS + 0.8, PARENTS + 2.0, time) * (0.62 + 0.3 * smoothstep(33.4, 34.4, time))
	strength *= 1.0 - smoothstep(FADE_FROM + 1.8, FADE_FROM + 1.8 + FADE_SECONDS, time)
	for heart in _hearts:
		heart.set_shader_parameter(&"strength", strength * (0.94 + 0.06 * sin(time * 5.0) * sin(time * 3.1)))
		heart.set_shader_parameter(&"film_time", time)


## Thrown from one child to the other.
func _show_ball() -> void:
	_ball.visible = time > CHILDREN + 0.3 and time < CHILDREN + 3.0
	var share := clampf((fposmod(time / 1.4, 1.0) - 0.4) / 0.6, 0.0, 1.0)
	var start := _thrower.position.lerp(_catcher.position, 0.12)
	_ball.position = start.lerp(_catcher.position.lerp(_thrower.position, 0.2), share) + Vector3.UP * (0.55 + sin(share * PI) * 1.1)
	(_ball.material_override as ShaderMaterial).set_shader_parameter(&"film_time", time)


## Room for the motes of everyone who goes quietly.
func _set_motes() -> void:
	var mote := SphereMesh.new()
	mote.radius = 0.035
	mote.height = 0.07
	mote.radial_segments = 6
	mote.rings = 3
	var material := _light_material()
	mote.material = material
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mote
	many.instance_count = _bodies.size() * MOTES
	_motes = MultiMeshInstance3D.new()
	_motes.multimesh = many
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_motes)


func _show_motes() -> void:
	var many := _motes.multimesh
	var used := 0
	for body in _bodies:
		var group: Dictionary = _groups[body["group"]]
		if not group.has("leaves") or group.has("light"):
			continue
		var age := time - float(group["leaves"])
		if age <= 0.0 or age >= FADE_SECONDS + 1.4:
			continue
		var actor: HomecomingActor = body["actor"]
		for index in range(MOTES):
			# Each mote has its own moment, place and speed, the same every time it is drawn.
			var seed_value := used * 0.618 + index * 0.377
			var born := fposmod(seed_value * 7.13, 1.0) * FADE_SECONDS
			var lived := (age - born) / 1.4
			if lived <= 0.0 or lived >= 1.0:
				continue
			var turn := fposmod(seed_value * 3.71, 1.0) * TAU
			var out := actor.radius * (0.3 + 0.7 * fposmod(seed_value * 5.29, 1.0))
			var high := 0.2 + 1.3 * fposmod(seed_value * 9.41, 1.0) + lived * 1.3
			var place := actor.position + Vector3(cos(turn) * out, high, sin(turn) * out)
			many.set_instance_transform(used, Transform3D(Basis.IDENTITY, place))
			many.set_instance_color(used, Color(1.0, 0.96, 0.88, sin(lived * PI)))
			used += 1
	many.visible_instance_count = used


func _show_effects() -> void:
	for effect in _effects:
		var node: MeshInstance3D = effect["node"]
		var share := (time - float(effect["from"])) / float(effect["seconds"])
		if effect["kind"] == &"sword":
			# It stays where it fell, and goes with the monsters.
			node.visible = share > 0.0 and time < RED_GONE + CRUMBLE
			if node.visible:
				var high := 9.0 * pow(1.0 - minf(share, 1.0), 2.0)
				node.position = (effect["rest"] as Vector3) + Vector3.UP * high
				var metal := node.material_override as ShaderMaterial
				metal.set_shader_parameter(&"presence", 1.0 - smoothstep(RED_GONE, RED_GONE + CRUMBLE, time))
				metal.set_shader_parameter(&"film_time", time)
			continue
		node.visible = share > 0.0 and share < 1.0
		if not node.visible:
			continue
		var bright := (1.0 - share) * (0.35 if calm else 1.0)
		match effect["kind"]:
			&"flash":
				var glow := node.material_override as ShaderMaterial
				glow.set_shader_parameter(&"strength", 2.4 * bright * smoothstep(0.0, 0.12, share))
				glow.set_shader_parameter(&"film_time", time)
			&"slash":
				node.rotation.y = -float(effect["spin"]) * share * 4.0
				node.scale = Vector3.ONE * (0.8 + 0.35 * share)
				(node.material_override as StandardMaterial3D).albedo_color.a = bright
			&"wave":
				node.position = (effect["start"] as Vector3).lerp(effect["end"], share)
				(node.material_override as StandardMaterial3D).albedo_color.a = minf(1.0, bright * 2.0)
			&"streak":
				(node.material_override as StandardMaterial3D).albedo_color.a = bright


## Out of the fox that got up, onto the sword, and with the swords onto the necromancer.
func _show_lights() -> void:
	for index in range(_lights.size()):
		var light := _lights[index]
		var turns: float = light["turns"]
		var shown := time > turns and time < STRIKE - 0.05
		var halo: MeshInstance3D = light["halo"]
		var beads: Array[MeshInstance3D] = light["beads"]
		halo.visible = shown
		for part in range(beads.size()):
			# The tail shows only while the light flies.
			var moment := time - part * 0.045
			var flies := time < turns + ARRIVE - LIGHT + 0.25 or time > STRIKE - 0.55
			beads[part].visible = shown and moment > turns and (part == 0 or flies)
			if beads[part].visible:
				beads[part].position = _light_place(index, moment)
		if not shown:
			continue
		halo.position = beads[0].position
		var glow := halo.material_override as ShaderMaterial
		glow.set_shader_parameter(&"strength", (0.7 if calm else 1.1) * smoothstep(turns, turns + 0.2, time))
		glow.set_shader_parameter(&"film_time", time)


func _light_place(index: int, moment: float) -> Vector3:
	var light := _lights[index]
	var turns: float = light["turns"]
	var arrives := turns + ARRIVE - LIGHT
	var onto := _blade_point(0.3 + 0.22 * index, moment)
	var share := clampf((moment - turns) / (arrives - turns), 0.0, 1.0)
	var place := (light["start"] as Vector3).lerp(onto, smoothstep(0.0, 1.0, share)) + Vector3.UP * sin(share * PI) * 1.6
	var thrown := smoothstep(STRIKE - 0.55, STRIKE - 0.1, moment)
	if thrown > 0.0:
		var turn := index * TAU / LOOPS
		var above := at(0.0, NECROMANCER) + Vector3(cos(turn) * 1.2, 4.6, sin(turn) * 1.2)
		place = place.lerp(above, thrown) + Vector3.UP * sin(thrown * PI) * 0.8
	return place


## A point on the hero's sword, a share of the way from its grip to its tip.
func _blade_point(share: float, moment: float) -> Vector3:
	var box := _hero_sword.mesh.get_aabb()
	var axis := box.size.max_axis_index()
	var tip := box.get_center()
	tip[axis] = box.end[axis] if absf(box.end[axis]) > absf(box.position[axis]) else box.position[axis]
	var hand := _hero_sword.get_parent() as BoneAttachment3D
	var skeleton := hand.get_parent() as Skeleton3D
	var held := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(hand.bone_name)) * _hero_sword.transform
	# The pose is that of the moment shown; a moment just before it only trails behind along the road.
	return held * (tip * share) + _hero.position_at(moment) - _hero.position


func _show_figure_light() -> void:
	var presence := smoothstep(OPEN, FIGURE + APPEAR, time) * (1.0 - smoothstep(PARTING + 0.4, PARTING + 2.0, time))
	_glow.visible = presence > 0.0
	_glow.position = _figure_place() + Vector3.UP * 1.25
	var glow := _glow.material_override as ShaderMaterial
	glow.set_shader_parameter(&"strength", presence)
	glow.set_shader_parameter(&"film_time", time)


func _place_camera() -> void:
	var view: Array[float] = [0.0, _road_at(STAGE_FROM if still else time), OPENING_HEIGHT, OPENING_DISTANCE, YAW, opening_pitch]
	_follow_shots(SHOTS, view, ROAD)


## From this view, [across, up the road, height, distance, yaw, pitch], through the shots; way is the road the fox walks.
func _follow_shots(shots: Array[Array], view: Array[float], way: Array[Array]) -> void:
	for shot in shots:
		var from: float = shot[0]
		var blend: float = shot[1]
		var weight := smoothstep(from, from + blend, time) if blend > 0.0 and not still else (1.0 if time >= from else 0.0)
		if weight <= 0.0:
			continue
		var far: float = shot[3]
		if shot[8]:
			# A camera that does not travel waits where the fox was when the shot began.
			far += _along(way, from if still else time)
		var goal: Array[float] = [shot[2], far, shot[4], shot[5], shot[6], shot[7]]
		for index in range(view.size()):
			view[index] = lerpf(view[index], goal[index], weight)
	var target := at(view[0], view[1]) + Vector3.UP * view[2]
	var side := Vector3(sin(view[4]) * cos(view[5]), sin(view[5]), cos(view[4]) * cos(view[5]))
	_camera.look_at_from_position(target + side * view[3], target)
	var shake := 0.0
	if not still and not calm:
		for moment in _shakes:
			if time >= moment:
				shake = maxf(shake, 1.0 - smoothstep(moment, moment + 0.4, time))
	_camera.h_offset = sin(time * 83.0) * 0.12 * shake
	_camera.v_offset = cos(time * 71.0) * 0.12 * shake


## Where a road of [moment, metres up the road] is at a moment.
static func _along(road: Array[Array], moment: float) -> float:
	var far: float = road[0][1]
	for index in range(road.size() - 1):
		var from: float = road[index][0]
		far = lerpf(far, road[index + 1][1], clampf((moment - from) / (float(road[index + 1][0]) - from), 0.0, 1.0))
	return far


## Metres up the road the fox is at a moment.
func _road_at(moment: float) -> float:
	return _along(ROAD, moment)
