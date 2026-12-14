class_name BigSlimeBoss
extends BigSlime

const BOSS_DEATH_MESSAGES: String = "I guess this is goo-dbye for now!"

enum BossSlimeSize {
	SUPER_BIG = 4, 
	GIGANTIC = 5
}

func _init() -> void:
	slime_size = BossSlimeSize.GIGANTIC

func set_up_slime() -> bool:
	if not super.set_up_slime():
		match slime_size:
			BossSlimeSize.SUPER_BIG:
				max_health = 125
				speed = 70
				damage = 30
				scale = Vector2(2.0, 2.0)
				
			BossSlimeSize.GIGANTIC:
				max_health = 250
				speed = 60
				damage = 40
				scale = Vector2(2.5,2.5)
			_:
				return false
			
	return true

func find_next_size(slime_size) -> Variant:
	match slime_size:
		BossSlimeSize.GIGANTIC:
			return BossSlimeSize.SUPER_BIG
		
		BossSlimeSize.SUPER_BIG:
			return SlimeSize.BIG
		
		SlimeSize.BIG:
			return SlimeSize.MEDIUM

		SlimeSize.MEDIUM:
			return SlimeSize.SMALL

		SlimeSize.SMALL:
			return SlimeSize.NULL
			
		_:
			return SlimeSize.NULL

func announce_boss() -> String:
	return "You're about to get Slimed Out"


func on_death_finished() -> void:
	if slime_size == BossSlimeSize.GIGANTIC:
		boss_family = BossFamily.new()
		boss_family.death_message = BOSS_DEATH_MESSAGES
		boss_family.boss_name = "SUPER BIG SLIME"
	super.on_death_finished()
