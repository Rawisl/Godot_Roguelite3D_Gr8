extends Node3D
## Runs the corridor level's gameplay on the arena blockout. Takes the arena's sky and sun,
## drops its preview player and cameras, puts the wall slots on the square pads of the
## fortress model and adds the river banks and land edges to the navmesh source, so a
## rebake after building keeps the same limits. The baked navmeshes are saved next to this
## script; bake them again in the editor after moving the floor, the rivers or the spawn zone.
## The Weather node (art/weather/weather.tscn) works on the level's Environment and sun after
## they have taken the arena's look here, so its clear weather is the arena as built.

## Pads the four wall slots sit on, in W1 to W4 order from north to south.
const WALL_PADS: Array[NodePath] = [
	^"Fortress/CurtainWalls/NorthWing/TowerBay1/TowerPad",
	^"Fortress/NorthGateTower/TowerPad",
	^"Fortress/SouthGateTower/TowerPad",
	^"Fortress/CurtainWalls/SouthWing/TowerBay1/TowerPad",
]
## Limits the enemies walk inside: river banks, city wall and forest edge. The floor itself
## stops a little behind the cave mouth, before the forest edge.
const NAV_LIMITS: Array[NodePath] = [^"Terrain/RiverBanks", ^"Terrain/LandBoundaries"]
## Farthest distance the sun draws shadows at, in metres; the camera is orthographic and close.
const SHADOW_MAX_DISTANCE := 60.0

@onready var _arena: Node3D = $Arena


func _ready() -> void:
	_arena.set_process(false)
	var env := _arena.get_node(^"Environment") as WorldEnvironment
	($Environment as WorldEnvironment).environment = env.environment
	var sun := _arena.get_node(^"Sun") as DirectionalLight3D
	var light := $DirectionalLight3D as DirectionalLight3D
	light.global_basis = sun.global_basis
	light.light_energy = sun.light_energy
	light.light_color = sun.light_color
	# The arena sun's cheaper shadow setup: fewer cascades over the short distance the camera sees.
	light.directional_shadow_mode = sun.directional_shadow_mode
	light.directional_shadow_max_distance = minf(sun.directional_shadow_max_distance, SHADOW_MAX_DISTANCE)
	for path in [^"Environment", ^"Sun", ^"Overview", ^"CameraRig", ^"CameraBounds", ^"PreviewPlayer", ^"PreviewHUD"]:
		var node := _arena.get_node_or_null(path)
		if node != null:
			node.free()
	# The fortress entity keeps its hit box but the arena model is what you see.
	(%Fortress.get_node(^"Model") as Node3D).visible = false
	_arena.get_node(^"Fortress").add_to_group(&"fortress_model")
	# Under the arena, so it is hidden with it while the Hazard room is in use.
	var damage := FortressDamageFx.new()
	damage.name = "FortressDamageFx"
	_arena.add_child(damage)
	damage.setup(_arena.get_node(^"Fortress"), _arena.get_node_or_null(^"FortressQuarter"))
	var slots := %Slots
	for i in WALL_PADS.size():
		var slot := slots.get_node("W%d" % (i + 1)) as Node3D
		var pad := _arena.get_node(WALL_PADS[i]) as Node3D
		slot.global_position = pad.global_position + Vector3.UP * 0.06
	for path in NAV_LIMITS:
		_arena.get_node(path).add_to_group(&"nav_source")
	# The arena ground is one wide plane at the Hazard Trial room's floor height, so it flickers
	# through the room's floor. Hide the arena scenery while the room is in use.
	EventBus.hazard_trial_entered.connect(func(_wave: int, _types: Array) -> void: _arena.visible = false)
	EventBus.hazard_trial_exited.connect(func(_result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void: _arena.visible = true)
