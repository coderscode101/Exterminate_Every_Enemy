class_name NecromancerBoss
extends Necromancer

const BOSS_DEATH_MESSAGES: String = "At least my death was Humerous"


var skeleton_group : int = 3

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super._ready()

	max_health = 500
	if multiplayer.is_server():
		curr_health = max_health
	speed = 30
	damage = 20
	stop_distance = 120
	summon_cooldown = 8
	apply_difficulty()

func attempt_summon(delta : float) -> void:
	summon_timer -= delta
	if summon_timer <= 0.0:
		summon_timer = summon_cooldown
		for i in range(skeleton_group):
			var offset := Vector2.from_angle(randf() * TAU) * randf_range(40, 50)
			minion_spawner.spawn(self.global_position + offset)
	
func announce_boss() -> String:
	return "I can feel your bones quiver"


func announce_boss_death() -> void:
	GameNetwork.announce_boss_death(BOSS_DEATH_MESSAGES, "Necromancer")
