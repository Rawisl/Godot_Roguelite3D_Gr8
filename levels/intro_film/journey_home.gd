extends "res://levels/intro_film/journey_stage.gd"
## The end of the journey: Homecoming's way home in the dark, without its fights. The six come home with
## the fox, and the freed soldiers part from it there. Its seconds are Homecoming's own, from HOME_FROM on.

const Road := preload("res://levels/intro_film/journey_road.gd")

## The first moment of it that is shown: the fox walks on from the road.
const HOME_FROM := 23.4
## When the freed go up into the light.
const FREED_GO := 38.6
## The picture is closed round the number (WinningOutro.CLOSE_FROM): the crowd goes where nobody sees it.
const CROWD_GOES := 44.1
## Where each of the six and of the freed stands at home: [across, up the road].
const FRIENDS_AT: Array[Vector2] = [Vector2(-5.2, 32.6), Vector2(4.9, 32.1), Vector2(-5.9, 34.2), Vector2(5.9, 33.7), Vector2(-2.7, 31.2), Vector2(2.9, 31.0)]
const FREED: Array[String] = ["knight", "rogue", "barbarian", "ranger"]
const FREED_AT: Array[Vector2] = [Vector2(-6.4, 30.6), Vector2(6.4, 30.4), Vector2(-7.5, 31.9), Vector2(7.5, 31.7)]
## Camera shots, as Homecoming.SHOTS.
const VIEWS: Array[Array] = [
	[HOME_FROM, 0.0, 0.0, 2.2, 0.8, 24.0, YAW, 0.56, true],
	[VILLAGE - 0.2, 1.2, 1.8, 3.2, 0.7, 22.0, YAW, 0.64, true],
	[CHILDREN - 0.2, 1.2, -1.8, 2.8, 0.7, 22.0, YAW, 0.64, true],
	[PARENTS - 0.2, 1.2, 0.0, 33.0, 0.9, 17.0, YAW, 0.62, false],
	[GATHER - 0.2, 2.2, 0.0, 32.8, 0.8, 25.0, YAW - 0.14, 0.64, false],
	[GATHER + 2.4, 4.0, 0.0, 32.4, 0.8, 22.5, YAW + 0.10, 0.52, false],
	[OPEN - 0.3, 0.0, -0.8, HOME - 0.5, 0.9, 19.0, YAW + 0.12, 0.47, false],
	[OPEN, 6.0, -0.9, HOME - 0.6, 0.9, 15.0, YAW + 0.02, 0.43, false],
]


func _parts() -> Array[Callable]:
	return [_set_the_dark, _cast_hero, _cast_friends, _cast_freed, _cast_family, _cast_village, _cast_children, _cast_parents,
			_cast_figure, _set_partings, _sort_rings, _keep_apart, _set_motes]


func _set_partings() -> void:
	for group_name: StringName in [&"village", &"guard", &"family", &"children", &"parents", &"friends"]:
		_groups[group_name]["leaves"] = CROWD_GOES
		_groups[group_name]["fade"] = 0.6
		# Nobody sees them go: no motes.
		_groups[group_name]["light"] = true
	_groups[&"freed"]["leaves"] = FREED_GO
	_groups[&"figure"]["leaves"] = PARTING
	_groups[&"hero"]["leaves"] = PARTING + 0.3


func _cast_friends() -> void:
	var group := _add_group(&"friends", STAGE_FROM, INF, at(0.0, HOME), false)
	var cream := _material(group, FRIEND_CREAM)
	for index in range(FRIENDS.size()):
		var place := Road.HOME_BEHIND[index]
		var late := 0.15 * index
		var friend := _friend(group, index, cream, at(place.x, 21.0 + place.y))
		friend.play(0.0, "deeds/Walking_A", 1.4, true, late)
		friend.go(HOME_FROM, VILLAGE, at(place.x, 24.4 + place.y))
		friend.go(VILLAGE, PARENTS + late, at(place.x, 29.0 + place.y))
		friend.face(0.0, at(place.x, 100.0))
		_follow(friend, PARENTS + late, GATHER + 0.4 + late, FRIENDS_AT[index], ["deeds/Cheering", "deeds/Waving", "deeds/Cheering", "deeds/Waving", "deeds/Jump_Full_Short", "deeds/Cheering"][index], 0.15 * index)


## They walk along to where the others are, wave, and go up as light.
func _cast_freed() -> void:
	var group := _add_group(&"freed", STAGE_FROM, INF, at(0.0, HOME), false)
	var light := _soul_material(group)
	for index in range(FREED.size()):
		var spot := FREED_AT[index]
		var late := 0.2 * index
		var place := Road.HOME_FREED[index]
		var soul := _person(group, FREED[index], 0.8, light, at(place.x, 21.0 + place.y))
		soul.play(0.0, "deeds/Walking_A", 1.4, true, late)
		soul.go(HOME_FROM, VILLAGE, at(place.x, 24.4 + place.y))
		soul.go(VILLAGE, GATHER + late, at(spot.x, spot.y))
		soul.play(GATHER + late, "deeds/Waving", 0.8, true, late)
		soul.face(0.0, at(spot.x, 100.0))
		soul.face(GATHER + late, at(0.0, HOME))


func _place_camera() -> void:
	var view: Array[float] = [0.0, 24.0, 0.8, 24.0, YAW, 0.56]
	_follow_shots(VIEWS, view, ROAD)
