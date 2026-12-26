extends RefCounted
## How the Demon Lord holds itself: part -> [degrees at the end of the wind-up, degrees as the blow lands], as in
## DemonBossModel.POSES, with its elbows (ForeL, ForeR) and knees (ShinL, ShinR). An arm goes up with a negative x, an
## elbow bends with a negative x, a knee with a positive one.

const POSES: Dictionary[StringName, Dictionary] = {
	# Greatsword over its head, back arched, then straight down with the whole trunk behind it.
	&"strike": {"Body": [Vector3(-20, -8, 0), Vector3(34, 6, 0)], "Head": [Vector3(16, 6, 0), Vector3(-26, -4, 0)],
			"ArmR": [Vector3(-168, 0, 12), Vector3(-62, 0, 10)], "ForeR": [Vector3(-42, 0, 0), Vector3(-8, 0, 0)],
			"Weapon": [Vector3(42, 0, 0), Vector3(58, 0, 0)],
			"ArmL": [Vector3(-156, 0, -26), Vector3(-52, 0, -26)], "ForeL": [Vector3(-58, 0, 0), Vector3(-22, 0, 0)],
			"LegL": [Vector3(-14, 0, -4), Vector3(-48, 0, -4)], "ShinL": [Vector3(10, 0, 0), Vector3(48, 0, 0)],
			"LegR": [Vector3(20, 0, 4), Vector3(30, 0, 4)], "ShinR": [Vector3(8, 0, 0), Vector3(22, 0, 0)]},
	# Coiled to its right with the sword drawn back, then thrown round to the left.
	&"sweep": {"Body": [Vector3(6, -50, -6), Vector3(16, 58, 8)], "Head": [Vector3(-4, 38, 0), Vector3(-10, -40, 0)],
			"ArmR": [Vector3(-54, -72, 0), Vector3(-72, 66, 0)], "ForeR": [Vector3(-26, 0, 0), Vector3(-8, 0, 0)],
			"Weapon": [Vector3(76, -14, 0), Vector3(66, 0, 0)],
			"ArmL": [Vector3(-46, 40, -20), Vector3(34, 0, 46)], "ForeL": [Vector3(-66, 0, 0), Vector3(-24, 0, 0)],
			"LegL": [Vector3(-30, 0, -6), Vector3(16, 0, -6)], "ShinL": [Vector3(26, 0, 0), Vector3(18, 0, 0)],
			"LegR": [Vector3(20, 0, 8), Vector3(-34, 0, 8)], "ShinR": [Vector3(22, 0, 0), Vector3(34, 0, 0)]},
	# Both fists over its head, then bent double over them.
	&"slam": {"Body": [Vector3(-22, 0, 0), Vector3(58, 0, 0)], "Head": [Vector3(20, 0, 0), Vector3(-38, 0, 0)],
			"ArmL": [Vector3(-172, 0, 14), Vector3(-78, 0, 10)], "ForeL": [Vector3(-52, 0, 0), Vector3(-6, 0, 0)],
			"ArmR": [Vector3(-172, 0, -14), Vector3(-78, 0, -10)], "ForeR": [Vector3(-52, 0, 0), Vector3(-6, 0, 0)],
			"Weapon": [Vector3(60, 0, 0), Vector3(16, 50, 0)],
			"LegL": [Vector3(-10, 0, -8), Vector3(-66, 0, -12)], "ShinL": [Vector3(14, 0, 0), Vector3(74, 0, 0)],
			"LegR": [Vector3(10, 0, 8), Vector3(-40, 0, 12)], "ShinR": [Vector3(16, 0, 0), Vector3(82, 0, 0)],
			"WingL": [Vector3(0, -8, 34), Vector3(0, 26, 8)], "WingR": [Vector3(0, 8, -34), Vector3(0, -26, -8)]},
	# The hammer swung up over its back in the left hand, then down with the whole trunk behind it.
	&"hammer": {"Body": [Vector3(-20, 24, 0), Vector3(50, -14, 0)], "Head": [Vector3(14, -20, 0), Vector3(-30, 10, 0)],
			"ArmL": [Vector3(-166, 0, -14), Vector3(-74, 0, -6)], "ForeL": [Vector3(-40, 0, 0), Vector3(-10, 0, 0)],
			"PlateHammer": [Vector3(113, 0, 0), Vector3(44, 0, 0)], "ArmR": [Vector3(24, 0, -34), Vector3(40, 0, -40)],
			"ForeR": [Vector3(-24, 0, 0), Vector3(-20, 0, 0)], "Weapon": [Vector3(118, 0, 0), Vector3(34, 0, 0)],
			"LegL": [Vector3(18, 0, -6), Vector3(-58, 0, -8)], "ShinL": [Vector3(12, 0, 0), Vector3(62, 0, 0)],
			"LegR": [Vector3(-18, 0, 6), Vector3(24, 0, 8)], "ShinR": [Vector3(18, 0, 0), Vector3(48, 0, 0)]},
	# Coiled to its left behind the hammer, then all of it thrown round to the right.
	&"hammer_swing": {"Body": [Vector3(6, 50, 6), Vector3(16, -58, -8)], "Head": [Vector3(-4, -38, 0), Vector3(-10, 40, 0)],
			"ArmL": [Vector3(-54, 72, 0), Vector3(-72, -66, 0)], "ForeL": [Vector3(-26, 0, 0), Vector3(-8, 0, 0)],
			"PlateHammer": [Vector3(76, 14, 0), Vector3(66, 0, 0)], "ArmR": [Vector3(-20, -20, -20), Vector3(34, 0, -46)],
			"ForeR": [Vector3(-50, 0, 0), Vector3(-24, 0, 0)], "Weapon": [Vector3(110, 0, 0), Vector3(50, 0, 0)],
			"LegR": [Vector3(-30, 0, 6), Vector3(16, 0, 6)], "ShinR": [Vector3(26, 0, 0), Vector3(18, 0, 0)],
			"LegL": [Vector3(20, 0, -8), Vector3(-34, 0, -8)], "ShinL": [Vector3(22, 0, 0), Vector3(34, 0, 0)]},
	# The same from the other side with the sword.
	&"sword_swing": {"Body": [Vector3(6, -50, -6), Vector3(16, 58, 8)], "Head": [Vector3(-4, 38, 0), Vector3(-10, -40, 0)],
			"ArmR": [Vector3(-54, -72, 0), Vector3(-72, 66, 0)], "ForeR": [Vector3(-26, 0, 0), Vector3(-8, 0, 0)],
			"Weapon": [Vector3(76, -14, 0), Vector3(66, 0, 0)], "ArmL": [Vector3(-10, 0, 30), Vector3(34, 0, 46)],
			"ForeL": [Vector3(-40, 0, 0), Vector3(-24, 0, 0)], "PlateHammer": [Vector3(100, 0, 0), Vector3(50, 0, 0)],
			"LegL": [Vector3(-30, 0, -6), Vector3(16, 0, -6)], "ShinL": [Vector3(26, 0, 0), Vector3(18, 0, 0)],
			"LegR": [Vector3(20, 0, 8), Vector3(-34, 0, 8)], "ShinR": [Vector3(22, 0, 0), Vector3(34, 0, 0)]},
	# Hammer and sword up together, and down together.
	&"both": {"Body": [Vector3(-24, 0, 0), Vector3(50, 0, 0)], "Head": [Vector3(18, 0, 0), Vector3(-32, 0, 0)],
			"ArmR": [Vector3(-168, 0, 12), Vector3(-66, 0, -6)], "ForeR": [Vector3(-42, 0, 0), Vector3(-8, 0, 0)],
			"Weapon": [Vector3(100, 0, 0), Vector3(62, 0, 0)], "ArmL": [Vector3(-166, 0, -12), Vector3(-74, 0, 6)],
			"ForeL": [Vector3(-40, 0, 0), Vector3(-10, 0, 0)], "PlateHammer": [Vector3(113, 0, 0), Vector3(44, 0, 0)],
			"LegL": [Vector3(-12, 0, -8), Vector3(-60, 0, -10)], "ShinL": [Vector3(12, 0, 0), Vector3(66, 0, 0)],
			"LegR": [Vector3(16, 0, 8), Vector3(20, 0, 10)], "ShinR": [Vector3(10, 0, 0), Vector3(52, 0, 0)]},
	# Low behind its sword, the point level at its hip; then all of it in one line behind that point.
	&"lunge": {"Body": [Vector3(16, -44, 0), Vector3(40, 34, 0)], "Head": [Vector3(-10, 38, 0), Vector3(-40, -26, 0)],
			"ArmR": [Vector3(40, 0, -16), Vector3(-100, 0, 0)], "ForeR": [Vector3(-100, 0, 0), Vector3(-4, 0, 0)],
			"Weapon": [Vector3(34, 42, 0), Vector3(54, -34, 0)], "ArmL": [Vector3(-50, -10, 0), Vector3(46, 0, 40)],
			"ForeL": [Vector3(-40, 0, 0), Vector3(-20, 0, 0)], "PlateHammer": [Vector3(150, 0, 0), Vector3(40, 0, 0)],
			"LegL": [Vector3(-52, 0, -6), Vector3(44, 0, -4)], "ShinL": [Vector3(56, 0, 0), Vector3(30, 0, 0)],
			"LegR": [Vector3(28, 0, 6), Vector3(-66, 0, 4)], "ShinR": [Vector3(52, 0, 0), Vector3(50, 0, 0)]},
	# Its sword is in the pillar up to where it holds it, and it pulls.
	&"impaled": {"Body": [Vector3(30, 30, 0), Vector3(30, 30, 0)], "Head": [Vector3(-40, -26, 0), Vector3(-40, -26, 0)],
			"ArmR": [Vector3(-100, 0, 0), Vector3(-100, 0, 0)], "ForeR": [Vector3(-4, 0, 0), Vector3(-4, 0, 0)],
			"Weapon": [Vector3(54, -34, 0), Vector3(54, -34, 0)], "ArmL": [Vector3(-70, -20, 0), Vector3(46, 0, 40)],
			"ForeL": [Vector3(-50, 0, 0), Vector3(-20, 0, 0)], "PlateHammer": [Vector3(150, 0, 0), Vector3(40, 0, 0)],
			"LegL": [Vector3(44, 0, -4), Vector3(44, 0, -4)], "ShinL": [Vector3(30, 0, 0), Vector3(30, 0, 0)],
			"LegR": [Vector3(-66, 0, 4), Vector3(-66, 0, 4)], "ShinR": [Vector3(50, 0, 0), Vector3(50, 0, 0)]},
	# The left hand shot out and closed round something, held up before its face.
	&"hold": {"Body": [Vector3(20, 30, 0), Vector3(-10, -14, 0)], "Head": [Vector3(-8, -20, 0), Vector3(6, 16, 0)],
			"ArmL": [Vector3(-58, 0, 22), Vector3(-104, -8, 0)], "ForeL": [Vector3(-60, 0, 0), Vector3(-26, 0, 0)],
			"ArmR": [Vector3(20, 0, -40), Vector3(26, 0, -46)], "ForeR": [Vector3(-30, 0, 0), Vector3(-24, 0, 0)],
			"Weapon": [Vector3(60, 0, 0), Vector3(56, 0, 0)],
			"WingL": [Vector3(0, 20, 10), Vector3(0, -10, 26)], "WingR": [Vector3(0, -20, -10), Vector3(0, 10, -26)],
			"LegL": [Vector3(-26, 0, -6), Vector3(-20, 0, -8)], "ShinL": [Vector3(34, 0, 0), Vector3(26, 0, 0)],
			"LegR": [Vector3(16, 0, 6), Vector3(18, 0, 8)], "ShinR": [Vector3(26, 0, 0), Vector3(18, 0, 0)]},
	# The sword lifted point down in both hands, and driven into the ground.
	&"plant": {"Body": [Vector3(-18, 0, 0), Vector3(36, 0, 0)], "Head": [Vector3(14, 0, 0), Vector3(-22, 0, 0)],
			"ArmR": [Vector3(-150, 26, 0), Vector3(-58, 22, 0)], "ForeR": [Vector3(-56, 0, 0), Vector3(-44, 0, 0)],
			"Weapon": [Vector3(300, 0, 0), Vector3(152, 0, 0)],
			"ArmL": [Vector3(-150, -28, 0), Vector3(-58, -26, 0)], "ForeL": [Vector3(-60, 0, 0), Vector3(-50, 0, 0)],
			"LegL": [Vector3(-12, 0, -8), Vector3(-56, 0, -8)], "ShinL": [Vector3(12, 0, 0), Vector3(62, 0, 0)],
			"LegR": [Vector3(14, 0, 8), Vector3(12, 0, 8)], "ShinR": [Vector3(12, 0, 0), Vector3(58, 0, 0)]},
	# Doubled over its breath, then thrown open in a roar.
	&"roar": {"Body": [Vector3(34, 0, 0), Vector3(-26, 0, 0)], "Head": [Vector3(30, 0, 0), Vector3(-42, 0, 0)],
			"ArmL": [Vector3(-26, -20, 0), Vector3(-30, 0, 72)], "ForeL": [Vector3(-84, 0, 0), Vector3(-34, 0, 0)],
			"ArmR": [Vector3(-26, 20, 0), Vector3(-30, 0, -72)], "ForeR": [Vector3(-60, 0, 0), Vector3(-20, 0, 0)],
			"Weapon": [Vector3(70, 0, 0), Vector3(48, 0, 0)],
			"LegL": [Vector3(-42, 0, -4), Vector3(-26, 0, -10)], "ShinL": [Vector3(58, 0, 0), Vector3(18, 0, 0)],
			"LegR": [Vector3(-8, 0, 4), Vector3(24, 0, 10)], "ShinR": [Vector3(58, 0, 0), Vector3(12, 0, 0)],
			"WingL": [Vector3(0, 40, -10), Vector3(0, -14, 30)], "WingR": [Vector3(0, -40, 10), Vector3(0, 14, -30)]},
	# Low and drawn back under raised wings, then stretched out along the dash.
	&"wings": {"Body": [Vector3(-22, 0, 0), Vector3(56, 0, 0)], "Head": [Vector3(10, 0, 0), Vector3(-44, 0, 0)],
			"WingL": [Vector3(0, -10, 40), Vector3(0, 52, -6)], "WingR": [Vector3(0, 10, -40), Vector3(0, -52, 6)],
			"ArmL": [Vector3(38, 0, 26), Vector3(52, 0, 16)], "ForeL": [Vector3(-54, 0, 0), Vector3(-10, 0, 0)],
			"ArmR": [Vector3(38, 0, -26), Vector3(52, 0, -16)], "ForeR": [Vector3(-54, 0, 0), Vector3(-10, 0, 0)],
			"Weapon": [Vector3(136, 0, 0), Vector3(60, 0, 0)],
			"LegL": [Vector3(-46, 0, -6), Vector3(36, 0, -4)], "ShinL": [Vector3(66, 0, 0), Vector3(24, 0, 0)],
			"LegR": [Vector3(-10, 0, 6), Vector3(50, 0, 4)], "ShinR": [Vector3(62, 0, 0), Vector3(30, 0, 0)]},
	# Up in the air under spread wings, fists already high.
	&"soar": {"Body": [Vector3(10, 0, 0), Vector3(10, 0, 0)], "Head": [Vector3(16, 0, 0), Vector3(16, 0, 0)],
			"WingL": [Vector3(0, -6, 14), Vector3(0, -6, 14)], "WingR": [Vector3(0, 6, -14), Vector3(0, 6, -14)],
			"ArmL": [Vector3(-40, 0, 52), Vector3(-40, 0, 52)], "ForeL": [Vector3(-48, 0, 0), Vector3(-48, 0, 0)],
			"ArmR": [Vector3(-40, 0, -52), Vector3(-40, 0, -52)], "ForeR": [Vector3(-48, 0, 0), Vector3(-48, 0, 0)],
			"Weapon": [Vector3(60, 0, 0), Vector3(60, 0, 0)],
			"LegL": [Vector3(-30, 0, -4), Vector3(-30, 0, -4)], "ShinL": [Vector3(62, 0, 0), Vector3(62, 0, 0)],
			"LegR": [Vector3(10, 0, 4), Vector3(10, 0, 4)], "ShinR": [Vector3(48, 0, 0), Vector3(48, 0, 0)]},
	# Its head sinks, and as it comes up again the breast is laid open.
	&"stare": {"Body": [Vector3(20, 0, 0), Vector3(-22, 0, 0)], "Head": [Vector3(34, 0, 0), Vector3(-10, 0, 0)],
			"ArmL": [Vector3(-34, 0, 34), Vector3(-34, 0, 78)], "ForeL": [Vector3(-60, 0, 0), Vector3(-26, 0, 0)],
			"ArmR": [Vector3(-34, 0, -34), Vector3(-34, 0, -78)], "ForeR": [Vector3(-60, 0, 0), Vector3(-26, 0, 0)],
			"Weapon": [Vector3(60, 0, 0), Vector3(50, 0, 0)],
			"WingL": [Vector3(0, 26, 6), Vector3(0, -12, 26)], "WingR": [Vector3(0, -26, -6), Vector3(0, 12, -26)],
			"LegL": [Vector3(-26, 0, -8), Vector3(-14, 0, -12)], "ShinL": [Vector3(36, 0, 0), Vector3(16, 0, 0)],
			"LegR": [Vector3(4, 0, 8), Vector3(14, 0, 12)], "ShinR": [Vector3(36, 0, 0), Vector3(12, 0, 0)]},
	# Down on one knee behind its sword.
	&"kneel": {"Body": [Vector3(38, 6, 0), Vector3(38, 6, 0)], "Head": [Vector3(26, 0, 0), Vector3(26, 0, 0)],
			"LegL": [Vector3(-104, 0, -10), Vector3(-104, 0, -10)], "ShinL": [Vector3(104, 0, 0), Vector3(104, 0, 0)],
			"LegR": [Vector3(6, 0, 6), Vector3(6, 0, 6)], "ShinR": [Vector3(88, 0, 0), Vector3(88, 0, 0)],
			"ArmR": [Vector3(-84, 10, 0), Vector3(-84, 10, 0)], "ForeR": [Vector3(-22, 0, 0), Vector3(-22, 0, 0)],
			"Weapon": [Vector3(156, 0, 0), Vector3(156, 0, 0)],
			"ArmL": [Vector3(-46, 0, 6), Vector3(-46, 0, 6)], "ForeL": [Vector3(-36, 0, 0), Vector3(-36, 0, 0)],
			"WingL": [Vector3(0, 46, -34), Vector3(0, 46, -34)], "WingR": [Vector3(0, -46, 34), Vector3(0, -46, 34)]},
	# The left arm wound back behind it with the sword let hang, then the chain flung out off its shoulder.
	&"throw": {"Body": [Vector3(-8, 46, 0), Vector3(22, -34, 0)], "Head": [Vector3(4, -36, 0), Vector3(-14, 26, 0)],
			"ArmL": [Vector3(66, 0, 34), Vector3(-96, 0, 0)], "ForeL": [Vector3(-72, 0, 0), Vector3(-2, 0, 0)],
			"ArmR": [Vector3(26, 0, -34), Vector3(34, 0, -26)], "ForeR": [Vector3(-24, 0, 0), Vector3(-38, 0, 0)],
			"Weapon": [Vector3(54, 0, 0), Vector3(30, 0, 0)], "LegL": [Vector3(26, 0, -4), Vector3(-44, 0, -4)],
			"ShinL": [Vector3(14, 0, 0), Vector3(40, 0, 0)], "LegR": [Vector3(-22, 0, 4), Vector3(30, 0, 4)],
			"ShinR": [Vector3(20, 0, 0), Vector3(18, 0, 0)]},
	# Its claw goes up to the sun, shuts on it, and drags it down on the ground at its feet.
	&"sun_in": {"Body": [Vector3(-20, 24, 0), Vector3(56, -24, 0)], "Head": [Vector3(-32, -16, 0), Vector3(-34, 18, 0)],
			"ArmL": [Vector3(-164, 0, 4), Vector3(-78, 0, -4)], "ForeL": [Vector3(-14, 0, 0), Vector3(-6, 0, 0)],
			"HandL": [Vector3(-14, 0, 0), Vector3(24, 0, 0)], "ArmR": [Vector3(30, 0, -34), Vector3(34, 0, -44)],
			"ForeR": [Vector3(-20, 0, 0), Vector3(-16, 0, 0)], "Weapon": [Vector3(165, 0, 0), Vector3(78, 0, 0)],
			"LegL": [Vector3(-10, 0, -6), Vector3(-68, 0, -10)], "ShinL": [Vector3(8, 0, 0), Vector3(80, 0, 0)],
			"LegR": [Vector3(14, 0, 8), Vector3(-14, 0, 12)], "ShinR": [Vector3(10, 0, 0), Vector3(82, 0, 0)]},
	# The fist shut against its breast, wound up behind it; then the whole arm flung out to its left, palm first.
	&"sun_out": {"Body": [Vector3(26, -42, -4), Vector3(-14, 44, 4)], "Head": [Vector3(4, 34, 0), Vector3(-16, -24, 0)],
			"ArmL": [Vector3(-64, -58, 0), Vector3(-86, 40, 14)], "ForeL": [Vector3(-92, 0, 0), Vector3(-4, 0, 0)],
			"HandL": [Vector3(34, 0, 0), Vector3(-62, 0, 0)], "ArmR": [Vector3(18, -10, -28), Vector3(28, 0, -54)],
			"ForeR": [Vector3(-22, 0, 0), Vector3(-14, 0, 0)], "Weapon": [Vector3(134, 0, 0), Vector3(156, 0, 0)],
			"LegL": [Vector3(-38, 0, -6), Vector3(-34, 0, -16)], "ShinL": [Vector3(52, 0, 0), Vector3(26, 0, 0)],
			"LegR": [Vector3(-8, 0, 8), Vector3(26, 0, 14)], "ShinR": [Vector3(48, 0, 0), Vector3(14, 0, 0)]},
	# Its claw hooked into the air over its head, and it rips that open, down and out to its left.
	&"pry": {"Body": [Vector3(16, -6, 0), Vector3(24, 34, 0)], "Head": [Vector3(-14, 10, 0), Vector3(-38, -26, 0)],
			"ArmL": [Vector3(-112, -6, 0), Vector3(-52, 44, 20)], "ForeL": [Vector3(-44, 0, 0), Vector3(-22, 0, 0)],
			"HandL": [Vector3(26, 0, 0), Vector3(10, 0, 0)], "ArmR": [Vector3(20, 0, -40), Vector3(30, 0, -50)],
			"ForeR": [Vector3(-20, 0, 0), Vector3(-16, 0, 0)], "Weapon": [Vector3(137, 0, 0), Vector3(116, 0, 0)],
			"LegL": [Vector3(-34, 0, -8), Vector3(-20, 0, -12)], "ShinL": [Vector3(42, 0, 0), Vector3(20, 0, 0)],
			"LegR": [Vector3(14, 0, 10), Vector3(24, 0, 10)], "ShinR": [Vector3(30, 0, 0), Vector3(20, 0, 0)]},
	# Low, its palm over the ground, it stirs what is under it round and round; then tears all of it up into the air.
	&"erupt": {"Body": [Vector3(40, -12, 0), Vector3(-24, 16, 0)], "Head": [Vector3(-26, 8, 0), Vector3(-30, -8, 0)],
			"ArmL": [Vector3(-76, -6, 0), Vector3(-162, 0, 14)], "ForeL": [Vector3(-18, 0, 0), Vector3(-10, 0, 0)],
			"HandL": [Vector3(-34, 0, 0), Vector3(-24, 0, 0)], "ArmR": [Vector3(22, 0, -44), Vector3(24, 0, -40)],
			"ForeR": [Vector3(-22, 0, 0), Vector3(-14, 0, 0)], "Weapon": [Vector3(112, 0, 0), Vector3(170, 0, 0)],
			"LegL": [Vector3(-62, 0, -18), Vector3(-16, 0, -14)], "ShinL": [Vector3(78, 0, 0), Vector3(12, 0, 0)],
			"LegR": [Vector3(-36, 0, 18), Vector3(12, 0, 14)], "ShinR": [Vector3(80, 0, 0), Vector3(10, 0, 0)]},
	# The sword laid back over its shoulder, the claw wound up low behind it; then the chains flung out of the open hand.
	&"cast_net": {"Body": [Vector3(8, 52, 0), Vector3(30, -38, 0)], "Head": [Vector3(-6, -42, 0), Vector3(-28, 30, 0)],
			"ArmL": [Vector3(44, 30, 26), Vector3(-102, -6, 0)], "ForeL": [Vector3(-64, 0, 0), Vector3(-2, 0, 0)],
			"HandL": [Vector3(40, 0, 0), Vector3(-26, 0, 0)], "ArmR": [Vector3(-30, 0, -26), Vector3(-34, 0, -30)],
			"ForeR": [Vector3(-98, 0, 0), Vector3(-96, 0, 0)], "Weapon": [Vector3(330, 0, 0), Vector3(310, 0, 0)],
			"LegL": [Vector3(22, 0, -6), Vector3(-54, 0, -8)], "ShinL": [Vector3(26, 0, 0), Vector3(46, 0, 0)],
			"LegR": [Vector3(-36, 0, 8), Vector3(32, 0, 8)], "ShinR": [Vector3(44, 0, 0), Vector3(20, 0, 0)]},
	# The sword still behind it in the ground, all its back turned into it; then torn up out of there past its head.
	&"drag_cut": {"Body": [Vector3(26, -44, 0), Vector3(-12, 34, 0)], "Head": [Vector3(-22, 36, 0), Vector3(-6, -28, 0)],
			"ArmR": [Vector3(42, 0, -22), Vector3(-122, 0, 6)], "ForeR": [Vector3(-18, 0, 0), Vector3(-8, 0, 0)],
			"Weapon": [Vector3(100, 0, 0), Vector3(102, 0, 0)], "ArmL": [Vector3(-72, -10, 10), Vector3(40, 0, 44)],
			"ForeL": [Vector3(-40, 0, 0), Vector3(-30, 0, 0)], "HandL": [Vector3(-30, 0, 0), Vector3(-10, 0, 0)],
			"LegL": [Vector3(-56, 0, -8), Vector3(-30, 0, -8)], "ShinL": [Vector3(62, 0, 0), Vector3(22, 0, 0)],
			"LegR": [Vector3(20, 0, 10), Vector3(28, 0, 8)], "ShinR": [Vector3(48, 0, 0), Vector3(14, 0, 0)]},
	# Four fingers straight as a spear over its head, and driven into the ground up to the wrist.
	&"dig": {"Body": [Vector3(-22, 28, 0), Vector3(54, -26, 0)], "Head": [Vector3(10, -24, 0), Vector3(-34, 20, 0)],
			"ArmL": [Vector3(-160, 0, 12), Vector3(-78, 0, -4)], "ForeL": [Vector3(-52, 0, 0), Vector3(-4, 0, 0)],
			"HandL": [Vector3(10, 0, 0), Vector3(14, 0, 0)], "ArmR": [Vector3(26, 0, -36), Vector3(34, 0, -46)],
			"ForeR": [Vector3(-22, 0, 0), Vector3(-16, 0, 0)], "Weapon": [Vector3(172, 0, 0), Vector3(80, 0, 0)],
			"LegL": [Vector3(-8, 0, -6), Vector3(-74, 0, -8)], "ShinL": [Vector3(14, 0, 0), Vector3(84, 0, 0)],
			"LegR": [Vector3(16, 0, 8), Vector3(4, 0, 10)], "ShinR": [Vector3(14, 0, 0), Vector3(76, 0, 0)]},
	# Its claw shut on what it has hold of down there, and it wrenches that out sideways.
	&"rend": {"Body": [Vector3(56, -38, 0), Vector3(0, 46, 0)], "Head": [Vector3(-30, 28, 0), Vector3(-20, -30, 0)],
			"ArmL": [Vector3(-72, -16, 0), Vector3(-94, 42, 16)], "ForeL": [Vector3(-8, 0, 0), Vector3(-24, 0, 0)],
			"HandL": [Vector3(24, 0, 0), Vector3(-20, 0, 0)], "ArmR": [Vector3(34, 0, -46), Vector3(26, 0, -50)],
			"ForeR": [Vector3(-16, 0, 0), Vector3(-18, 0, 0)], "Weapon": [Vector3(78, 0, 0), Vector3(144, 0, 0)],
			"LegL": [Vector3(-70, 0, -10), Vector3(-24, 0, -14)], "ShinL": [Vector3(84, 0, 0), Vector3(24, 0, 0)],
			"LegR": [Vector3(-10, 0, 12), Vector3(24, 0, 12)], "ShinR": [Vector3(82, 0, 0), Vector3(18, 0, 0)]},
	# Down on its haunches, its palm on its own shadow.
	&"sink": {"Body": [Vector3(58, -10, 0), Vector3(62, -10, 0)], "Head": [Vector3(-20, 8, 0), Vector3(-10, 8, 0)],
			"ArmL": [Vector3(-78, 0, 4), Vector3(-80, 0, 4)], "ForeL": [Vector3(-12, 0, 0), Vector3(-12, 0, 0)],
			"HandL": [Vector3(-52, 0, 0), Vector3(-52, 0, 0)], "ArmR": [Vector3(36, 0, -48), Vector3(36, 0, -48)],
			"ForeR": [Vector3(-20, 0, 0), Vector3(-20, 0, 0)], "Weapon": [Vector3(80, 0, 0), Vector3(78, 0, 0)],
			"LegL": [Vector3(-88, 0, -12), Vector3(-94, 0, -12)], "ShinL": [Vector3(104, 0, 0), Vector3(110, 0, 0)],
			"LegR": [Vector3(-40, 0, 12), Vector3(-46, 0, 12)], "ShinR": [Vector3(104, 0, 0), Vector3(110, 0, 0)]},
	# Its claw drawn back out to its left, fingers hooked, then torn across all that is before it.
	&"rake": {"Body": [Vector3(12, 54, 6), Vector3(26, -58, -8)], "Head": [Vector3(-12, -44, 0), Vector3(-20, 44, 0)],
			"ArmL": [Vector3(-74, 64, 10), Vector3(-76, -52, 0)], "ForeL": [Vector3(-48, 0, 0), Vector3(-8, 0, 0)],
			"HandL": [Vector3(-30, 0, 0), Vector3(28, 0, 0)], "ArmR": [Vector3(24, 0, -30), Vector3(38, 0, -52)],
			"ForeR": [Vector3(-24, 0, 0), Vector3(-14, 0, 0)], "Weapon": [Vector3(142, 0, 0), Vector3(104, 0, 0)],
			"LegL": [Vector3(18, 0, -8), Vector3(-42, 0, -8)], "ShinL": [Vector3(34, 0, 0), Vector3(44, 0, 0)],
			"LegR": [Vector3(-40, 0, 8), Vector3(22, 0, 8)], "ShinR": [Vector3(44, 0, 0), Vector3(22, 0, 0)]},
	# Wound the other way round behind its own arm, and out of that the back of the claw.
	&"backhand": {"Body": [Vector3(22, -60, -8), Vector3(8, 56, 8)], "Head": [Vector3(-16, 46, 0), Vector3(-14, -42, 0)],
			"ArmL": [Vector3(-70, -62, 0), Vector3(-84, 54, 0)], "ForeL": [Vector3(-80, 0, 0), Vector3(-4, 0, 0)],
			"HandL": [Vector3(36, 0, 0), Vector3(-34, 0, 0)], "ArmR": [Vector3(30, 0, -46), Vector3(26, 0, -40)],
			"ForeR": [Vector3(-20, 0, 0), Vector3(-20, 0, 0)], "Weapon": [Vector3(122, 0, 0), Vector3(140, 0, 0)],
			"LegL": [Vector3(-44, 0, -8), Vector3(20, 0, -10)], "ShinL": [Vector3(50, 0, 0), Vector3(26, 0, 0)],
			"LegR": [Vector3(16, 0, 8), Vector3(-40, 0, 10)], "ShinR": [Vector3(40, 0, 0), Vector3(42, 0, 0)]},
	# Up on its toes with the claw spread over its head, then the flat of it on whoever is there.
	&"claw_slam": {"Body": [Vector3(-26, 18, 0), Vector3(58, -20, 0)], "Head": [Vector3(24, -14, 0), Vector3(-36, 14, 0)],
			"ArmL": [Vector3(-170, 0, 8), Vector3(-80, 0, -2)], "ForeL": [Vector3(-44, 0, 0), Vector3(-4, 0, 0)],
			"HandL": [Vector3(-30, 0, 0), Vector3(-46, 0, 0)], "ArmR": [Vector3(30, 0, -40), Vector3(36, 0, -50)],
			"ForeR": [Vector3(-24, 0, 0), Vector3(-16, 0, 0)], "Weapon": [Vector3(172, 0, 0), Vector3(76, 0, 0)],
			"LegL": [Vector3(-14, 0, -8), Vector3(-66, 0, -12)], "ShinL": [Vector3(10, 0, 0), Vector3(78, 0, 0)],
			"LegR": [Vector3(18, 0, 8), Vector3(-22, 0, 12)], "ShinR": [Vector3(10, 0, 0), Vector3(84, 0, 0)]},
	# High on spread wings with its claws drawn back and its knees up, then down on whoever is under it.
	&"dive": {"Body": [Vector3(-18, 0, 0), Vector3(62, 0, 0)], "Head": [Vector3(34, 0, 0), Vector3(-46, 0, 0)],
			"ArmL": [Vector3(-150, 0, 40), Vector3(-84, 0, 14)], "ForeL": [Vector3(-78, 0, 0), Vector3(-10, 0, 0)],
			"ArmR": [Vector3(-150, 0, -40), Vector3(-84, 0, -14)], "ForeR": [Vector3(-64, 0, 0), Vector3(-10, 0, 0)],
			"Weapon": [Vector3(70, 0, 0), Vector3(12, 40, 0)], "WingL": [Vector3(0, -14, 44), Vector3(0, 40, 28)],
			"WingR": [Vector3(0, 14, -44), Vector3(0, -40, -28)], "LegL": [Vector3(-72, 0, -10), Vector3(-78, 0, -16)],
			"ShinL": [Vector3(92, 0, 0), Vector3(92, 0, 0)], "LegR": [Vector3(-50, 0, 10), Vector3(-58, 0, 16)],
			"ShinR": [Vector3(88, 0, 0), Vector3(96, 0, 0)]},
	# Shut round the light in its breast; then up to its whole height with the sword to the sky, and down with all of it.
	&"doom": {"Body": [Vector3(-26, 0, 0), Vector3(48, 0, 0)], "Head": [Vector3(-18, 0, 0), Vector3(-24, 0, 0)],
			"ArmR": [Vector3(-172, 18, 0), Vector3(-58, 22, 0)], "ForeR": [Vector3(-10, 0, 0), Vector3(-44, 0, 0)],
			"Weapon": [Vector3(126, 0, 0), Vector3(152, 0, 0)], "ArmL": [Vector3(-168, -20, 0), Vector3(-58, -26, 0)],
			"ForeL": [Vector3(-16, 0, 0), Vector3(-50, 0, 0)], "WingL": [Vector3(0, -26, 40), Vector3(0, 44, -14)],
			"WingR": [Vector3(0, 26, -40), Vector3(0, -44, 14)], "LegL": [Vector3(-8, 0, -8), Vector3(-70, 0, -10)],
			"ShinL": [Vector3(6, 0, 0), Vector3(84, 0, 0)], "LegR": [Vector3(10, 0, 8), Vector3(-6, 0, 10)],
			"ShinR": [Vector3(6, 0, 0), Vector3(82, 0, 0)]},
	# It draws its wings round itself and sinks into them.
	&"shroud": {"Body": [Vector3(44, 0, 0), Vector3(50, 0, 0)], "Head": [Vector3(38, 0, 0), Vector3(40, 0, 0)],
			"ArmL": [Vector3(-58, -46, 0), Vector3(-58, -46, 0)], "ForeL": [Vector3(-104, 0, 0), Vector3(-104, 0, 0)],
			"ArmR": [Vector3(-20, 20, 0), Vector3(-20, 20, 0)], "ForeR": [Vector3(-60, 0, 0), Vector3(-60, 0, 0)],
			"Weapon": [Vector3(96, 0, 0), Vector3(96, 0, 0)], "WingL": [Vector3(0, -74, -6), Vector3(0, -80, -10)],
			"WingR": [Vector3(0, 74, 6), Vector3(0, 80, 10)], "LegL": [Vector3(-66, 0, -6), Vector3(-70, 0, -6)],
			"ShinL": [Vector3(88, 0, 0), Vector3(94, 0, 0)], "LegR": [Vector3(-40, 0, 6), Vector3(-44, 0, 6)],
			"ShinR": [Vector3(90, 0, 0), Vector3(94, 0, 0)]},
	# Out of the dark, all along its left arm.
	&"snatch": {"Body": [Vector3(20, 40, 0), Vector3(40, -40, 0)], "Head": [Vector3(-10, -30, 0), Vector3(-34, 34, 0)],
			"ArmL": [Vector3(-20, 0, 60), Vector3(-104, 0, -6)], "ForeL": [Vector3(-90, 0, 0), Vector3(-2, 0, 0)],
			"ArmR": [Vector3(20, 0, -40), Vector3(44, 0, -30)], "ForeR": [Vector3(-30, 0, 0), Vector3(-20, 0, 0)],
			"Weapon": [Vector3(50, 0, 0), Vector3(56, 0, 0)], "WingL": [Vector3(0, 10, 34), Vector3(0, 48, 4)],
			"WingR": [Vector3(0, -10, -34), Vector3(0, -48, -4)], "LegL": [Vector3(-40, 0, -6), Vector3(-62, 0, -6)],
			"ShinL": [Vector3(56, 0, 0), Vector3(50, 0, 0)], "LegR": [Vector3(10, 0, 6), Vector3(40, 0, 6)],
			"ShinR": [Vector3(50, 0, 0), Vector3(24, 0, 0)]},
}
## What the whole body does with a pose, round its hips: [metres it is moved (x, y up, z ahead) wound up, the same as the
## blow lands, degrees it leans over wound up, the same as the blow lands].
const STEPS: Dictionary[StringName, Array] = {
	&"strike": [Vector3(0.0, 0.15, -0.5), Vector3(0.0, 0.0, 0.9), Vector3(-7, 0, 0), Vector3(9, 0, 0)],
	&"sweep": [Vector3(-0.2, 0.0, -0.4), Vector3(0.2, 0.0, 0.6), Vector3(-3, 0, -5), Vector3(6, 0, 6)],
	&"slam": [Vector3(0.0, 0.25, -0.3), Vector3(0.0, 0.0, 0.5), Vector3(-8, 0, 0), Vector3(8, 0, 0)],
	&"throw": [Vector3(-0.1, 0.0, -0.5), Vector3(0.1, 0.0, 0.7), Vector3(-5, 0, 5), Vector3(8, 0, -4)],
	&"hammer": [Vector3(0, 0.15, -0.4), Vector3(0, 0, 0.8), Vector3(-7, 0, 0), Vector3(9, 0, 0)],
	&"hammer_swing": [Vector3(0.2, 0, -0.4), Vector3(-0.2, 0, 0.6), Vector3(-3, 0, 5), Vector3(6, 0, -6)],
	&"sword_swing": [Vector3(-0.2, 0, -0.4), Vector3(0.2, 0, 0.6), Vector3(-3, 0, -5), Vector3(6, 0, 6)],
	&"both": [Vector3(0, 0.2, -0.5), Vector3(0, 0, 0.9), Vector3(-8, 0, 0), Vector3(10, 0, 0)],
	&"lunge": [Vector3(0, 0, -0.7), Vector3(0, 0, 1.0), Vector3(-4, 0, 0), Vector3(14, 0, 0)],
	&"impaled": [Vector3(0, 0, 0.3), Vector3(0, 0, 1.0), Vector3(8, 0, 0), Vector3(14, 0, 0)],
	&"plant": [Vector3(0.0, 0.3, -0.2), Vector3(0.0, 0.0, 0.2), Vector3(-6, 0, 0), Vector3(6, 0, 0)],
	&"wings": [Vector3(0.0, 0.0, -0.6), Vector3(0.0, 0.0, 0.4), Vector3(-6, 0, 0), Vector3(20, 0, 0)],
	&"roar": [Vector3(0.0, 0.0, -0.2), Vector3(0.0, 0.0, 0.3), Vector3(4, 0, 0), Vector3(-6, 0, 0)],
	&"sun_in": [Vector3(0, 0.3, -0.2), Vector3(0, 0, 0.6), Vector3(-8, 0, 0), Vector3(8, 0, 0)],
	&"sun_out": [Vector3(0.2, 0, -0.3), Vector3(-0.1, 0.1, 0.5), Vector3(4, 0, 5), Vector3(-6, 0, -5)],
	&"pry": [Vector3(0, 0, 0.2), Vector3(0, 0, 0.7), Vector3(2, 0, 0), Vector3(6, 0, 0)],
	&"erupt": [Vector3(0, 0, -0.2), Vector3(0, 0.3, 0.1), Vector3(4, 0, 0), Vector3(-8, 0, 0)],
	&"drag_cut": [Vector3(-0.1, 0, -0.6), Vector3(0.1, 0.1, 1.0), Vector3(4, 0, -4), Vector3(-4, 0, 4)],
	&"dig": [Vector3(0, 0.3, -0.4), Vector3(0, 0, 0.7), Vector3(-7, 0, 0), Vector3(9, 0, 0)],
	&"rend": [Vector3(0, 0, 0.5), Vector3(0.1, 0.1, -0.3), Vector3(8, 0, 4), Vector3(-6, 0, -6)],
	&"sink": [Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3(6, 0, 0), Vector3(8, 0, 0)],
	&"rake": [Vector3(0.2, 0, -0.5), Vector3(-0.2, 0, 0.9), Vector3(-3, 0, 6), Vector3(8, 0, -7)],
	&"backhand": [Vector3(-0.2, 0, -0.3), Vector3(0.2, 0, 0.8), Vector3(2, 0, -6), Vector3(5, 0, 7)],
	&"claw_slam": [Vector3(0, 0.4, -0.4), Vector3(0, 0, 0.9), Vector3(-9, 0, 0), Vector3(10, 0, 0)],
	&"cast_net": [Vector3(0, 0, -0.6), Vector3(0, 0, 0.9), Vector3(4, 0, 0), Vector3(8, 0, 0)],
	&"dive": [Vector3(0, 0.3, -0.4), Vector3(0, 0, 0.5), Vector3(-10, 0, 0), Vector3(16, 0, 0)],
	&"doom": [Vector3(0, 0.35, -0.2), Vector3(0, 0, 0.4), Vector3(-8, 0, 0), Vector3(10, 0, 0)],
	&"snatch": [Vector3(0, 0, -0.6), Vector3(0, 0, 1.2), Vector3(4, 0, 0), Vector3(12, 0, 0)],
}
## Poses thrown a moment early, so that the steel is down as the ground is hit.
const THROWN_EARLY: Array[StringName] = [&"strike", &"sweep", &"slam", &"throw", &"plant", &"sun_in", &"sun_out", &"erupt",
		&"cast_net", &"dive", &"doom", &"hammer", &"hammer_swing", &"sword_swing", &"both", &"pry", &"dig", &"rend", &"rake", &"backhand", &"claw_slam",
		&"drag_cut"]
## Blows that stop for an instant as they bite.
const HEAVY: Array[StringName] = [&"strike", &"slam", &"plant", &"sun_in", &"dive", &"doom", &"hammer", &"both", &"dig", &"claw_slam"]
## What its left arm does otherwise with the hammer in its hand.
const WITH_HAMMER: Dictionary[StringName, Dictionary] = {
	&"strike": {"ArmL": [Vector3(-14, 0, 36), Vector3(30, 0, 40)], "ForeL": [Vector3(-40, 0, 0), Vector3(-24, 0, 0)],
			"PlateHammer": [Vector3(120, 0, 0), Vector3(40, 0, 0)]},
	&"sweep": {"PlateHammer": [Vector3(110, 0, 0), Vector3(40, 0, 0)]},
}
## Long wind-ups that go through another pose first, and the share of the wind-up that is over by then.
const FIRST: Dictionary[StringName, Dictionary] = {
	&"doom": {"Body": Vector3(52, 0, 0), "Head": Vector3(36, 0, 0), "ArmR": Vector3(-30, 34, 0), "ForeR": Vector3(-66, 0, 0),
			"Weapon": Vector3(98, 0, 0), "ArmL": Vector3(-62, -48, 0), "ForeL": Vector3(-100, 0, 0), "WingL": Vector3(0, -62, -4),
			"WingR": Vector3(0, 62, 4), "LegL": Vector3(-62, 0, -8), "ShinL": Vector3(82, 0, 0), "LegR": Vector3(-36, 0, 8),
			"ShinR": Vector3(84, 0, 0)},
	&"pry": {"Body": Vector3(-14, -26, 0), "Head": Vector3(-20, 18, 0), "ArmL": Vector3(-160, -22, 0), "ForeL": Vector3(-14, 0, 0),
			"HandL": Vector3(-20, 0, 0), "ArmR": Vector3(24, 0, -34), "ForeR": Vector3(-20, 0, 0), "Weapon": Vector3(162, 0, 0),
			"LegL": Vector3(-14, 0, -8), "ShinL": Vector3(12, 0, 0), "LegR": Vector3(12, 0, 8), "ShinR": Vector3(12, 0, 0)},
}
const FIRST_TILL := 0.5
## What a wind-up does over and over: how many times, and the degrees each part goes to and fro by.
const WORKS: Dictionary[StringName, Array] = {
	&"erupt": [3.0, {"ArmL": Vector3(15, 0, 0), "Body": Vector3(3, 0, 0), "Head": Vector3(-3, 0, 0)},
			{"ArmL": Vector3(0, 26, 0), "Body": Vector3(0, 7, 3), "HandL": Vector3(0, 0, 12)}],
	&"pry": [3.5, {"Body": Vector3(-6, 0, 0), "ArmL": Vector3(12, 6, 0), "ForeL": Vector3(-8, 0, 0)}],
	&"sun_in": [2.5, {"Body": Vector3(-4, 0, 0), "ArmL": Vector3(9, 0, 0), "ForeL": Vector3(-14, 0, 0)}],
	&"rend": [3.0, {"Body": Vector3(-7, 4, 0), "ArmL": Vector3(5, 0, 0), "ForeL": Vector3(-9, 0, 0)}],
}
## How far its left claw is shut (0 open, 1 a fist, below 0 bent back) half way through a wind-up, at the end of it and as
## the blow lands; and in a pose that has none of its own.
const GRIPS: Dictionary[StringName, Vector3] = {
	&"sun_in": Vector3(-0.3, 0.95, 1.0), &"sun_out": Vector3(0.9, 1.0, -0.35), &"pry": Vector3(-0.2, 0.55, 0.3), &"erupt": Vector3(-0.25, 0.1, 0.35),
	&"dig": Vector3(0.0, 0.05, 0.1), &"rend": Vector3(0.7, 1.0, 0.4), &"cast_net": Vector3(0.8, 1.0, -0.3), &"throw": Vector3(0.8, 1.0, 0.9),
	&"sink": Vector3(-0.2, -0.25, -0.2), &"drag_cut": Vector3(-0.1, 0.0, 0.5), &"sword_swing": Vector3(0.2, 0.3, 0.2), &"rake": Vector3(0.1, 0.35, 0.45), &"backhand": Vector3(0.6, 0.7, 0.1),
	&"claw_slam": Vector3(-0.3, -0.25, -0.15),
}
const GRIP_PLAIN := Vector3(0.9, 1.0, 1.0)
## Blows that carry it over the ground.
const RUSHES: Array[StringName] = [&"lunge", &"wings"]
## Sweeps that go all the way round, and it with them, and the seconds that takes.
const WHIRLS: Array[StringName] = [&"sweep"]
const WHIRL_TIME := 0.4
## Between two moves, by stage: the wall of armour, the priest with the rite in his raised hand and the sword trailing after him, the thing that came out of it.
const STANCES: Array[Dictionary] = [
	{"Body": Vector3(6, -8, 0), "Head": Vector3(-4, 8, 0), "ArmR": Vector3(-10, 0, -14), "ForeR": Vector3(-26, 0, 0),
			"Weapon": Vector3(48, 0, 0), "ArmL": Vector3(-6, 0, 20), "ForeL": Vector3(-34, 0, 0), "PlateHammer": Vector3(74, 0, 0),
			"LegL": Vector3(-14, 0, -5), "ShinL": Vector3(14, 0, 0), "LegR": Vector3(12, 0, 5), "ShinR": Vector3(12, 0, 0)},
	{"Body": Vector3(12, -20, 0), "Head": Vector3(-2, 18, 0), "ArmR": Vector3(24, 0, -26), "ForeR": Vector3(-16, 0, 0),
			"Weapon": Vector3(134, 0, 0), "ArmL": Vector3(-42, 0, 14), "ForeL": Vector3(-78, 0, 0), "HandL": Vector3(-24, 165, 0),
			"LegL": Vector3(-26, 0, -6), "ShinL": Vector3(26, 0, 0), "LegR": Vector3(14, 0, 6), "ShinR": Vector3(16, 0, 0)},
	{"Body": Vector3(24, 0, 0), "Head": Vector3(-24, 0, 0), "ArmR": Vector3(4, 0, -22), "ForeR": Vector3(-30, 0, 0),
			"Weapon": Vector3(34, 0, 0), "ArmL": Vector3(-16, 0, 18), "ForeL": Vector3(-26, 0, 0),
			"LegL": Vector3(-30, 0, -8), "ShinL": Vector3(38, 0, 0), "LegR": Vector3(8, 0, 8), "ShinR": Vector3(36, 0, 0),
			"WingL": Vector3(0, 34, -6), "WingR": Vector3(0, -34, 6)},
]
## What it goes through outside of its moves: bent under armour that is giving way, and thrown open as it is rid of it.
const ACTS: Dictionary[StringName, Dictionary] = {
	&"strain": {"Body": Vector3(40, 0, 0), "Head": Vector3(24, 0, 0), "ArmL": Vector3(-40, -30, 0), "ForeL": Vector3(-92, 0, 0),
			"ArmR": Vector3(-78, 8, 0), "ForeR": Vector3(-24, 0, 0), "Weapon": Vector3(146, 0, 0),
			"LegL": Vector3(-58, 0, -8), "ShinL": Vector3(74, 0, 0), "LegR": Vector3(-2, 0, 8), "ShinR": Vector3(66, 0, 0)},
	&"burst": {"Body": Vector3(-28, 0, 0), "Head": Vector3(-40, 0, 0), "ArmL": Vector3(-36, 0, 80), "ForeL": Vector3(-30, 0, 0),
			"ArmR": Vector3(-36, 0, -80), "ForeR": Vector3(-16, 0, 0), "Weapon": Vector3(46, 0, 0),
			"LegL": Vector3(-24, 0, -10), "ShinL": Vector3(18, 0, 0), "LegR": Vector3(20, 0, 10), "ShinR": Vector3(14, 0, 0)},
	# How it dies. The blow goes through it.
	&"struck": {"Body": Vector3(-30, 14, 0), "Head": Vector3(-34, -10, 8), "ArmL": Vector3(-20, 0, 64), "ForeL": Vector3(-22, 0, 0),
			"ArmR": Vector3(12, 0, -48), "ForeR": Vector3(-14, 0, 0), "Weapon": Vector3(30, 0, 0),
			"LegL": Vector3(-30, 0, -8), "ShinL": Vector3(22, 0, 0), "LegR": Vector3(26, 0, 8), "ShinR": Vector3(20, 0, 0),
			"WingL": Vector3(0, -16, 24), "WingR": Vector3(0, 16, -24)},
	# Its knees give, the sword is all that holds it up.
	&"broken": {"Body": Vector3(42, 4, 0), "Head": Vector3(30, 0, 6), "ArmR": Vector3(-92, 12, 0), "ForeR": Vector3(-20, 0, 0),
			"Weapon": Vector3(150, 0, 0), "ArmL": Vector3(-22, 0, 10), "ForeL": Vector3(-26, 0, 0),
			"LegL": Vector3(-6, 0, -10), "ShinL": Vector3(94, 0, 0), "LegR": Vector3(2, 0, 10), "ShinR": Vector3(90, 0, 0),
			"WingL": Vector3(0, 40, -30), "WingR": Vector3(0, -40, 30)},
	# It looks up once more, and its hand goes out.
	&"grasp": {"Body": Vector3(14, -14, 0), "Head": Vector3(-26, 10, 0), "ArmR": Vector3(-70, 12, 0), "ForeR": Vector3(-34, 0, 0),
			"Weapon": Vector3(140, 0, 0), "ArmL": Vector3(-104, -8, 0), "ForeL": Vector3(-8, 0, 0),
			"LegL": Vector3(-4, 0, -10), "ShinL": Vector3(92, 0, 0), "LegR": Vector3(4, 0, 10), "ShinR": Vector3(88, 0, 0),
			"WingL": Vector3(0, 20, 4), "WingR": Vector3(0, -20, -4)},
	# Over on its face, wings over it.
	&"fallen": {"Body": Vector3(98, -6, 4), "Head": Vector3(-14, 24, 0), "ArmR": Vector3(-150, 0, -26), "ForeR": Vector3(-16, 0, 0),
			"Weapon": Vector3(76, 24, 60), "ArmL": Vector3(-162, 0, 22), "ForeL": Vector3(-10, 0, 0),
			"LegL": Vector3(16, 0, -12), "ShinL": Vector3(80, 0, 0), "LegR": Vector3(20, 0, 12), "ShinR": Vector3(76, 0, 0),
			"WingL": Vector3(0, -24, -16), "WingR": Vector3(0, 24, 16)},
}
## Degrees its trunk shakes by in each.
const SHAKES: Dictionary[StringName, float] = {&"strain": 3.0, &"struck": 2.2, &"broken": 1.8, &"grasp": 2.6, &"fallen": 0.0}
## Where the whole body goes as it dies: metres it is moved, degrees it leans over.
const DEATH_STEPS: Dictionary[StringName, Array] = {
	&"struck": [Vector3(0.0, 0.0, -0.9), Vector3(-10, 0, 0)], &"broken": [Vector3(0.0, 0.0, -0.5), Vector3(0, 0, 0)],
	&"grasp": [Vector3(0.0, 0.0, -0.4), Vector3(2, 0, 0)], &"fallen": [Vector3(0.0, 0.0, 0.3), Vector3(8, 0, 0)],
}
## A body with no strength left in it: loose, and it swings past where it comes to lie.
const DYING_SPRING := Vector2(52, 9.0)
const DYING_ROOT := Vector2(46, 9.5)
## Stiffness and drag of each part as it winds up, as it strikes, and as it comes to rest. The trunk starts a blow, the
## shoulder goes after it, then the elbow, and the blade is dragged last and swings past its mark.
const SPRINGS: Dictionary[String, Array] = {
	"Body": [Vector2(75, 15), Vector2(900, 46), Vector2(34, 9.5)],
	"Head": [Vector2(90, 17), Vector2(420, 30), Vector2(42, 10)],
	"ArmL": [Vector2(75, 15), Vector2(700, 36), Vector2(30, 8.5)],
	"ArmR": [Vector2(75, 15), Vector2(760, 38), Vector2(30, 8.5)],
	"ForeL": [Vector2(70, 13), Vector2(560, 28), Vector2(28, 7.0)],
	"ForeR": [Vector2(70, 13), Vector2(600, 30), Vector2(28, 7.0)],
	"Weapon": [Vector2(60, 11), Vector2(480, 26), Vector2(22, 5.5)],
	"HandL": [Vector2(80, 14), Vector2(520, 26), Vector2(30, 7.0)],
	"PlateHammer": [Vector2(58, 11), Vector2(460, 26), Vector2(22, 5.5)],
	"LegL": [Vector2(110, 20), Vector2(620, 42), Vector2(48, 12.5)],
	"LegR": [Vector2(110, 20), Vector2(620, 42), Vector2(48, 12.5)],
	"ShinL": [Vector2(110, 20), Vector2(620, 42), Vector2(48, 12.5)],
	"ShinR": [Vector2(110, 20), Vector2(620, 42), Vector2(48, 12.5)],
	"WingL": [Vector2(60, 12), Vector2(420, 28), Vector2(24, 7)],
	"WingR": [Vector2(60, 12), Vector2(420, 28), Vector2(24, 7)],
	"PlateCape": [Vector2(26, 5.5), Vector2(26, 5.5), Vector2(26, 5.5)],
}
const ROOT_SPRING: Array[Vector2] = [Vector2(70, 15), Vector2(480, 36), Vector2(32, 9.5)]
