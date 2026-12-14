class_name PoisonAssassinCharacter
extends PlayerCharacter

func _init() -> void:
	super()
	basic_attack_scene = preload("res://assets/attack_animated_sprites/white_slash.tscn")
	animated_sprite = preload("res://assets/class_sprites/poison_assassin_sprite.tscn")
	special_ability_scene = preload("res://assets/attack_animated_sprites/poison_slash.tscn")

func basic_attack_desc() -> String:
	return "This Basic Attack allows the player to swing their sword a short distance, doing 10 damage to any entity in contact."

func special_ability_desc() -> String:
	return "Poison Slash dashes as far as possible toward the mouse, leaving a temporary poison trail that damages enemies standing in it over time."
