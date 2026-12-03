extends Node2D
signal class_selected(class_id: String)

@onready var carousel = $Carousel
@onready var left_button = $Carousel/left_button
@onready var right_button = $Carousel/right_button
@onready var clssses_name = $"Class Name"
@onready var basic_atk_desc = $"AbilityDescriptions/Basic Attack Description"
@onready var special_abi_desc = $"AbilityDescriptions/Special Ability Description"
@onready var select_class_button = $SelectClass

@onready var button_sound: AudioStreamPlayer = get_node("../../ButtonSound")

# class_id -> character instance (for previews and descriptions)
var CLASSES : Dictionary = {}

func _ready() -> void:
	for id in PlayerCharacter.class_ids():
		CLASSES[id] = PlayerCharacter.create(id)

	select_class_button.pressed.connect(select_class)
	set_up_carousel()
	if carousel.size() == 1:
		right_button.disabled = true
		left_button.disabled = true
		
func _input(event) -> void:
	if event.is_action_pressed("right_arrow"):
		right_button_pressed()
	elif event.is_action_pressed("left_arrow"):
		left_button_pressed()
	elif event.is_action_pressed("enter"):
		select_class()
	

func left_button_pressed() -> void:
	button_sound.play()
	var index = carousel.move_selection(-1)
	update_info(index)


func right_button_pressed() -> void:
	button_sound.play()
	var index = carousel.move_selection(1)
	update_info(index)

func set_up_carousel() -> void:
	for clas in CLASSES:
		var panel = Panel.new()
		var preview = CLASSES[clas].animated_sprite.instantiate()
		panel.add_child(preview)
		carousel.get_node("Control").add_child(panel)

	update_info(carousel.selected_index)

func update_info(index : int) -> void:
	clssses_name.text = CLASSES.keys()[index]
	basic_atk_desc.text = CLASSES.values()[index].basic_attack_desc()
	special_abi_desc.text = CLASSES.values()[index].special_ability_desc()

func select_class() -> void:
	if carousel.size() == 0:
		return

	button_sound.play()
	
	var class_id: String = CLASSES.keys()[carousel.selected_index]

	print("Selected Class: ", class_id)

	select_class_button.disabled = true
	class_selected.emit(class_id)
