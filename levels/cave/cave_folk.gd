class_name CaveFolk
extends Townsfolk
## The people of the camp in the Ice Abyss: cut off when the tunnel fell, so what is left of them is
## mostly soldiers. Two at the gate, two on patrol or at practice, two off duty (one of them now and
## then the sergeant), one civilian who came down with them or was dug out, and the shopkeeper. No
## children, and fewer people than in the fortress quarter. Everything else is Townsfolk's.

const CAVE_SPOTS: Dictionary = {
	&"forge_yard": [Vector2(-40.8, -3.4), Vector2(-45.5, -6.1), &"Idle_A"],
	&"fire_west": [Vector2(-35.0, 7.4), Vector2(-33.0, 7.5), &"Sit_Floor_Idle"],
	&"fire_north": [Vector2(-33.4, 5.6), Vector2(-33.0, 7.5), &"Sit_Floor_Idle"],
	&"fire_south": [Vector2(-33.0, 9.5), Vector2(-33.0, 7.5), &"Idle_A"],
	&"table": [Vector2(-30.5, 3.4), Vector2(-30.5, 5.0), &"Interact"],
	&"bedrolls": [Vector2(-38.8, 10.6), Vector2(-38.8, 12.4), &"Sit_Floor_Idle"],
	&"tents": [Vector2(-40.8, 14.6), Vector2(-43.0, 13.5), &"Idle_B"],
	&"tent_row": [Vector2(-33.4, 14.6), Vector2(-36.5, 16.0), &"Working_A"],
	&"lumber": [Vector2(-27.6, 14.6), Vector2(-25.3, 15.0), &"Working_B"],
	&"pallet": [Vector2(-27.8, 9.6), Vector2(-26.0, 9.5), &"Working_A"],
	&"crates": [Vector2(-29.8, -13.0), Vector2(-28.0, -14.0), &"Working_B"],
	&"barrels": [Vector2(-28.0, -16.6), Vector2(-26.0, -16.4), &"Interact"],
	&"barrow": [Vector2(-28.6, -8.4), Vector2(-27.0, -8.0), &"Working_A"],
	&"lift": [Vector2(-44.6, 4.5), Vector2(-48.0, 4.5), &"Idle_B"],
	&"trunk": [Vector2(-45.4, 9.4), Vector2(-47.0, 10.0), &"Interact"],
	&"candles": [Vector2(-35.4, 2.8), Vector2(-35.4, -0.15), &"Idle_B"],
	&"wall_north": [Vector2(-25.6, -9.2), Vector2(-20.0, -9.2), &"Idle_A"],
	&"wall_south": [Vector2(-25.6, 9.2), Vector2(-20.0, 9.2), &"Idle_A"],
	&"abyss_north": [Vector2(-36.0, -17.6), Vector2(-36.0, -24.0), &"Idle_B"],
	&"abyss_west": [Vector2(-46.0, -15.2), Vector2(-54.0, -18.0), &"Idle_A"],
	&"crossroads": [Vector2(-39.6, -2.4), Vector2(-35.4, -0.15), &"Waving"],
	&"rest": [Vector2(-38.4, 4.6), Vector2(-33.0, 7.5), &"Push_Ups"],
}

const CAVE_GATE_POSTS: Array = [[Vector2(-25.0, -2.6), Vector2(-25.0, 2.8)], [Vector2(-25.0, 2.8), Vector2(-25.0, -2.6)]]
const CAVE_SPAR_POSTS: Array = [Vector2(-34.6, -7.6), Vector2(-33.0, -7.0)]
const CAVE_BOW_POSTS: Array = [Vector2(-31.6, -7.8), Vector2(-33.0, -6.6)]
## The bows are drawn at the wall's north platforms.
const CAVE_BOW_TARGET := Vector2(-20.0, -6.0)
const CAVE_ROUNDS: Array = [
	[Vector2(-27.0, -4.4), Vector2(-33.0, -5.0), Vector2(-41.0, -2.6), Vector2(-41.6, 3.0), Vector2(-37.0, 5.0),
			Vector2(-27.6, 1.6)],
	[Vector2(-27.6, -11.0), Vector2(-34.0, -14.6), Vector2(-42.0, -13.4), Vector2(-42.4, -2.6), Vector2(-34.0, -4.4)],
	[Vector2(-27.4, 5.6), Vector2(-27.6, 11.4), Vector2(-35.0, 11.6), Vector2(-40.4, 8.0), Vector2(-38.0, 2.6),
			Vector2(-29.0, 1.0)],
]

## The civilians; one of them is out on a run.
const CAVE_REGULARS: Array[Dictionary] = [
	{"id": &"cuoc", "book": &"cave_cuoc", "name": "Chú Cuốc", "voice": "chú", "scale": 0.76, "speed": 1.0, "clip": &"Walking_C",
		"look": {"head": "barbarian", "body": "ranger", "legs": "barbarian", "hair": "knight"},
		"spots": [&"abyss_north", &"crates", &"barrow", &"lumber", &"fire_south", &"lift"]},
	{"id": &"cuc", "book": &"cave_cuc", "name": "Cô Cúc", "voice": "tôi", "scale": 0.73, "speed": 1.25, "clip": &"Walking_A",
		"look": {"head": "rogue", "body": "mage", "cape": "mage", "dye": "teal"},
		"spots": [&"bedrolls", &"fire_west", &"table", &"candles", &"trunk", &"tents"]},
]
## The sergeant, out about half the time in the place of one off duty.
const SERGEANT: Dictionary = {"id": &"han", "book": &"cave_han", "name": "Đội Hãn", "group": &"soldier", "voice": "tao", "scale": 0.78,
		"speed": 1.1, "clip": &"Walking_B", "look": {"head": "knight", "body": "knight", "legs": "knight",
		"hair": "barbarian", "cape": "knight", "gear": [["shield_badge", "back"]]},
		"spots": [&"wall_north", &"wall_south", &"table", &"crossroads", &"rest", &"crates"]}
const SERGEANT_CHANCE := 0.5
const OFF_DUTY := 2
const CAVE_GARRISON: Dictionary = {&"patrol": 0.65, &"drill": 0.35}
const CAVE_TEMPERS: Dictionary = {
	&"tre": ["Lính mới", "em"],
	&"gia": ["Lão binh", "tôi"],
	&"lo": ["Lính", "em"],
}
const CAVE_SOLDIER_SPOTS: Array[StringName] = [&"fire_west", &"fire_north", &"fire_south", &"table",
		&"bedrolls", &"forge_yard", &"candles", &"lift", &"wall_north", &"wall_south", &"abyss_north",
		&"abyss_west", &"crossroads", &"rest", &"tent_row", &"pallet"]
const CAVE_HAILS: Dictionary = {
	&"post": ["Cổng trại yên, thưa chỉ huy!", "Chào chỉ huy!", "Cọc còn đứng, người còn đứng.",
			"Lạnh mà chưa đông, thưa chỉ huy.", "Ngoài kia mới có tiếng bò.", "Chỉ huy đi cẩn thận, sàn trơn."],
	&"drill": ["Đang luyện cho ấm người!", "Chỉ huy coi đường này!", "Thêm hiệp nữa cho đỡ cóng!",
			"Đứng yên là đóng băng đó!", "Chưa mỏi đâu ạ!"],
	&"patrol": ["Đội tuần chào chỉ huy!", "Mé vực không thấy kén mới.", "Một vòng nữa rồi về hơ tay.",
			"Phía này sạch, thưa chỉ huy.", "Tụi này nghe đất kỹ lắm."],
}


func _init() -> void:
	# The wall's platforms and the deck over the gate take more room than the arena's gatehouse.
	east_limit = -24.2
	places = CAVE_SPOTS
	gate_posts = CAVE_GATE_POSTS
	spar_posts = CAVE_SPAR_POSTS
	bow_posts = CAVE_BOW_POSTS
	bow_target = CAVE_BOW_TARGET
	rounds = CAVE_ROUNDS
	regulars = CAVE_REGULARS
	regulars_about = 1
	kids = []
	workers = 0
	garrison_odds = CAVE_GARRISON
	tempers = CAVE_TEMPERS
	soldier_spots = CAVE_SOLDIER_SPOTS
	soldier_book = &"cave_soldier"
	keeper_book = &"cave_keeper"
	chatter_book = "cave_chatter"
	hails = CAVE_HAILS
	keeper_at = preload("res://levels/cave/cave_camp.gd").KEEPER_AT
	keeper_yaw = 0.3


func _cast_garrison() -> void:
	super()
	var sergeant := _rng.randf() < SERGEANT_CHANCE
	if sergeant:
		var data := SERGEANT.duplicate(true)
		# He wears this run's company colour.
		data.look.dye = company
		_settle_named(data)
	for i in OFF_DUTY - int(sergeant):
		_cast_off_duty("linh%d" % (i + 1))
