extends Node

## Entry point: input actions, the start menu, command-line automation and session start.
##
## User args (after `--`):
##   --solo | --host | --join=ADDRESS     start without the menu
##   --bind=IP                            host bind address (default all interfaces)
##   --view=bridge|nav|ladder|keel_aft    start the local player at a debug viewpoint
##   --pitch=DEG                          initial look pitch
##   --camera=outside                     fixed camera outside the hull
##   --autotest-shot=PATH [--shot-delay=S]  save a screenshot, then quit
##   --autotest-net=S [--autowalk]        client check: players replicated and ship moving
##   --autotest-host=S                    host check: a remote player joined and moved
##   --quit-after=S

const INPUT_KEYS := {
	"move_forward": KEY_W,
	"move_back": KEY_S,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"jump": KEY_SPACE,
	"sprint": KEY_SHIFT,
	"ship_autopilot": KEY_P,
	"ship_throttle_up": KEY_UP,
	"ship_throttle_down": KEY_DOWN,
	"ship_rudder_left": KEY_LEFT,
	"ship_rudder_right": KEY_RIGHT,
	"ship_elevator_up": KEY_PAGEUP,
	"ship_elevator_down": KEY_PAGEDOWN,
}

var game: Game
var _args: Dictionary = {}
var _menu: Control
var _address: LineEdit
var _status: Label


func _ready() -> void:
	DisplayServer.window_set_title("Lift")
	_setup_input()
	_parse_args()
	_build_menu()
	if _args.has("quit-after"):
		_quit_after(_arg_float("quit-after", 10.0))
	if _args.has("solo"):
		start("solo")
	elif _args.has("host"):
		start("host")
	elif _args.has("join"):
		start("client", str(_args["join"]))


func start(mode: String, address: String = "127.0.0.1") -> void:
	_menu.hide()
	game = Game.new()
	game.name = "Game"
	game.debug_view = str(_args.get("view", ""))
	game.debug_pitch_deg = _arg_float("pitch", 0.0)
	game.debug_autowalk = _args.has("autowalk")
	add_child(game)

	var err: Error = OK
	match mode:
		"solo":
			err = Net.start_solo()
		"host":
			err = Net.start_host(Net.DEFAULT_PORT, str(_args.get("bind", "*")))
		"client":
			err = Net.join(address)
	if err != OK:
		_back_to_menu("Could not start %s: %s" % [mode, error_string(err)])
		return
	print("[net] started as %s (peer id %d)" % [mode, multiplayer.get_unique_id()])

	if mode == "client":
		multiplayer.connection_failed.connect(_on_connection_failed)
		multiplayer.server_disconnected.connect(_on_server_disconnected)
		multiplayer.connected_to_server.connect(func() -> void: print("[net] connected, peer id %d" % multiplayer.get_unique_id()))
	else:
		game.begin_host()

	if str(_args.get("camera", "")) == "outside":
		game.use_outside_camera()
	if _args.has("autotest-shot"):
		_autotest_shot(str(_args["autotest-shot"]), _arg_float("shot-delay", 3.0))
	if _args.has("autotest-net"):
		_autotest_client(_arg_float("autotest-net", 6.0))
	if _args.has("autotest-host"):
		_autotest_host(_arg_float("autotest-host", 10.0))
	if _args.has("report-after"):
		_report_after(_arg_float("report-after", 5.0))


func _on_connection_failed() -> void:
	_back_to_menu("Connection failed.")


func _on_server_disconnected() -> void:
	_back_to_menu("Host closed the session.")


func _back_to_menu(message: String) -> void:
	print("[net] ", message)
	if multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.disconnect(_on_connection_failed)
	if multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.disconnect(_on_server_disconnected)
	Net.leave()
	if game != null:
		game.queue_free()
		game = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_status.text = message
	_menu.show()


# --- Automation -----------------------------------------------------------------

func _autotest_shot(path: String, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	print("SHOT_SAVED %s (%s)" % [path, error_string(err)])
	get_tree().quit(0 if err == OK else 1)


func _autotest_client(seconds: float) -> void:
	var start_pos := game.ship_controller.display_pose.origin
	await get_tree().create_timer(seconds).timeout
	var count := game.players.get_child_count()
	var moved := game.ship_controller.display_pose.origin.distance_to(start_pos)
	var host_player := game.players.get_node_or_null("1")
	var ok := count >= 2 and moved > 5.0 and host_player != null and multiplayer.get_unique_id() != 1
	print("NET_TEST %s players=%d ship_moved=%.1fm host_player=%s peer_id=%d" % [
		"PASS" if ok else "FAIL", count, moved, host_player != null, multiplayer.get_unique_id()])
	get_tree().quit(0 if ok else 1)


func _autotest_host(seconds: float) -> void:
	# Sample every frame: the client may leave before the time is up.
	var remote_moved := 0.0
	var remote_count := 0
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		for child: Node in game.players.get_children():
			var p := child as Player
			if p != null and p.peer_id != 1:
				remote_count = maxi(remote_count, game.players.get_child_count() - 1)
				remote_moved = maxf(remote_moved, p.position.distance_to(p.respawn_position))
	var ok := remote_count >= 1 and remote_moved > 1.0
	print("HOST_TEST %s remote_players=%d remote_moved=%.1fm" % ["PASS" if ok else "FAIL", remote_count, remote_moved])
	get_tree().quit(0 if ok else 1)


## Prints where the local player ended up (used to check ladders and walking).
func _report_after(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	var p := game.players.get_node_or_null(str(multiplayer.get_unique_id())) as Player
	if p != null:
		print("REPORT pos=(%.2f, %.2f, %.2f) on_floor=%s keel_floor_here=%.2f car_floor=%.2f hatch_z=[%.2f, %.2f]" % [
			p.position.x, p.position.y, p.position.z, p.is_on_floor(), ShipDims.keel_floor_y(p.position.z),
			game.ship.car_floor_y, game.ship.hatch_z0, game.ship.hatch_z1])
	get_tree().quit()


func _quit_after(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	get_tree().quit()


# --- Setup ----------------------------------------------------------------------

func _setup_input() -> void:
	for action: String in INPUT_KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = INPUT_KEYS[action]
		InputMap.action_add_event(action, ev)


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var kv := arg.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1] if kv.size() > 1 else ""


func _arg_float(key: String, fallback: float) -> float:
	if not _args.has(key) or str(_args[key]) == "":
		return fallback
	return str(_args[key]).to_float()


func _build_menu() -> void:
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	_menu = centre
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(340.0, 0.0)
	box.add_theme_constant_override("separation", 10)
	centre.add_child(box)

	var title := Label.new()
	title.text = "LIFT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "M0 prototype"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var solo := Button.new()
	solo.text = "Solo"
	solo.pressed.connect(func() -> void: start("solo"))
	box.add_child(solo)
	var host := Button.new()
	host.text = "Host co-op (port %d)" % Net.DEFAULT_PORT
	host.pressed.connect(func() -> void: start("host"))
	box.add_child(host)
	var row := HBoxContainer.new()
	box.add_child(row)
	_address = LineEdit.new()
	_address.text = "127.0.0.1"
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_address)
	var join := Button.new()
	join.text = "Join"
	join.pressed.connect(func() -> void: start("client", _address.text.strip_edges()))
	row.add_child(join)
	var quit := Button.new()
	quit.text = "Quit"
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)
