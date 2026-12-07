extends Control

var color: Color = Color("f8d681")
var _pulse: float = 0.0


func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta * 2.8, TAU)
	position = get_viewport().get_mouse_position()
	queue_redraw()


func _draw() -> void:
	var pulse_radius := 10.0 + sin(_pulse) * 1.2
	draw_circle(Vector2.ZERO, 3.0, Color(color, 0.95))
	draw_arc(Vector2.ZERO, pulse_radius, 0.0, TAU, 20, Color(color, 0.8), 1.5)
	draw_line(Vector2(-15, 0), Vector2(-7, 0), color, 1.5)
	draw_line(Vector2(7, 0), Vector2(15, 0), color, 1.5)
	draw_line(Vector2(0, -15), Vector2(0, -7), color, 1.5)
	draw_line(Vector2(0, 7), Vector2(0, 15), color, 1.5)
