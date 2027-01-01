class_name MenuRoom
extends Node3D
## Tavern room behind the main menu. The fox commander sits on a barrel and swings his legs.
## leave() plays the exit: he pushes off the barrel with his left hand, lands beside it, grabs
## the sword leaning on the bar with his left paw and drags it, tip scraping the floor, to the
## double door. Once his whole head is on screen the camera rises and keeps him in view.
## The door opens onto white light, he steps through and glances back over his right shoulder,
## the camera rushes in to catch his face and the screen fades to white. Then left_room is emitted.

signal left_room
## The fox looks back over his shoulder at the door, just before the screen turns white.
signal glanced_back
## The walk to the door can be skipped from now on: the fox sets off towards skip_from_marker.
signal skip_available

const ENV_DIR := "res://contents/assets/environment/menu_room/"
## Room materials by the material name exported from Blender.
const MATERIALS := {
	"BO_Floor": "mat_floor", "BO_Wall": "mat_wall", "BO_Roof": "mat_roof",
	"BO_Beam": "mat_wood", "BO_Bar": "mat_wood", "BO_Barrel": "mat_wood",
	"BO_DoorFrame": "mat_wood", "BO_DoorPlank": "mat_wood",
	"BO_Iron": "mat_iron", "BO_Chandelier": "mat_chandelier", "BO_WindowGlass": "mat_window_glass",
	"BO_Paper": "mat_paper", "BO_Pin": "mat_pin", "BO_Flame": "mat_flame", "BO_Gold": "mat_gold",
}
## The floor the fox lands on after jumping off the barrel.
const FLOOR_Y := 0.0
## Where the jump animation sets the fox down, measured from where he sat. The barrel is taller
## than the one the animation was made for, so the rest of the drop is added while he jumps.
const JUMP_DROP := 0.555
## Size of the sword model in the room, and how far its tip is from the grip at that size.
const SWORD_SCALE := 0.67
const SWORD_LENGTH := 1.31
## Top of the hat above the head bone, before the fox's scale is applied.
const HEAD_TOP := 0.6
## Eye position from the head bone: up, towards the face, and to the side.
const EYE_UP := 0.28
const EYE_FORWARD := 0.24
const EYE_SIDE := 0.17
## How far the vignette's clear middle and dark edge grow for the shop view (past 1.25, the
## farthest screen corner). The menu values are read from the Vignette/Shade material.
const VIGNETTE_INNER_WIDE := 1.3
const VIGNETTE_OUTER_WIDE := 1.9

@export_group("Walk")
## Playback speed of the jump off the barrel. Above 1 is quicker.
@export var jump_speed := 1.5
@export var walk_speed := 2.0
## How fast the fox turns towards the next point, in radians per second.
@export var turn_speed := 2.0
@export_group("Camera")
## Wait after the fox starts walking before the camera lifts off.
@export var rise_delay := 1.6
## How long the camera takes to settle in behind the fox. It starts slowly and speeds up.
@export var rise_time := 2.0
## Camera spot while following, in metres: behind the fox, off to his right, and above the floor.
## It keeps the fox at about the size he is when he lands.
@export var follow_back := 4.6
@export var follow_side := 2.0
@export var follow_height := 2.6
## Where the camera looks: this far ahead of the fox and this high, so it looks down and across
## to the left.
@export var look_ahead := 1.8
@export var look_height := 1.5
@export var follow_smoothing := 3.0
## How long the camera takes to glide from the menu view to Markers/ShopCamera.
@export var shop_travel_time := 0.9
@export_group("Campaign map")
## The way to the map on the bar and back. Turning the camera all the way from the room down to the bar made people
## dizzy, so it only leans that way, the picture dips to dark, and it settles over the map without turning.
@export var book_dip_time := 0.28
@export var book_settle_time := 0.62
## Share of the way the camera leans before the dip, and how far it still comes closer after it, in metres.
@export_range(0.0, 1.0) var book_lean := 0.09
@export var book_settle_way := 0.14
@export var book_dip_color := Color("120a06")
## When a run starts there is no dip: the map rolls up in view, and the camera turns back to the fox. How long the turn
## takes, how much of the rolling up is seen before it, and how much of the turn before the fox may jump.
@export var book_back_time := 1.4
@export_range(0.0, 1.0) var book_back_after := 0.6
@export_range(0.0, 1.0) var book_back_jump := 0.85
## How far the dark corners of the picture open there (0: as in the menu, 1: gone).
@export_range(0.0, 1.0) var book_vignette_open := 0.6
## Width reserved for the open parchment and its rolls, in metres.
@export var book_wide := 2.4
@export_group("Sword")
@export var grab_time := 0.2
## How long the grip takes to come down from the bar to the paw's carrying spot.
@export var carry_time := 0.6
## How sharp the first turn after the grab has to be, in radians still to go, for him to lift the
## sword. He lifts it once only.
@export var lift_turn_angle := 0.35
@export var lift_speed := 1.5
@export_group("Paws")
## Near the door the right paw gives the backside a quick scratch.
@export var scratch_distance := 4.5
@export var scratch_time := 1.2
@export var scratch_speed := 3.0
@export var dust_color := Color(0.62, 0.52, 0.4, 0.5)
@export_group("Coin")
## Passing the CoinFlip marker the fox, still walking, looks at the chest, takes a coin from his
## pocket and flicks it onto the coins on the floor in front of the chest.
@export var coin_look_time := 0.4
@export var coin_pocket_time := 0.45
@export var coin_raise_time := 0.4
@export var coin_flight_time := 0.8
@export var coin_arc_height := 1.4
@export var coin_spins := 5.0
@export_group("Lights")
## How much the lights in the "flicker" group waver, as a share of their brightness.
@export var flicker_amount := 0.18
@export var flicker_speed := 6.0
## Torches waver more than the hanging lamps.
@export var torch_flicker_amount := 0.35
@export_group("Door Light")
## Light through the doorway once the leaves are open.
@export var door_sun_open := 12.0
@export var door_glow_open := 0.3
@export var door_glare_open := 0.5
@export var door_beam_open := 0.35
## Peak values while the camera rushes in and the screen turns white.
@export var door_sun_peak := 24.0
@export var door_glow_peak := 1.5
@export var door_glare_peak := 1.5
@export var white_out_exposure := 4.0
@export_group("Door")
## The leaves open outwards, away from the fox standing right at the door.
@export var door_open_degrees := 100.0
## Before bursting open the leaves give a little, as if pressed against a spring.
@export var door_squeeze_degrees := 4.0
@export var door_squeeze_time := 0.18
@export var door_open_time := 0.45
## How far the brim of the hat sticks out in front of the fox, in metres. The door is well open
## before that reaches the leaves.
@export var fox_front_reach := 0.8
@export var door_clearance := 0.25
## How long the glance back over the shoulder takes. It starts once the camera begins to fly in.
@export var glance_time := 0.6
@export var glance_delay := 0.05
## How far the head turns back over the right shoulder, in degrees. The upper body turns a third
## of that.
@export var glance_degrees := 95.0
## Camera rush towards the fox's face and fade to white, in seconds.
@export var rush_time := 1.1
## How close to the eye the rush ends, in metres.
@export var rush_end_distance := 0.12
@export_group("Quest board")
## How much wider the quest board is than in the model. It grows to the right, away from the torch.
@export var quest_board_stretch := 1.26
@export_group("Skip")
## Index in Markers/WalkPath of the marker whose leg opens the skip: the walk can be skipped from
## the moment the fox sets off towards it (1 = the second one, CoinFlip).
@export var skip_from_marker := 2
## Seconds of the skip: the fox is pulled through the door, the camera rushes after him and the
## light swells to white.
@export var skip_pull_time := 0.45
@export var skip_rush_time := 0.35
## Seconds the camera waits before rushing after the fox, so the pull reads first.
@export var skip_rush_delay := 0.12
## How high the fox is lifted off the floor and how far he leans into the pull, in metres and
## degrees.
@export var skip_lift := 0.0
@export var skip_lean_degrees := -20.0
## Seconds for the fox to spread out like a skydiver once he is pulled off his feet.
@export var skydive_time := 0.38
## The shopkeeper who kicks him out on a skip, with the run-up and kick of her ShopKeeper_Kick clip
## (from shopkeeper.glb). kick_contact_time is the second of the clip where her right toe meets the
## fox and kick_reach how far ahead of where she starts that toe is then, in her model's metres
## (scaled by her node). She runs in from behind the fox, kick_angle degrees off his line, from
## the side away from the camera.
@export var kick_clip := &"ShopKeeper_Kick"
@export var kick_contact_time := 0.25
## How fast her clip plays: 1 as animated, above 1 a quicker run-up and kick. The fox still flies
## the moment her toe meets him, at kick_contact_time of the clip.
@export_range(0.25, 3.0, 0.05) var kick_speed := 1.4
@export var kick_reach := 1.73
@export var kick_angle := 30.0
## How far past the door the fox is pulled, in metres.
@export var skip_pull_depth := 2.5
@export_group("Chests")
## The chest screen: where the chest lands on the floor, where the camera stands and how it is turned (position and rotation as the Inspector shows them)
## (a place and an angle of view, like the shop camera), and the warm light that comes up over the spot.
@export var chest_spot := Vector3(6.35, 0.0, -13.39)
@export var chest_camera_position := Vector3(2.178, 0.966, -10.486)
@export var chest_camera_rotation_degrees := Vector3(-1.1, -65.4, 0.0)
@export var chest_camera_fov := 45.0
@export var chest_travel_time := 0.9
## While a chest opens the camera comes round to face the chest straight on: how far from the chest, how
## high, the height of the point it looks at on the chest's spot, and the seconds the move takes.
@export var chest_focus_distance := 3.6
@export var chest_focus_height := 1.3
@export var chest_focus_look := 1.0
@export var chest_focus_time := 0.9
@export var chest_light_color := Color(1.0, 0.82, 0.55, 1.0)
@export var chest_light_energy := 0.2
@export var chest_light_height := 1.8
## How far the dark corners of the picture open there (0: as in the menu, 1: gone), for the signpost on the right.
@export_range(0.0, 1.0) var chest_vignette_open := 0.25
## The camera shake on a beat of the chest: degrees at strength 1, and the seconds it fades in.
@export var shake_degrees := 0.4
@export var shake_time := 0.28

var _leaving := false
var _skipped := false
## The place of the chest on the floor and the light over it, made in _ready.
var _chest_anchor := Node3D.new()
var _chest_light := OmniLight3D.new()
## Where the camera rests while the chest screen is open, and how hard it shakes now (0 to 1 of a beat).
var _chest_base := Transform3D()
var _chest_pick_view := Transform3D()
var _focus_tween: Tween
var _chest_view := false
var _shake := 0.0
var _shake_amount := 0.0
var _shake_tween: Tween
## True from the moment the fox sets off towards skip_from_marker.
var can_skip := false
## 0 to 1: how far the fox has spread out like a skydiver while pulled through the door.
var _skydive := 0.0
var _left_emitted := false
var _tracking := false
var _rushing := false
var _door_opened := false
var _glance := 0.0
## Grows from 0 to 1 while the camera rises, so it starts turning gently instead of snapping.
var _track_weight := 0.0
var _flicker_noise := FastNoiseLite.new()
var _flicker_lights: Array[OmniLight3D] = []
var _flicker_base: Array[float] = []
var _flames: Array[Node3D] = []
var _time := 0.0
var _sword: MeshInstance3D
var _grab_weight := 0.0
var _carry_blend := 0.0
var _dragging := false
var _tip := Vector3.ZERO
## Dust puffs are plain quads made one by one: CPUParticles3D in the Compatibility renderer
## leaves unspawned particles drawn as squares at the emitter.
var _dust_mesh: QuadMesh
var _dust_wait := 0.0
## Hips position under the root bone while sitting, so the grip can bob with the hips.
var _hips_sit := Vector3.ZERO
## After the jump the root bone stays where it is at rest; the walk has no root track to reset it.
var _root_baked := false
## 0 while dragging, 1 while the sword is held straight up during a turn.
var _upright := 0.0
var _upright_target := 0.0
## The sword is lifted only for the first turn after the grab; later turns keep dragging it.
var _lift_done := false
## Head turn towards the chest during the coin flick, 0 to 1.
var _look_chest := 0.0
## Right paw: 0 at rest, 1 on its target, which moves from the pocket up to the flick spot.
var _coin_hand := 0.0
var _coin_hand_raise := 0.0
var _coin: MeshInstance3D
var _coin_in_hand := false
## Barrels on the floor as (centre x, centre z, radius), so the dragged tip slides round them.
var _barrels: Array[Vector3] = []
var _scratch_weight := 0.0
var _scratched := false
## Where the camera stood before it glided to the shop, to glide back.
var _menu_view := Transform3D()
var _menu_fov := 75.0
## The vignette as set on the Vignette/Shade material, read in _ready.
var _vignette_inner := 0.35
var _vignette_outer := 0.95

@onready var _room: Node3D = $Room
@onready var _fox: Node3D = $Fox
@onready var _anim: AnimationPlayer = _fox.find_child("FoxAnimationPlayer", true, false)
@onready var _skeleton: Skeleton3D = _fox.find_child("Skeleton3D", true, false)
@onready var _camera: Camera3D = _room.find_child("Camera", true, false)
@onready var _door_l: Node3D = _room.find_child("DoorHinge_L", true, false)
@onready var _door_r: Node3D = _room.find_child("DoorHinge_R", true, false)
@onready var _door_glow: OmniLight3D = %DoorGlow
## Daylight through the doorway, so the floor just inside the door lights up in its shape.
@onready var _door_sun: SpotLight3D = %DoorSun
## A copy of the scene's Environment, so raising the exposure for the white-out never leaks into
## the next time the room is loaded.
@onready var _env: Environment = ($WorldEnvironment as WorldEnvironment).environment.duplicate()
@onready var _white: ColorRect = %White
@onready var _glare: ShaderMaterial = ($DoorGlare as MeshInstance3D).material_override
@onready var _door_beam: ShaderMaterial = ($DoorBeam as MeshInstance3D).material_override
## Positions you can drag in the editor. World ones sit under Markers; the ones under Fox move
## with him and are measured in his own frame.
@onready var _sword_lean_grip: Marker3D = %SwordLeanGrip
@onready var _sword_lean_tip: Marker3D = %SwordLeanTip
@onready var _coin_landing: Marker3D = %CoinLanding
@onready var _walk_path: Node3D = %WalkPath
@onready var _hip_marker: Marker3D = %HipGrip
@onready var _upright_marker: Marker3D = %UprightGrip
@onready var _butt_marker: Marker3D = %ButtScratch
@onready var _pocket_marker: Marker3D = %PocketRight
@onready var _flick_marker: Marker3D = %FlickHand
@onready var _keeper: Node3D = $ShopKeeper
## The rolled map on the bar where a run is chosen.
@onready var play_book: PlayBook = $PlayBook
## Darkens the room on the way to the map, under the menu.
var _dip := ColorRect.new()


func _ready() -> void:
	_dip.color = Color(book_dip_color, 0.0)
	_dip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dip.set_anchors_preset(Control.PRESET_FULL_RECT)
	$Vignette.add_child(_dip)
	($WorldEnvironment as WorldEnvironment).environment = _env
	_apply_materials(_room)
	_stretch_quest_board()
	_camera.current = true
	_door_glow.light_energy = 0.0
	_door_sun.light_energy = 0.0
	_white.color.a = 0.0
	_glare.set_shader_parameter(&"strength", 0.0)
	_door_beam.set_shader_parameter(&"intensity", 0.0)
	_anim.play(&"menu/Sit_Swing")
	_anim.advance(0.0)
	_make_sword()
	_share_shader(self)
	_make_dust()
	_hips_sit = _skeleton.get_bone_pose_position(_skeleton.find_bone(&"hips"))
	for barrel in _room.find_children("Barrel_Seat_*", "MeshInstance3D", true, false):
		var box: AABB = (barrel as MeshInstance3D).global_transform * (barrel as MeshInstance3D).get_aabb()
		var centre := box.get_center()
		_barrels.append(Vector3(centre.x, centre.z, maxf(box.size.x, box.size.z) * 0.5))
	_add_glance()
	_setup_flicker()
	_chest_anchor.name = &"ChestSpot"
	_chest_anchor.position = chest_spot
	add_child(_chest_anchor)
	_chest_light.position = Vector3(-0.55, chest_light_height, 0.38)
	_chest_light.light_color = chest_light_color
	_chest_light.light_energy = 0.0
	_chest_light.omni_range = 5.0
	_chest_anchor.add_child(_chest_light)
	var shade := (%Shade as ColorRect).material as ShaderMaterial
	_vignette_inner = shade.get_shader_parameter(&"inner")
	_vignette_outer = shade.get_shader_parameter(&"outer")


func _unhandled_input(event: InputEvent) -> void:
	# F6 on this scene: Enter makes the fox leave.
	if event.is_action_pressed(&"ui_accept") and get_tree().current_scene == self:
		leave()


func _process(delta: float) -> void:
	_flicker(delta)
	if _chest_view and _shake > 0.001:
		var t := TimeManager.real_time
		var angle := deg_to_rad(shake_degrees * _shake_amount * _shake)
		_camera.global_transform = _chest_base * Transform3D(Basis.from_euler(Vector3(sin(t * 71.0) * angle, cos(t * 59.0) * angle, 0.0)), Vector3.ZERO)
	elif _chest_view:
		_camera.global_transform = _chest_base
	if not _tracking:
		return
	var t := (1.0 - exp(-follow_smoothing * delta)) * _track_weight
	_camera.global_transform = _camera.global_transform.interpolate_with(_follow_transform(), t)


## Glides the camera to Markers/ShopCamera (place and preview it in the editor), position, angle
## and field of view together. Returns once the camera has arrived. instant puts it there at once,
## for a screen that opens straight on the shop.
func go_to_shop(instant := false) -> void:
	var target: Camera3D = %ShopCamera
	_menu_view = _camera.global_transform
	_menu_fov = _camera.fov
	if instant:
		_camera.global_transform = target.global_transform
		_camera.fov = target.fov
		_widen_vignette(1.0)
		return
	var glide := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glide.tween_method(_shop_glide_step.bind(_camera.global_transform, target.global_transform),
			0.0, 1.0, shop_travel_time)
	glide.tween_property(_camera, "fov", target.fov, shop_travel_time)
	# The board is read at full light: the clear middle of the vignette widens past the screen
	# edges over the same glide, so the dark corners slide away instead of switching off.
	glide.tween_method(_widen_vignette, 0.0, 1.0, shop_travel_time)
	await glide.finished


## Glides the camera back to where it stood before go_to_shop().
func return_from_shop() -> void:
	var glide := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glide.tween_method(_shop_glide_step.bind(_camera.global_transform, _menu_view),
			0.0, 1.0, shop_travel_time)
	glide.tween_property(_camera, "fov", _menu_fov, shop_travel_time)
	glide.tween_method(_widen_vignette, 1.0, 0.0, shop_travel_time)
	await glide.finished


## Over to the map, which unrolls there. The menu can select a destination before the camera arrives.
func go_to_book(instant := false) -> void:
	var target: Camera3D = %BookCamera
	_menu_view = _camera.global_transform
	_menu_fov = _camera.fov
	play_book.wake()
	if instant or GameState.get_setting(&"reduced_motion", false):
		play_book.open(true)
		_cut_to(target.global_transform, book_fov(), book_vignette_open)
		return
	await _lean_into_dip(target.global_transform)
	play_book.open()
	_cut_to(target.global_transform, book_fov(), book_vignette_open)
	await _settle(target.global_transform)


## Return to the tavern view as the parchment rolls up.
func return_from_book() -> void:
	if GameState.get_setting(&"reduced_motion", false):
		play_book.close(true)
		_cut_to(_menu_view, _menu_fov, 0.0)
	else:
		play_book.close()
		await _lean_into_dip(_menu_view)
		_cut_to(_menu_view, _menu_fov, 0.0)
		await _settle(_menu_view)
	play_book.sleep()


## The way back when a run starts: the map rolls up and the camera turns to the fox in one go, all in view. Returns
## when he can jump, just before the camera has come to rest.
func turn_back_from_book() -> void:
	if GameState.get_setting(&"reduced_motion", false):
		return_from_book()
		return
	play_book.close()
	var turn := create_tween().set_parallel()
	var wait := play_book.open_time * book_back_after
	turn.tween_method(_turn_back_step.bind(_camera.global_transform, _camera.fov), 0.0, 1.0, book_back_time) \
			.set_delay(wait)
	turn.chain().tween_callback(play_book.sleep)
	await get_tree().create_timer(wait + book_back_time * book_back_jump).timeout


func _turn_back_step(weight: float, from: Transform3D, fov: float) -> void:
	var way := smoothstep(0.0, 1.0, weight)
	# As a head does it: up from the map, then round to the fox. The horizon stays level all the way.
	var down := from.basis.get_euler()
	var ahead := _menu_view.basis.get_euler()
	var look := Vector3(lerp_angle(down.x, ahead.x, smoothstep(0.0, 0.8, weight)), lerp_angle(down.y, ahead.y, smoothstep(0.15, 1.0, weight)),
			lerp_angle(down.z, ahead.z, way))
	_camera.global_transform = Transform3D(Basis.from_euler(look), from.origin.lerp(_menu_view.origin, way))
	_camera.fov = lerpf(fov, _menu_fov, way)
	_widen_vignette(book_vignette_open * (1.0 - way))


func _cut_to(view: Transform3D, fov: float, vignette_open: float) -> void:
	_camera.global_transform = view
	_camera.fov = fov
	_widen_vignette(vignette_open)


## A small start towards the new view, gone dark before the turn can be felt.
func _lean_into_dip(view: Transform3D) -> void:
	var from := _camera.global_transform
	var lean := create_tween().set_parallel()
	lean.tween_method(func(weight: float) -> void: _camera.global_transform = from.interpolate_with(view, weight), 0.0, book_lean, book_dip_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	lean.tween_property(_dip, ^"color:a", 1.0, book_dip_time * 0.8).set_delay(book_dip_time * 0.2)
	await lean.finished


## Out of the dark, straight on to the view and slower and slower.
func _settle(view: Transform3D) -> void:
	var come := create_tween().set_parallel()
	come.tween_method(func(away: float) -> void: _camera.global_transform = view.translated_local(Vector3(0, 0, away)), book_settle_way, 0.0, book_settle_time) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	come.tween_property(_dip, ^"color:a", 0.0, book_settle_time * 0.55)
	await come.finished


## Keep the whole map in view on narrow screens too.
func book_fov() -> float:
	var target: Camera3D = %BookCamera
	var screen := get_viewport().get_visible_rect().size
	var far := target.global_position.distance_to(play_book.global_position)
	var needed := rad_to_deg(2.0 * atan(book_wide * 0.5 / far * screen.y / maxf(screen.x, 1.0)))
	return maxf(target.fov, needed)


## Where the chest of the chest screen stands in the room.
func chest_anchor() -> Node3D:
	return _chest_anchor


## The camera the room is seen by.
func view_camera() -> Camera3D:
	return _camera


## Where the camera rests while the chests are chosen.
func chest_view() -> Transform3D:
	return _chest_pick_view


## Dust kicked up from the floor all round a point: this many puffs, spread metres away at most, size times
## as big as those of the dragged sword. These keep their own size and shrink away; the sword's do not.
func dust(at: Vector3, puffs: int, spread: float, size: float) -> void:
	var fine := _dust_mesh.duplicate() as QuadMesh
	fine.material = _dust_mesh.material.duplicate()
	(fine.material as StandardMaterial3D).billboard_keep_scale = true
	for i in puffs:
		var way := Vector2.from_angle(TAU * i / puffs) * spread * randf_range(0.3, 1.0)
		_puff(at + Vector3(way.x, 0.0, way.y), size, fine)


## Glides the camera to the chest spot (chest_camera_*) and lights the floor there; returns once it has
## arrived. instant puts it there at once.
func go_to_chests(instant := false) -> void:
	_chest_anchor.position = chest_spot
	_menu_view = _camera.global_transform
	_menu_fov = _camera.fov
	var target := Transform3D(Basis.from_euler(chest_camera_rotation_degrees * PI / 180.0, EULER_ORDER_YXZ), chest_camera_position)
	_chest_base = target
	_chest_pick_view = target
	if instant:
		_camera.global_transform = target
		_camera.fov = chest_camera_fov
		_chest_light.light_energy = chest_light_energy
		_widen_vignette(chest_vignette_open)
		_chest_view = true
		return
	var glide := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glide.tween_method(_shop_glide_step.bind(_camera.global_transform, target), 0.0, 1.0, chest_travel_time)
	glide.tween_property(_camera, "fov", chest_camera_fov, chest_travel_time)
	glide.tween_property(_chest_light, "light_energy", chest_light_energy, chest_travel_time)
	glide.tween_method(_widen_vignette, 0.0, chest_vignette_open, chest_travel_time)
	await glide.finished
	_chest_view = true


## The camera comes round to face the chest straight on (its front is turned front_degrees about the
## vertical), or goes back to the view it had while the chests were chosen. Only while the chest screen is open.
func focus_chest(front_degrees: float, on: bool) -> void:
	if not _chest_view:
		return
	var goal := _chest_pick_view
	if on:
		var front := Vector3(sin(deg_to_rad(front_degrees)), 0.0, cos(deg_to_rad(front_degrees)))
		var at := chest_spot + front * chest_focus_distance + Vector3(0.0, chest_focus_height, 0.0)
		goal = Transform3D(Basis.IDENTITY, at).looking_at(chest_spot + Vector3(0.0, chest_focus_look, 0.0))
	if _focus_tween != null:
		_focus_tween.kill()
	_focus_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_focus_tween.tween_method(_focus_step.bind(_chest_base, goal), 0.0, 1.0, chest_focus_time)


func _focus_step(weight: float, from: Transform3D, to: Transform3D) -> void:
	_chest_base = from.interpolate_with(to, weight)


## A short shake of the camera, for a beat of the chest: strength 1 is shake_degrees. Only while the chest
## screen is open.
func shake(strength := 1.0) -> void:
	if not _chest_view:
		return
	_shake_amount = strength
	if _shake_tween != null:
		_shake_tween.kill()
	_shake = 1.0
	_shake_tween = create_tween()
	_shake_tween.tween_property(self, "_shake", 0.0, shake_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Glides the camera back to where it stood before go_to_chests() and puts the floor light out.
func return_from_chests() -> void:
	_chest_view = false
	if _focus_tween != null:
		_focus_tween.kill()
	_camera.global_transform = _chest_base
	var glide := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glide.tween_method(_shop_glide_step.bind(_camera.global_transform, _menu_view), 0.0, 1.0, chest_travel_time)
	glide.tween_property(_camera, "fov", _menu_fov, chest_travel_time)
	glide.tween_property(_chest_light, "light_energy", 0.0, chest_travel_time)
	glide.tween_method(_widen_vignette, chest_vignette_open, 0.0, chest_travel_time)
	await glide.finished


#region Views and door
## Glides the camera to another view of the room, at full light. Returns once it has arrived.
func go_to_view(view: Camera3D) -> void:
	_menu_view = _camera.global_transform
	_menu_fov = _camera.fov
	var glide := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glide.tween_method(_shop_glide_step.bind(_camera.global_transform, view.global_transform), 0.0, 1.0, shop_travel_time)
	glide.tween_property(_camera, "fov", view.fov, shop_travel_time)
	glide.tween_method(_widen_vignette, 0.0, 1.0, shop_travel_time)
	await glide.finished


## Puts the camera at another view at once, while it is away from the menu.
func cut_to_view(view: Camera3D) -> void:
	_camera.global_transform = view.global_transform
	_camera.fov = view.fov


## Glides the camera back to where it stood before go_to_view().
func return_from_view() -> void:
	await return_from_shop()


## Opens the door for somebody who comes in. Returns once the way is free.
func open_for_guest() -> void:
	await _open_door().finished


## Shuts the door again, at once and with the light behind it.
func shut_door() -> void:
	_door_opened = false
	_door_l.rotation.y = 0.0
	_door_r.rotation.y = 0.0
	_door_sun.light_energy = 0.0
	_door_glow.light_energy = 0.0
	_glare.set_shader_parameter(&"strength", 0.0)
	_door_beam.set_shader_parameter(&"intensity", 0.0)


## Takes the old notes off the quest board, while other sheets hang there, or puts them back.
func show_notes(on: bool) -> void:
	for note: Node3D in _room.find_children("Quest_Paper*", "MeshInstance3D"):
		note.visible = on


## Glides on to a view, while the camera is away from the menu.
func glide_to_view(view: Camera3D, time: float) -> void:
	var glide := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glide.tween_method(_shop_glide_step.bind(_camera.global_transform, view.global_transform), 0.0, 1.0, time)
	glide.tween_property(_camera, "fov", view.fov, time)
	await glide.finished
#endregion


## 0 is the menu's vignette, 1 has its clear middle grown past every screen corner.
func _widen_vignette(weight: float) -> void:
	var shade := (%Shade as ColorRect).material as ShaderMaterial
	shade.set_shader_parameter(&"inner", lerpf(_vignette_inner, VIGNETTE_INNER_WIDE, weight))
	shade.set_shader_parameter(&"outer", lerpf(_vignette_outer, VIGNETTE_OUTER_WIDE, weight))


## The shop board on screen, from Markers/ShopBoardTopLeft and ShopBoardBottomRight as the camera
## sees them now. Only meaningful once go_to_shop() has finished.
func shop_board_rect() -> Rect2:
	var top_left := _camera.unproject_position((%ShopBoardTopLeft as Marker3D).global_position)
	var bottom_right := _camera.unproject_position((%ShopBoardBottomRight as Marker3D).global_position)
	return Rect2(top_left, bottom_right - top_left)


func _shop_glide_step(weight: float, from: Transform3D, to: Transform3D) -> void:
	_camera.global_transform = from.interpolate_with(to, weight)


func leave() -> void:
	if _leaving:
		return
	_leaving = true
	_anim.play(&"menu/Sit_JumpDown", 0.2, jump_speed)
	var jump_time := _anim.current_animation_length / jump_speed
	var extra_drop := _fox.global_position.y - JUMP_DROP - FLOOR_Y
	if extra_drop > 0.0:
		var fall := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_interval(jump_time * 0.35)
		fall.tween_property(_fox, "global_position:y", _fox.global_position.y - extra_drop, jump_time * 0.4)
	await _anim.animation_finished
	_bake_root_motion()
	_anim.play(&"general/Idle_A", 0.15)
	var grab := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	grab.tween_property(self, "_grab_weight", 1.0, grab_time)
	await grab.finished
	_tip = _sword_lean_tip.global_position
	_dragging = true
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT) 			.tween_property(self, "_carry_blend", 1.0, carry_time)
	_anim.play(&"move/Fox_Walk", 0.2)
	_start_follow()
	var points := _walk_path.get_children()
	for i in points.size():
		var marker := points[i] as Node3D
		if i == skip_from_marker:
			can_skip = true
			skip_available.emit()
		await _walk_to(marker.global_position, i == points.size() - 1)
		# A skip takes over from here; and once the run replaces the menu, the room has left the
		# tree and its markers are gone, so the walk stops either way.
		if _skipped or not is_inside_tree():
			return
		if marker.name == &"CoinFlip":
			_flick_coin()
	_anim.play(&"general/Idle_A", 0.3)
	# The ending has begun and is nearly as short as a skip: no skip from here.
	can_skip = false
	get_tree().create_timer(glance_delay).timeout.connect(_glance_back)
	await _rush_to_face()
	if _skipped or not is_inside_tree():
		return
	# Let the final white frame register before handing the viewport to the run.
	await get_tree().create_timer(0.18).timeout
	_emit_left()


## No cinematic: the screen slowly turns white where it is, then left_room is emitted. The tutorial
## replay and the training room leave this way.
func fade_to_white(time := 0.9) -> void:
	if _leaving:
		return
	_leaving = true
	glanced_back.emit()
	var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(_white, "color:a", 1.0, time)
	await fade.finished
	if not is_inside_tree():
		return
	await get_tree().create_timer(0.18).timeout
	_emit_left()


## Cuts the exit short once the fox has set off towards skip_from_marker: the shopkeeper appears
## behind him and kicks him out, the doors fly open, he is pulled straight through them like a
## skydiver, the camera rushes after him into the light and left_room is emitted.
func skip() -> void:
	if not can_skip or _skipped or _left_emitted:
		return
	_skipped = true
	glanced_back.emit()
	await _kick_out()
	if not is_inside_tree():
		return
	await _pull_through_door()
	if not is_inside_tree():
		return
	await get_tree().create_timer(0.1).timeout
	_emit_left()


## The shopkeeper takes a run-up from behind the fox and kicks him towards the door like a penalty;
## the pull starts the moment her toe meets him, and her follow-through plays on as he flies.
func _kick_out() -> void:
	var door := _door_center()
	var heading := Vector3(door.x - _fox.global_position.x, 0.0, door.z - _fox.global_position.z)
	heading = heading.normalized() if heading.length() > 0.01 else _fox.global_basis.z
	# The camera follows on the fox's right: she runs in from his left, at an angle like a penalty.
	var toward_camera := heading.cross(Vector3.UP)
	var run := (heading * cos(deg_to_rad(kick_angle)) + toward_camera * sin(deg_to_rad(kick_angle))).normalized()
	var start := _fox.global_position - run * kick_reach * _keeper.scale.z
	start.y = FLOOR_Y
	_keeper.global_transform = Transform3D(Basis.looking_at(-run).scaled(_keeper.scale), start)
	# The fox stops dead and lets go of the sword: it stays where he was. The doors start opening.
	_tracking = false
	_dragging = false
	_grab_weight = 0.0
	_anim.play(&"general/Idle_A", 0.1)
	_fox.rotation.y = atan2(heading.x, heading.z)
	if not _door_opened:
		_open_door().set_speed_scale(3.0)
	var anim := _keeper.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim == null or not anim.has_animation(kick_clip):
		push_warning("Menu room: the shopkeeper has no '%s' clip" % kick_clip)
		return
	anim.play(kick_clip, 0.05, kick_speed)
	await get_tree().create_timer(kick_contact_time / maxf(kick_speed, 0.01)).timeout


func _pull_through_door() -> void:
	_tracking = false
	_rushing = true
	var door := _door_center()
	door.y = FLOOR_Y
	var start := _fox.global_position
	var heading := Vector3(door.x - start.x, 0.0, door.z - start.z)
	if heading.length() < 0.01:
		heading = _fox.global_basis.z
	heading = heading.normalized()
	var end := door + heading * skip_pull_depth
	end.y = FLOOR_Y
	if not _door_opened:
		_open_door().set_speed_scale(3.0)
	_fox.rotation.y = atan2(heading.x, heading.z)
	var from := _camera.global_transform
	# The camera ends in the doorway at eye height, looking out along the fox's way.
	var cam_end := door + Vector3.UP * look_height - heading * 0.4
	var cam_look := door + Vector3.UP * look_height + heading * 4.0
	var pull := create_tween().set_parallel()
	# Yanked off his feet: up and forward into the light, leaning into the pull, faster and faster.
	# Snatched up off the floor at once, then dragged towards the light faster and faster.
	pull.tween_method(func(t: float) -> void:
			var p := start.lerp(end, t * t * t)
			p.y = FLOOR_Y + skip_lift * sin(minf(t * 3.0, 1.0) * PI * 0.5)
			_fox.global_position = p, 0.0, 1.0, skip_pull_time)
	pull.tween_property(_fox, "rotation:x", deg_to_rad(skip_lean_degrees), skip_pull_time * 0.5) 			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# Arms and legs fly out like a skydiver's as he is yanked off.
	pull.tween_property(self, "_skydive", 1.0, skydive_time) 			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pull.tween_method(_skip_rush_step.bind(from, cam_end, cam_look), 0.0, 1.0, skip_rush_time) 			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN).set_delay(skip_rush_delay)
	pull.tween_property(_env, "tonemap_exposure", white_out_exposure, skip_rush_time) 			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	pull.tween_property(_door_sun, "light_energy", door_sun_peak, skip_rush_time)
	pull.tween_property(_door_glow, "light_energy", door_glow_peak, skip_rush_time)
	pull.tween_method(func(v: float) -> void: _glare.set_shader_parameter(&"strength", v),
			0.0, door_glare_peak, skip_rush_time)
	pull.tween_property(_white, "color:a", 1.0, skip_rush_time * 0.35) 			.set_delay(skip_rush_delay + skip_rush_time * 0.65)
	await pull.finished


func _skip_rush_step(weight: float, from: Transform3D, to: Vector3, look: Vector3) -> void:
	var pos := from.origin.lerp(to, weight)
	var heading := from.basis.get_rotation_quaternion().slerp(
			Basis.looking_at(look - pos).get_rotation_quaternion(), minf(weight * 2.0, 1.0))
	_camera.global_transform = Transform3D(Basis(heading), pos)


func _emit_left() -> void:
	if _left_emitted:
		return
	_left_emitted = true
	left_room.emit()


## Lamps and torches waver on their own noise, each at its own offset so they never pulse together.
func _setup_flicker() -> void:
	_flicker_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_flicker_noise.frequency = 1.0
	for node in get_tree().get_nodes_in_group(&"flicker"):
		if node is OmniLight3D and is_ancestor_of(node):
			_flicker_lights.append(node)
			_flicker_base.append((node as OmniLight3D).light_energy)
	for node in _room.find_children("Torch*_Flame*", "Node3D", true, false):
		_flames.append(node)


func _flicker(delta: float) -> void:
	_time += delta * flicker_speed
	for i in _flicker_lights.size():
		var light := _flicker_lights[i]
		var amount := torch_flicker_amount if String(light.name).begins_with("Torch") else flicker_amount
		light.light_energy = _flicker_base[i] * (1.0 + amount * _flicker_noise.get_noise_1d(_time + i * 37.0))
	for i in _flames.size():
		var wobble := 1.0 + 0.2 * _flicker_noise.get_noise_1d(_time * 1.3 + 200.0 + i * 53.0)
		_flames[i].scale = Vector3(wobble, 1.0 + (wobble - 1.0) * 1.6, wobble)


func _apply_materials(node: Node) -> void:
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src and MATERIALS.has(src.resource_name):
				mi.set_surface_override_material(i, load(ENV_DIR + MATERIALS[src.resource_name] + ".tres"))


func _stretch_quest_board() -> void:
	var left := (_room.find_child("QuestBoard_Roof") as MeshInstance3D)
	var edge := (left.global_transform * left.get_aabb()).position.x
	var wider := Transform3D(Basis.from_scale(Vector3(quest_board_stretch, 1.0, 1.0)), Vector3(edge * (1.0 - quest_board_stretch), 0.0, 0.0))
	for part: Node3D in _room.find_children("Quest*", "MeshInstance3D"):
		part.global_transform = wider * part.global_transform


## Gives every plain lit material in the room the two switches some of them need (glow, and both sides
## drawn). A StandardMaterial3D compiles a shader for each set of switches it uses, several seconds each
## on the web, so three sets nearly alike made the boot wait three times. The look stays: a glow that is
## black adds nothing. The room's own mat_*.tres have the switches already; this is for the materials
## that come inside the models, which other scenes use as they are.
func _share_shader(root: Node) -> void:
	var shared := {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.material_override != null:
			continue
		for i in mi.mesh.get_surface_count():
			var material := mi.get_active_material(i) as StandardMaterial3D
			if material == null or material.uv1_triplanar or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
					or material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
				continue
			if material.emission_enabled and material.cull_mode == BaseMaterial3D.CULL_DISABLED:
				continue
			if not shared.has(material):
				var copy := material.duplicate() as StandardMaterial3D
				if not copy.emission_enabled:
					copy.emission = Color.BLACK
					copy.emission_enabled = true
				copy.cull_mode = BaseMaterial3D.CULL_DISABLED
				shared[material] = copy
			mi.set_surface_override_material(i, shared[material])


## The fox's own sword stays hidden in his paw; this copy leans on the bar until he grabs it.
func _make_sword() -> void:
	var sword := _fox.find_child("FoxSword", true, false) as MeshInstance3D
	if sword == null:
		return
	_sword = MeshInstance3D.new()
	_sword.mesh = sword.mesh
	_sword.material_override = sword.material_override
	add_child(_sword)
	sword.visible = false
	_place_sword(_sword_lean_grip.global_position, _sword_lean_tip.global_position)
	_make_coin()


## Grip at one end, tip at the other, edge kept upright.
## The flat of the blade faces the fox's sides, the way it hung on his hip.
func _place_sword(grip: Vector3, tip: Vector3) -> void:
	var along := (tip - grip).normalized()
	var side := _fox.global_basis.x.normalized()
	var face := side - along * side.dot(along)
	if face.length() < 0.01:
		face = _fox.global_basis.z.normalized() - along * _fox.global_basis.z.normalized().dot(along)
	face = face.normalized()
	var across := along.cross(face)
	_sword.global_transform = Transform3D(Basis(across, along, face).scaled(Vector3.ONE * SWORD_SCALE), grip)


## Dust kicked up where the tip scrapes the floor.
func _make_dust() -> void:
	_dust_mesh = QuadMesh.new()
	_dust_mesh.size = Vector2(0.12, 0.12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = dust_color
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_dust_mesh.material = mat


## One puff: rises a little, drifts, shrinks away and frees itself.
func _puff(at: Vector3, scale_by := 1.0, mesh: QuadMesh = _dust_mesh) -> void:
	var puff := MeshInstance3D.new()
	puff.mesh = mesh
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)
	puff.global_position = at + Vector3(randf_range(-0.05, 0.05), 0.02, randf_range(-0.05, 0.05))
	var size := randf_range(0.6, 1.4) * scale_by
	puff.scale = Vector3.ONE * size
	var life := randf_range(0.6, 0.9)
	var drift := Vector3(randf_range(-0.15, 0.15), randf_range(0.15, 0.35), randf_range(-0.15, 0.15))
	var tween := puff.create_tween().set_parallel()
	tween.tween_property(puff, "global_position", puff.global_position + drift, life).set_ease(Tween.EASE_OUT)
	tween.tween_property(puff, "scale", Vector3.ZERO, life).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(puff.queue_free)


## The glance back is added on top of whatever animation is playing.
func _add_glance() -> void:
	_anim.mixer_applied.connect(_apply_glance)


func _apply_glance() -> void:
	if _look_chest > 0.0:
		var to_chest := _coin_landing.global_position - _fox.global_position
		var forward := _fox.global_basis.z
		var angle := clampf(atan2(forward.cross(to_chest).y, forward.dot(to_chest)), -1.4, 1.4) * _look_chest
		for part: Array in [[&"head", 0.6], [&"spine", 0.4]]:
			var bone := _skeleton.find_bone(part[0])
			_skeleton.set_bone_pose_rotation(bone, _skeleton.get_bone_pose_rotation(bone) * Quaternion(Vector3.UP, angle * part[1]))
	if _root_baked:
		var root_bone := _skeleton.find_bone(&"root")
		_skeleton.set_bone_pose_position(root_bone, _skeleton.get_bone_rest(root_bone).origin)
	_apply_paws()
	if _skydive > 0.0:
		_apply_skydive()
	if _glance <= 0.0:
		return
	var angle := deg_to_rad(glance_degrees) * _glance
	for part: Array in [[&"head", 0.67], [&"spine", 0.33]]:
		var bone := _skeleton.find_bone(part[0])
		var turn := Quaternion(Vector3.UP, -angle * part[1])
		_skeleton.set_bone_pose_rotation(bone, _skeleton.get_bone_pose_rotation(bone) * turn)


## Spread-eagle pose while the fox is pulled through the door: arms out to the sides and a little
## forward, legs apart and trailing, back arched with the head up. Directions are in the
## skeleton's space (x left, y up, z forward); the whole fox is pitched forward on top of this.
const SKYDIVE := {
	&"upper_arm.L": Vector3(1.0, 0.45, 0.35), &"forearm.L": Vector3(0.8, 0.75, 0.45),
	&"upper_arm.R": Vector3(-1.0, 0.45, 0.35), &"forearm.R": Vector3(-0.8, 0.75, 0.45),
	&"thigh.L": Vector3(0.65, -0.55, -0.55), &"shin.L": Vector3(0.5, -0.2, -1.0),
	&"thigh.R": Vector3(-0.65, -0.55, -0.55), &"shin.R": Vector3(-0.5, -0.2, -1.0),
	&"head": Vector3(0.0, 0.7, 0.75), &"tail.1": Vector3(0.0, 0.5, -1.0),
}


func _apply_skydive() -> void:
	for bone_name: StringName in SKYDIVE:
		var bone := _skeleton.find_bone(bone_name)
		if bone < 0:
			continue
		_point_bone(bone, (SKYDIVE[bone_name] as Vector3).normalized(), _skydive)


## Turns a bone so it points along dir (skeleton space), blended by weight. Bones point along +y.
func _point_bone(bone: int, dir: Vector3, weight: float) -> void:
	var skeleton := _skeleton
	var global := skeleton.get_bone_global_pose(bone)
	var along := global.basis.y.normalized()
	if along.dot(dir) > 0.9999:
		return
	var turn := Quaternion(along, dir).slerp(Quaternion.IDENTITY, 1.0 - weight)
	var parent := skeleton.get_bone_parent(bone)
	var parent_basis := skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var local := parent_basis.inverse() * (Basis(turn) * global.basis)
	skeleton.set_bone_pose_rotation(bone, local.get_rotation_quaternion())


## Paw poses laid over the walk: the left paw on the hilt, the right one scratching.
func _apply_paws() -> void:
	var to_skeleton := _skeleton.global_transform.affine_inverse()
	if _grab_weight > 0.0 and _sword:
		var carried := _hip_grip().lerp(_upright_marker.global_position, _upright)
		var lean := _sword_lean_grip.global_position
		var grip := lean.lerp(carried, _carry_blend) if _dragging else lean
		_reach(&"upper_arm.L", &"forearm.L", &"", to_skeleton * grip, Vector3(1.0, 0.0, -1.0), _grab_weight)
		if _dragging:
			_drag_sword(grip)
	if _scratch_weight > 0.0:
		var wiggle := Vector3(0.02 * sin(_time * scratch_speed), 0.035 * sin(_time * scratch_speed * 2.0), 0.0)
		_reach(&"upper_arm.R", &"forearm.R", &"hand.R", _butt_marker.position + wiggle, Vector3(-1.0, 0.0, -0.6), _scratch_weight)
	if _coin_hand > 0.0:
		var hand := _pocket_marker.position.lerp(_flick_marker.position, _coin_hand_raise)
		_reach(&"upper_arm.R", &"forearm.R", &"hand.R", hand, Vector3(-1.0, -0.3, -0.4), _coin_hand)
	if _coin_in_hand:
		_coin.global_position = _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(&"hand.R")).origin


## Two-bone reach: bends the arm so the end of the lower bone lands on the target, elbow towards
## the pole. Everything is in skeleton space.
func _reach(upper_name: StringName, lower_name: StringName, end_name: StringName, target: Vector3,
		pole: Vector3, weight: float) -> void:
	var upper := _skeleton.find_bone(upper_name)
	var lower := _skeleton.find_bone(lower_name)
	var shoulder := _skeleton.get_bone_global_pose(upper).origin
	var elbow_now := _skeleton.get_bone_global_pose(lower).origin
	var l1 := shoulder.distance_to(elbow_now)
	var l2 := l1
	if end_name != &"":
		l2 = elbow_now.distance_to(_skeleton.get_bone_global_pose(_skeleton.find_bone(end_name)).origin)
	var to_target := target - shoulder
	var d := clampf(to_target.length(), 0.01, l1 + l2 - 0.001)
	var dir := to_target.normalized()
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var side := (pole - dir * pole.dot(dir)).normalized()
	var elbow := shoulder + dir * a + side * h
	_aim(upper, elbow - shoulder, weight)
	_aim(lower, shoulder + dir * d - elbow, weight)


## Turns a bone so its length axis points along the direction, blended by weight.
func _aim(bone: int, direction: Vector3, weight: float) -> void:
	var pose := _skeleton.get_bone_global_pose(bone)
	var along := pose.basis.y.normalized()
	var turn := Quaternion.IDENTITY.slerp(Quaternion(along, direction.normalized()), weight)
	_skeleton.set_bone_global_pose(bone, Transform3D(Basis(turn) * pose.basis, pose.origin))


## The grip rides on the left hip under the paw; the tip trails behind on the floor, so the blade tilts with each step
## and never sinks into the floor.
## The left hip, moving up and down with the hips as the fox walks.
func _hip_grip() -> Vector3:
	var bob := _skeleton.get_bone_pose_position(_skeleton.find_bone(&"hips")) - _hips_sit
	return _hip_marker.global_position + _fox.global_basis * bob


func _drag_sword(grip: Vector3) -> void:
	var drop := grip.y - FLOOR_Y
	var reach := sqrt(maxf(SWORD_LENGTH * SWORD_LENGTH - drop * drop, 0.0))
	var trail := Vector3(_tip.x - grip.x, 0.0, _tip.z - grip.z)
	if trail.length() < 0.001:
		trail = -_fox.global_basis.z
	var tip := grip + trail.normalized() * reach
	tip.y = FLOOR_Y + 0.01
	var hanging := grip + Vector3.DOWN * SWORD_LENGTH
	hanging.y = maxf(hanging.y, FLOOR_Y + 0.02)
	tip = tip.lerp(hanging, _upright)
	for barrel in _barrels:
		var out := Vector2(tip.x - barrel.x, tip.z - barrel.y)
		var clear := barrel.z + 0.05
		if out.length() < clear:
			out = out.normalized() * clear if out.length() > 0.001 else Vector2(clear, 0.0)
			tip.x = barrel.x + out.x
			tip.z = barrel.y + out.y
	var moved := tip.distance_to(_tip)
	_tip = tip
	_place_sword(grip, tip)
	_dust_wait -= get_process_delta_time()
	if moved > 0.004 and _upright < 0.3 and _dust_wait <= 0.0:
		_dust_wait = 0.035
		_puff(tip)


func _make_coin() -> void:
	_coin = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.06
	disc.bottom_radius = 0.06
	disc.height = 0.014
	disc.radial_segments = 16
	_coin.mesh = disc
	_coin.material_override = load(ENV_DIR + "mat_gold.tres")
	_coin.visible = false
	add_child(_coin)


## Without breaking stride: looks at the chest, pulls a coin from the right pocket and flicks it
## onto the coins on the floor, then looks ahead again.
func _flick_coin() -> void:
	var look := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	look.tween_property(self, "_look_chest", 1.0, coin_look_time)
	var paw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	paw.tween_interval(coin_look_time * 0.5)
	paw.tween_property(self, "_coin_hand", 1.0, coin_pocket_time)
	await paw.finished
	_coin.visible = true
	_coin_in_hand = true
	var raise := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	raise.tween_property(self, "_coin_hand_raise", 1.0, coin_raise_time)
	await raise.finished
	# A little dip, then the flick.
	var dip := create_tween()
	dip.tween_property(self, "_coin_hand_raise", 0.85, 0.12)
	dip.tween_property(self, "_coin_hand_raise", 1.15, 0.08)
	await dip.finished
	_coin_in_hand = false
	var start := _coin.global_position
	var end := _coin_landing.global_position
	var fly := create_tween()
	fly.tween_method(_coin_flight.bind(start, end), 0.0, 1.0, coin_flight_time)
	var settle := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	settle.tween_property(self, "_coin_hand", 0.0, 0.35).set_delay(0.1)
	settle.tween_property(self, "_coin_hand_raise", 0.0, 0.35).set_delay(0.1)
	await fly.finished
	# Lands flat with a small hop.
	var land := create_tween()
	land.tween_property(_coin, "rotation", Vector3(0.0, 1.3, 0.0), 0.08)
	land.tween_property(_coin, "global_position:y", end.y + 0.06, 0.08).set_ease(Tween.EASE_OUT)
	land.tween_property(_coin, "global_position:y", end.y, 0.08).set_ease(Tween.EASE_IN)
	var back := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	back.tween_interval(0.25)
	back.tween_property(self, "_look_chest", 0.0, coin_look_time)


## A spinning arc from the paw to the coins on the floor.
func _coin_flight(t: float, start: Vector3, end: Vector3) -> void:
	var p := start.lerp(end, t)
	p.y += coin_arc_height * 4.0 * t * (1.0 - t)
	_coin.global_position = p
	_coin.rotation = Vector3(t * TAU * coin_spins, t * 2.0, 0.0)


func _scratch() -> void:
	_scratched = true
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "_scratch_weight", 1.0, 0.35)
	tween.tween_interval(scratch_time)
	tween.tween_property(self, "_scratch_weight", 0.0, 0.35)


## The jump moves the root bone. Move the fox node to where it landed so the walk starts there.
func _bake_root_motion() -> void:
	var root_bone := _skeleton.find_bone("root")
	var landed := _skeleton.global_transform * _skeleton.get_bone_global_pose(root_bone).origin
	var rest := _skeleton.global_transform * _skeleton.get_bone_global_rest(root_bone).origin
	_fox.global_position += landed - rest
	_fox.global_position.y = FLOOR_Y
	_skeleton.set_bone_pose_position(root_bone, _skeleton.get_bone_rest(root_bone).origin)
	_root_baked = true


## Turns smoothly towards the point while walking. The fox slows down while it still faces away,
## so it curves round instead of snapping to the new direction.
func _walk_to(point: Vector3, last := false) -> void:
	if not is_inside_tree():
		return
	var flat := Vector3(point.x, _fox.global_position.y, point.z)
	while _fox.global_position.distance_to(flat) > 0.05:
		await get_tree().process_frame
		if _skipped or not is_inside_tree():
			return
		var delta := get_process_delta_time()
		var to_point := flat - _fox.global_position
		var target_yaw := atan2(to_point.x, to_point.z)
		var still_to_turn := absf(angle_difference(_fox.rotation.y, target_yaw))
		if _lift_done:
			_upright_target = 0.0
		elif still_to_turn > lift_turn_angle:
			_upright_target = 1.0
		elif _upright_target > 0.0:
			_upright_target = 0.0
			_lift_done = true
		_upright = move_toward(_upright, _upright_target, lift_speed * delta)
		var yaw := rotate_toward(_fox.rotation.y, target_yaw, turn_speed * delta)
		_fox.rotation.y = yaw
		var facing := Vector3(sin(yaw), 0.0, cos(yaw))
		var pace := clampf(facing.dot(to_point.normalized()), 0.2, 1.0)
		var step := minf(walk_speed * pace * delta, to_point.length())
		_fox.global_position += facing.lerp(to_point.normalized(), 0.5).normalized() * step
		if not _scratched and _fox.global_position.distance_to(_door_center()) < scratch_distance:
			_scratch()
		if not _door_opened and last and _distance_to_leaves() < _door_lead():
			_open_door()


## Distance from the fox to the closed leaves, along his way through the door.
func _distance_to_leaves() -> float:
	return _fox.global_position.z - _door_center().z


## How far out the door has to start opening: the squeeze, plus enough of the swing to clear the
## fox's face, plus his reach and a little room.
func _door_lead() -> float:
	return fox_front_reach + door_clearance + walk_speed * (door_squeeze_time + door_open_time * 0.35)


## Lifts the camera off and settles it in behind the fox, on his right, looking across to the left.
func _start_follow() -> void:
	await get_tree().create_timer(rise_delay).timeout
	if _rushing:
		return
	_tracking = true
	var rise := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	rise.tween_property(self, "_track_weight", 1.0, rise_time)


func _follow_transform() -> Transform3D:
	var forward := _fox.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP)
	var base := _fox.global_position
	var eye := base - forward * follow_back + right * follow_side + Vector3.UP * follow_height
	var look := base + forward * look_ahead + Vector3.UP * look_height
	return Transform3D(Basis.looking_at(look - eye), eye)


func _head() -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("head")).origin


func _head_top() -> Vector3:
	return _head() + Vector3.UP * HEAD_TOP * _fox.scale.y


func _door_center() -> Vector3:
	return _door_l.global_position.lerp(_door_r.global_position, 0.5)


func _open_door() -> Tween:
	_door_opened = true
	var open := deg_to_rad(door_open_degrees)
	var squeeze := deg_to_rad(door_squeeze_degrees)
	var doors := create_tween()
	# Pressed back a little, then let go: they spring open past the stop and settle.
	doors.tween_property(_door_l, "rotation:y", -squeeze, door_squeeze_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	doors.parallel().tween_property(_door_r, "rotation:y", squeeze, door_squeeze_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	doors.tween_property(_door_l, "rotation:y", open, door_open_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	doors.parallel().tween_property(_door_r, "rotation:y", -open, door_open_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	doors.parallel().tween_property(_door_sun, "light_energy", door_sun_open, door_open_time * 0.5)
	doors.parallel().tween_property(_door_glow, "light_energy", door_glow_open, door_open_time * 0.5)
	doors.parallel().tween_method(func(v: float) -> void: _glare.set_shader_parameter(&"strength", v), 0.0, door_glare_open, door_open_time * 0.5)
	doors.parallel().tween_method(func(v: float) -> void: _door_beam.set_shader_parameter(&"intensity", v), 0.0, door_beam_open, door_open_time * 0.5)

	return doors

## In front of the door the fox looks back over his right shoulder, towards the camera.
func _glance_back() -> void:
	glanced_back.emit()
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(v: float) -> void: _glance = v, 0.0, 1.0, glance_time)
	await tween.finished


## The camera rushes into the fox's eye while the light swells to full white. The eye is followed
## every frame, since the head is still turning during the rush.
func _rush_to_face() -> void:
	_tracking = false
	_rushing = true
	var from := _camera.global_transform
	var rush := create_tween().set_parallel()
	rush.tween_method(_rush_step.bind(from), 0.0, 1.0, rush_time) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	rush.tween_property(_env, "tonemap_exposure", white_out_exposure, rush_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	rush.tween_property(_door_sun, "light_energy", door_sun_peak, rush_time)
	rush.tween_property(_door_glow, "light_energy", door_glow_peak, rush_time)
	rush.tween_method(func(v: float) -> void: _glare.set_shader_parameter(&"strength", v), door_glare_open, door_glare_peak, rush_time)
	rush.tween_property(_white, "color:a", 1.0, rush_time * 0.35).set_delay(rush_time * 0.65)
	await rush.finished


func _rush_step(weight: float, from: Transform3D) -> void:
	# Flies in a straight line from where it stood into the eye, still facing the door. The heading
	# only settles a little at the start so the eye ends up dead centre.
	var eye := _eye()
	var line := eye - from.origin
	var end_pos := eye - line.normalized() * rush_end_distance
	var pos := from.origin.lerp(end_pos, weight)
	var heading := from.basis.get_rotation_quaternion().slerp(
			Basis.looking_at(line).get_rotation_quaternion(), minf(weight * 3.0, 1.0))
	_camera.global_transform = Transform3D(Basis(heading), pos)


func _head_basis() -> Basis:
	return (_skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("head"))).basis


## The fox's eye on the camera's side, from the head bone, before the fox's scale is applied.
func _eye() -> Vector3:
	var b := _head_basis()
	var s := _fox.scale.y
	var centre := _head() + b.y.normalized() * EYE_UP * s + b.z.normalized() * EYE_FORWARD * s
	var side := b.x.normalized() * EYE_SIDE * s
	var cam := _camera.global_position
	return centre + side if (centre + side).distance_to(cam) < (centre - side).distance_to(cam) else centre - side
