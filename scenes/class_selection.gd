extends Node2D
@onready var carousel = $Carousel
@onready var left_button = $Carousel/left_button
@onready var right_button = $Carousel/right_button

var CLASSES : Dictionary = {
	"Knight" : KnightCharacter.new(),
	"Another" : KnightCharacter.new(),
	"Chess" : KnightCharacter.new(),
	"Sers" : KnightCharacter.new()
}

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	set_up_carousel()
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
	for clas in CLASSES:
		print("Adding Panel")
		
		var panel = Panel.new()
		var sprite = CLASSES[clas].animated_sprite.instantiate()
		panel.add_child(sprite)
		carousel.get_node("Control").add_child(panel)
	
