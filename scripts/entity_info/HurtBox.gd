class_name Hurtbox
extends Area2D

# Emitted whenever a Hitbox enters Hurtbox
signal damage_received(amount: int, dealer: Hitbox)

func _ready() -> void:
	area_entered.connect(_on_area_entered)

func _on_area_entered(area: Area2D) -> void:
	if not multiplayer.is_server():
		return
	if area is Hitbox and area.get_parent() != self.get_parent():
		var final_damage: int = area.get_damage()
		damage_received.emit(final_damage, area)
