class_name Hitbox
extends Area2D

@export var damage: int = 10
@export var crit_chance: float = 0.25

# Calculates crit and final damage
func get_damage() -> int:
	print("Try to damage")
	var is_crit: bool = randf() < crit_chance
	if is_crit:
		return int(round(damage * 1.5))
	return damage
