class_name KnightCharacter
extends PlayerCharacter

func _init() -> void:
	super()
	walk_sound_stream = preload("res://assets/music/walk_steps.wav")

	basic_attack_scene = preload("res://assets/attack_animated_sprites/white_slash.tscn")
	animated_sprite = preload("res://assets/class_sprites/knight_sprite.tscn")
	special_ability_scene = preload("res://assets/attack_animated_sprites/cleave.tscn")

func basic_attack_desc() -> String:
	return "This Basic Attack allows the player to swing their sword a short distance, doing 10 damage to any entity in contact."

func special_ability_desc() -> String:
	return "This Special Ability allows the player to swing a big sword reaching a medium distance, doing 25 damage and knock backany entity in contact."
