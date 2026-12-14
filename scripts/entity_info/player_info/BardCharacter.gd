class_name BardCharacter
extends PlayerCharacter

func _init() -> void:
	super()
	walk_sound_stream = preload("res://assets/music/walk_mage.wav")
	
	basic_attack_scene = preload("res://assets/attack_animated_sprites/magic_bullet.tscn")
	special_ability_scene = preload("res://assets/attack_animated_sprites/aura.tscn")
	animated_sprite = preload("res://assets/class_sprites/bard_sprite.tscn")

func basic_attack_desc() -> String:
	return "This Basic Attack fires a short-range magic bolt in the direction the player is facing, doing 10 damage to any entity it hits."

func special_ability_desc() -> String:
	return "Healing Aura starts automatically and restores 2 health per second to the Bard and nearby allies. Press K or right-click to switch between healing and 15% faster movement. Switching has a 6-second cooldown."
