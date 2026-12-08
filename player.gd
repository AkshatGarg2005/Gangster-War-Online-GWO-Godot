extends CharacterBody2D

@export var speed = 400

func get_input():
	look_at(get_global_mouse_position())
	var dir = Input.get_vector("left", "right", "up", "down")
	velocity = dir * speed

func _physics_process(_delta):
	get_input()
	move_and_slide()
