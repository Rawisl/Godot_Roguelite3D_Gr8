class_name UpdateLogItem
extends Resource
## One line of an update log section, with optional sub lines under it.

## Shown bold before the text, e.g. 2 in "2 new bosses". 0 = no number.
@export var count: int = 0
@export var text_key: StringName  # locale key, UI calls tr(text_key)
## Locale keys of the "+" lines shown under this one.
@export var sub_keys: Array[StringName] = []
