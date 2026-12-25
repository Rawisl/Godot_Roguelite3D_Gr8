class_name PhoneInput
extends RefCounted

static var enabled: bool = _detect()

static func _detect() -> bool:
	# The homebrew Switch build: its screen is touched like a phone, and its buttons are bound beside the keys.
	if OS.has_feature("switch"):
		return true
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval(
			"/iPhone|iPod|Android.*Mobile/i.test(navigator.userAgent) || navigator.userAgentData?.mobile === true", true))
	if OS.has_feature("android") or OS.has_feature("ios"):
		var screen := DisplayServer.screen_get_size()
		var dpi := DisplayServer.screen_get_dpi()
		return dpi > 0 and minf(screen.x, screen.y) * 160.0 / dpi < 600.0
	return false
