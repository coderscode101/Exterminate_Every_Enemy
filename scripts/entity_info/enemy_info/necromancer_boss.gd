class_name NecromancerBoss
extends Necromancer

var skeleton_group : int = 3

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super._ready()

	max_health = 500
	curr_health = 500
	speed = 30
	damage = 20
	stop_distance = 120
	summon_cooldown = 8

func attempt_summon(delta : float) -> void:
	summon_timer -= delta
	if summon_timer <= 0.0:
		summon_timer = summon_cooldown
		for i in range(skeleton_group):
			var offset := Vector2.from_angle(randf() * TAU) * randf_range(40, 50)
			minion_spawner.spawn(self.global_position + offset)
	
func announce_boss() -> String:
	return "I can feel your bones quiver"
