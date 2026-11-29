class_name ViewHint
extends Label
## Reminder of the view key, shown once when the run's HUD appears: it names the camera rig's key,
## stays for show_time and fades out. Later waves of the same run do not bring it back.

## Seconds the reminder stays fully visible.
@export var show_time: float = 5.0
## Seconds it takes to fade out.
@export var fade_time: float = 0.6


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	text = tr(&"hud.view_hint").format({"key": OS.get_keycode_string(_view_key())})
	modulate.a = 1.0
	visible = true
	var fade := create_tween()
	fade.tween_interval(show_time)
	fade.tween_property(self, ^"modulate:a", 0.0, fade_time)
	fade.tween_callback(hide)


func _view_key() -> Key:
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig != null:
		return rig.view_toggle_key
	var rig_script: Script = load("res://systems/camera/camera_rig.gd")
	return rig_script.get_property_default_value(&"view_toggle_key") as Key
