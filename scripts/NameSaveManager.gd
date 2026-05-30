extends Node

const SAVE_PATH := "user://saved_names.json"
const MAX_NAMES := 15

var names: Array[String] = []


func load_names() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		names = []
		return

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(file.get_as_text())

	if data is Array:
		names.clear()

		for item in data:
			names.append(str(item))


func save_names() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(names))


func add_name(new_name: String) -> void:
	new_name = new_name.strip_edges()

	if new_name == "":
		return

	if names.has(new_name):
		names.erase(new_name)

	names.push_front(new_name)

	if names.size() > MAX_NAMES:
		names.resize(MAX_NAMES)

	save_names()
