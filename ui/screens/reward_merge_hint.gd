class_name RewardMergeHint
extends TextureRect
## One recipe hint on a reward card: the result icon in a circle. Hovering shows the recipe as
## ingredient + ingredient = result, each ingredient with one dot per level it must reach.
## The tooltip is built fresh every time it is asked for, because Godot frees it when it closes.

var _recipe: MergeRecipe
var _tip: Dictionary = {}

## `tip` carries the look of the tooltip: icon_size (Vector2), dot_radius, dot_gap (float), dot_color (Color).
func setup(recipe: MergeRecipe, tip: Dictionary) -> void:
	_recipe = recipe
	_tip = tip
	texture = recipe.result.icon
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

func _make_custom_tooltip(_for_text: String) -> Object:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_ingredient(_recipe.ingredient_a))
	row.add_child(_sign(&"reward.merge.plus"))
	row.add_child(_ingredient(_recipe.ingredient_b))
	row.add_child(_sign(&"reward.merge.equals"))
	row.add_child(_icon(_recipe.result))
	return row

func _icon(data: SkillData) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = data.icon
	icon.custom_minimum_size = _tip.get("icon_size", Vector2.ZERO)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return icon

func _ingredient(data: SkillData) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_child(_icon(data))
	var dots := Dots.new()
	dots.count = data.get_max_level()
	dots.radius = _tip.get("dot_radius", 0.0)
	dots.gap = _tip.get("dot_gap", 0.0)
	dots.color = _tip.get("dot_color", Color.WHITE)
	dots.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(dots)
	return column

func _sign(key: StringName) -> Label:
	var label := Label.new()
	label.text = tr(key)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label

## A row of filled circles, one per level.
class Dots extends Control:
	var count := 0
	var radius := 0.0
	var gap := 0.0
	var color := Color.WHITE

	func _get_minimum_size() -> Vector2:
		var width := count * radius * 2.0 + maxi(count - 1, 0) * gap
		return Vector2(width, radius * 2.0)

	func _draw() -> void:
		for i in count:
			draw_circle(Vector2(radius + i * (radius * 2.0 + gap), radius), radius, color)
