extends CanvasLayer
@onready var resume_button = $ColorRect/VBoxContainer/ResumeButton
@onready var quit_button = $ColorRect/VBoxContainer/QuitButton

func _ready():
	print("--- Pause Menu Ready! Script is running in the game. ---")
	visible = false
	
	# Safe connection check
	if resume_button and quit_button:
		resume_button.pressed.connect(_on_resume_pressed)
		quit_button.pressed.connect(_on_quit_pressed)
		print("Buttons connected successfully!")
	else:
		print("ERROR: Buttons could not be found! Check your node names.")

func _input(event):
	# This triggers pause on Escape key press
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			print("Toggling pause now...")
			toggle_pause()

func toggle_pause():
	visible = !visible
	get_tree().paused = visible
	print("Pause status changed. Visible? ", visible, " | Paused? ", get_tree().paused)

func _on_resume_pressed():
	toggle_pause()

func _on_quit_pressed():
	get_tree().quit()
