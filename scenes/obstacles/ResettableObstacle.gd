class_name ResettableObstacle
extends Node2D

## Clase base para obstáculos e interactivos reseteables mediante GameManager.trigger_quick_restart().


func _ready() -> void:
	add_to_group(SignalBus.GRUPO_RESETTABLE)


func reset() -> void:
	pass
