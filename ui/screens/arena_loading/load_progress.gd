class_name LoadProgress
extends Control
## A bar and a line of text at the foot of the loading card: what of a map has come over the network, then how much of
## it is ready to be drawn. Shown only while one of the two goes on.

const MEGABYTE := 1000000.0

## Gives [bytes in, bytes in all]; asked every frame while a download shows.
var _bytes := Callable()

@onready var _bar: ProgressBar = %Bar
@onready var _text: Label = %Text


func _ready() -> void:
	hide_all()


func follow_download(bytes: Callable) -> void:
	_bytes = bytes
	_process(0.0)
	show()
	set_process(true)


## ratio: 0 to 1; first, so a caller can bind the key.
func show_share(ratio: float, key: StringName) -> void:
	set_process(false)
	_bar.value = clampf(ratio, 0.0, 1.0) * _bar.max_value
	_text.text = tr(key).format({"percent": roundi(ratio * 100.0)})
	show()


func hide_all() -> void:
	set_process(false)
	hide()


func _process(_delta: float) -> void:
	if not _bytes.is_valid():
		return
	var told: Array[int] = _bytes.call()
	var ratio := float(told[0]) / maxi(told[1], 1)
	_bar.value = ratio * _bar.max_value
	_text.text = tr(&"loading.download").format({"percent": floori(ratio * 100.0),
			"done": "%.1f" % (told[0] / MEGABYTE), "total": "%.1f" % (told[1] / MEGABYTE)})
