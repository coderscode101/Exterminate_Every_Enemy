class_name FireMageCharacter
extends PlayerCharacter

func _init() -> void:
	super()
	walk_sound_stream = preload("res://assets/music/walk_mage.wav")
	
	basic_attack_scene = preload("res://assets/attack_animated_sprites/magic_bullet.tscn")
	special_ability_scene = preload("res://assets/attack_animated_sprites/fireball.tscn")
	animated_sprite = preload("res://assets/class_sprites/fire_mage_sprite.tscn")

func basic_attack_desc() -> String:
	return "This Basic Attack fires a short-range magic bolt in the direction the player is facing, doing 10 damage to any entity it hits."

func special_ability_desc() -> String:
	return "This Special Ability allows the player to shoot a fireball, knocking enemies back a bit and dealing 25 damage on contact"
