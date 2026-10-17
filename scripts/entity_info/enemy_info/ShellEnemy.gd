class_name ShellEnemy
extends CharacterBody2D

#base player stats, add or remove as needed
var max_health = 100
var curr_health : int = 100
var movement_speed : int = 200
var char_alive : bool = true
var player_name : String = ""

#constructor
func _init() -> void:
	curr_health = max_health

#class functions here ->
