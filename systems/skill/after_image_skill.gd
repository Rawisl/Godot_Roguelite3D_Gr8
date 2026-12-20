class_name AfterImageSkill
extends TimedSkill
## After Image: for duration seconds every dodge the commander starts (EventBus.commander_dodged) leaves an
## image of the commander where the dodge began. BURST_DELAY seconds later the image bursts: every enemy within
## radius of it takes damage, each enemy once per image (the same enemy standing in two images' reach takes both).
## Nothing else makes an image: only a real dodge does. The time running out stops new images, but the ones
## already left still burst, so the node lives until the last of them has. The skill is carried by the
## commander, but only the carrying ends with it: when the commander dies or enters Commander mode no new
## images are taken and the ones on the ground play on. At most MAX_IMAGES are waiting to burst at once. The
## cooldown counts the effect length from the cast, so the extra half second the node lives holds nothing
## back. It never moves or holds an enemy. Its moment for the sound is "burst". A single tier skill.

## Game seconds from the dodge to the burst of its image.
const BURST_DELAY := 0.5
## Most images waiting to burst at the same time.
const MAX_IMAGES := 5

## An image was left: which one (counting from 0 in this cast) and where.
signal image_left(index: int, origin: Vector3)
## An image burst. main_beat is true for the first image of the cast that hit an enemy: the only one that
## shakes the camera and stops the game for a moment.
signal burst(index: int, point: Vector3, main_beat: bool)

## Images waiting to burst: {index, origin, made (elapsed seconds), at (elapsed seconds of the burst)}.
var _images: Array[Dictionary] = []
var _made := 0
var _cut := false
var _beat_given := false


func effect_length() -> float:
	return value(&"duration")


func _ready() -> void:
	super._ready()
	EventBus.commander_dodged.connect(_on_dodged)
	EventBus.commander_died.connect(_on_commander_cut)
	EventBus.town_state_changed.connect(_on_town_state_changed)


## True while a dodge still leaves an image: the time is not up, the commander is not cut away and fewer than
## MAX_IMAGES wait.
func is_taking() -> bool:
	return is_active() and _images.size() < MAX_IMAGES


## True while the time is not up and the commander is not cut away, whatever the images waiting.
func is_active() -> bool:
	return _open_at(elapsed)


## How many images wait to burst.
func image_count() -> int:
	return _images.size()


## The images waiting to burst: {index, origin, made, at}. The effect draws them from this.
func image_states() -> Array[Dictionary]:
	return _images.duplicate()


## The reach of a burst.
func reach() -> float:
	return value(&"radius")


func _on_dodged(origin: Vector3, _direction: Vector3) -> void:
	if not is_taking():
		return
	var image := {"index": _made, "origin": origin, "made": elapsed, "at": elapsed + BURST_DELAY}
	_images.append(image)
	_made += 1
	image_left.emit(int(image.index), origin)


func _on_commander_cut() -> void:
	_cut = true


func _on_town_state_changed(inside: bool) -> void:
	if inside:
		_cut = true


func _advance(_from: float, to: float) -> bool:
	while not _images.is_empty() and to >= float(_images[0].at):
		_burst(_images.pop_front())
	return _open_at(to) or not _images.is_empty()


## True while the time is not up at game second at and the commander is not cut away, so a dodge may still come.
func _open_at(at: float) -> bool:
	return not _cut and at < effect_length()


func _burst(image: Dictionary) -> void:
	var point: Vector3 = image.origin
	EventBus.skill_moment.emit(data.id, &"burst", point)
	var landed := 0
	for enemy in targets_in_circle(point, reach()):
		if not is_instance_valid(enemy):
			continue
		hit(enemy, value(&"damage"), TimedSkill.flat_dir(point, enemy))
		landed += 1
	var main_beat := landed > 0 and not _beat_given
	_beat_given = _beat_given or main_beat
	burst.emit(int(image.index), point, main_beat)
