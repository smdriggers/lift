class_name Hud
extends CanvasLayer

## M0 debug HUD: session/ship status, controls and a crosshair.

var game: Game
var _label: Label


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(14.0, 10.0)
	_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.92))
	_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	_label.add_theme_constant_override("outline_size", 5)
	add_child(_label)

	var cross := ColorRect.new()
	cross.color = Color(1.0, 1.0, 1.0, 0.8)
	cross.anchor_left = 0.5
	cross.anchor_right = 0.5
	cross.anchor_top = 0.5
	cross.anchor_bottom = 0.5
	cross.offset_left = -2.0
	cross.offset_right = 2.0
	cross.offset_top = -2.0
	cross.offset_bottom = 2.0
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cross)


func _process(_delta: float) -> void:
	if game != null:
		_label.text = game.status_text()
