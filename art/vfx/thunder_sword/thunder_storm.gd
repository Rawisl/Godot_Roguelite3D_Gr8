class_name ThunderStorm
extends SwordFxPart
## The storm that comes up as the lightning greatsword gathers its strength for its last blow: dark clouds run together in the
## sky behind the commander, as the camera sees it, and wheel about an eye that is open to the camera, the world goes dim under them and the camera steps back to show the sky. As the blade
## points up, lightning breaks out of the eye into it and the dragon comes down out of there (ThunderDragon.dive). With the blow
## the storm breaks up. One whose swing is broken off goes away.
## "Reduce flashing" leaves out the flashes.

## Metres above the ground the clouds hang and behind the commander they lie, seconds they take to gather and to go, and seconds they stay once the blow has landed.
@export var height := 8.6
@export var behind := 4.6
@export var gather_time := 0.85
@export var leave_time := 0.7
@export var stays := 0.3
## How dark the world gets, 0 to 1, and how fast a flash goes out, in shares a second.
@export_range(0.0, 1.0) var dusk := 0.95
@export var flash_fade := 3.2
@export_group("Clouds")
@export var lumps := 130
## Metres from the middle they lie, how big one is, and how far up and down they are strewn.
@export var ring := Vector2(1.7, 6.4)
@export var lump_size := Vector2(1.3, 2.5)
@export var thick := 1.0
@export_group("Lightning")
@export var bolt_time := 0.3
## Share of the billows that glow at any moment, and in a fierce storm.
@export_range(0.0, 1.0) var glow := 0.1
@export_range(0.0, 1.0) var fierce_glow := 0.3
@export_group("View")
## Metres of the world the camera shows from top to bottom, how much higher its middle is, and seconds it takes there and back.
@export var view_height := 17.0
@export var view_rise := 3.8
@export var view_time := 0.8
@export var view_back_time := 0.55

var _player: AnimationPlayer
var _clip := &""
var _gathered := 0.0
var _way := 0.0
## Who holds the sword it comes of. Over another player's fox it leaves this screen as it is.
var holder: Node3D
var _left := INF
var _flash := 0.0
var _bolt_age := INF
var _bolts: Array[MeshInstance3D] = []
var _reduce_flash := false

@onready var _clouds := $Clouds as MultiMeshInstance3D
@onready var _dusk := $Dusk as MeshInstance3D
@onready var _rumble := $Rumble as AudioStreamPlayer
@onready var _crack := $Crack as AudioStreamPlayer


func _ready() -> void:
	super()
	top_level = true
	_strew()
	var band := MeshRows.new()
	band.quad([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Vector3.ONE], [Vector2(0, -1), Vector2(1, -1), Vector2(0, 1), Vector2(1, 1)], Vector2.ZERO)
	var quad := band.done()
	for node in $Bolts.get_children():
		_bolts.append(node as MeshInstance3D)
		_bolts[-1].mesh = quad
		_bolts[-1].hide()
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduce_flash":
			_reduce_flash = value == true)
	hide()


## Lays the lumps out round the eye, the big ones outside, always the same way.
func _strew() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	all.use_colors = true
	all.mesh = _clouds.multimesh.mesh
	all.instance_count = lumps
	for i in lumps:
		# In no order from the middle out, so that the first of them are a whole storm too.
		var out := sqrt(lerpf(ring.x * ring.x, ring.y * ring.y, fmod((i + 0.5) * 0.618034, 1.0)))
		var share := inverse_lerp(ring.x, ring.y, out)
		all.set_instance_transform(i, Transform3D.IDENTITY)
		all.set_instance_custom_data(i, Color(i * 2.39996, out, dice.randf_range(-thick, thick) * (0.4 + 0.6 * share), lerpf(lump_size.x, lump_size.y, share) * dice.randf_range(0.6, 1.3)))
		all.set_instance_color(i, Color(dice.randf(), 0.0, 0.0))
	_clouds.multimesh = all
	var wide := ring.y * 1.7 + lump_size.y * 2.0
	_clouds.custom_aabb = AABB(Vector3(-wide * 1.5, -4.0, -wide), Vector3(wide * 3.0, 8.0, wide * 2.0))


## Comes up over that place of the ground, as long as player plays the clip it plays now. There is more lightning in a fierce one.
func gather(over: Vector3, player: AnimationPlayer, is_fierce := false) -> void:
	ShaderParams.set_param(_clouds, &"glow", 0.0 if _reduce_flash else fierce_glow if is_fierce else glow)
	_player = player
	_clip = StringName(player.current_animation)
	global_position = over
	var camera := get_viewport().get_camera_3d()
	var away := -camera.global_basis.z if camera != null else Vector3.FORWARD
	away = Vector3(away.x, 0.0, away.z).normalized()
	global_basis = Basis(Vector3.UP, atan2(-away.x, -away.z))
	# Fewer of them where every layer costs.
	_clouds.multimesh.visible_instance_count = roundi(lumps * (phone_share if PhoneInput.enabled else 1.0))
	_clouds.position = Vector3(0.0, height, -behind)
	_way = 1.0 / gather_time
	_left = INF
	_flash = 0.0
	ShaderParams.set_param(_dusk, &"middle", over + Vector3.UP)
	_dusk.visible = not SkillActor.is_shown_only(holder)
	show()
	_show_it()
	if SkillActor.is_heard(holder):
		_rumble.play()
	if not SkillActor.is_shown_only(holder):
		EventBus.camera_pull_back_requested.emit(view_height, view_rise, view_time)


func is_out() -> bool:
	return visible


## The eye of the storm, out of which the dragon comes.
func eye() -> Vector3:
	return _clouds.global_position


## Lightning breaks out of the eye into the blade, whose point is there.
func break_out(point: Vector3) -> void:
	if not is_out():
		return
	_flash = 1.0
	_bolt_age = 0.0
	for i in _bolts.size():
		var bolt := _bolts[i]
		bolt.global_position = point
		var side := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / _bolts.size() + 0.7) * (0.0 if i == 0 else ring.x)
		ShaderParams.set_param(bolt, &"way", eye() + side - point)
		ShaderParams.set_param(bolt, &"seed", randf())
	if SkillActor.is_heard(holder):
		_crack.play()
	_show_it()


## The blow has landed; the storm stays so many seconds longer than it does by itself.
func strike(longer := 0.0) -> void:
	if not is_out():
		return
	_flash = 1.0
	_left = stays + longer


func leave() -> void:
	_player = null
	_left = INF
	if _way < 0.0:
		return
	_way = -1.0 / leave_time
	if not SkillActor.is_shown_only(holder):
		EventBus.camera_pull_back_requested.emit(0.0, 0.0, view_back_time)


func _exit_tree() -> void:
	if _way > 0.0:
		leave()


func _process(delta: float) -> void:
	super(delta)
	if not visible:
		return
	if _left == INF and _way > 0.0 and (not is_instance_valid(_player) or _player.current_animation != _clip):
		leave()
	_left -= delta
	if _left <= 0.0:
		leave()
	_gathered = clampf(_gathered + _way * delta, 0.0, 1.0)
	_flash = maxf(_flash - flash_fade * delta, 0.0)
	_bolt_age += delta
	_show_it()
	if _way < 0.0 and _gathered <= 0.0:
		_way = 0.0
		hide()


func _show_it() -> void:
	var flash := 0.0 if _reduce_flash else _flash
	ShaderParams.set_param(_clouds, &"gathered", _gathered)
	ShaderParams.set_param(_clouds, &"flash", flash)
	ShaderParams.set_param(_dusk, &"dusk", smoothstep(0.0, 1.0, _gathered) * dusk)
	ShaderParams.set_param(_dusk, &"flash", flash)
	for bolt in _bolts:
		bolt.visible = _bolt_age < bolt_time and not _reduce_flash
		ShaderParams.set_param(bolt, &"age", clampf(_bolt_age / bolt_time, 0.0, 1.0))
