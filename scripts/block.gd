extends StaticBody2D

@onready var spr: Sprite2D = $Sprite2D
@onready var col: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	# Ensure we always have a visible texture
	if spr.texture == null:
		spr.texture = load("res://icon.svg")
	# Make sure it's not invisible by alpha/visibility
	spr.modulate = Color(0.2, 0.9, 1.0, 1.0)
	spr.visible = true

	# Match sprite scale to the rectangle collider size
	var rect := col.shape as RectangleShape2D
	if rect and spr.texture:
		var size := rect.size                # e.g., (64, 64)
		var tex_size := spr.texture.get_size()
		if tex_size.x > 0.0 and tex_size.y > 0.0:
			spr.scale = size / tex_size      # exact visual = collider
		# Keep it centered on the body origin
		spr.position = Vector2.ZERO
