class_name PauseMenu
extends CanvasLayer

## The in-game menu: Esc opens it, Esc (or Resume) closes it. Return to the mooring leaves the sortie
## for the inter-mission screen
## (the host's joiners are dropped with it); Quit leaves the game.
## Solo, opening it pauses the whole game. With other players aboard it can't: the ship keeps
## flying, and the menu is only an overlay. When the sortie ends (won, or lost in the fog) it opens
## by itself after a few seconds, with the result, and offers to keep flying instead.

signal exit_requested

var game: Game
var _dim: ColorRect
var _title: Label
var _note: Label
var _resume: Button
var _ended: bool = false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_dim = ColorRect.new()
	_dim.color = Color(0.03, 0.04, 0.06, 0.62)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(320.0, 0.0)
	box.add_theme_constant_override("separation", 10)
	centre.add_child(box)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 44)
	box.add_child(_title)
	_note = Label.new()
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_note)
	_resume = Button.new()
	_resume.pressed.connect(close)
	box.add_child(_resume)
	var to_menu := Button.new()
	to_menu.text = "Return to the mooring"
	to_menu.pressed.connect(func() -> void: _leave(false))
	box.add_child(to_menu)
	var quit := Button.new()
	quit.text = "Quit game"
	quit.pressed.connect(func() -> void: _leave(true))
	box.add_child(quit)


func is_open() -> bool:
	return visible


## Opens the menu. `ended` is the sortie's result ("MISSION COMPLETE"...): then it offers to keep
## flying rather than to resume, and never pauses.
func open(ended: String = "") -> void:
	if visible and ended == "":
		return
	_ended = ended != ""
	_title.text = ended if _ended else "PAUSED"
	_resume.text = "Keep flying" if _ended else "Resume"
	var alone := _alone()
	_note.text = "" if (alone or _ended) else "Other players are aboard: the ship keeps flying."
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if alone and not _ended:
		get_tree().paused = true
	_resume.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func toggle() -> void:
	if visible:
		close()
	else:
		open()


## Solo, or hosting with nobody else connected.
func _alone() -> bool:
	return multiplayer.get_peers().is_empty()


func _process(_delta: float) -> void:
	# Someone joins while the host has it paused: the game can't wait for them.
	if visible and get_tree().paused and not _alone():
		get_tree().paused = false
		_note.text = "Another player joined: the ship is flying again."


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _leave(quit_game: bool) -> void:
	visible = false
	get_tree().paused = false
	if quit_game:
		get_tree().quit()
	else:
		exit_requested.emit()
