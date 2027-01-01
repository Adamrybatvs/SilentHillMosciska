extends Node3D

## Puste dane zgodności dla interfejsu i ekwipunku w DLC bez wędrujących stworów.
var night := 4
var score := 0
var rest := 0.0
var spiders: Array = []

func reset_all() -> void:
	pass

func drive_off(_candle: Node3D) -> void:
	pass

func beasts() -> Array:
	return []

func strike(_camera: Camera3D) -> bool:
	return false

