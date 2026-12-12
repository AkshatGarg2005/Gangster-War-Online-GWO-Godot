extends StaticBody2D

signal flag_captured

@export var max_health: int = 1500
var current_health: int = max_health
var is_captured: bool = false

@onready var health_bar: ProgressBar = $HealthBar
var health_label: Label

func _ready() -> void:
	# Uncomment the line below if you only want player bullets (not enemy bullets) to damage the flag
	# add_to_group("enemies")
	
	health_bar.max_value = max_health
	health_bar.value = current_health
	health_bar.show_percentage = false
	
	health_label = Label.new()
	health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	health_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	health_bar.add_child(health_label)
	
	_update_health_ui()

func take_damage(amount: int) -> void:
	if is_captured:
		return
		
	current_health = clamp(current_health - amount, 0, max_health)
	_update_health_ui()
	
	if current_health <= 0:
		_on_flag_captured()

func _update_health_ui() -> void:
	health_bar.value = current_health
	if is_captured:
		health_label.text = "CAPTURED"
	else:
		health_label.text = str(current_health)

func _on_flag_captured() -> void:
	is_captured = true
	_update_health_ui()
	_show_capture_message()
	flag_captured.emit()

func _show_capture_message() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 100
	add_child(canvas)
	
	var container := CenterContainer.new()
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(container)
	
	var message := Label.new()
	message.text = "Flag Captured Successfully"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 48)
	message.add_theme_color_override("font_color", Color("#22ff49"))
	message.add_theme_constant_override("outline_size", 8)
	message.add_theme_color_override("font_outline_color", Color.BLACK)
	container.add_child(message)
	get_tree().create_timer(1.0).timeout.connect(canvas.queue_free)
