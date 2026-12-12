extends Node3D
## Plays the smoothed 7-hit combo in groups: (1,2) (3,4) (5,6) (7).
## Hits run straight on; between groups the fox can hold its pose for `group_pause`
## seconds. The sequence loops. Slider: game speed. Space: restart from hit 1.

const MODEL := preload("res://contents/assets/characters/fox_commander/animations/fox_combo7.glb")
const COMBO_ANIMATIONS := preload("res://contents/assets/characters/fox_commander/animations/fox_combo7_low_windup.res")
const TRAIL := preload("res://art/vfx/fox_commander/combo7_trail.gd")
const HIT_FX := preload("res://art/vfx/fox_commander/combo7_hit_fx.gd")
const SWORD_PALETTES := preload("res://art/vfx/sword_palettes.gd").DEFAULTS
const GROUPS: Array = [[1, 2], [3, 4], [5, 6], [7]]
const FINISHER_WINDUP_SPEED := 0.60

@export var group_pause := 0.0
@export var loop_pause := 0.0

var _ap: AnimationPlayer
var _label: Label
var _group := 0
var _hit := 0
var _wait := 0.0


func _ready() -> void:
	_build_stage()
	var fox := MODEL.instantiate()
	add_child(fox)
	_ap = fox.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_ap.remove_animation_library(&"")
	_ap.add_animation_library(&"", COMBO_ANIMATIONS)
	_ap.animation_finished.connect(_on_finished)
	var trail := TRAIL.new()
	trail.model = MODEL
	trail.player = _ap
	trail.fox = fox
	add_child(trail)
	var hit := HIT_FX.new()
	hit.sword = fox.find_child("FoxSword", true, false) as Node3D
	hit.player = _ap
	add_child(hit)
	_build_ui(trail, hit)
	_start()


func _process(delta: float) -> void:
	if _ap.current_animation == &"Combo7_7" and _ap.speed_scale < 1.0 \
			and _ap.current_animation_position >= TRAIL.FINISHER_SWEEP_START:
		_ap.speed_scale = TRAIL.FINISHER_SWING_SPEED
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_play_current()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		_start()


func _start() -> void:
	_group = 0
	_hit = 0
	_wait = 0.0
	_play_current()


func _play_current() -> void:
	var id: int = GROUPS[_group][_hit]
	_ap.speed_scale = FINISHER_WINDUP_SPEED if id == 7 else 1.0
	_ap.play("Combo7_%d" % id, 0.0)
	_label.text = "Hit %d   (group %d of %d)" % [id, _group + 1, GROUPS.size()]


func _on_finished(_anim: StringName) -> void:
	_hit += 1
	if _hit < GROUPS[_group].size():
		_play_current()
		return
	_hit = 0
	_group += 1
	if _group >= GROUPS.size():
		_group = 0
		_wait = loop_pause
	else:
		_wait = group_pause
	if _wait <= 0.0:
		_play_current()
		return
	_label.text += "   - pause"


func _build_stage() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(3.3, 2.0, -2.1)
	add_child(cam)
	cam.look_at(Vector3(0, 0.65, 0.25))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.22, 0.26)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.6)
	add_child(env)
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	floor.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.4, 0.36)
	floor.material_override = mat
	add_child(floor)


func _build_ui(trail: Node, hit: Node) -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(16, 16)
	layer.add_child(box)
	_label = Label.new()
	box.add_child(_label)
	var row := HBoxContainer.new()
	box.add_child(row)
	var speed_label := Label.new()
	speed_label.text = "Speed x1.00"
	row.add_child(speed_label)
	var slider := HSlider.new()
	slider.min_value = 0.05
	slider.max_value = 2.0
	slider.step = 0.05
	slider.value = 1.0
	slider.custom_minimum_size = Vector2(220, 0)
	slider.value_changed.connect(func(v: float) -> void:
		Engine.time_scale = v
		speed_label.text = "Speed x%.2f" % v)
	row.add_child(slider)
	var sword := OptionButton.new()
	var weapon_ids := SWORD_PALETTES.keys()
	for weapon_id: StringName in weapon_ids:
		sword.add_item(tr("weapon.%s.name" % weapon_id))
	box.add_child(sword)
	var select_sword := func(index: int) -> void:
		var palette := SWORD_PALETTES[weapon_ids[index]] as SkillPalette
		trail.support_color = palette.band
		hit.sword_color = palette.band
	sword.item_selected.connect(select_sword)
	sword.select(0)
	select_sword.call(0)
	var hint := Label.new()
	hint.text = "Space: restart from hit 1"
	box.add_child(hint)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
