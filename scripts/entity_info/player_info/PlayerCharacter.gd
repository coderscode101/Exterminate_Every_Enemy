class_name PlayerCharacter
extends Resource

const DEFAULT_CLASS := "Knight"

#base player stats, add or remove as needed
var max_health = 100
var curr_health : int = 100
var movement_speed : int = 200
var char_alive : bool = true
var player_name : String = ""

var basic_attack_scene : PackedScene = null
var special_ability_scene : PackedScene = null
var animated_sprite : PackedScene = null

var walk_sound_stream : AudioStream = null

#constructor
func _init() -> void:
	curr_health = max_health

func basic_attack_desc() -> String:
	return ""

func special_ability_desc() -> String:
	return ""


# ---------- Class registry ----------
# Add new classes here; the key is the class_id sent over the network

static func _class_table() -> Dictionary:
	return {
		"Knight": KnightCharacter,
		"Fire Mage": FireMageCharacter,
		"Ice Mage": IceMageCharacter,
		"Bard": BardCharacter,
		"Healing Mage": HealingMageCharacter,
		"Potion Healer": PotionHealerCharacter,
		"Poison Master": PoisonMasterCharacter,
		"Poison Assassin": PoisonAssassinCharacter,
		"Shadow Assassin": ShadowAssassinCharacter,
	}

static func class_ids() -> Array:
	return _class_table().keys()

static func is_valid_class(class_id: String) -> bool:
	return _class_table().has(class_id)

static func create(class_id: String) -> PlayerCharacter:
	var table := _class_table()
	if not table.has(class_id):
		return null
	return table[class_id].new()
