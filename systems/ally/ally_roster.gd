class_name AllyRoster
extends RefCounted
## The ally heroes there are. A hero listed here can be recruited, shows on the ally screen and can go into a run
## without anything else to change. Static only.

const FILES: Array[String] = [
	"res://data/allies/swordmaster.tres",
	"res://data/allies/mage.tres",
	"res://data/allies/archer.tres",
	"res://data/allies/healer.tres",
	"res://data/allies/tanker.tres",
]

## Loaded when first asked for: the heroes hold scenes whose scripts lead back here, so a preload would go in a circle.
static var _heroes: Array[AllyData] = []


## Every hero, in the order of FILES.
static func all() -> Array[AllyData]:
	if _heroes.is_empty():
		for file in FILES:
			_heroes.append(load(file) as AllyData)
	return _heroes


## Null when there is no ally with that id.
static func find(id: StringName) -> AllyData:
	for ally in all():
		if ally.id == id:
			return ally
	return null
