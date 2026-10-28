extends Button


func _pressed() -> void:
	disabled = true
	hide()

	StartRoundController.request_start_round()
