class_name CapsText
extends RefCounted
## Upper-cases the text under a node, because Cormorant SC draws lower case as small caps and a
## mixed-case string looks uneven. strings.csv stays mixed case for the HUD and tooltips.
## Nodes in the group "keep_case" (and their children), LineEdit and TextEdit are left alone.
## Safe to call again after a text was rewritten.

const KEEP_CASE := &"keep_case"


static func apply(root: Node) -> void:
	if root.is_in_group(KEEP_CASE) or root is LineEdit or root is TextEdit:
		return
	if root is Label:
		(root as Label).uppercase = true
	elif root is RichTextLabel:
		var rich := root as RichTextLabel
		rich.text = rich.text.to_upper()
	elif root is OptionButton:
		var list := root as OptionButton
		for i in list.item_count:
			list.set_item_text(i, list.get_item_text(i).to_upper())
	elif root is Button:
		var button := root as Button
		button.text = button.text.to_upper()
	elif root is TabContainer:
		var tabs := root as TabContainer
		for i in tabs.get_tab_count():
			tabs.set_tab_title(i, tabs.get_tab_title(i).to_upper())
	for child in root.get_children():
		apply(child)
