extends Node

## SaveManager stub reserved for Milestone 1 persistent chunk/player saves.

const SAVE_PATH: String = "user://tidewood_save.json"


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	return false


func load_game() -> bool:
	return false


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
