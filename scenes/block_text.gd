extends Control

@onready var letter_row: HBoxContainer = $LetterRow

var text_color := Color.WHITE

const LETTER_TEXTURES := {
	"A": preload("res://assets/Font/GameFont_A.png"),
	"B": preload("res://assets/Font/GameFont_B.png"),
	"C": preload("res://assets/Font/GameFont_C.png"),
	"D": preload("res://assets/Font/GameFont_D.png"),
	"E": preload("res://assets/Font/GameFont_E.png"),
	"F": preload("res://assets/Font/GameFont_F.png"),
	"G": preload("res://assets/Font/GameFont_G.png"),
	"H": preload("res://assets/Font/GameFont_H.png"),
	"I": preload("res://assets/Font/GameFont_I.png"),
	"J": preload("res://assets/Font/GameFont_J.png"),
	"K": preload("res://assets/Font/GameFont_K.png"),
	"L": preload("res://assets/Font/GameFont_L.png"),
	"M": preload("res://assets/Font/GameFont_M.png"),
	"N": preload("res://assets/Font/GameFont_N.png"),
	"O": preload("res://assets/Font/GameFont_O.png"),
	"P": preload("res://assets/Font/GameFont_P.png"),
	"Q": preload("res://assets/Font/GameFont_Q.png"),
	"R": preload("res://assets/Font/GameFont_R.png"),
	"S": preload("res://assets/Font/GameFont_S.png"),
	"T": preload("res://assets/Font/GameFont_T.png"),
	"U": preload("res://assets/Font/GameFont_U.png"),
	"V": preload("res://assets/Font/GameFont_V.png"),
	"W": preload("res://assets/Font/GameFont_W.png"),
	"X": preload("res://assets/Font/GameFont_X.png"),
	"Y": preload("res://assets/Font/GameFont_Y.png"),
	"Z": preload("res://assets/Font/GameFont_Z.png"),
	
	# keep going...
}

@export var letter_size := Vector2(48, 48)
@export var letter_spacing := 2

func _ready() -> void:
	letter_row.add_theme_constant_override("separation", letter_spacing)
	letter_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	letter_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	
func set_text_color(new_color: Color) -> void:
	text_color = new_color

	for wrapper in letter_row.get_children():
		for child in wrapper.get_children():
			if child is TextureRect:
				child.modulate = text_color

func set_text(value: String, new_letter_size := Vector2(-1, -1)) -> void:
	if new_letter_size.x > 0 and new_letter_size.y > 0:
		letter_size = new_letter_size

	for child in letter_row.get_children():
		child.queue_free()

	value = value.to_upper()

	for ch in value:
		if ch == " ":
			var spacer := Control.new()
			spacer.custom_minimum_size = Vector2(letter_size.x * 0.8, letter_size.y)
			letter_row.add_child(spacer)
			continue
			
		if not LETTER_TEXTURES.has(ch):
			continue
			

		var wrapper := Control.new()
		wrapper.custom_minimum_size = letter_size
		wrapper.size = letter_size
		wrapper.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		wrapper.size_flags_vertical = Control.SIZE_SHRINK_CENTER

		var tex := TextureRect.new()
		tex.texture = LETTER_TEXTURES[ch]
		tex.modulate = text_color
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex.stretch_mode = TextureRect.STRETCH_SCALE
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE

		wrapper.add_child(tex)
		letter_row.add_child(wrapper)
