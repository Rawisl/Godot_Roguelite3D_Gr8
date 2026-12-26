extends SaveRepository
## Keeps the save in memory for a test. A wave that starts or a run that ends writes the save, and without this
## that is the save of whoever runs the test, their account's copy included.
##     const MemorySave := preload("res://tests/memory_save.gd")
##     MemorySave.use()  # first line of _ready, before anything starts a run

var _stored: Dictionary = {}


## Puts an empty save in place of the real one until the game closes. The real one is not put back: a write still
## on its way when the test ends would reach it.
static func use() -> void:
	SaveManager.set_repository(new())
	SaveManager.load_save()


func has_data() -> bool:
	return not _stored.is_empty()


func load_data() -> Dictionary:
	last_error = OK if has_data() else ERR_FILE_NOT_FOUND
	return _stored.duplicate(true)


func save_data(envelope: Dictionary) -> Error:
	_stored = envelope.duplicate(true)
	last_error = OK
	return OK
