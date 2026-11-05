extends Node2D
@onready var carousel = $Carousel
@onready var left_button = $Carousel/left_button
@onready var right_button = $Carousel/right_button
@onready var clssses_name = $"Class Name"
@onready var basic_atk_desc = $"AbilityDescriptions/Basic Attack Description"
@onready var special_abi_desc = $"AbilityDescriptions/Special Ability Description"

var CLASSES : Dictionary = {
	"Knight" : KnightCharacter.new(),
	"Another" : KnightCharacter.new(),
	"Chess" : KnightCharacter.new(),
	"Sers" : KnightCharacter.new(),
	"Serss" : KnightCharacter.new(),
	"Sersss" : KnightCharacter.new()
}

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	set_up_carousel()
	if carousel.size() == 1:
		right_button.disabled = true
		left_button.disabled = true

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func left_button_pressed() -> void:
	var index = carousel.move_selection(-1)
	update_info(index)
	

func right_button_pressed() -> void:
	var index = carousel.move_selection(1)
	update_info(index)

func set_up_carousel() -> void:
	for clas in CLASSES:
		print("Adding Panel")
		
		var panel = Panel.new()
		var sprite = CLASSES[clas].animated_sprite.instantiate()
		panel.add_child(sprite)
		carousel.get_node("Control").add_child(panel)
	
	update_info(carousel.selected_index)
	
func update_info(index : int) -> void:
	clssses_name.text = CLASSES.keys()[index] 
	basic_atk_desc.text = CLASSES.values()[index].basic_attack_desc() 
	special_abi_desc.text = CLASSES.values()[index].special_ability_desc()
