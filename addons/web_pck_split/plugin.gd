@tool
extends EditorPlugin

const PackSplit := preload("res://addons/web_pck_split/pack_split.gd")

var _split: EditorExportPlugin


func _enter_tree() -> void:
	_split = PackSplit.new()
	add_export_plugin(_split)


func _exit_tree() -> void:
	remove_export_plugin(_split)
	_split = null
