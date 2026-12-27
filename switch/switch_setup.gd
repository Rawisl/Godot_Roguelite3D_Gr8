extends Node
## All that the Switch build does differently and that can be set from outside the game's own scripts, so a new main
## never clashes with it. tools/switch/dua_vao_switch.py puts this first in the autoload list, ahead of the scripts it
## sets up; the few edits that need the game's own files are listed there. Does nothing without the "switch" feature.

const PARTS: Array[String] = ["res://switch/switch_log.gd", "res://switch/switch_bench.gd", "res://switch/switch_light_map.gd",
	"res://switch/switch_cuts.gd", "res://switch/switch_hud.gd"]
const MENU_ROOM := "res://levels/menu_room/menu_room.tscn"

## The console's buttons beside each action's keys: a button, or an axis with its direction.
const BUTTONS := {
	&"attack": [JOY_BUTTON_X], &"dodge": [JOY_BUTTON_A], &"skill_1": [JOY_BUTTON_Y], &"skill_2": [JOY_BUTTON_B],
	&"skill_3": [JOY_BUTTON_RIGHT_SHOULDER], &"battle_cry": [JOY_BUTTON_LEFT_SHOULDER], &"weapon_swap": [JOY_BUTTON_DPAD_DOWN],
	&"use_potion": [JOY_BUTTON_DPAD_LEFT], &"use_scroll": [JOY_BUTTON_DPAD_RIGHT], &"interact": [JOY_BUTTON_DPAD_UP],
	&"pause": [JOY_BUTTON_START], &"character_status": [JOY_BUTTON_BACK],
}
const AXES := {
	&"move_up": [JOY_AXIS_LEFT_Y, -1.0], &"move_down": [JOY_AXIS_LEFT_Y, 1.0], &"move_left": [JOY_AXIS_LEFT_X, -1.0],
	&"move_right": [JOY_AXIS_LEFT_X, 1.0], &"attack": [JOY_AXIS_TRIGGER_RIGHT, 1.0], &"emergency_repair": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}


func _init() -> void:
	if OS.has_feature("switch"):
		# The console's screen is touched like a phone's. Read by the other autoloads as they are made.
		PhoneInput.enabled = true


## Before any other autoload is ready.
func _enter_tree() -> void:
	if not OS.has_feature("switch"):
		return
	_bind_buttons()
	var screens := get_node(^"/root/ScreenManager")
	# The sweep holds over 1 GB of pictures.
	screens.set(&"preload_on_boot", false)
	screens.child_entered_tree.connect(_on_screen_child.bind(screens))
	get_tree().node_added.connect(_on_node_added)
	get_tree().scene_changed.connect(_on_scene_changed)
	for path in PARTS:
		var part := (load(path) as GDScript).new() as Node
		part.name = path.get_file().get_basename().to_pascal_case()
		add_child(part)


func _bind_buttons() -> void:
	for action: StringName in BUTTONS:
		for button: int in BUTTONS[action]:
			var press := InputEventJoypadButton.new()
			press.button_index = button
			_bind(action, press)
	for action: StringName in AXES:
		var tilt := InputEventJoypadMotion.new()
		tilt.axis = AXES[action][0]
		tilt.axis_value = AXES[action][1]
		_bind(action, tilt)


func _bind(action: StringName, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		push_warning("SwitchSetup: the game has no action %s any more" % action)
		return
	event.device = -1
	InputMap.action_add_event(action, event)


## The story before a run hides the whole map: no 3D is drawn behind it.
func _on_screen_child(node: Node, screens: Node) -> void:
	if node is Control and node == screens.get(&"_opening"):
		WorldCover.add(node)


## Outside a run only: the menu's views without anti-aliasing, and its room without lamp shadows, which are two thirds
## of the menu's drawing (1786 draw calls, 212 without). The boot warm-up builds the same room and comes here too.
func _on_node_added(node: Node) -> void:
	if node is SubViewport:
		(node as SubViewport).msaa_3d = Viewport.MSAA_DISABLED
	elif node.scene_file_path == MENU_ROOM:
		for light: Light3D in node.find_children("*", "Light3D", true, false):
			light.shadow_enabled = false


func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	var in_run := scene != null and RunLoader.is_run_scene(scene.scene_file_path)
	if in_run == get_tree().node_added.is_connected(_on_node_added):
		if in_run:
			get_tree().node_added.disconnect(_on_node_added)
		else:
			get_tree().node_added.connect(_on_node_added)
	if in_run:
		await get_tree().process_frame
		_keep_blade_light_on_sword()


## A passive card's light is laid along the blade in _process, before the swing's clip moves the hand. At the console's
## frame rate it stood where the blade was a frame ago: a second, orange sword trailing the real one. So it is laid once
## more after the clip.
func _keep_blade_light_on_sword() -> void:
	var runner := get_tree().get_first_node_in_group(&"passive_runner")
	var fx: Node = runner.get(&"fx") if runner != null else null
	if fx == null or not fx.has_method(&"_update_blade") or not &"_blade" in fx:
		return
	for mount in get_tree().get_nodes_in_group(&"weapon_mount"):
		var bones := mount.get_parent()
		while bones != null and not bones is Skeleton3D:
			bones = bones.get_parent()
		if bones == null:
			continue
		var lay := func() -> void:
			if is_instance_valid(fx) and (fx.get(&"_blade") as Node3D).visible:
				fx.call(&"_update_blade", 0.0)
		(bones as Skeleton3D).skeleton_updated.connect(lay)
