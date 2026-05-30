extends Area2D

const L_PLAYER        := 1 << 2
const L_HAZARD_DAMAGE := 1 << 4

@export var speed: float = 1200.0
@export var lifetime: float = 2.0
@export var damage: int = 1
@export var knockback_speed: float = 1400.0
@export var knockback_duration: float = 0.12
@export var pressure_on_hit: int = 1     # how much to add when this hits a player

var direction: Vector2 = Vector2.RIGHT
var _age: float = 0.0


func _ready() -> void:
	collision_layer = L_HAZARD_DAMAGE
	collision_mask = L_PLAYER
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	_age += delta
	if _age >= lifetime:
		queue_free()


func _on_body_entered(body: Node) -> void:
	var cb := body as CharacterBody2D
	if cb == null:
		return

	# Direction from projectile → target
	var dir := cb.global_position - global_position
	if dir.length() == 0.0:
		dir = Vector2.RIGHT

	# ----- scale knockback by RECIPIENT's pressure -----
	var scalar := 1.0
	if cb.has_method("get_knockback_scalar"):
		scalar = float(cb.get_knockback_scalar())

	var kb_speed := knockback_speed * scalar
	
	if cb.has_method("get_hitstop_from_pressure") and cb.has_method("apply_hitstop"):
		var freeze_time: float = cb.get_hitstop_from_pressure()
		cb.apply_hitstop(freeze_time)

	if cb.has_method("apply_knockback"):
		cb.apply_knockback(dir, kb_speed, knockback_duration)
	else:
		# fallback: just push its velocity if it's some other body
		cb.velocity += dir.normalized() * kb_speed

	# ----- apply damage, if supported -----
	if cb.has_method("take_hazard_damage"):
		cb.take_hazard_damage(damage)

	# ----- add pressure to the hit player -----
	if cb.has_method("add_pressure"):
		cb.add_pressure(pressure_on_hit)

	queue_free()
