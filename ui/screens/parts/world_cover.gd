class_name WorldCover
extends RefCounted
## While a page that hides the whole screen is open, the viewport draws no 3D: the menu room or the
## paused run behind it would be rendered every frame for nobody.

static var _pages := 0


## Call from the page's _ready. It counts until the page leaves the tree.
static func add(page: Node) -> void:
	var viewport := page.get_viewport()
	cover(viewport)
	page.tree_exiting.connect(uncover.bind(viewport), CONNECT_ONE_SHOT)


## For what hides the screen only part of the time. Each call needs its own uncover.
static func cover(viewport: Viewport) -> void:
	_pages += 1
	viewport.disable_3d = true


static func uncover(viewport: Viewport) -> void:
	_pages -= 1
	viewport.disable_3d = _pages > 0
