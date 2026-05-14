extends Camera2D

@export var follow_smooth: float = 8.0      # how quickly camera moves to center
@export var zoom_smooth: float = 5.0        # how quickly zoom changes

@export var close_zoom: Vector2 = Vector2(1.0, 1.0)   # zoom when players are close
@export var far_zoom:   Vector2 = Vector2(0.6, 0.6)   # zoom when players are far apart

@export var min_span: float = 300.0   # distance where we are fully at close_zoom
@export var max_span: float = 1600.0  # distance where we are fully at far_zoom

enum Mode { PLAY, FIXED }
var mode: Mode = Mode.PLAY

var fixed_pos: Vector2 = Vector2.ZERO
var fixed_zoom: Vector2 = Vector2(0.6, 0.6)

func _ready() -> void:
	make_current()

func set_play_mode() -> void:
	mode = Mode.PLAY

func set_fixed_mode(center: Vector2, zoom: Vector2) -> void:
	mode = Mode.FIXED
	fixed_pos = center
	fixed_zoom = zoom

func _process(delta: float) -> void:
	
	if mode == Mode.FIXED:
		# Gently interpolate to the fixed settings
		global_position = global_position.lerp(fixed_pos, clamp(follow_smooth * delta, 0.0, 1.0))
		zoom = zoom.lerp(fixed_zoom, clamp(zoom_smooth * delta, 0.0, 1.0))
		return
		
	var players = get_tree().get_nodes_in_group("players")
	if players.is_empty():
		return

	# -----------------------
	# 1) Centroid + spread
	# -----------------------
	var centroid := Vector2.ZERO

	var first_pos: Vector2 = players[0].global_position
	var min_p: Vector2 = first_pos
	var max_p: Vector2 = first_pos

	for p in players:
		var pos: Vector2 = p.global_position
		centroid += pos

		min_p.x = min(min_p.x, pos.x)
		min_p.y = min(min_p.y, pos.y)
		max_p.x = max(max_p.x, pos.x)
		max_p.y = max(max_p.y, pos.y)

	centroid /= float(players.size())

	var span: Vector2 = max_p - min_p
	var dist: float = max(span.x, span.y)   # “how far apart” the group is

	# -----------------------
	# 2) Follow centroid
	# -----------------------
	var pos_t: float = clamp(follow_smooth * delta, 0.0, 1.0)
	global_position = global_position.lerp(centroid, pos_t)

	# -----------------------
	# 3) Zoom based on spread
	# -----------------------
	var t: float
	if dist <= min_span:
		t = 0.0
	elif dist >= max_span:
		t = 1.0
	else:
		t = (dist - min_span) / (max_span - min_span)

	var target_zoom: Vector2 = close_zoom.lerp(far_zoom, t)
	var z_t: float = clamp(zoom_smooth * delta, 0.0, 1.0)
	zoom = zoom.lerp(target_zoom, z_t)
