class_name BigSlimeBoss
extends BigSlime

enum BossSlimeSize {
	SUPER_BIG = 4, 
	GIGANTIC = 5
}

func _init() -> void:
	slime_size = BossSlimeSize.GIGANTIC

func set_up_slime() -> bool:
	print("Setting up Slime")
	if not super.set_up_slime():
		print("Trying to match")
		match slime_size:
			BossSlimeSize.SUPER_BIG:
				max_health = 125
				speed = 60
				damage = 30
				scale = Vector2(2.0, 2.0)
				
			BossSlimeSize.GIGANTIC:
				max_health = 250
				speed = 40
				damage = 40
				scale = Vector2(2.5,2.5)
			_:
				return false
			
	curr_health = max_health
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
