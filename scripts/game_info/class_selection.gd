extends Node2D
signal class_selected(class_id: String)

@onready var carousel = $Carousel
@onready var left_button = $Carousel/left_button
@onready var right_button = $Carousel/right_button
@onready var clssses_name = $"Class Name"
@onready var basic_atk_desc = $"AbilityDescriptions/Basic Attack Description"
@onready var special_abi_desc = $"AbilityDescriptions/Special Ability Description"
@onready var select_class_button = $SelectClass

var CLASSES : Dictionary = {
	"Knight" : KnightCharacter.new(),
	"Fire Mage" : FireMageCharacter.new(),
	"Another" : KnightCharacter.new(),
	"Chess" : KnightCharacter.new(),
	"Sers" : KnightCharacter.new(),
	"Serss" : KnightCharacter.new(),
	"Sersss" : KnightCharacter.new()
}

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	select_class_button.pressed.connect(select_class)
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

func select_class() -> void:
	if carousel.size() == 0:
		return

	var class_id = CLASSES.keys()[carousel.selected_index]

	print("Selected Class: ", class_id)

	select_class_button.disabled = true
	class_selected.emit(class_id)
