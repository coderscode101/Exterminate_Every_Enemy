class_name FireMageCharacter
extends PlayerCharacter

func _init() -> void:
	super()
	special_ability_scene = preload("res://assets/attack_animated_sprites/cleave.tscn")
