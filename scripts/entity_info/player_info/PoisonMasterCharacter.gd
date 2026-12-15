class_name PoisonMasterCharacter
extends PlayerCharacter

func _init() -> void:
	super()
	basic_attack_scene = preload("res://assets/attack_animated_sprites/potion_poison_slash.tscn")
	walk_sound_stream = preload("res://assets/music/walk_potion.wav")
	special_ability_scene = preload("res://assets/attack_animated_sprites/poison_potion.tscn")
	animated_sprite = preload("res://assets/class_sprites/poison_master_sprite.tscn")

func basic_attack_desc() -> String:
	return "This Basic Attack allows the player to swing a poisoned sword a short distance, doing 10 damage to any entity in contact and poisoning it for 2 damage every half second for 3 seconds."

func special_ability_desc() -> String:
	return "This Special Ability allows the player to throw a poison potion toward the mouse. When it lands it splashes, doing 10 damage to any entity hit and poisoning it for 6 damage every half second for 4 seconds."
