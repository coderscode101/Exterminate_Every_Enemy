class_name FireMageCharacter
extends PlayerCharacter

func _init() -> void:
	super()
	special_ability_scene = preload("res://assets/attack_animated_sprites/fireball.tscn")
	animated_sprite = preload("res://assets/class_sprites/fire_mage_sprite.tscn")
	
func basic_attack_desc() -> String:
	return "This Basic Attack allows the player to swing their sword a short distance, doing 10 damage to any entity in contact."
	
func special_ability_desc() -> String:
	return "This Special Ability allows the player to shoot a fireball, knocking enemies back a bit and dealing 25 damage on contact"
