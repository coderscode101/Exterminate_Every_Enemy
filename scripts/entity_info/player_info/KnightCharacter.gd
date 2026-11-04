class_name KnightCharacter
extends PlayerCharacter

func _init() -> void:
	super()
	special_ability_scene = preload("res://assets/attack_animated_sprites/cleave.tscn")
	animated_sprite = preload("res://assets/classes/knight_sprite.tscn")
