extends Node

var _grid_size: float = 64.0
var _grid_origin: Vector2 = Vector2.ZERO

func setup(grid_size: float, grid_origin: Vector2) -> void:
	_grid_size = grid_size
	_grid_origin = grid_origin

func build_stage(level_path: String) -> Node:
	var level_scene = load(level_path)
	var level = level_scene.instantiate()
	return level

func snap_scalar(value: float, grid_size: float, origin: float = 0.0) -> float:
	return round((value - origin) / grid_size) * grid_size + origin

func snap_to_grid(pos: Vector2) -> Vector2:
	return Vector2(
		snap_scalar(pos.x, _grid_size, _grid_origin.x),
		snap_scalar(pos.y, _grid_size, _grid_origin.y)
	)

func place_block_pattern(parent: Node, pos: Vector2, rot: float, pattern: Array[Vector2]) -> void:
	for off in pattern:
		var block := preload("res://scenes/stage/Block.tscn").instantiate()
		block.position = pos + off.rotated(rot)
		block.rotation = rot
		parent.add_child(block)
