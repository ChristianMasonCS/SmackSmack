extends Node2D

const L_PLAYER        := 1 << 2
const L_HAZARD_DAMAGE := 1 << 4

@export var damage: int = 1
@export var base_knockback_speed: float = 1400.0
@export var knockback_duration: float = 0.12
@export var pressure_on_hit: int = 1

# How big the hurt zone should be (in pixels)
@export var hitbox_width: float = 120.0
@export var hitbox_height: float = 40.0
@export var hitbox_offset: Vector2 = Vector2(0, 0)  # shift it to line up with the tips

var dmg_area: Area2D
var dmg_collision: CollisionShape2D
var dmg_shape: RectangleShape2D


func _ready() -> void:
	# --- ensure DamageArea exists ---
	dmg_area = get_node_or_null("DamageArea") as Area2D
	if dmg_area == null:
		dmg_area = Area2D.new()
		dmg_area.name = "DamageArea"
		add_child(dmg_area)
		dmg_area.position = Vector2.ZERO

	# --- ensure CollisionShape2D exists under DamageArea ---
	dmg_collision = dmg_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if dmg_collision == null:
		dmg_collision = CollisionShape2D.new()
		dmg_collision.name = "CollisionShape2D"
		dmg_area.add_child(dmg_collision)
		dmg_collision.position = Vector2.ZERO

	# --- ensure RectangleShape2D shape exists ---
	dmg_shape = dmg_collision.shape as RectangleShape2D
	if dmg_shape == null:
		dmg_shape = RectangleShape2D.new()
		dmg_collision.shape = dmg_shape

	# size + offset so it covers the spike tips area
	dmg_shape.extents = Vector2(hitbox_width * 0.5, hitbox_height * 0.5)
	dmg_area.position = hitbox_offset

	# collision layer/mask
	dmg_area.collision_layer = L_HAZARD_DAMAGE
	dmg_area.collision_mask = L_PLAYER
	dmg_area.monitoring = true
	dmg_area.monitorable = true

	dmg_area.body_entered.connect(_on_body_entered)

	# debug
	print("[SPIKES] ready at", global_position, " hitbox=", hitbox_width, "x", hitbox_height)


func _on_body_entered(body: Node) -> void:
	var cb := body as CharacterBody2D
	if cb == null:
		return

	# Direction from spikes → player (knock away from the spikes)
	var dir: Vector2 = cb.global_position - global_position
	if dir.length() == 0.0:
		dir = Vector2.UP

	# Scale knockback with recipient's pressure if available
	var scalar := 1.0
	if cb.has_method("get_knockback_scalar"):
		scalar = float(cb.get_knockback_scalar())

	var kb_speed := base_knockback_speed * scalar
	
	if cb.has_method("get_hitstop_from_pressure") and cb.has_method("apply_hitstop"):
		var freeze_time: float = cb.get_hitstop_from_pressure()
		cb.apply_hitstop(freeze_time)

	if cb.has_method("apply_knockback"):
		cb.apply_knockback(dir, kb_speed, knockback_duration)
	else:
		cb.velocity += dir.normalized() * kb_speed

	if cb.has_method("take_hazard_damage"):
		cb.take_hazard_damage(damage)

	if cb.has_method("add_pressure"):
		cb.add_pressure(pressure_on_hit)

	print("[SPIKES] HIT", cb.name, "kb_speed=", kb_speed, " pressure_added=", pressure_on_hit)
