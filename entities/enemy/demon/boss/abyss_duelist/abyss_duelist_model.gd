class_name AbyssDuelistModel
extends DemonBossModel
## The Abyss Duelist. On top of the shared poses it has its own, a second sword it draws from its back in the second
## stage, a back that is bare while its three swords stand in the ground, a red rim while it guards and a whirl. An echo wears the same model without a boss and is told
## its pose.

const AURA := preload("res://art/materials/abyss_aura_armour.tres")
const AURA_LOOK := preload("res://art/vfx/demon/looks/abyss.tres")
## Seconds the power takes to spread over the armour, and to go.
const AURA_TIME := 0.18
const OWN_POSES: Dictionary[StringName, Dictionary] = {
	&"guard": {"ArmR": [Vector3(-78, -46, 0), Vector3(-78, -46, 0)], "ForeR": [Vector3(-38, 0, 0), Vector3(-38, 0, 0)],
			"Weapon": [Vector3(-4, 0, 18), Vector3(-4, 0, 18)], "ArmL": [Vector3(-62, 38, 0), Vector3(-62, 38, 0)],
			"ForeL": [Vector3(-70, 0, 0), Vector3(-70, 0, 0)], "Body": [Vector3(12, 16, 0), Vector3(12, 16, 0)],
			"Head": [Vector3(-8, -12, 0), Vector3(-8, -12, 0)], "LegL": [Vector3(-24, 0, 0), Vector3(-24, 0, 0)],
			"LegR": [Vector3(26, 0, 0), Vector3(26, 0, 0)]},
	# A cut coils the body one way and throws it the other. As the arm swings the blade lies out along it, so that it is
	# the steel that cuts; the head stays on whoever is cut at.
	&"sweep": {"ArmR": [Vector3(-62, 104, 0), Vector3(-74, -98, 0)], "ForeR": [Vector3(-70, 0, 0), Vector3(28, 0, 0)],
			"Weapon": [Vector3(36, 0, 0), Vector3(38, 0, 0)], "ArmL": [Vector3(-34, 0, -24), Vector3(42, 0, -46)],
			"ForeL": [Vector3(-55, 0, 0), Vector3(-20, 0, 0)], "Body": [Vector3(10, 58, -6), Vector3(22, -60, 8)],
			"Head": [Vector3(-6, -40, 0), Vector3(-12, 40, 0)], "LegL": [Vector3(-10, 0, 0), Vector3(-42, 0, 0)],
			"LegR": [Vector3(30, 0, 0), Vector3(40, 0, 0)]},
	&"back_cut": {"ArmR": [Vector3(-66, -98, 0), Vector3(-74, 88, 0)], "ForeR": [Vector3(-60, 0, 0), Vector3(28, 0, 0)],
			"Weapon": [Vector3(40, 0, 0), Vector3(38, 0, 0)], "ArmL": [Vector3(-30, 0, -16), Vector3(46, 0, -44)],
			"ForeL": [Vector3(-50, 0, 0), Vector3(-15, 0, 0)], "Body": [Vector3(14, -58, 8), Vector3(20, 56, -8)],
			"Head": [Vector3(-8, 40, 0), Vector3(-10, -38, 0)], "LegL": [Vector3(26, 0, 0), Vector3(38, 0, 0)],
			"LegR": [Vector3(-14, 0, 0), Vector3(-40, 0, 0)]},
	# From beside the knee up over the other shoulder.
	&"rise_cut": {"ArmR": [Vector3(18, -52, 0), Vector3(-138, 62, 0)], "ForeR": [Vector3(-20, 0, 0), Vector3(20, 0, 0)],
			"Weapon": [Vector3(54, 0, 0), Vector3(32, 0, 0)], "ArmL": [Vector3(24, 0, -20), Vector3(30, 0, -58)],
			"ForeL": [Vector3(-40, 0, 0), Vector3(-30, 0, 0)], "Body": [Vector3(34, -48, 10), Vector3(-10, 46, -8)],
			"Head": [Vector3(-26, 32, 0), Vector3(4, -30, 0)], "LegL": [Vector3(-34, 0, 0), Vector3(18, 0, 0)],
			"LegR": [Vector3(32, 0, 0), Vector3(-22, 0, 0)]},
	&"left_cut": {"ArmL": [Vector3(-62, -104, 0), Vector3(-74, 98, 0)], "ForeL": [Vector3(-70, 0, 0), Vector3(28, 0, 0)],
			"ArmR": [Vector3(-34, 0, 24), Vector3(42, 0, 46)], "ForeR": [Vector3(-45, 0, 0), Vector3(-20, 0, 0)],
			"SecondSword": [Vector3(36, 0, 0), Vector3(38, 0, 0)], "Body": [Vector3(10, -58, 6), Vector3(22, 60, -8)],
			"Head": [Vector3(-6, 40, 0), Vector3(-12, -40, 0)], "LegL": [Vector3(30, 0, 0), Vector3(40, 0, 0)],
			"LegR": [Vector3(-10, 0, 0), Vector3(-42, 0, 0)]},
	# The two that end the flurry come down across each other, one from each shoulder.
	&"cross_right": {"ArmR": [Vector3(-150, 58, 0), Vector3(-34, -62, 0)],
			"ForeR": [Vector3(-80, 0, 0), Vector3(26, 0, 0)], "Weapon": [Vector3(50, 0, 0), Vector3(34, 0, 0)],
			"ArmL": [Vector3(-20, 0, -30), Vector3(38, 0, -30)], "ForeL": [Vector3(-50, 0, 0), Vector3(-20, 0, 0)],
			"Body": [Vector3(-12, 46, -10), Vector3(34, -44, 10)], "Head": [Vector3(8, -32, 0), Vector3(-22, 30, 0)],
			"LegL": [Vector3(-14, 0, 0), Vector3(-46, 0, 0)], "LegR": [Vector3(20, 0, 0), Vector3(40, 0, 0)]},
	&"cross_left": {"ArmL": [Vector3(-152, -58, 0), Vector3(-34, 62, 0)],
			"ForeL": [Vector3(-80, 0, 0), Vector3(26, 0, 0)], "ArmR": [Vector3(-34, -62, 0), Vector3(44, 0, 44)],
			"ForeR": [Vector3(-45, 0, 0), Vector3(-15, 0, 0)], "SecondSword": [Vector3(50, 0, 0), Vector3(34, 0, 0)],
			"Body": [Vector3(-14, -48, 10), Vector3(40, 48, -10)], "Head": [Vector3(8, 34, 0), Vector3(-26, -32, 0)],
			"LegL": [Vector3(22, 0, 0), Vector3(44, 0, 0)], "LegR": [Vector3(-16, 0, 0), Vector3(-50, 0, 0)]},
	&"strike": {"ArmR": [Vector3(-184, 0, 10), Vector3(-32, 0, 0)], "ForeR": [Vector3(-75, 0, 0), Vector3(24, 0, 0)],
			"Weapon": [Vector3(35, 0, 0), Vector3(22, 0, 0)], "ArmL": [Vector3(-160, 0, -10), Vector3(-26, 0, 14)],
			"ForeL": [Vector3(-60, 0, 0), Vector3(-10, 0, 0)], "Body": [Vector3(-26, 0, 0), Vector3(48, 0, 0)],
			"Head": [Vector3(22, 0, 0), Vector3(-34, 0, 0)], "LegL": [Vector3(-30, 0, 0), Vector3(-50, 0, 0)],
			"LegR": [Vector3(26, 0, 0), Vector3(44, 0, 0)]},
	&"crouch": {"Body": [Vector3(52, 0, 0), Vector3(30, 0, 0)], "ArmR": [Vector3(66, 0, 14), Vector3(-96, 0, 0)],
			"ForeR": [Vector3(-30, 0, 0), Vector3(28, 0, 0)], "Weapon": [Vector3(38, 0, 0), Vector3(38, 0, 0)],
			"ArmL": [Vector3(-24, 0, -34), Vector3(56, 0, -30)], "ForeL": [Vector3(-60, 0, 0), Vector3(-30, 0, 0)],
			"Head": [Vector3(-40, 0, 0), Vector3(-24, 0, 0)], "LegL": [Vector3(-52, 0, 0), Vector3(-58, 0, 0)],
			"LegR": [Vector3(44, 0, 0), Vector3(52, 0, 0)]},
	&"leap": {"ArmR": [Vector3(-186, 0, 6), Vector3(-28, 0, 0)], "ForeR": [Vector3(-70, 0, 0), Vector3(24, 0, 0)],
			"ArmL": [Vector3(-178, 0, -6), Vector3(-28, 0, 0)], "ForeL": [Vector3(-70, 0, 0), Vector3(20, 0, 0)],
			"Weapon": [Vector3(24, 0, 0), Vector3(20, 0, 0)], "Body": [Vector3(-28, 0, 0), Vector3(54, 0, 0)],
			"Head": [Vector3(26, 0, 0), Vector3(-36, 0, 0)], "LegL": [Vector3(-62, 0, 0), Vector3(-54, 0, 0)],
			"LegR": [Vector3(30, 0, 0), Vector3(46, 0, 0)]},
	# A salute, then the point of the sword at whoever is challenged.
	&"point": {"ArmR": [Vector3(-122, 30, 0), Vector3(-88, -4, 0)], "ForeR": [Vector3(-70, 0, 0), Vector3(30, 0, 0)],
			"Weapon": [Vector3(12, 0, 0), Vector3(36, 0, 0)], "ArmL": [Vector3(30, 0, -18), Vector3(52, 0, -40)],
			"ForeL": [Vector3(-20, 0, 0), Vector3(-40, 0, 0)], "Body": [Vector3(-10, 16, 0), Vector3(16, -34, 0)],
			"Head": [Vector3(16, -14, 0), Vector3(-12, 30, 0)], "LegL": [Vector3(0, 0, 0), Vector3(-38, 0, 0)],
			"LegR": [Vector3(0, 0, 0), Vector3(32, 0, 0)]},
	&"whirl": {"ArmR": [Vector3(-14, 0, 70), Vector3(-10, 0, 86)], "ForeR": [Vector3(-20, 0, 0), Vector3(30, 0, 0)],
			"Weapon": [Vector3(50, -10, 0), Vector3(36, 0, 0)], "ArmL": [Vector3(-20, 0, -60), Vector3(-10, 0, -86)],
			"ForeL": [Vector3(-20, 0, 0), Vector3(25, 0, 0)], "Body": [Vector3(22, -70, 0), Vector3(12, 0, 0)],
			"Head": [Vector3(-16, 40, 0), Vector3(-10, 0, 0)], "LegL": [Vector3(-34, 0, 0), Vector3(-26, 0, 0)],
			"LegR": [Vector3(32, 0, 0), Vector3(28, 0, 0)]},
	&"plant": {"ArmR": [Vector3(-172, 0, 0), Vector3(-26, 0, 0)], "ForeR": [Vector3(-60, 0, 0), Vector3(10, 0, 0)],
			"ArmL": [Vector3(-164, 0, 0), Vector3(-26, 0, 0)], "ForeL": [Vector3(-60, 0, 0), Vector3(10, 0, 0)],
			"Body": [Vector3(-24, 0, 0), Vector3(50, 0, 0)], "Head": [Vector3(18, 0, 0), Vector3(-28, 0, 0)],
			"LegL": [Vector3(-18, 0, 0), Vector3(-48, 0, 0)], "LegR": [Vector3(18, 0, 0), Vector3(44, 0, 0)]},
	# Held from the planted swords to the cut that ends the duel, which is thrown out of the same stance.
	&"gather": {"ArmR": [Vector3(-172, 0, -18), Vector3(-172, 0, -18)],
			"ForeR": [Vector3(-35, 0, 0), Vector3(-35, 0, 0)], "ArmL": [Vector3(-156, 0, 22), Vector3(-156, 0, 22)],
			"ForeL": [Vector3(-45, 0, 0), Vector3(-45, 0, 0)], "Weapon": [Vector3(11, 0, 0), Vector3(11, 0, 0)],
			"Body": [Vector3(-16, 0, 0), Vector3(-16, 0, 0)], "Head": [Vector3(-14, 0, 0), Vector3(-14, 0, 0)],
			"LegL": [Vector3(-10, 0, -6), Vector3(-10, 0, -6)], "LegR": [Vector3(20, 0, 6), Vector3(20, 0, 6)]},
	&"final_cut": {"ArmR": [Vector3(-190, 26, -10), Vector3(-40, -48, 0)],
			"ForeR": [Vector3(-70, 0, 0), Vector3(24, 0, 0)], "ArmL": [Vector3(-172, 20, 10), Vector3(-30, -30, 0)],
			"ForeL": [Vector3(-70, 0, 0), Vector3(10, 0, 0)], "Weapon": [Vector3(26, 0, 0), Vector3(36, 0, 0)],
			"Body": [Vector3(-32, 24, 0), Vector3(54, -34, 0)], "Head": [Vector3(28, -16, 0), Vector3(-40, 24, 0)],
			"LegL": [Vector3(-30, 0, 0), Vector3(-58, 0, 0)], "LegR": [Vector3(28, 0, 0), Vector3(50, 0, 0)]},
}
## What the whole body does with a pose, round its hips: [metres it is moved (x, y up, z ahead) wound up, the same as the
## blow lands, degrees it leans over wound up, the same as the blow lands].
const STEPS: Dictionary[StringName, Array] = {
	&"sweep": [Vector3(0.1, -0.15, -0.35), Vector3(-0.1, -0.3, 0.7), Vector3(-4, 0, -4), Vector3(8, 0, 6)],
	&"pivot_cut": [Vector3(0.0, -0.35, 0.0), Vector3(0.0, -0.35, 0.8), Vector3(10, 0, 0), Vector3(10, 0, -6)],
	&"back_cut": [Vector3(-0.1, -0.15, -0.35), Vector3(0.1, -0.3, 0.7), Vector3(-4, 0, 4), Vector3(8, 0, -6)],
	&"rise_cut": [Vector3(0.0, -0.5, -0.2), Vector3(0.0, 0.1, 0.55), Vector3(8, 0, 6), Vector3(-6, 0, -6)],
	&"left_cut": [Vector3(-0.1, -0.15, -0.35), Vector3(0.1, -0.3, 0.7), Vector3(-4, 0, 4), Vector3(8, 0, -6)],
	&"cross_right": [Vector3(0.0, 0.2, -0.5), Vector3(0.0, -0.4, 0.9), Vector3(-8, 0, -6), Vector3(14, 0, 8)],
	&"cross_left": [Vector3(0.0, 0.3, -0.4), Vector3(0.0, -0.45, 1.1), Vector3(-10, 0, 6), Vector3(16, 0, -8)],
	&"strike": [Vector3(0.0, 0.1, -0.5), Vector3(0.0, -0.5, 1.0), Vector3(-10, 0, 0), Vector3(14, 0, 0)],
	&"crouch": [Vector3(0.0, -0.7, -0.6), Vector3(0.0, -0.55, 0.6), Vector3(6, 0, 0), Vector3(26, 0, 0)],
	&"leap": [Vector3(0.0, 0.0, -0.2), Vector3(0.0, -0.65, 0.7), Vector3(-14, 0, 0), Vector3(16, 0, 0)],
	&"point": [Vector3(0.0, 0.0, -0.3), Vector3(0.0, -0.2, 0.5), Vector3(-4, 0, 0), Vector3(6, 0, 0)],
	&"whirl": [Vector3(0.0, -0.35, 0.0), Vector3(0.0, -0.3, 0.0), Vector3(8, 0, 0), Vector3(0, 0, 0)],
	&"plant": [Vector3(0.0, 0.3, 0.0), Vector3(0.0, -0.65, 0.2), Vector3(-10, 0, 0), Vector3(12, 0, 0)],
	&"guard": [Vector3(0.0, -0.35, -0.35), Vector3(0.0, -0.35, -0.35), Vector3(0, 0, 0), Vector3(0, 0, 0)],
	&"final_cut": [Vector3(0.0, 0.9, -0.7), Vector3(0.0, -0.7, 1.4), Vector3(-16, 0, 0), Vector3(18, 0, 0)],
}
## What it goes through outside of its moves: driven to its knees behind its sword, and up again with a roar. Then its
## death (DuelistFall): thrown back, sword up for one more cut, down on its knees with both hands on the sword it has
## driven in, and lifted off the ground by the light that tears out of it.
const ACTS: Dictionary[StringName, Dictionary] = {
	&"broken": {"Body": Vector3(46, 6, 0), "Head": Vector3(26, 0, 0), "ArmR": Vector3(-78, -14, 0), "ForeR": Vector3(-18, 0, 0),
			"Weapon": Vector3(96, 0, 0), "ArmL": Vector3(-14, 0, -12), "ForeL": Vector3(-30, 0, 0), "LegL": Vector3(-34, 0, -4),
			"LegR": Vector3(38, 0, 4)},
	&"roar": {"Body": Vector3(-24, 0, 0), "Head": Vector3(-34, 0, 0), "ArmR": Vector3(-34, 0, 70), "ForeR": Vector3(-34, 0, 0),
			"Weapon": Vector3(80, 0, 0), "ArmL": Vector3(-34, 0, -70), "ForeL": Vector3(-60, 0, 0), "LegL": Vector3(-26, 0, -8),
			"LegR": Vector3(24, 0, 8)},
	&"struck": {"Body": Vector3(-34, 22, 6), "Head": Vector3(-30, 14, 0), "ArmR": Vector3(24, 0, 48), "ForeR": Vector3(-30, 0, 0),
			"Weapon": Vector3(40, 0, 0), "ArmL": Vector3(-40, 0, -74), "ForeL": Vector3(-20, 0, 0), "LegL": Vector3(-30, 0, -4),
			"LegR": Vector3(34, 0, 4)},
	&"defiant": {"Body": Vector3(-20, 10, 0), "Head": Vector3(6, -8, 0), "ArmR": Vector3(-178, 16, 0), "ForeR": Vector3(-46, 0, 0),
			"Weapon": Vector3(22, 0, 0), "ArmL": Vector3(-150, -20, 0), "ForeL": Vector3(-60, 0, 0), "LegL": Vector3(-26, 0, -4),
			"LegR": Vector3(28, 0, 4)},
	&"down": {"Body": Vector3(34, 0, 0), "Head": Vector3(30, 0, 0), "ArmR": Vector3(-104, -30, 0), "ForeR": Vector3(-14, 0, 0),
			"Weapon": Vector3(96, 0, 0), "ArmL": Vector3(-104, 46, 0), "ForeL": Vector3(-14, 0, 0), "LegL": Vector3(-30, 0, -6),
			"LegR": Vector3(40, 0, 6)},
	&"torn": {"Body": Vector3(-38, 0, 0), "Head": Vector3(-42, 0, 0), "ArmR": Vector3(-24, 0, 84), "ForeR": Vector3(-24, 0, 0),
			"Weapon": Vector3(40, 0, 0), "ArmL": Vector3(-24, 0, -84), "ForeL": Vector3(-24, 0, 0), "LegL": Vector3(6, 0, -8),
			"LegR": Vector3(26, 0, 8)},
}
## Metres its hips go with each of them, and those it goes into as fast as into a blow.
const ACT_STEPS: Dictionary[StringName, Vector3] = {
	&"broken": Vector3(0.0, -KNEEL, -0.2), &"roar": Vector3(0.0, 0.05, 0.2), &"struck": Vector3(0.0, -0.2, -0.9),
	&"defiant": Vector3(0.0, 0.05, -0.3), &"down": Vector3(0.0, -KNEEL * 1.15, 0.1), &"torn": Vector3(0.0, 0.95, -0.35),
}
const SUDDEN: Array[StringName] = [&"roar", &"struck", &"down"]
## Its sword as it is driven in: along the blade in the space of the part, how far over it leans, seconds it takes to
## turn point down, and metres of it that go into the ground.
const HILT := Vector3(0.1, -0.2, 0.3)
const POINT := Vector3(0.45, -1.5, 3.05)
const SWORD_LEANS := 0.14
const SWORD_TURNS := 0.17
const SWORD_BURIED := 1.0
## Seconds before the end of its stagger it roars.
const ROAR_TIME := 0.55
## Drawing the second sword: seconds the hand takes to the back, and until the blade is down at its side.
const REACH_TIME := 0.28
const DRAW_TIME := 0.7
const REACH := Vector3(-150, 0, 26)
const REACH_BEND := Vector3(-80, 0, 0)
const DRAWN := Vector3(-52, 30, -46)
const DRAWN_BEND := Vector3(-20, 0, 0)
## How it stands between moves: low, blade ready, never quite still.
const STANCE: Dictionary[String, Vector3] = {
	"Body": Vector3(12, 14, 0), "Head": Vector3(-10, -12, 0), "ArmR": Vector3(-6, 12, 16), "ForeR": Vector3(-20, 0, 0),
	"Weapon": Vector3(26, 0, 0), "ArmL": Vector3(-12, 0, -20), "ForeL": Vector3(-38, 0, 0), "LegL": Vector3(-20, 0, -3), "LegR": Vector3(20, 0, 3),
}
## Stiffness and drag of each part as it winds up, as it strikes, and as it comes to rest. The body starts a blow, the arm
## goes after it and the blade is dragged last and whips past its mark: less drag, more swing.
const SPRINGS: Dictionary[String, Array] = {
	"Body": [Vector2(150, 21), Vector2(1500, 58), Vector2(70, 14)],
	"Head": [Vector2(170, 23), Vector2(700, 40), Vector2(80, 15)],
	"ArmR": [Vector2(150, 21), Vector2(1100, 44), Vector2(60, 12)],
	"ArmL": [Vector2(150, 21), Vector2(1000, 42), Vector2(60, 12)],
	"ForeR": [Vector2(140, 19), Vector2(900, 37), Vector2(58, 11)],
	"ForeL": [Vector2(140, 19), Vector2(850, 36), Vector2(58, 11)],
	"Hips": [Vector2(130, 20), Vector2(700, 42), Vector2(70, 14)],
	"Weapon": [Vector2(120, 15), Vector2(620, 27), Vector2(50, 9)],
	"SecondSword": [Vector2(120, 15), Vector2(620, 27), Vector2(50, 9)],
	"LegL": [Vector2(200, 26), Vector2(900, 50), Vector2(90, 17)],
	"LegR": [Vector2(200, 26), Vector2(900, 50), Vector2(90, 17)],
}
const ROOT_SPRING: Array[Vector2] = [Vector2(120, 20), Vector2(700, 44), Vector2(55, 13)]
## The longest step a spring is reckoned in, in seconds.
const SPRING_STEP := 0.008
## Parts of its own that move as the shared ones do.
const OWN_PARTS: Array[String] = ["Hips", "ForeL", "ForeR", "SecondSword"]
## How much of the turn of its breast its hips follow: pitch, yaw, roll.
const HIPS_FOLLOW := Vector3(0.25, 0.4, 0.3)
## Its feet stay on the ground and its knees bend for it. Metres it stands lower than with straight legs, the share of a
## leg's reach a step may take it to, how much of its own step forward its feet make, and how far apart a stance puts them.
const CROUCH := 0.14
const LONGEST_STEP := 0.68
const FEET_ALONG := 0.6
const STANCE_WIDTH := 0.72
## In the air its legs are drawn up to this share of their length, and its toes hang by these degrees.
const DRAWN_UP := 0.78
const TOES_HANG := 38.0
## Metres it sinks on its knees.
const KNEEL := 0.85
## Strips of hide round its hips, each with a hem under it: stiffness and drag of both, radians for each metre a second they
## are blown by, for each radian a second it turns, and the most they fly out.
const STRIPS := 5
const CLOTH_SPRING := Vector2(62, 7.5)
const HEM_SPRING := Vector2(38, 4.6)
const BLOWN := 0.085
const FLUNG := 0.034
const MOST_FLOWN := 0.95
## The two tails of its scarf, each with an end under it: stiffness and drag of both. They hang by their own weight; the
## wind they get for each metre a second they are moved by, and the draft that keeps them off its back, are shares of it.
const TAILS: Array[String] = ["L", "R"]
const TAIL_SPRING := Vector2(58, 6.4)
const TAIL_END_SPRING := Vector2(34, 4.0)
const TAIL_BLOWN := 0.17
const TAIL_DRAFT := 0.3
## How much more of the wind the end takes, and radians it may bend from the tail.
const TAIL_END_BLOWN := 1.5
const TAIL_BEND := 0.85
## Radians a tail stands off its back, least and most, and swings aside. Less than the least and it is in its body.
const TAIL_OFF_BACK := Vector2(0.16, 2.4)
const TAIL_ASIDE := 0.85
## Its hips, in metres over its feet: it leans and turns over round them.
const HIPS := 2.3
## A body that turns right round while it winds up: degrees, and the shares of the wind-up it begins and ends at.
const PIVOT := Vector3(-360, 0.0, 0.7)
const SOMERSAULT := Vector3(360, 0.1, 0.6)
## Blows that stop for an instant as they bite: seconds after the blow, and for how long.
const HEAVY: Array[StringName] = [&"strike", &"leap", &"cross_left", &"final_cut", &"plant"]
const BITE_AT := 0.07
const BITE_TIME := 0.06

## How fast it comes down out of its leap.
@export var drop_rate: float = 15.0
## Seconds it stays in the end of a blow, and takes to come out of it.
@export var hold_after: float = 0.16
@export var ease_after: float = 0.5
@export var breath_speed: float = 1.7
@export var breath_deg: float = 2.6
## Metres it floats over its planted swords by the end of the channel.
@export var float_height: float = 0.8
## Turns a second while it whirls.
@export var whirl_speed: float = 2.2
## And as the whirl ends.
@export var whirl_speed_end: float = 4.2
## How fast it gets up to that, in turns a second each second.
@export var whirl_start: float = 9.0

## The pose an echo was told, wound up and thrown as a boss's.
var held_pose: StringName = &""
var _held_wind := 0.0
var _held_blow := 0.0
var _two_swords := false
var _planted := false
var _whirl := 0.0
## Radians it has turned round in the whirl.
var _heading := 0.0
var _pace: Dictionary[String, Vector3] = {}
var _root := Vector3.ZERO
var _root_pace := Vector3.ZERO
var _lean := Vector3.ZERO
var _lean_pace := Vector3.ZERO
## The pose of the last blow, and the seconds since it fell.
var _thrown: StringName = &""
var _since_blow := 100.0
var _last_blow := 0.0
var _turned_over := Vector3.ZERO
var _act: StringName = &""
## Seconds of its stagger that are left.
var _stagger := 0.0
## Seconds since it reached for the second sword, more than DRAW_TIME when it is not at it.
var _drawing := 100.0
var _aura_top := 1.0
## How far its sword is turned point down, and where it stands once it is driven in.
var _upright := 0.0
var _is_stuck := false
var _stuck_at := Transform3D.IDENTITY
## For each leg [thigh, shin, foot, hip at rest, knee from the hip, hock from the knee, 1 or -1 as it steps].
var _legs: Array[Array] = []
## For each strip [cloth, hem, way out, angle, pace, hem's angle, hem's pace].
var _strips: Array[Array] = []
var _hips_at := Vector3.INF
var _hips_facing := 0.0
var _wind_on_it := Vector3.ZERO
var _spin_on_it := 0.0
var _tails: Array[ScarfTail] = []
var _rim: Array[MeshInstance3D] = []
var _aura := 0.0
var _aura_clock := 0.0


## One tail of its scarf. Angles are [off its back, aside], in the space of its body.
class ScarfTail:
	var top: Node3D
	var end: Node3D
	## Ways the two point in the model as it was made.
	var top_way := Vector3.DOWN
	var end_way := Vector3.DOWN
	var top_angles := Vector2.ZERO
	var top_pace := Vector2.ZERO
	var end_angles := Vector2.ZERO
	var end_pace := Vector2.ZERO
	var place := Vector3.INF
	var wind := Vector3.ZERO


func _ready() -> void:
	super()
	for part in OWN_PARTS:
		var found := find_child(part) as Node3D
		if found == null:
			continue
		_parts[part] = found
		_rest[part] = found.transform
		_turn[part] = Vector3.ZERO
	_find_legs()
	_find_strips()
	_find_tails()
	fall_rate = drop_rate
	show_second_sword(false)
	var duelist := _boss as AbyssDuelist
	if duelist == null:
		return
	show_second_sword(duelist.stage >= 2)
	duelist.stage_changed.connect(func(stage: int) -> void:
		if stage >= 2 and not _two_swords:
			_drawing = 0.0)
	_build_rim()


func own_poses() -> Dictionary:
	return OWN_POSES


func show_second_sword(shown: bool) -> void:
	_two_swords = shown
	show_part("SecondSword", shown)
	_show_back()


func _show_back() -> void:
	show_part("BackSword1", not _planted)
	show_part("BackSword2", not _planted and not _two_swords)
	show_part("BackSword3", not _planted)


func copy_pose(pose_name: StringName, wind: float, blow: float) -> void:
	held_pose = pose_name
	_held_wind = wind
	_held_blow = blow


## A shell over every part that lights up along its cracks and edges while it guards. It is not part of the body, so the
## dark and the hit flash leave it alone.
func _build_rim() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var shell := MeshInstance3D.new()
		shell.name = "Rim"
		shell.mesh = mesh.mesh
		shell.material_override = AURA
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.visible = false
		shell.add_to_group(DarkVeil.SHOWN_GROUP)
		shell.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		mesh.add_child(shell)
		AURA_LOOK.paint(shell)
		_rim.append(shell)


func _process(delta: float) -> void:
	var duelist := _boss as AbyssDuelist
	_watch_blow(delta)
	_act_on(delta)
	super(delta)
	if _boss != null and ((_boss.is_dead and not plays_dead) or _is_held()):
		return
	_carry_body(delta)
	_hold_sword(delta)
	if duelist == null:
		return
	_show_aura(duelist.guarding or _act != &"", delta)
	if duelist.channeling != _planted:
		_planted = duelist.channeling
		_show_back()
	if _is_held():
		return
	if duelist.spinning:
		_whirl = move_toward(_whirl, lerpf(whirl_speed, whirl_speed_end, duelist.spin_share()), whirl_start * delta)
		_heading = wrapf(_heading + TAU * _whirl * delta, -PI, PI)
	else:
		_whirl = 0.0
		_heading = lerp_angle(_heading, 0.0, minf(1.0, delta * follow))


func _show_aura(on: bool, delta: float) -> void:
	if not on and _aura <= 0.0:
		return
	_aura = move_toward(_aura, 1.0 if on else 0.0, delta / AURA_TIME)
	_aura_clock += delta
	for shell in _rim:
		shell.visible = _aura > 0.0
		ShaderParams.set_param(shell, &"power", _aura * _aura_top * (0.55 + 0.45 * sin(_aura_clock * 13.0) if _act == &"broken" else 1.0))
		ShaderParams.set_param(shell, &"clock", _aura_clock)


#region Weight
## Notes when a blow falls.
func _watch_blow(delta: float) -> void:
	var blow := _boss.pose_blow if _boss != null else _held_blow
	_since_blow += delta
	if blow > _last_blow + 0.2:
		_since_blow = 0.0
		_thrown = _pose_now()
	_last_blow = blow


func _pose_now() -> StringName:
	return _boss.pose if _boss != null else held_pose


func _wind_now() -> float:
	return _boss.pose_wind if _boss != null else _held_wind


## 0 winding up, 1 striking, 2 at rest.
func _stage_of_motion() -> int:
	if _act != &"":
		return 1 if SUDDEN.has(_act) else 0
	if _last_blow > 0.0:
		return 1
	return 0 if _wind_now() > 0.0 else 2


## How much of the end of the last blow is still in its body, 1 to 0.
func _aftermath() -> float:
	return 1.0 - smoothstep(hold_after, hold_after + ease_after, _since_blow - 0.33)


func _bites() -> bool:
	return HEAVY.has(_thrown) and _since_blow > BITE_AT and _since_blow < BITE_AT + BITE_TIME


## Its armour has broken: it reels, goes down on its sword for that many seconds and gets up again.
func stagger(seconds: float) -> void:
	CoopMode.act_out(self, &"stagger", [seconds])
	_stagger = seconds
	_act = &"broken"
	jolt(1.7)


func is_staggered() -> bool:
	return _act != &""


## Its last fall, thrown back by the blow that killed it. DuelistFall tells it what comes next with act_out().
func fall() -> void:
	plays_dead = true
	_aura_top = 0.6
	# It draws no sword any more.
	_drawing = 100.0
	act_out(&"struck")
	jolt(2.2)


func act_out(act: StringName) -> void:
	_act = act


## How bright it burns out of its own cracks.
func burn(power: float) -> void:
	_aura_top = power


func breast() -> Vector3:
	return _parts["Body"].to_global(Vector3.UP * 0.75)


## Drives its sword into the ground at that height. It stays there, whatever the hands do.
func stick_sword(ground: float) -> void:
	var sword := _parts.get("Weapon") as Node3D
	if sword == null:
		return
	_upright = 1.0
	_turn_down(sword)
	sword.global_position.y += ground - SWORD_BURIED - sword.to_global(POINT).y
	_stuck_at = sword.global_transform
	_is_stuck = true


## Where the blade goes into the ground.
func sword_foot(ground: float) -> Vector3:
	var sword := _parts.get("Weapon") as Node3D
	if sword == null:
		return global_position * Vector3(1.0, 0.0, 1.0) + Vector3.UP * ground
	var point := sword.to_global(POINT)
	return Vector3(point.x, ground, point.z)


func _hold_sword(delta: float) -> void:
	if not _is_stuck and _act != &"down":
		return
	var sword := _parts.get("Weapon") as Node3D
	if sword == null:
		return
	if _is_stuck:
		sword.global_transform = _stuck_at
		return
	_upright = move_toward(_upright, 1.0, delta / SWORD_TURNS)
	_turn_down(sword)


func _turn_down(sword: Node3D) -> void:
	var blade := (sword.global_basis * (POINT - HILT)).normalized()
	var down := (Vector3.DOWN + global_basis.z * SWORD_LEANS).normalized()
	var share := smoothstep(0.0, 1.0, _upright)
	sword.global_basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(blade, down), share)) * sword.global_basis
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	# The flat of the blade to whoever looks on, by whichever side is nearer.
	var flat := sword.global_basis.x.slide(down)
	var aside := flat.signed_angle_to(camera.global_basis.z.slide(down), down)
	sword.global_basis = Basis(down, wrapf(aside, -PI * 0.5, PI * 0.5) * share) * sword.global_basis


func _act_on(delta: float) -> void:
	_drawing += delta
	if _drawing >= REACH_TIME and not _two_swords and _drawing < 50.0:
		show_second_sword(true)
	if _act == &"" or plays_dead:
		return
	_stagger -= delta
	if _stagger <= ROAR_TIME:
		_act = &"roar"
	if _stagger <= 0.0:
		_act = &""


## Thrown back by a blow it caught, in degrees a second.
func jolt(strength: float) -> void:
	CoopMode.act_out(self, &"jolt", [strength])
	_pace["Body"] = _pace.get("Body", Vector3.ZERO) + Vector3(-260, 70, 0) * strength
	_pace["ArmR"] = _pace.get("ArmR", Vector3.ZERO) + Vector3(-420, -260, 0) * strength
	_pace["Weapon"] = _pace.get("Weapon", Vector3.ZERO) + Vector3(-600, 0, 200) * strength
	_root_pace += Vector3(0.0, 0.0, -7.0) * strength


func _turned(part: String, wanted: Vector3, delta: float) -> Vector3:
	if not SPRINGS.has(part):
		return super(part, wanted, delta)
	if _bites():
		return _turn[part]
	var spring: Vector2 = SPRINGS[part][_stage_of_motion()]
	var moved := _sprung(_turn[part], _pace.get(part, Vector3.ZERO), wanted, spring, delta)
	_pace[part] = moved[1]
	return moved[0]


## [where, pace] after delta seconds on a spring.
static func _sprung(at: Vector3, pace: Vector3, wanted: Vector3, spring: Vector2, delta: float) -> Array[Vector3]:
	var steps := clampi(ceili(delta / SPRING_STEP), 1, 12)
	var step := minf(delta, SPRING_STEP * 12.0) / steps
	for i in steps:
		pace += ((wanted - at) * spring.x - pace * spring.y) * step
		at += pace * step
	return [at, pace]


## Steps into its blows, sinks as its legs spread, leans, turns over in the air. It all happens round its hips.
func _carry_body(delta: float) -> void:
	var stage := _stage_of_motion()
	var step := Vector3.ZERO
	var lean := Vector3.ZERO
	var now: Array = STEPS.get(_pose_now(), [])
	if _act != &"":
		step = ACT_STEPS[_act]
	elif stage == 0 and not now.is_empty():
		var wind := _coiled(_wind_now())
		step = now[0] * wind
		lean = now[2] * wind
	elif stage != 0 and STEPS.has(_thrown):
		var left := _aftermath() if stage == 2 else 1.0
		step = STEPS[_thrown][1] * left
		lean = STEPS[_thrown][3] * left
	lean.x += clampf(_speed * 1.6, 0.0, 14.0) * _on_ground() * (1.0 if stage == 2 else 0.0)
	var duelist := _boss as AbyssDuelist
	if duelist != null and duelist.channeling:
		step.y += float_height * smoothstep(0.0, 1.0, duelist.channel_share())
	if duelist != null and duelist.spinning:
		# It rocks as a top does, wider the faster it goes.
		var rock := lerpf(3.0, 9.0, duelist.spin_share())
		lean += Vector3(cos(_clock * 9.0), 0.0, sin(_clock * 9.0)) * rock
	if not _bites():
		var moved := _sprung(_root, _root_pace, step, ROOT_SPRING[stage], delta)
		_root = moved[0]
		_root_pace = moved[1]
		moved = _sprung(_lean, _lean_pace, lean, ROOT_SPRING[stage], delta)
		_lean = moved[0]
		_lean_pace = moved[1]
	_turned_over = _round_turn()
	rotation = Vector3(deg_to_rad(_lean.x + _turned_over.x), _heading + deg_to_rad(_turned_over.y), deg_to_rad(_lean.z))
	var hips := Vector3.UP * HIPS
	var off := hips - Basis.from_euler(rotation) * hips
	position = Vector3(0.0, position.y - CROUCH, 0.0) + off + _root
	position.y -= _short_of_ground()
	for leg in _legs:
		_plant(leg)
	_blow_strips(delta)
	_blow_tails(delta)


## Degrees of a whole turn it is through: round itself after a dash, head over heels in a leap.
func _round_turn() -> Vector3:
	var wind := _wind_now()
	if _boss == null or _act != &"" or _last_blow > 0.0 or wind <= 0.0:
		return Vector3.ZERO
	match _boss.pose:
		&"pivot_cut":
			return Vector3(0.0, PIVOT.x * smoothstep(PIVOT.y, PIVOT.z, wind), 0.0)
		&"leap":
			return Vector3(SOMERSAULT.x * smoothstep(SOMERSAULT.y, SOMERSAULT.z, wind), 0.0, 0.0)
	return Vector3.ZERO


#region Legs
func _find_legs() -> void:
	for side: String in ["L", "R"]:
		var thigh := find_child("Leg" + side) as Node3D
		var shin := find_child("Shin" + side) as Node3D
		var foot := find_child("Foot" + side) as Node3D
		if thigh != null and shin != null and foot != null:
			_legs.append([thigh, shin, foot, thigh.position, shin.position, foot.position, 1.0 if side == "L" else -1.0])


## Its legs walk by their own feet, not by the swing of a stiff leg.
func _foot_of(_part: String) -> float:
	return 0.0


## Its legs are measured in its own space, its way over the ground in that of the world.
func _step_rate() -> float:
	return super() / global_basis.get_scale().y


func _leg_length() -> float:
	return (_legs[0][3] as Vector3).y if not _legs.is_empty() else super()


## 1 with its weight on its feet, 0 in the air or afloat.
func _standing() -> float:
	return _on_ground() * (1.0 - clampf((_root.y - 0.1) / 0.5, 0.0, 1.0))


## Where the hock of a leg should be on the ground, in the space the model stands in.
func _foothold(leg: Array) -> Vector3:
	var turn: Vector3 = _turn["LegL" if leg[6] > 0.0 else "LegR"]
	var at: Vector3 = leg[3] + leg[4] + leg[5]
	var length := _leg_length()
	at.z -= sin(deg_to_rad(turn.x)) * length * STANCE_WIDTH
	at.x += sin(deg_to_rad(turn.z)) * length
	var walk := clampf(_speed / 1.5, 0.0, 1.0) * _on_ground()
	at.z -= sin(_phase) * leg[6] * length * sin(deg_to_rad(leg_swing_deg)) * walk
	at.y += step_height * maxf(0.0, -cos(_phase) * leg[6]) * walk
	at = at.rotated(Vector3.UP, _heading) + Vector3(_root.x, 0.0, _root.z) * FEET_ALONG
	# No farther from under its hip than the leg reaches.
	var hip := transform * (leg[3] as Vector3)
	var out := (at - hip) * Vector3(1.0, 0.0, 1.0)
	var most := ((leg[4] as Vector3).length() + (leg[5] as Vector3).length()) * LONGEST_STEP
	return Vector3(hip.x, at.y, hip.z) + out.limit_length(most)


## Metres its hips must still come down for both feet to stand.
func _short_of_ground() -> float:
	var short := 0.0
	for leg in _legs:
		var hip := transform * (leg[3] as Vector3)
		var hock := _foothold(leg)
		var reach := ((leg[4] as Vector3).length() + (leg[5] as Vector3).length()) * 0.985
		var aside := Vector2(hock.x - hip.x, hock.z - hip.z).length()
		short = maxf(short, hip.y - hock.y - sqrt(maxf(reach * reach - aside * aside, 0.01)))
	return short * _standing()


## Bends a leg between its hip and its foothold, the knee ahead.
func _plant(leg: Array) -> void:
	var hip: Vector3 = leg[3]
	var knee_rest: Vector3 = leg[4]
	var hock_rest: Vector3 = leg[5]
	var swing := deg_to_rad((_turn["LegL" if leg[6] > 0.0 else "LegR"] as Vector3).x)
	var stands := _standing()
	var hanging := hip + (knee_rest + hock_rest).rotated(Vector3.RIGHT, swing) * DRAWN_UP
	var goal := hanging.lerp(transform.affine_inverse() * _foothold(leg), stands)
	var way := goal - hip
	var thigh := knee_rest.length()
	var shin := hock_rest.length()
	var far := clampf(way.length(), absf(thigh - shin) + 0.05, (thigh + shin) * 0.998)
	way = way.normalized()
	var ahead := Vector3(0.18 * signf(hip.x), 0.0, 1.0)
	ahead = (ahead - way * ahead.dot(way)).normalized()
	var along := (thigh * thigh + far * far - shin * shin) / (2.0 * far)
	var knee := way * along + ahead * sqrt(maxf(thigh * thigh - along * along, 0.0))
	var upper := _turned_onto(knee_rest, knee)
	var lower := _turned_onto(hock_rest, upper.inverse() * (way * far - knee))
	(leg[0] as Node3D).basis = upper
	(leg[1] as Node3D).basis = lower
	var flat := basis.orthonormalized().inverse() * Basis(Vector3.UP, _heading)
	var hangs := Basis(Vector3.RIGHT, swing + deg_to_rad(TOES_HANG))
	var lies := Basis(hangs.get_rotation_quaternion().slerp(flat.get_rotation_quaternion(), stands))
	(leg[2] as Node3D).basis = (upper * lower).inverse() * lies


static func _turned_onto(from: Vector3, to: Vector3) -> Basis:
	return Basis(Quaternion(from.normalized(), to.normalized()))
#endregion


#region Hide round its hips
func _find_strips() -> void:
	for i in STRIPS:
		var cloth := find_child("Cloth%d" % (i + 1)) as Node3D
		var hem := find_child("Hem%d" % (i + 1)) as Node3D
		if cloth != null and hem != null:
			_strips.append([cloth, hem, (cloth.position * Vector3(1.0, 0.0, 1.0)).normalized(), 0.0, 0.0, 0.0, 0.0])


## They trail behind its hips as those move, fly out as it turns, rise as it falls, and never hang quite still.
func _blow_strips(delta: float) -> void:
	var hips := _parts.get("Hips") as Node3D
	if hips == null or delta <= 0.0 or not hips.is_inside_tree():
		return
	var at := hips.global_position
	var facing := hips.global_rotation.y
	var moved := (at - _hips_at) / delta if _hips_at.is_finite() else Vector3.ZERO
	var turned := absf(angle_difference(_hips_facing, facing)) / delta
	_hips_at = at
	_hips_facing = facing
	var soon := minf(1.0, delta * 14.0)
	if moved.length() < JUMP_SPEED:
		_wind_on_it = _wind_on_it.lerp(-moved, soon)
	_spin_on_it = lerpf(_spin_on_it, minf(turned, 18.0), soon)
	var wind := hips.global_basis.orthonormalized().inverse() * _wind_on_it
	for i in _strips.size():
		var strip := _strips[i]
		var out: Vector3 = strip[2]
		var pushed := wind.dot(out) * BLOWN + maxf(wind.y, 0.0) * BLOWN * 0.7 + _spin_on_it * FLUNG
		# A leg that goes back takes the hide behind it along.
		var leg := (_turn["LegL" if out.x > 0.0 else "LegR"] as Vector3).x
		var goal := clampf(0.05 + pushed + maxf(leg, 0.0) * 0.008, -0.1, MOST_FLOWN)
		var stir := sin(_clock * 2.3 + i * 1.9) * (0.05 + 0.012 * wind.length())
		var cloth := _swung(strip[3], strip[4], goal + stir * 0.5, CLOTH_SPRING, delta)
		strip[3] = cloth.x
		strip[4] = cloth.y
		var hem := _swung(strip[5], strip[6], clampf(pushed * 0.6, -0.25, 0.8) - cloth.y * 0.05 + stir, HEM_SPRING, delta)
		strip[5] = hem.x
		strip[6] = hem.y
		var hinge := out.cross(Vector3.UP)
		(strip[0] as Node3D).basis = Basis(hinge, clampf(cloth.x, -0.12, 1.5))
		(strip[1] as Node3D).basis = Basis(hinge, clampf(hem.x, -0.6, 1.2))


## One angle on a spring: [angle, pace].
static func _swung(angle: float, pace: float, goal: float, spring: Vector2, delta: float) -> Vector2:
	var steps := clampi(ceili(delta / SPRING_STEP), 1, 12)
	var step := minf(delta, SPRING_STEP * 12.0) / steps
	for i in steps:
		pace += ((goal - angle) * spring.x - pace * spring.y) * step
		angle += pace * step
	return Vector2(angle, pace)
#endregion


#region Scarf
func _find_tails() -> void:
	for side in TAILS:
		var top := find_child("ScarfTail" + side) as Node3D
		var end := find_child("ScarfEnd" + side) as MeshInstance3D
		if top == null or end == null:
			continue
		var tail := ScarfTail.new()
		tail.top = top
		tail.end = end
		tail.top_way = end.position.normalized()
		tail.end_way = end.mesh.get_aabb().get_center().normalized()
		tail.top_angles = _angles_of(tail.top_way)
		tail.end_angles = _angles_of(tail.end_way)
		_tails.append(tail)


## They hang straight down whichever way its body leans, stream behind it as it moves, fly up as it drops and are dragged
## round after it as it whirls.
func _blow_tails(delta: float) -> void:
	var body := _parts.get("Body") as Node3D
	if body == null or delta <= 0.0 or not body.is_inside_tree():
		return
	var to_body := body.global_basis.orthonormalized().inverse()
	for i in _tails.size():
		var tail := _tails[i]
		var at := tail.top.global_position
		var moved := (at - tail.place) / delta if tail.place.is_finite() else Vector3.ZERO
		tail.place = at
		if moved.length() < JUMP_SPEED:
			tail.wind = tail.wind.lerp(-moved, minf(1.0, delta * 12.0))
		var weight := to_body * Vector3.DOWN + Vector3.FORWARD * TAIL_DRAFT
		var wind := to_body * tail.wind * TAIL_BLOWN
		var flutter := 0.05 + 0.014 * minf(tail.wind.length(), 12.0)
		var beat := _clock * 2.6 + i * 1.9
		# Each keeps to its own side.
		var own_side := Vector2(0.0, _angles_of(tail.top_way).y * 0.6)
		var goal := _angles_of(weight + wind) + own_side + Vector2(sin(beat), sin(beat * 0.7) * 0.6) * flutter
		var swung := _hung(tail.top_angles, tail.top_pace, _off_body(goal), TAIL_SPRING, delta)
		tail.top_angles = _off_body(swung[0])
		tail.top_pace = swung[1]
		goal = _angles_of(weight + wind * TAIL_END_BLOWN) + own_side + Vector2(sin(beat - 1.2), sin(beat * 0.7 - 1.2) * 0.6) * flutter * 2.2
		swung = _hung(tail.end_angles, tail.end_pace, goal, TAIL_END_SPRING, delta)
		var bend := Vector2.ONE * TAIL_BEND
		tail.end_angles = _off_body(swung[0].clamp(tail.top_angles - bend, tail.top_angles + bend))
		tail.end_pace = swung[1]
		tail.top.basis = _turned_onto(tail.top_way, _way_of(tail.top_angles))
		tail.end.basis = tail.top.basis.inverse() * _turned_onto(tail.end_way, _way_of(tail.end_angles))


## [radians off its back, radians aside] of a way in the space of its body, 0 straight down. Past its head it goes on
## from the back, not round by the breast.
static func _angles_of(way: Vector3) -> Vector2:
	var unit := way.normalized()
	return Vector2(wrapf(atan2(-unit.z, -unit.y), -PI * 0.5, PI * 1.5), asin(clampf(unit.x, -1.0, 1.0)))


static func _way_of(angles: Vector2) -> Vector3:
	return Vector3(sin(angles.y), -cos(angles.x) * cos(angles.y), -sin(angles.x) * cos(angles.y))


static func _off_body(angles: Vector2) -> Vector2:
	return Vector2(clampf(angles.x, TAIL_OFF_BACK.x, TAIL_OFF_BACK.y), clampf(angles.y, -TAIL_ASIDE, TAIL_ASIDE))


## Two angles on a spring: [angles, pace].
static func _hung(angles: Vector2, pace: Vector2, goal: Vector2, spring: Vector2, delta: float) -> Array[Vector2]:
	var off := _swung(angles.x, pace.x, goal.x, spring, delta)
	var aside := _swung(angles.y, pace.y, goal.y, spring, delta)
	return [Vector2(off.x, aside.x), Vector2(off.y, aside.y)]
#endregion


## Its stance, breathing: slow and deep, heavier the nearer it is to its end.
func _at_ease() -> Dictionary:
	var turns: Dictionary = STANCE.duplicate()
	var tired := (_boss.stage - 1) * 0.5 if _boss != null else 0.0
	var breath := sin(_clock * breath_speed * (1.0 + tired * 0.8)) * breath_deg * (1.0 + tired)
	turns["Body"] += Vector3(breath + tired * 8.0, 0.0, 0.0)
	turns["Head"] += Vector3(-breath * 0.6 - tired * 4.0, sin(_clock * 0.6) * 5.0, 0.0)
	turns["ArmR"] += Vector3(-breath * 1.4, 0.0, breath * 0.8)
	turns["ArmL"] += Vector3(-breath * 1.8, 0.0, -breath)
	turns["Weapon"] += Vector3(sin(_clock * 0.9) * 4.0, 0.0, 0.0)
	# The shoulders go against the hips as it walks, and the free arm with them.
	var walk := clampf(_speed / 1.5, 0.0, 1.0) * _on_ground()
	turns["Body"] += Vector3(4.0, sin(_phase) * 8.0, 0.0) * walk
	turns["ArmL"] += Vector3(-sin(_phase) * 24.0, 0.0, 0.0) * walk
	turns["ArmR"] += Vector3(sin(_phase) * 10.0 + 14.0, 0.0, 0.0) * walk
	turns["ForeL"] += Vector3(-14.0, 0.0, 0.0) * walk
	if walk > 0.0:
		for leg: String in ["LegL", "LegR"]:
			turns[leg] = (turns[leg] as Vector3) * (1.0 - walk)
	return turns
#endregion


func _wanted_turns() -> Dictionary:
	var turns := _wanted_pose()
	turns["Hips"] = (turns.get("Body", Vector3.ZERO) as Vector3) * HIPS_FOLLOW
	return turns


func _wanted_pose() -> Dictionary:
	var turns := _at_ease()
	if _act != &"":
		turns.merge(ACTS[_act], true)
		# Its breath shakes it while it is down, and the light that is in it much more.
		turns["Body"] += Vector3(sin(_clock * 5.0) * 3.0, 0.0, 0.0)
		if plays_dead and _act != &"struck":
			_shiver(turns, 5.0 if _act == &"torn" else 2.0)
		return turns
	_blend_pose(turns)
	if _drawing < DRAW_TIME:
		turns["ArmL"] = REACH if _drawing < REACH_TIME else DRAWN
		turns["ForeL"] = REACH_BEND if _drawing < REACH_TIME else DRAWN_BEND
		turns["SecondSword"] = Vector3.ZERO if _drawing < REACH_TIME else Vector3(40, 0, 0)
	return turns


## The pose of its move over its stance.
func _blend_pose(turns: Dictionary) -> void:
	var stage := _stage_of_motion()
	var shape: Dictionary = _shape_of(_pose_now() if stage == 0 else _thrown)
	if shape.is_empty():
		return
	var share := 1.0
	if stage == 0:
		share = _coiled(_wind_now())
	elif stage == 2:
		share = _aftermath()
	for part: String in shape:
		var goal: Vector3 = shape[part][0 if stage == 0 else 1]
		turns[part] = (turns.get(part, Vector3.ZERO) as Vector3).lerp(goal, share)
	if stage == 0:
		_strain(turns)


func _shape_of(pose_name: StringName) -> Dictionary:
	# The cut after a dash is the back cut, out of a whole turn.
	var known := &"back_cut" if pose_name == &"pivot_cut" else pose_name
	return OWN_POSES.get(known, POSES.get(known, {}))


## The sword shakes in its hands as the power is pressed into it, and over the planted swords more and more.
func _strain(turns: Dictionary) -> void:
	var duelist := _boss as AbyssDuelist
	var much := smoothstep(0.6, 1.0, _wind_now()) * 1.6
	if duelist != null and duelist.channeling:
		much = lerpf(1.0, 7.0, duelist.channel_share())
	_shiver(turns, much)


func _shiver(turns: Dictionary, much: float) -> void:
	for part: String in ["ArmR", "ArmL", "Weapon"]:
		turns[part] = (turns.get(part, Vector3.ZERO) as Vector3) + Vector3(sin(_clock * 61.0), sin(_clock * 47.0 + 2.0), 0.0) * much


## A wind-up goes back fast and then hangs there: the stance is read before the cut, not on its way to it.
static func _coiled(wind: float) -> float:
	var left := 1.0 - clampf(wind, 0.0, 1.0)
	return 1.0 - left * left * left
