class_name WorldCover
extends RefCounted
## While a page that hides the whole screen is open, the viewport draws no 3D: the menu room or the
## paused run behind it would be rendered every frame for nobody.

static var _pages := 0


## Call from the page's _ready. It counts until the page leaves the tree.
static func add(page: Node) -> void:
	var viewport := page.get_viewport()
	_pages += 1
	viewport.disable_3d = true
	page.tree_exiting.connect(func() -> void:
		_pages -= 1
		viewport.disable_3d = _pages > 0, CONNECT_ONE_SHOT)
