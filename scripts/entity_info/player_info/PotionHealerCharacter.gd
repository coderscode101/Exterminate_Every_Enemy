class_name PotionHealerCharacter
extends PlayerCharacter

func _init() -> void:
	super()
	walk_sound_stream = preload("res://assets/music/walk_potion.wav")
	
	basic_attack_scene = preload("res://assets/attack_animated_sprites/white_slash.tscn")
	special_ability_scene = preload("res://assets/attack_animated_sprites/potion_throw.tscn")
	animated_sprite = preload("res://assets/class_sprites/potion_healer_sprite.tscn")

func basic_attack_desc() -> String:
	return "This Basic Attack allows the player to swing their sword a short distance, doing 10 damage to any entity in contact."

func special_ability_desc() -> String:
	return "This Special Ability allows the player to throw a potion toward the mouse. When it lands it splashes, restoring 50 health to any player standing inside the splash."
