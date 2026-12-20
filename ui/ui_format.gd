class_name UiFormat
extends RefCounted
## Formats numbers and times the same way regardless of the OS locale.

static func time_mmss(seconds: float) -> String:
	var total := maxi(ceili(seconds), 0)
	return "%02d:%02d" % [floori(total / 60.0), total % 60]

static func decimal(value: float, digits: int = 1) -> String:
	return "%.*f" % [digits, value]

## Whole numbers without ".0" (3, not 3.0), others with up to `digits` decimals.
static func num(value: float, digits: int = 1) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	return String.num(value, digits)

## Model tier (bậc) of a tower level; the rule lives in TowerData.model_tier.
static func model_tier(level: int) -> int:
	return TowerData.model_tier(level)

## A text with its **marked** parts as plain words, for the labels that cannot highlight.
static func plain(text: String) -> String:
	return text.replace("**", "")


## A text with its **marked** parts as bold and in the given colour, for a RichTextLabel with bbcode on.
static func marked(text: String, colour: Color) -> String:
	var parts := text.split("**")
	var out := ""
	for i in parts.size():
		out += "[b][color=#%s]%s[/color][/b]" % [colour.to_html(false), parts[i]] if i % 2 == 1 else parts[i]
	return out


## Fills named placeholders such as {gold} instead of concatenating strings.
static func tr_fmt(key: StringName, params: Dictionary) -> String:
	return TranslationServer.translate(key).format(params)
