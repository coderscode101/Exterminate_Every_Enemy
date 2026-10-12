extends Node

func _ready():
	if DisplayServer.get_name() == "headless":
		print("Headless mode detected. Loading server engine...")
		get_tree().change_scene_to_file("res://scenes/server.tscn")
	else:
		print("Display detected. Loading player main menu...")
		get_tree().change_scene_to_file("res://scenes/client_menu.tscn")
