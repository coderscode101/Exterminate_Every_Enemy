class_name PlayerCharacter
extends Resource

#base player stats, add or remove as needed
var max_health = 100
var curr_health : int = 100
var movement_speed : int = 200
var char_alive : bool = true
var player_name : String = ""

var special_ability_scene : PackedScene = null
var animated_sprite : PackedScene = null

#constructor
func _init() -> void:
	curr_health = max_health

func basic_attack_desc() -> String:
	return ""

	
func special_ability_desc() -> String:
	return ""
