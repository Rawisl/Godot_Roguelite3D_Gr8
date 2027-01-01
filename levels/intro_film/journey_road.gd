extends "res://levels/intro_film/journey_stage.gd"
## The road of the whole campaign, in the dark of the intro film: before the gate, through the ice cave
## and the fire to the dark point. Each land comes with a ripple of its own ground and scenery; on both
## sides the fox is seen beating what came at it there, the lord of the land last. The six who go with it
## walk behind. The soldiers who fell at the gate go ahead into the cave, are found there in the ice, and
## come free when the last crystal breaks; that opens the eye. At the end of the road all of them stand in
## one line, the demon lord falls under the swords and the eye shuts; the land goes, and they walk home in the dark.
## show_at() draws any moment, in the seconds of the journey outro (journey_outro.gd).

const Beast := preload("res://levels/intro_film/journey_beast.gd")
const LAND_GROUND := preload("res://art/materials/journey_ground.tres")
const EYE := preload("res://art/shaders/dark_fall_eye.gdshader")
const DEMONS := "res://contents/assets/characters/demons/"

# The moments, in the seconds of the outro. STAGE_FROM and WALK are those of Homecoming.
const GATE := 4.8
const CAVE := 14.0
const FIRE := 23.4
const DARK := 34.8
## Seconds into a fight when the blows land.
const BLOW := 1.1
const GOLEMS := 26.2
## The dwarves' engines: [across, up the road, seconds after the first that its stone lands]. A stone flies for FLIGHT seconds.
const ENGINES: Array[Vector3] = [Vector3(-4.7, 39.6, 0.0), Vector3(-6.4, 37.6, 0.25)]
const FLIGHT := 0.55
## [moment, land, across: -1 left of the road, 1 right of it].
const CLASHES: Array[Array] = [
	[5.6, &"undead", -1.0], [8.0, &"riders", 1.0], [10.4, &"necromancer", -1.0],
	[14.6, &"spiders", 1.0], [17.0, &"miners", -1.0], [19.3, &"abyss", 1.0],
	[23.9, &"wolves", -1.0], [GOLEMS, &"golems", 1.0], [28.4, &"dragon", -1.0],
	[35.2, &"demons", 1.0], [36.9, &"brutes", -1.0],
]
## The fallen soldiers go ahead, from the gate to the cave.
const SOULS_FROM := 12.2
const SOULS_TO := 15.2
## The last crystal: when it comes, when it is struck, when the eye opens behind it.
const CRYSTAL := 28.0
const BREAK := 32.1
const EYE_OPENS := 33.0
## The line at the end of the road, and the last blow.
const LORD := 39.0
const LINE := 41.0
const RAIN := 44.0
const EYE_SHUTS := 45.5
const RED_ENDS := 46.2
## The land of the demon lord goes as well, and there is only the dark.
const QUIET := 46.6
## They are on their way home: the home takes over from here.
const WALK_HOME := 47.4
const ROAD_END := 52.0

## Metres up the road the line is made, and the metres a second Homecoming walks from there.
const LINE_AT := 57.0
const PACE := 1.214
## Where the fox walks: [moment, metres up the road].
const WAY: Array[Array] = [
	[WALK, -0.8], [5.8, 0.6], [CAVE, 14.8], [FIRE, 31.6], [31.2, 45.4], [34.6, 45.4], [LINE, LINE_AT],
	[WALK_HOME, LINE_AT], [ROAD_END, LINE_AT + (ROAD_END - WALK_HOME) * PACE],
]
## Metres up the road the last crystal, the demon lord and the eye are.
const CRYSTAL_AT := 47.8
const LORD_AT := 74.0
const EYE_AT := 100.0
const EYE_HIGH := 11.0
## Metres ahead of the fox, as a fight begins, that the fight is, and how far off the road.
const AHEAD := 4.4
const SIDE := 3.7
## Where the six walk behind the fox, and where they stand in the line: [across, up the road].
const BEHIND: Array[Vector2] = [Vector2(-0.95, -1.8), Vector2(0.95, -2.0), Vector2(-1.6, -3.1), Vector2(1.6, -3.3), Vector2(-0.6, -4.2), Vector2(0.6, -4.5)]
const IN_LINE: Array[Vector2] = [Vector2(-1.5, -0.2), Vector2(1.5, -0.2), Vector2(-2.7, -0.5), Vector2(2.7, -0.5), Vector2(-3.8, -0.9), Vector2(3.8, -0.9)]
const SOULS: Array[String] = ["knight", "rogue", "barbarian", "ranger"]
const SOULS_IN_LINE: Array[Vector2] = [Vector2(-5.0, -1.3), Vector2(5.0, -1.3), Vector2(-6.1, -1.8), Vector2(6.1, -1.8)]

## How they walk home, counted from the fox: the places journey_home.gd starts them in. By FALLEN_IN they are there.
const HOME_BEHIND: Array[Vector2] = [Vector2(-1.2, -1.4), Vector2(1.2, -1.4), Vector2(-1.7, -2.6), Vector2(1.7, -2.6), Vector2(-2.2, -3.8), Vector2(2.2, -3.8)]
const HOME_FREED: Array[Vector2] = [Vector2(-4.0, -1.8), Vector2(4.0, -1.8), Vector2(-4.9, -2.9), Vector2(4.9, -2.9)]
const FALLEN_IN := 50.2

const SCENERY: Array[Color] = [Color.BLACK, Color(0.24, 0.33, 0.30), Color(0.14, 0.42, 0.62), Color(0.46, 0.17, 0.07), Color(0.27, 0.16, 0.38)]
const SKY: Array[Color] = [Color(0.03, 0.03, 0.045), Color(0.028, 0.036, 0.042), Color(0.016, 0.034, 0.060), Color(0.058, 0.022, 0.016), Color(0.036, 0.016, 0.042)]
const FLAME_ORANGE := Color(1.0, 0.45, 0.12)

## Camera shots, as Homecoming.SHOTS. Before the first the camera is where the battle's left the fox.
const VIEWS: Array[Array] = [
	[WALK + 0.2, 1.2, -1.0, 1.7, 0.6, 23.0, YAW, PITCH, true],
	[7.8, 1.0, 1.0, 1.7, 0.6, 23.0, YAW, PITCH, true],
	[10.2, 1.0, -1.4, 1.9, 1.0, 23.0, YAW, 0.62, true],
	[12.4, 1.6, 0.0, 2.8, 0.6, 24.0, YAW + 0.12, 0.72, true],
	[14.6, 1.0, 1.0, 1.7, 0.6, 23.0, YAW, PITCH, true],
	[16.8, 1.0, -1.0, 1.7, 0.6, 23.0, YAW, PITCH, true],
	[19.1, 1.0, 1.5, 1.9, 1.0, 23.0, YAW - 0.10, 0.64, true],
	[23.2, 1.2, -1.0, 1.7, 0.6, 23.0, YAW, PITCH, true],
	[26.0, 1.0, 1.2, 1.7, 0.6, 23.0, YAW, PITCH, true],
	[28.2, 1.0, -1.5, 1.9, 1.2, 24.0, YAW + 0.10, 0.60, true],
	[30.6, 1.0, 0.0, CRYSTAL_AT - 1.2, 1.2, 15.0, YAW + 0.10, 0.44, false],
	[BREAK + 0.4, 1.3, 0.0, CRYSTAL_AT - 2.0, 4.3, 20.0, YAW, 0.02, false],
	[DARK, 1.4, 0.8, 1.7, 0.7, 23.0, YAW, 0.66, true],
	[36.7, 1.0, -1.2, 1.7, 0.7, 23.0, YAW, 0.62, true],
	[LORD, 2.2, 0.0, 57.0, 3.6, 19.0, YAW, 0.09, false],
	[RAIN - 0.9, 1.4, 0.0, 58.0, 4.1, 18.0, YAW, 0.05, false],
	# Down on the fox again, to the picture the home begins with.
	[RED_ENDS + 0.3, 3.0, 0.0, 2.2, 0.8, 24.0, YAW, 0.56, true],
]

var _eye: MeshInstance3D
var _balls: Array[Dictionary] = []
var _blades: Array[Dictionary] = []
var _shards: Array[Dictionary] = []
var _flames: Array[Dictionary] = []
var _arms: Array[Dictionary] = []


func _parts() -> Array[Callable]:
	var parts: Array[Callable] = [_set_the_dark, _cast_hero, _cast_friends, _set_gate, _set_cave, _set_fire, _set_dark_point]
	for clash in CLASHES:
		parts.append(_cast_clash.bind(clash[0], clash[1], clash[2]))
	parts.append_array([_cast_souls, _cast_crystal, _cast_lord, _cast_host, _cast_rain, _cast_eye, _sort_rings, _keep_apart])
	return parts


func _set_the_dark() -> void:
	super()
	_ground.material_override = LAND_GROUND.duplicate()
	_ball.hide()
	_glow.hide()


func show_at(moment: float) -> void:
	time = moment
	_step_aside()
	_show_hero()
	_show_ground()
	_show_sky()
	for group: Dictionary in _groups.values():
		_show_group(group)
	_show_effects()
	_show_flames()
	_show_shots()
	_show_shards()
	_show_eye()
	_place_camera()


## How many lands have come by a moment. The fifth is the dark again.
static func _come(moment: float) -> int:
	return int(moment >= GATE) + int(moment >= CAVE) + int(moment >= FIRE) + int(moment >= DARK) + int(moment >= QUIET)


## The land the fox is in at a moment: 0 the dark, 1 to 4 the four of the campaign.
static func land_at(moment: float) -> int:
	return _come(moment) % 5


## How far the eye is open at the moment shown.
func eye_open() -> float:
	return smoothstep(EYE_OPENS, EYE_OPENS + 0.9, time) * (1.0 - smoothstep(EYE_SHUTS, EYE_SHUTS + 0.7, time))


# The scenery of each land. It comes with the ripple of its land and goes with that of the next.

func _land(id: StringName, from: float, gone: float, far: float) -> Dictionary:
	var group := _add_group(id, from, gone, at(0.0, far))
	group["scenery"] = _material(group, SCENERY[land_at(from)])
	return group


func _set_gate() -> void:
	var land := _land(&"land_gate", GATE, CAVE + 1.4, 1.0)
	var stone: Material = land["scenery"]
	for side: float in [-1.0, 1.0]:
		# The gate they came out of: a tower on each side and the wall going off from it.
		_then(_prop.bind(land, "fortress/fbx/full/tower_4_full.fbx", side * 5.2, -1.4, 0.36, 0.0, stone))
		for part in range(3):
			_then(_prop.bind(land, "fortress/fbx/full/_wall_2.fbx", side * (8.3 + part * 3.2) - 1.6, -1.2, 0.58, 0.0, stone))
		_then(_prop.bind(land, "environment/kaykit_cave/halloween/fence.gltf", side * 6.6, 8.4, 0.7, side * 0.5, stone))
		_then(_prop.bind(land, "environment/kaykit_cave/halloween/fence_broken.gltf", side * 6.8, 15.6, 0.7, side * -0.4, stone))
	_then(_prop.bind(land, "towers/fbx/Full/_Ballista_tower_LVL_1.fbx", 7.4, 5.6, 0.30, PI, stone))
	_then(_prop.bind(land, "towers/fbx/Full/_archer_tower_LVL_2.fbx", -7.6, 10.8, 0.30, PI, stone))
	_then(_prop.bind(land, "towers/fbx/Full/_Cannon_tower_LVL_1.fbx", 7.6, 13.8, 0.30, PI, stone))
	for spot: Vector3 in [Vector3(-5.4, 14.0, 0.8), Vector3(5.8, 17.4, 0.9), Vector3(-9.4, 6.4, 1.1), Vector3(9.8, 10.2, 1.0)]:
		_then(_prop.bind(land, "environment/bush/Bush_temp_climate/Fbx/Bush_temp_climate_003.fbx", spot.x, spot.y, spot.z, spot.x, stone))


func _set_cave() -> void:
	var land := _land(&"land_cave", CAVE, FIRE + 1.4, 17.0)
	var ice: Material = land["scenery"]
	var crystals := ["environment/cave_quaternius/crystal_big.glb", "environment/cave_quaternius/crystal_cluster.glb", "environment/cave_quaternius/mineral.glb"]
	for index in range(12):
		var side := -1.0 if index % 2 == 0 else 1.0
		var far := 15.6 + index * 1.5
		_then(_prop.bind(land, crystals[index % 3], side * (6.4 + 1.3 * sin(index * 2.3)), far, 1.5 + 0.8 * absf(sin(index * 1.7)), index * 1.1, ice))
	for spot: Vector3 in [Vector3(-5.2, 17.6, 1.7), Vector3(5.4, 21.4, 1.3), Vector3(-8.0, 23.5, 2.6), Vector3(8.6, 17.4, 2.2)]:
		_then(_prop.bind(land, "environment/cave_quaternius/mushroom.glb", spot.x, spot.y, spot.z, spot.x, ice))
	_then(_prop.bind(land, "environment/kaykit_cave/halloween/tree_dead_large.gltf", -8.4, 27.6, 0.8, 0.4, ice))
	# The rails of the mine, under the feet of all of them.
	var iron := _material(land, Color(0.30, 0.46, 0.58))
	var rail := BoxMesh.new()
	rail.size = Vector3(0.07, 0.09, 18.0)
	var sleeper := BoxMesh.new()
	sleeper.size = Vector3(1.5, 0.06, 0.24)
	for side: float in [-0.5, 0.5]:
		_track(land, rail, iron, side, 23.6)
	for index in range(21):
		_track(land, sleeper, ice, 0.0, 14.8 + index * 0.88)


func _track(group: Dictionary, mesh: Mesh, material: Material, across: float, far: float) -> void:
	var node := _still(mesh)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at(across, far) + Vector3.UP * 0.05
	node.rotation.y = YAW
	group["root"].add_child(node)


func _set_fire() -> void:
	var land := _land(&"land_fire", FIRE, DARK + 0.6, 33.8)
	var burnt: Material = land["scenery"]
	for index in range(10):
		var side := -1.0 if index % 2 == 0 else 1.0
		var piece: String = ["ENV_18_Rock_Decoration_C", "ENV_18_Rock_Decoration_F", "ENV_18_Rock_Decoration_A"][index % 3]
		_then(_prop.bind(land, piece, side * (7.0 + 1.6 * sin(index * 1.9)), 33.0 + index * 1.7, 1.2, index * 0.9, burnt))
	_then(_prop.bind(land, "environment/kaykit_cave/halloween/tree_dead_medium.gltf", 6.4, 35.6, 0.8, 0.3, burnt))
	_then(_prop.bind(land, "environment/kaykit_cave/halloween/tree_dead_large.gltf", -6.8, 42.4, 0.7, 2.0, burnt))
	_then(_prop.bind(land, "environment/kaykit_cave/halloween/fence_broken.gltf", -5.8, 34.0, 0.6, 0.4, burnt))
	for spot: Vector2 in [Vector2(2.3, 33.2), Vector2(-2.6, 38.4), Vector2(3.0, 43.6), Vector2(-3.1, 46.4), Vector2(3.4, 48.4)]:
		_then(_prop.bind(land, Beast.BAKED + "fire_basket.res", spot.x, spot.y, 0.42, 0.0, burnt))
		_flames.append({"node": _halo(at(spot.x, spot.y) + Vector3.UP * 0.75, 1.9, FLAME_ORANGE), "from": FIRE + 0.3, "to": DARK + 0.4, "strength": 1.7, "seed": spot.x})
	# The dwarves' engines still throw.
	var engines := _add_group(&"engines", FIRE + 1.2, DARK + 0.4, at(-4.8, 38.8), false)
	var wood := _material(engines, FRIEND_CREAM.darkened(0.35))
	for engine in ENGINES:
		_then(_set_engine.bind(engines, wood, engine))


func _set_engine(engines: Dictionary, wood: Material, spot: Vector3) -> void:
	var engine := _prop(engines, Beast.BAKED + "catapult.res", spot.x, spot.y, 0.95, PI * 0.02, wood)
	var arm := _still(load(Beast.BAKED + "catapult_arm.res"))
	arm.material_override = wood
	arm.position = Vector3(0.51, 0.36, 0.0)
	engine.add_child(arm)
	_arms.append({"node": arm, "throws": GOLEMS + BLOW + spot.z - FLIGHT})


func _set_dark_point() -> void:
	var land := _land(&"land_dark", DARK, QUIET, 48.0)
	var night: Material = land["scenery"]
	var pillars := ["ENV_11_Stone_Pillar_A", "ENV_11_Stone_Pillar_B", "ENV_11_Stone_Pillar_C"]
	for index in range(12):
		var side := -1.0 if index % 2 == 0 else 1.0
		_then(_prop.bind(land, pillars[index % 3], side * (9.4 + 2.2 * absf(sin(index * 1.3))), 49.0 + index * 2.7, 0.9 + 0.5 * absf(cos(index * 1.9)), index * 1.3, night))
	for index in range(8):
		var side := 1.0 if index % 2 == 0 else -1.0
		_then(_prop.bind(land, "ENV_18_Rock_Decoration_C" if index % 3 else "ENV_12_Wall_Broken", side * (6.6 + 1.2 * sin(index * 2.0)), 48.6 + index * 2.6, 0.9, index * 0.8, night))
	for index in range(5):
		_then(_prop.bind(land, "ENV_22_Root_A" if index % 2 else "ENV_22_Root_C", [-5.4, 5.0, -7.2, 6.6, -4.6][index], [49.0, 51.6, 55.0, 60.2, 62.4][index], 0.8, index * 1.4, night))


# The cast.

func _cast_hero() -> void:
	_spirit = SPIRIT.duplicate()
	var group := _add_group(&"hero", STAGE_FROM, INF, at(0.0, -0.8), false)
	_hero = _fox(group, 1.0, _spirit, at(0.0, -0.8), true)
	_hero_sword = _hero.find_children("*FoxSword*", "MeshInstance3D", true, false)[0]
	for index in range(WAY.size() - 1):
		if WAY[index][1] != WAY[index + 1][1]:
			_hero.go(WAY[index][0], WAY[index + 1][0], at(0.0, WAY[index + 1][1]))
	_hero.play(0.0, "Idle_A")
	_hero.play(WALK, "Fox_Walk", 1.4)
	_hero.play(31.2, "Idle_A")
	_hero.play(BREAK - 0.75, "Melee_Combo_Finisher", 1.4, false, 0.4)
	_hero.play(BREAK + 0.9, "Idle_A")
	_hero.play(34.6, "Fox_Walk", 1.4)
	_hero.play(LINE, "Idle_A")
	_hero.play(RAIN - 2.4, "Skill_BladeRain_Summon", 1.4, false)
	_hero.play(RAIN - 0.6, "Skill_BladeRain_Point", 1.0, false)
	_hero.play(RAIN + 0.4, "Skill_BladeRain_Launch", 1.6, false)
	_hero.play(RAIN + 2.0, "Idle_A")
	_hero.play(WALK_HOME, "Fox_Walk", 1.0)
	_hero.face(0.0, at(0.0, 200.0))


## The six come out of the gate after the fox and stay with it to the end.
func _cast_friends() -> void:
	var group := _add_group(&"friends", 6.6, INF, at(0.0, -2.0))
	var cream := _material(group, FRIEND_CREAM)
	for index in range(FRIENDS.size()):
		var place := BEHIND[index]
		var friend := _friend(group, index, cream, at(place.x, _along(WAY, 6.6) + place.y))
		var late := 0.12 * index
		friend.play(0.0, "deeds/Walking_A", 1.5, true, index * 0.17)
		for leg in range(1, WAY.size() - 1):
			if WAY[leg][1] != WAY[leg + 1][1] and float(WAY[leg][0]) < LINE:
				friend.go(maxf(WAY[leg][0], 6.6) + late, WAY[leg + 1][0] + late, at(place.x, float(WAY[leg + 1][1]) + place.y))
		friend.play(31.2 + late, "deeds/Idle_A")
		# The eye opens: shields and swords come up.
		friend.play(EYE_OPENS + 0.3 + late, "deeds/Melee_Blocking")
		friend.play(34.6 + late, "deeds/Walking_A", 1.5)
		var spot := IN_LINE[index]
		friend.go(LINE - 0.1 + late, LINE + 1.3 + late, at(spot.x, LINE_AT + spot.y))
		friend.play(LINE + 1.3 + late, "deeds/Melee_Blocking" if index % 2 == 0 else "deeds/Idle_A")
		friend.play(RAIN + 1.0 + late, "deeds/Cheering", 0.9 + 0.05 * index)
		friend.play(WALK_HOME, "deeds/Walking_A", 1.4, true, late)
		var home := HOME_BEHIND[index]
		friend.go(WALK_HOME, FALLEN_IN, at(home.x, _along(WAY, FALLEN_IN) + home.y))
		friend.go(FALLEN_IN, ROAD_END, at(home.x, _along(WAY, ROAD_END) + home.y))
		friend.face(0.0, at(place.x, 200.0))


## What came at the fox in one place, and the fox that beats it there.
func _cast_clash(from: float, kind: StringName, side: float) -> void:
	var hit := from + BLOW
	var far := _along(WAY, from) + AHEAD
	var place := at(side * SIDE, far)
	# Those of the dark point are out of the way before the line is made there.
	var group := _add_group(kind, from, from + 6.5 if from < DARK else LORD + 0.4, place)
	group["beaten_at"] = hit + 0.5
	var red := _material(group, ENEMY_RED)
	var memory := _add_group(StringName("fox_" + String(kind)), from, from + 2.6, place, false)
	var spirit := SPIRIT.duplicate() as ShaderMaterial
	memory["spirit"] = spirit
	var home := at(side * 2.0, far - 0.3)
	var fox := _fox(memory, 1.0, spirit, home, true)
	fox.play(0.0, "Idle_A")
	fox.face(0.0, place)
	match kind:
		&"undead":
			_spin(fox, side, far, hit)
			_foe(group, red, "grunt_model", Vector2(side * 4.7, far + 0.9), home, hit, "deeds/Skeletons_Death")
			_foe(group, red, "grunt_model", Vector2(side * 5.0, far - 0.6), home, hit + 0.08, "deeds/Death_A")
			_foe(group, red, "assassin_model", Vector2(side * 3.6, far + 1.6), home, hit + 0.16, "deeds/Death_B")
			_foe(group, red, "sniper_model", Vector2(side * 6.2, far + 0.4), home, hit + 0.2, "deeds/Death_A", "deeds/Ranged_Bow_Draw")
		&"riders":
			_finish(fox, side, far, hit)
			_foe(group, red, "knight_model", Vector2(side * 4.3, far - 0.8), home, hit - 0.05, "deeds/Death_A")
			_foe(group, red, "brute_model", Vector2(side * 4.4, far + 0.8), home, hit + 0.12, "deeds/Death_B")
			_rider(group, red, Vector2(side * 6.2, far + 0.2), home, hit + 0.3)
		&"necromancer":
			_cut(fox, side, far, hit)
			var lord := _add(group, HomecomingActor.create(NECROMANCER_MODEL, 1.8, red), 1.3)
			lord.stand(at(side * 4.7, far + 0.6)).face(0.0, home)
			lord.play(0.0, "deeds/Ranged_Magic_Summon", 1.5, false)
			lord.play(hit, "deeds/Hit_A", 0.9, false)
			lord.play(hit + 0.4, "deeds/Death_B", 1.4, false)
			lord.down_from = hit + 0.5
			_foe(group, red, "grunt_model", Vector2(side * 3.6, far + 2.4), home, hit + 0.15, "deeds/Skeletons_Death")
			_foe(group, red, "grunt_model", Vector2(side * 6.4, far - 1.0), home, hit + 0.1, "deeds/Skeletons_Death")
			for index in range(7):
				var turn := index * 2.4
				_blade(at(side * 4.7, far + 0.6) + Vector3(cos(turn), 0.0, sin(turn)) * (0.4 + 0.22 * index), hit - 0.05 + index * 0.05, FOX_COLORS[index % FOX_COLORS.size()].lightened(0.15), hit + 2.2)
		&"spiders":
			_spin(fox, side, far, hit)
			for spot: Vector3 in [Vector3(4.4, 1.0, 1.0), Vector3(5.2, -0.7, 0.85), Vector3(3.5, 2.0, 0.8), Vector3(6.4, 0.6, 1.2)]:
				_beast(group, red, "spider", spot.z, Vector2(side * spot.x, far + spot.y), home, from, hit + spot.x * 0.03, 2.6)
		&"miners":
			_dash(fox, side, far, hit)
			for spot: Vector2 in [Vector2(4.2, 0.6), Vector2(5.3, -0.6), Vector2(5.0, 1.8)]:
				_foe(group, red, "grunt_model", Vector2(side * spot.x, far + spot.y), home, hit + spot.x * 0.03, "deeds/Skeletons_Death")
				(group["actors"][-1] as HomecomingActor).hold(&"handslot.l", "axe")
		&"abyss":
			_cut(fox, side, far, hit)
			_beast(group, red, "cave_abyss", 1.0, Vector2(side * 4.9, far + 0.5), home, from, hit, 0.8, 1.7)
			for index in range(4):
				var turn := index * 1.7 + 0.4
				var spot := at(side * 4.9, far + 0.5) + Vector3(cos(turn), 0.0, sin(turn)) * 2.3
				var arm := _prop(group, "environment/cave_quaternius/tentacle.glb", 0.0, 0.0, 0.13 + 0.03 * (index % 2), turn * 2.0, red)
				arm.position = spot
		&"wolves":
			_wave_cut(fox, side, far, hit)
			for index in range(4):
				var spot := Vector2(side * (3.6 + 0.9 * index), far + [0.4, 1.7, -0.7, 0.8][index])
				var wolf := _beast(group, red, "wolf", 1.0, spot, home, from, hit + 0.06 * index, 2.4, 0.6)
				wolf.leap(hit - 0.6 + 0.06 * index, hit + 0.15 + 0.06 * index, 1.1)
		&"golems":
			_finish(fox, side, far, hit + 0.2)
			for index in range(ENGINES.size()):
				var engine := ENGINES[index]
				var where := [Vector2(side * 3.9, far + 1.5), Vector2(side * 6.1, far - 1.1)][index] as Vector2
				var lands := hit + engine.z
				_beast(group, red, "fire_golem", 1.0 + 0.15 * index, where, home, from, lands, 1.0, 1.2)
				_ball_throw(at(engine.x, engine.y), at(where.x, where.y), lands - FLIGHT, lands)
		&"dragon":
			_cut(fox, side, far, hit)
			var dragon := _beast(group, red, "fire_dragon", 1.05, Vector2(side * 5.2, far + 0.6), home, from, hit, 0.9, 2.2)
			dragon.hover(0.5)
			for index in range(5):
				_blade(at(side * (4.0 + index * 0.55), far + 0.6 + 0.8 * sin(index * 2.1)), hit - 0.05 + index * 0.05, FOX_COLORS[index % FOX_COLORS.size()].lightened(0.15), hit + 2.2)
		&"demons":
			_dash(fox, side, far, hit)
			_then(_demon.bind(group, red, "offerling", 1.0, Vector2(side * 4.1, far + 0.5), home, from, hit))
			_then(_demon.bind(group, red, "pillar_stalker", 1.0, Vector2(side * 5.5, far - 0.5), home, from, hit + 0.08))
			_then(_demon.bind(group, red, "life_trader", 0.9, Vector2(side * 4.5, far + 2.9), home, from, hit + 0.16))
		&"brutes":
			_finish(fox, side, far, hit)
			_then(_demon.bind(group, red, "blade_breaker", 1.1, Vector2(side * 4.4, far + 0.7), home, from, hit))
			_then(_demon.bind(group, red, "ward_bearer", 0.9, Vector2(side * 6.0, far - 0.6), home, from, hit + 0.12))


# The fox's four ways of ending a fight.

func _spin(fox: HomecomingActor, side: float, far: float, hit: float) -> void:
	fox.go(hit - 0.4, hit, at(side * 3.6, far), false)
	fox.play(hit - 0.45, "Melee_2H_Attack_Spinning", 1.3)
	fox.play(hit + 0.6, "Idle_A")
	_slash(at(side * 3.6, far), hit - 0.15, 1.6, TAU)
	_slash(at(side * 3.6, far), hit + 0.1, 1.9, -TAU)


func _dash(fox: HomecomingActor, side: float, far: float, hit: float) -> void:
	var past := at(side * 4.6, far - 1.9)
	fox.go(hit - 0.15, hit + 0.15, past, false)
	fox.play(hit - 0.4, "Skill_TripleDash_Right", 1.5, false, 0.55)
	fox.play(hit + 0.9, "Idle_A")
	_streak(at(side * 2.0, far - 0.3), past, hit - 0.1)
	_slash(at(side * 4.4, far), hit, 2.0, -PI * 1.4)


func _finish(fox: HomecomingActor, side: float, far: float, hit: float) -> void:
	fox.go(hit - 0.5, hit - 0.1, at(side * 3.0, far), false)
	fox.play(hit - 0.6, "Melee_Combo_Finisher", 1.7, false, 0.4)
	fox.play(hit + 1.1, "Idle_A")
	_slash(at(side * 3.5, far), hit - 0.1, 1.7, PI)
	_slash(at(side * 3.5, far), hit + 0.2, 2.2, -PI * 1.4)


func _wave_cut(fox: HomecomingActor, side: float, far: float, hit: float) -> void:
	fox.play(hit - 0.4, "Skill_SwordWave_B", 1.2, false, 0.5)
	fox.play(hit + 1.0, "Idle_A")
	_wave(at(side * 2.0, far - 0.3), at(side * 5.4, far + 0.5), hit - 0.1)


func _cut(fox: HomecomingActor, side: float, far: float, hit: float) -> void:
	fox.play(hit - 0.6, "Skill_SkyBlade", 2.0, false, 1.0)
	fox.play(hit + 1.0, "Idle_A")
	_slash(at(side * 4.2, far + 0.3), hit, 3.2, PI * 1.6)
	_flash(at(side * 4.6, far + 0.4), hit + 0.1, 6.0)
	_shakes.append(hit)


## One of the baked monsters: it comes on, is struck and goes down.
func _beast(group: Dictionary, material: Material, id: String, size: float, where: Vector2, fox: Vector3, from: float, hit: float, pace: float, room := 0.7) -> Beast:
	var beast: Beast = Beast.baked(id, size, material)
	beast.walk(pace, fposmod(where.x * 0.37 + where.y * 0.61, 1.0))
	_come_on(group, beast, where, fox, from, hit, room)
	return beast


func _demon(group: Dictionary, material: Material, id: String, size: float, where: Vector2, fox: Vector3, from: float, hit: float) -> Beast:
	var demon: Beast = Beast.built(DEMONS + id + ".glb", size, material)
	demon.swing("ArmL", Vector3.RIGHT, -20.0, 26.0, 1.3)
	demon.swing("ArmR", Vector3.RIGHT, -20.0, 26.0, 1.3, 0.5)
	if id != "life_trader" and id != "pillar_stalker":
		demon.swing("LegL", Vector3.RIGHT, 0.0, 24.0, 1.3, 0.5)
		demon.swing("LegR", Vector3.RIGHT, 0.0, 24.0, 1.3)
	_come_on(group, demon, where, fox, from, hit, 0.9)
	return demon


func _come_on(group: Dictionary, beast: Beast, where: Vector2, fox: Vector3, from: float, hit: float, room: float) -> void:
	var place := at(where.x, where.y)
	var away := (place - fox).normalized()
	_add(group, beast, room)
	beast.stand(place + away * 1.8)
	beast.face(0.0, fox)
	beast.go(from, hit - 0.1, place)
	beast.go(hit, hit + 0.4, place + away * 0.9, false)
	beast.fall(hit + 0.05)
	_flash(place, hit, 2.0 + room)


## Three walk ahead of the fox out of the first land; the others are found where they went.
func _cast_souls() -> void:
	var ahead := _add_group(&"souls_ahead", SOULS_FROM, INF, at(0.0, 13.0))
	ahead["leaves"] = SOULS_TO - 0.4
	ahead["fade"] = 1.0
	var light := _soul_material(ahead)
	for index in range(3):
		var across: float = [-1.5, 1.6, 0.2][index]
		var soul := _person(ahead, SOULS[index], 0.8, light, at(across, 15.4 + index * 0.7))
		soul.play(0.0, "deeds/Walking_A", 1.3, true, index * 0.3)
		soul.go(SOULS_FROM, SOULS_TO + 0.8, at(across * 0.8, 22.4 + index * 0.7))
		soul.face(0.0, at(across, 200.0))
	# In the ice of the cave.
	for spot: Vector3 in [Vector3(-3.3, 19.4, 0), Vector3(3.4, 24.4, 1), Vector3(-3.6, 28.2, 3)]:
		var id := StringName("ice_%d" % int(spot.z))
		var held := _add_group(id, CAVE + (spot.y - 17.0) / RIPPLE_SPEED, FIRE + 1.2, at(spot.x, spot.y), false)
		var soul := _person(held, SOULS[int(spot.z)], 0.85, _soul_material(held), at(spot.x, spot.y))
		soul.give = 0.0
		soul.play(0.0, "deeds/Idle_A", 0.0, true, 0.3)
		soul.face(0.0, at(0.0, spot.y - 4.0))
		_pane(held, at(spot.x, spot.y), 0.62, 2.3, 0.3 + spot.z)


## The last crystal, with all who are still in it. They come out as it breaks, and stand in the line.
func _cast_crystal() -> void:
	var place := at(0.0, CRYSTAL_AT)
	var held := _add_group(&"crystal", CRYSTAL, INF, place)
	held["ends"] = BREAK
	_pane(held, place, 1.75, 4.6, 0.2)
	var freed := _add_group(&"souls", CRYSTAL, INF, place, false)
	var light := _soul_material(freed)
	for index in range(SOULS.size()):
		var spot: Vector2 = [Vector2(-0.55, -0.35), Vector2(0.55, -0.35), Vector2(-0.5, 0.5), Vector2(0.55, 0.5)][index]
		var soul := _person(freed, SOULS[index], 0.8, light, place + at(spot.x, spot.y))
		soul.give = 0.0
		soul.play(0.0, "deeds/Idle_A", 0.4, true, index * 0.4)
		soul.play(BREAK + 0.1, "deeds/Hit_A", 0.8, false)
		var line := SOULS_IN_LINE[index]
		soul.go(BREAK + 0.1, BREAK + 0.9, at(signf(spot.x) * (2.4 + 0.9 * (index >> 1)), CRYSTAL_AT - 1.4 + 0.8 * (index >> 1)), false)
		soul.play(BREAK + 1.0, "deeds/Idle_A")
		# Behind the six, until all of them make the line.
		soul.go(34.7, LINE - 1.0, at(signf(line.x) * (2.4 + 0.5 * (index >> 1)), 50.3 + 1.1 * (index >> 1)))
		soul.go(LINE - 1.0, LINE + 0.8, at(line.x, LINE_AT + line.y))
		soul.play(34.7, "deeds/Walking_A", 1.5, true, index * 0.2)
		soul.play(LINE + 0.8, "deeds/Idle_A")
		soul.play(RAIN + 1.1, "deeds/Cheering", 0.9)
		soul.play(WALK_HOME, "deeds/Walking_A", 1.4, true, index * 0.2)
		var home := HOME_FREED[index]
		soul.go(WALK_HOME, FALLEN_IN, at(home.x, _along(WAY, FALLEN_IN) + home.y))
		soul.go(FALLEN_IN, ROAD_END, at(home.x, _along(WAY, ROAD_END) + home.y))
		soul.face(0.0, at(0.0, CRYSTAL_AT - 5.0))
		soul.face(34.7, at(line.x, 200.0))
	_flash(place, BREAK, 9.0, SOUL_ICE)
	_flash(place, BREAK + 0.15, 6.0, SOUL_ICE)
	_rings.append([BREAK, place])
	_shakes.append(BREAK)
	var prism := PrismMesh.new()
	prism.size = Vector3(0.22, 0.6, 0.16)
	var luck := RandomNumberGenerator.new()
	luck.seed = 47
	for index in range(46):
		var turn := luck.randf() * TAU
		var node := _light(prism)
		(node.material_override as StandardMaterial3D).vertex_color_use_as_albedo = false
		node.visible = false
		var out := Vector3(cos(turn), 0.0, sin(turn))
		_shards.append({"node": node, "from": place + out * luck.randf_range(0.6, 1.5) + Vector3.UP * luck.randf_range(0.3, 4.2),
				"way": out * luck.randf_range(1.6, 5.4) + Vector3.UP * luck.randf_range(0.8, 4.4), "spin": luck.randf_range(3.0, 9.0), "size": luck.randf_range(0.5, 1.6)})


## A block of ice one can see through: its outside, lit at the edges.
func _pane(group: Dictionary, place: Vector3, wide: float, high: float, turn: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 1
	mesh.bottom_radius = wide * 0.8
	mesh.top_radius = wide
	mesh.height = high * 0.62
	var tip := CylinderMesh.new()
	tip.radial_segments = 6
	tip.rings = 1
	tip.bottom_radius = wide
	tip.top_radius = 0.0
	tip.height = high * 0.38
	for part: Array in [[mesh, high * 0.31], [tip, high * 0.81]]:
		var node := _still(part[0])
		var glass := _light_material()
		glass.vertex_color_use_as_albedo = false
		glass.albedo_color = Color(SOUL_ICE, 0.13)
		node.material_override = glass
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = place + Vector3.UP * float(part[1])
		node.rotation.y = turn
		group["root"].add_child(node)


## The lord of the dark point.
func _cast_lord() -> void:
	var place := at(0.0, LORD_AT)
	var throne := _add_group(&"demon_lord", LORD, RAIN + 1.7, at(0.0, LORD_AT - 6.0))
	throne["beaten_at"] = RAIN + 0.7
	var lord: Beast = Beast.built(DEMONS + "bosses/demon_lord.glb", 1.18, _material(throne, ENEMY_RED))
	lord.swing("WingL", Vector3.BACK, 0.0, 7.0, 0.35)
	lord.swing("WingR", Vector3.BACK, 0.0, -7.0, 0.35)
	lord.swing("ArmR", Vector3.RIGHT, -18.0, 7.0, 0.3)
	lord.swing("Head", Vector3.RIGHT, 8.0, 3.0, 0.3)
	_add(throne, lord, 3.0)
	lord.stand(place).face(0.0, at(0.0, 40.0))
	lord.sink(RAIN + 0.5, 1.5, 3.4)


## His dragons on both sides of him, and his demons at his feet.
func _cast_host() -> void:
	var group := _add_group(&"host", LORD, RED_ENDS, at(0.0, LORD_AT - 6.0), false)
	group["beaten_at"] = RAIN + 0.9
	var red := _material(group, ENEMY_RED)
	for side: float in [-1.0, 1.0]:
		_then(_host_dragon.bind(group, red, side))
	for index in range(12):
		_then(_host_demon.bind(group, red, index))


func _host_dragon(group: Dictionary, red: Material, side: float) -> void:
	var dragon: Beast = Beast.built(DEMONS + "bosses/" + ("black_dragon" if side > 0.0 else "shadow_dragon") + ".glb", 0.72, red)
	dragon.swing("WingL", Vector3.BACK, 4.0, 26.0, 0.8, 0.1 * side)
	dragon.swing("WingR", Vector3.BACK, -4.0, -26.0, 0.8, 0.1 * side)
	dragon.hover(5.0)
	_add(group, dragon, 3.0)
	dragon.stand(at(side * 10.5, LORD_AT - 1.0)).face(0.0, at(side * 3.0, 50.0))
	dragon.fall(RAIN + 0.35 + 0.1 * side)


func _host_demon(group: Dictionary, red: Material, index: int) -> void:
	var kinds := ["ward_bearer", "blade_breaker", "offerling", "pile_giant", "meteor_caller", "life_trader"]
	var across := (index - 5.5) * 1.75
	var far := LORD_AT - 6.5 + 1.8 * absf(sin(index * 2.1))
	var demon: Beast = Beast.built(DEMONS + kinds[index % kinds.size()] + ".glb", 0.85, red)
	demon.swing("ArmL", Vector3.RIGHT, -25.0, 14.0, 0.7, index * 0.23)
	demon.swing("ArmR", Vector3.RIGHT, -25.0, 14.0, 0.7, index * 0.23 + 0.5)
	_add(group, demon, 0.8)
	demon.stand(at(across, far)).face(0.0, at(across * 0.6, 50.0))
	demon.fall(RAIN + 0.12 + 0.05 * (index % 5))


## Everyone's swords come down: the fox's, those of the six and those of the freed.
func _cast_rain() -> void:
	var hues: Array[Color] = [FOX_COLORS[1].lightened(0.2), FRIEND_CREAM, SOUL_ICE.lightened(0.2)]
	for index in range(46):
		var spread := fposmod(index * 0.618, 1.0) * 2.0 - 1.0
		var spot := at(spread * 11.0, LORD_AT - 8.5 + 10.0 * fposmod(index * 0.377, 1.0))
		_blade(spot, RAIN - 0.1 + index * 0.026, hues[index % 3], RED_ENDS, 1.1 + 1.1 * fposmod(index * 0.731, 1.0))
	for spot: Vector3 in [Vector3(0.0, 0.0, 14.0), Vector3(-9.0, 0.3, 9.0), Vector3(9.0, 0.45, 9.0), Vector3(0.0, 0.7, 18.0)]:
		_flash(at(spot.x, LORD_AT - 3.0), RAIN + spot.y, spot.z)
	_rings.append([RAIN, at(0.0, LORD_AT - 6.0)])
	_shakes.append_array([RAIN, RAIN + 0.45, RAIN + 0.9])


## The eye over all of them, far behind.
func _cast_eye() -> void:
	_eye = _still(QuadMesh.new())
	(_eye.mesh as QuadMesh).size = Vector2.ONE
	_eye.scale = Vector3(36.0, 18.0, 1.0)
	_eye.position = at(0.0, EYE_AT) + Vector3.UP * EYE_HIGH
	_eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := ShaderMaterial.new()
	look.shader = EYE
	_eye.material_override = look
	add_child(_eye)


# Things of the road.

func _halo(place: Vector3, wide: float, color: Color) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, wide * 0.8)
	var node := _sheet(quad, GLOW)
	(node.material_override as ShaderMaterial).set_shader_parameter(&"color", color)
	node.position = place
	node.visible = false
	return node


## A burning stone from an engine to where it lands.
func _ball_throw(start: Vector3, end: Vector3, from: float, lands: float) -> void:
	var stone := SphereMesh.new()
	stone.radius = 0.24
	stone.height = 0.48
	stone.radial_segments = 8
	stone.rings = 4
	var node := _light(stone)
	(node.material_override as StandardMaterial3D).vertex_color_use_as_albedo = false
	(node.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.72, 0.36)
	node.visible = false
	_balls.append({"node": node, "halo": _halo(start, 2.4, FLAME_ORANGE), "start": start + Vector3.UP * 1.6, "end": end + Vector3.UP * 0.6, "from": from, "lands": lands})
	_flash(end, lands, 5.0, FLAME_ORANGE)
	_shakes.append(lands)


## A sword out of the air, point down, in the ground until gone.
func _blade(place: Vector3, lands: float, color: Color, gone: float, size := 0.9) -> void:
	var mesh: Mesh = load(IntroFilmFigure.PEOPLE + "blade.res")
	var node := _sheet(mesh, SHADOW)
	node.visible = false
	(node.material_override as ShaderMaterial).set_shader_parameter(&"tint", color)
	node.scale = Vector3.ONE * size
	node.rotation = Vector3(PI + sin(lands * 91.0) * 0.18, lands * 37.0, sin(lands * 53.0) * 0.18)
	_blades.append({"node": node, "lands": lands, "gone": gone, "rest": place + Vector3.UP * (mesh.get_aabb().end.y * size - 0.25)})
	_flash(place, lands, 1.4 * size)


# Each moment.

func _show_hero() -> void:
	_hero.show_at(time)
	if time < TURN_TO:
		_hero.rotation.y = lerp_angle(opening_yaw, YAW + PI, smoothstep(TURN_FROM, TURN_TO, time))
	var there := smoothstep(STAGE_FROM, STAGE_FROM + 0.8, time)
	_spirit.set_shader_parameter(&"presence", there)
	_spirit.set_shader_parameter(&"film_time", time)
	_flame.position = _hero.position + Vector3.UP * 0.75
	var flame := _flame.material_override as ShaderMaterial
	flame.set_shader_parameter(&"strength", 0.3 * there)
	flame.set_shader_parameter(&"film_time", time)


func _show_ground() -> void:
	super()
	var now := _come(time)
	var from: float = [0.0, GATE, CAVE, FIRE, DARK, QUIET][now]
	var material := _ground.material_override as ShaderMaterial
	material.set_shader_parameter(&"land_before", maxi(now - 1, 0))
	material.set_shader_parameter(&"land_now", now % 5)
	# Each spreads from where the fox comes in, the dark from where the demon lord fell.
	material.set_shader_parameter(&"land_origin", at(0.0, [0.0, 0.0, 16.0, 33.0, 52.0, LORD_AT - 6.0][now]))
	material.set_shader_parameter(&"land_reach", (time - from) * RIPPLE_SPEED if now > 0 else 0.0)
	material.set_shader_parameter(&"film_time", time)
	material.set_shader_parameter(&"soul_glow", 0.9)


func _show_sky() -> void:
	var now := _come(time)
	var from: float = [0.0, GATE, CAVE, FIRE, DARK, QUIET][now]
	_environment.background_color = SKY[maxi(now - 1, 0)].lerp(SKY[now % 5], smoothstep(from, from + 1.6, time))


func _show_group(group: Dictionary) -> void:
	super(group)
	# What bursts is gone at once.
	if group.has("ends") and time >= float(group["ends"]):
		(group["root"] as Node3D).visible = false


func _show_flames() -> void:
	for flame in _flames:
		var node: MeshInstance3D = flame["node"]
		var lit := smoothstep(flame["from"], float(flame["from"]) + 0.6, time) * (1.0 - smoothstep(flame["to"], float(flame["to"]) + 0.5, time))
		node.visible = lit > 0.0
		if node.visible:
			var flicker := 1.0 + 0.16 * sin(time * 11.0 + float(flame["seed"]) * 5.0) * sin(time * 6.3 + float(flame["seed"]))
			(node.material_override as ShaderMaterial).set_shader_parameter(&"strength", float(flame["strength"]) * lit * flicker)
			(node.material_override as ShaderMaterial).set_shader_parameter(&"film_time", time)


## The engines, their burning stones, and the swords out of the air.
func _show_shots() -> void:
	for arm in _arms:
		var since := time - float(arm["throws"])
		(arm["node"] as Node3D).rotation.z = -1.35 * smoothstep(-0.08, 0.12, since) * (1.0 - smoothstep(0.8, 2.0, since))
	for ball in _balls:
		var share := (time - float(ball["from"])) / (float(ball["lands"]) - float(ball["from"]))
		var node: MeshInstance3D = ball["node"]
		var halo: MeshInstance3D = ball["halo"]
		node.visible = share > 0.0 and share < 1.0
		halo.visible = node.visible
		if node.visible:
			node.position = (ball["start"] as Vector3).lerp(ball["end"], share) + Vector3.UP * sin(share * PI) * 2.6
			halo.position = node.position
			(halo.material_override as ShaderMaterial).set_shader_parameter(&"strength", 2.4)
	for blade in _blades:
		var share := (time - float(blade["lands"]) + 0.3) / 0.3
		var gone: float = blade["gone"]
		var node: MeshInstance3D = blade["node"]
		node.visible = share > 0.0 and time < gone + CRUMBLE
		if node.visible:
			node.position = (blade["rest"] as Vector3) + Vector3.UP * 9.0 * pow(1.0 - minf(share, 1.0), 2.0)
			var metal := node.material_override as ShaderMaterial
			metal.set_shader_parameter(&"presence", 1.0 - smoothstep(gone, gone + CRUMBLE, time))
			metal.set_shader_parameter(&"film_time", time)


## The pieces of the last crystal, out and down.
func _show_shards() -> void:
	var age := time - BREAK
	for shard in _shards:
		var node: MeshInstance3D = shard["node"]
		node.visible = age > 0.0 and age < 1.9
		if not node.visible:
			continue
		var place := (shard["from"] as Vector3) + (shard["way"] as Vector3) * age * (1.35 - 0.3 * age) + Vector3.DOWN * 3.4 * age * age
		place.y = maxf(place.y, 0.06)
		node.position = place
		node.rotation = Vector3(age * float(shard["spin"]), age * 2.0, age * float(shard["spin"]) * 0.7)
		node.scale = Vector3.ONE * float(shard["size"])
		(node.material_override as StandardMaterial3D).albedo_color = Color(SOUL_ICE, (1.0 - smoothstep(1.0, 1.9, age)) * (0.3 if calm else 0.55))


func _show_eye() -> void:
	var open := eye_open()
	_eye.visible = open > 0.0
	if not _eye.visible:
		return
	var look := _eye.material_override as ShaderMaterial
	# In pain under the swords it is wide open, and then it shuts.
	look.set_shader_parameter(&"open", open * (1.0 + 0.25 * smoothstep(RAIN, RAIN + 0.3, time)))
	look.set_shader_parameter(&"pupil", 1.0 - 0.45 * smoothstep(RAIN, RAIN + 0.3, time))
	look.set_shader_parameter(&"look", Vector2(0.0, -0.10))
	look.set_shader_parameter(&"light", 0.9 if calm else 1.0)


func _place_camera() -> void:
	var view: Array[float] = [0.0, _along(WAY, time), OPENING_HEIGHT, OPENING_DISTANCE, YAW, opening_pitch]
	_follow_shots(VIEWS, view, WAY)
