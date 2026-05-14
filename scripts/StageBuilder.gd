extends Node

var grid_size: float = 64.0
var grid_origin: Vector2 = Vector2.ZERO

const BLOCK_SCENE := preload("res://scenes/Block.tscn")

func setup(new_grid_size: float, new_grid_origin: Vector2) -> void:
	grid_size = new_grid_size
	grid_origin = new_grid_origin

func snap_scalar(v: float, step: float, origin: float = 0.0) -> float:
	return round((v - origin) / step) * step + origin

func ceil_to_grid(v: float, step: float, origin: float = 0.0) -> float:
	var cells = ceil((v - origin) / step)
	return cells * step + origin

func floor_to_grid(v: float, step: float, origin: float = 0.0) -> float:
	var cells = floor((v - origin) / step)
	return cells * step + origin

func make_platform(parent: Node, viewport_size: Vector2, y: float, margin_px: float = 128.0, tile: float = 64.0) -> void:
	var start_x := margin_px
	var end_x := viewport_size.x - margin_px
	if end_x <= start_x:
		return

	var y_center := snap_scalar(y, grid_size, grid_origin.y)

	var half := tile * 0.5
	var first_center_x := ceil_to_grid(start_x + half, grid_size, grid_origin.x)
	var last_center_x := floor_to_grid(end_x - half, grid_size, grid_origin.x)

	if last_center_x < first_center_x:
		return

	var cols := int(floor((last_center_x - first_center_x) / tile)) + 1
	if cols <= 0:
		return

	for i in cols:
		var b := BLOCK_SCENE.instantiate()
		b.position = Vector2(first_center_x + i * tile, y_center)
		parent.add_child(b)

func spawn_block_at(parent: Node, pos: Vector2) -> void:
	var b = BLOCK_SCENE.instantiate()
	b.position = pos
	parent.add_child(b)

func place_block_pattern(parent: Node, anchor_pos: Vector2, rot: float, offsets: Array[Vector2]) -> void:
	for off in offsets:
		var rotated := off.rotated(rot)
		spawn_block_at(parent, anchor_pos + rotated)
