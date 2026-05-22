extends Node

var player_scene = preload("res://scenes/player/Player.tscn")

func build_stage(level_path: String):

	# Load level
	var level_scene = load(level_path)
	var level = level_scene.instantiate()

	# Return completed level
	return level
