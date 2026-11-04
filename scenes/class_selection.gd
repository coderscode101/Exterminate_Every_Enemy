extends Node2D
@onready var carousel = $Carousel
@onready var left_button = $Carousel/left_button
@onready var right_button = $Carousel/right_button

var CLASSES : Dictionary = {
	"Knight" : preload("res://scripts/entity_info/player_info/KnightCharacter.gd")
}

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if carousel.size() == 1 or carousel.selected_index == 0 :
		left_button.disabled = true
	if carousel.size() == 1:
		right_button.disabled = true

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func left_button_pressed() -> void:
	carousel.selected_index -= 1
	if right_button.disabled:
		right_button.disabled = false
	
	if carousel.selected_index == 0:
		left_button.disabled = true

func right_button_pressed() -> void:
	carousel.selected_index += 1
	if left_button.disabled:
		left_button.disabled = false
	
	if carousel.selected_index == carousel.size() - 1:
		right_button.disabled = true

func set_up_carousel() -> void:
	var panel = Panel.new()
	
	panel.custom_minimum_size = Vector2(200, 150)
	panel.position = Vector2(50, 50)
	
