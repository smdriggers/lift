extends Node

## Entry point: input actions, the start menu, command-line automation and session start.
##
## User args (after `--`):
##   --solo | --host | --join=ADDRESS     start without the menu
##   --level=NAME                         play scenes/levels/NAME.tscn (default halvard_raid); not a
##                                        campaign sortie, so a win doesn't count (GameState)
##   --campaign-save=PATH                 use this campaign save instead of user://campaign.json
##   --autotest-campaign                  the inter-mission screen: a won campaign sortie opens the
##                                        next mission and comes back to the mooring with a debrief
##                                        (--campaign-shot=PNG: then a screenshot of that screen)
##   (no --solo/--host/--join) --autotest-shot=PATH  a screenshot of the inter-mission screen
##   --mooring-time=S                     start the mooring backdrop S seconds into its loop
##   --bind=IP                            host bind address (default all interfaces)
##   --view=bridge|nav|ladder|keel_aft    start the local player at a debug viewpoint
##   --pitch=DEG                          initial look pitch
##   --camera=outside                     fixed camera outside the hull
##   --camera=car                         fixed camera off the control car's port bow, a little below it
##   --camera=gondola                     fixed camera off starboard engine gondola 2's bow
##   --camera=bay                         fixed camera under the bomb bay, looking up at its doors
##   --autotest-shot=PATH [--shot-delay=S]  save a screenshot, then quit
##   --autotest-net=S [--autowalk]        client check: players replicated and ship moving
##   --autotest-host=S                    host check: a remote player joined and moved
##   --station=NAME [--autogun]           take a station on spawn (Helm, Elevator,
##                                        Telegraph_Port, Telegraph_Starboard, ChinTurret)
##   --no-enemies                         no fighter waves
##   --autotest-gunnery=S                 check that the turret shot down at least one fighter
##   --autotest-buoyancy                  drop ballast and vent gas from the bridge stations
##   --autotest-damage                    hole the gas cells, then patch them from the keel
##                                        (as a client: patch the holes the host made)
##   --debug-holes                        host: hole the gas cells after 1 s
##   --debug-bullet-holes=N               host: N bullet holes in the envelope's cover after 1 s
##   --debug-engine-fire                  host: set engine 1 on fire after 1 s
##   --debug-fin-hits=N                   host: N hits on the rudder and on the elevator after 1 s (20 shoots them away)
##   --start-altitude=M --fog-countdown=S override the start altitude and fog clock
##   --port=N                             host/join on port N (tests beside a running game)
##   --autotest-dorsal                    walk the dorsal catwalk forward from amidships
##   --camera=nose|tail                   outside view of the nose or tail turret
##   --camera=dorsal                      a fixed camera above and aft of the dorsal gun position
##   --camera-at=x,y,z --camera-look=x,y,z  a fixed camera anywhere in ship space (art close-ups)
##   --no-clouds                          no volumetric clouds (frame-time comparison)
##   --perf-off=a,b,...                   switch rendering features off to measure them (see _perf_off)
##   --dump-layout[=PATH]                 write the grey-box layout the Blender scripts build from
##                                        (default blender/data/ship_layout.json) and quit
##   --debug-lightning                    host: a strike ahead of the ship after 1.5 s, held lit
##   --start-heading=D                    host: compass heading at the start
##   --time=H --clouds=C --storm=S        host: hour of day (0-24), cloud cover and storm (0-1)
##   --sky-speed=N                        host: the clock and the weather run N times faster
##   --autotest-fog                       sink into the fog floor; check countdown and loss
##   --autotest-crew                      shoot the chin-turret gunner; check death and keel respawn
##   --no-crew                            no AI crew aboard (every station starts free)
##   --autotest-engine                    shoot gondola 2, set its engine alight, put it out and repair it
##   --autotest-trim                      drop the forward ballast bags; check the ship trims nose up
##   --autotest-controls                  shoot away the rudder, check the helm stops working, repair it in the keel
##   --autotest-holes                     hole a cell's flank and top; patch from a ring ladder and the dorsal catwalk
##   --autotest-jam                       jam the chin gun on its first shot, check it won't fire, clear it
##   --autotest-turret                    shoot out the top turret, check it won't fire, repair it at the mount
##   --autotest-walk                      crew bots walk, hop and climb from the keel to five stations and crew them
##   --autotest-comms                     order crew from the comms panel: a move to a free post, then a swap
##   --autotest-dc                        the riggers patch keel, ladder and dorsal holes, put out a fire, mend engine and rudder
##   --autotest-botdeath                  shoot the chin-turret bot: it dies for good, frees its post, is listed lost
##   --autotest-helm                      from a keel speaking tube: send riggers to the helm and elevator, order a turn and a climb
##   --autotest-chart [--chart-shot=PNG]  fly with the wind from the chart table: the track goes down, lay a course to the objective, pass it to the AI helm; she drifts off her heading
##   --autotest-bases                     airfields: quiet out of range, scramble from the island in range, stop once bombed; optional targets don't win, the objective does
##   --autotest-nav                       crew nav graph: every station reachable, floor under every walked edge
##   --autotest-gondola                   walk out to gondola 1, crew its engine, answer an order
##   --autotest-gondola-crew              gondola 2's AI crew: on the gun, answers the telegraph, repairs a hurt engine, holds the gun under threat
##   --autotest-bombsight                 from the bombsight: open the doors, drop a bomb, check it lands on the reticle
##   --autotest-target                    line up on a target ring from the bombsight, drop a bomb, check the ring is struck
##   --autotest-aimer                     the default crew's bomb aimer opens the doors over ring 0 and strikes it
##   --autotest-pivot                     port telegraph ASTERN, starboard FLANK: the ship should swing to port quickly
##   --autotest-debug                     F1 clears the fighters and stops waves, F2 orbit camera on (working a bridge station from it) and back, F3 hides the HUD
##   --debug-orbit                        start in the F2 outside orbit view
##   --debug-over-island                  host: move the ship 400 m above the nearest target ring's island
##   --debug-bay-doors                    host: open the bomb-bay doors after 0.5 s
##   --debug-drop                         host: open the bomb-bay doors, then drop a stick of 6 at 4 s (to look at falling bombs and bursts)
##   --autotest-bombs                     at the bomb release: no drop with doors shut, open them, a single and a stick, impacts, lighter ship
##   --autotest-pause                     solo: the pause menu freezes the ship, Resume frees it, Return to menu leaves
##   --debug-pause                        open the pause menu after 1 s (for screenshots)
##   --quit-after=S

const INPUT_KEYS := {
	"move_forward": KEY_W,
	"move_back": KEY_S,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"jump": KEY_SPACE,
	"sprint": KEY_SHIFT,
	"interact": KEY_E,
	"reload": KEY_R,
	"station_center": KEY_C,
	"toggle_lead_assist": KEY_L,
	"ship_autopilot": KEY_P,
}

const INPUT_MOUSE := {
	"fire": MOUSE_BUTTON_LEFT,
	"aim": MOUSE_BUTTON_RIGHT,
}

const MOORING_SCENE := preload("res://scenes/menu/mooring.tscn")

var game: Game
var _args: Dictionary = {}
## The inter-mission screen (DESIGN.md §9.2): its menu, and the mooring scene behind it (freed
## while a sortie is flown).
var _menu: CampaignMenu
var _backdrop: Node3D
## The mission to fly when no --level says otherwise (LevelList index).
var _mission_index: int = 0
## The campaign mission this sortie counts for (its LevelList name), or "" (joiners, --level and
## command-line starts don't count).
var _campaign_mission: String = ""
## What the last campaign win opened, for the debrief.
var _opened: String = ""
## The host's address, while this peer is a joiner (to rejoin if the host plays another level).
var _join_address: String = ""
## The level a joiner rebuilt its game for, from the host.
var _rejoin_level: String = ""


func _ready() -> void:
	DisplayServer.window_set_title("Lift")
	_setup_input()
	_parse_args()
	if Game.direct_level != "":
		# A level was run on its own from the editor: a solo game in that level.
		_args["solo"] = ""
		_args["level"] = Game.direct_level
		Game.direct_level = ""
	if _args.has("campaign-save"):
		GameState.load_save(str(_args["campaign-save"]))
	_mission_index = maxi(LevelList.index_of(str(_args.get("level", ""))), 0)
	_build_menu()
	if _args.has("quit-after"):
		_quit_after(_arg_float("quit-after", 10.0))
	if _args.has("solo"):
		start("solo")
	elif _args.has("host"):
		start("host")
	elif _args.has("join"):
		start("client", str(_args["join"]))
	else:
		if _args.has("autotest-shot"):
			_autotest_shot(str(_args["autotest-shot"]), _arg_float("shot-delay", 3.0))
		if _args.has("autotest-campaign"):
			_autotest_campaign()


## Fly a campaign mission from the inter-mission screen.
func fly_mission(mode: String, index: int) -> void:
	var id := str((LevelList.ENTRIES[index] as Dictionary)["file"])
	if not GameState.progress.is_open(id):
		return
	_mission_index = index
	# The mission picked here, not one named with --level when the game was started.
	_args.erase("level")
	start(mode)
	if game != null:
		_campaign_mission = id


func start(mode: String, address: String = "127.0.0.1") -> void:
	_menu.hide()
	_campaign_mission = ""
	_opened = ""
	if _backdrop != null:
		_backdrop.queue_free()
		_backdrop = null
	game = Game.new()
	game.name = "Game"
	if _args.has("level"):
		var level := str(_args["level"])
		game.level_path = level if level.begins_with("res://") else "res://scenes/levels/%s.tscn" % level
	elif mode == "client" and _rejoin_level != "":
		game.level_path = _rejoin_level
	elif mode != "client":
		# Solo and host play the level picked in the menu; a joiner starts with the default and
		# rebuilds for the host's level once it hears which (Game.level_mismatch).
		game.level_path = LevelList.path(_mission_index)
	_join_address = address if mode == "client" else ""
	game.debug_view = str(_args.get("view", ""))
	game.debug_pitch_deg = _arg_float("pitch", 0.0)
	game.debug_autowalk = _args.has("autowalk")
	game.debug_station = str(_args.get("station", ""))
	game.debug_no_crew = _args.has("no-crew")
	game.debug_start_altitude = _arg_float("start-altitude", NAN)
	game.debug_start_heading = _arg_float("start-heading", NAN)
	game.debug_lightning = _args.has("debug-lightning")
	game.debug_no_clouds = _args.has("no-clouds")
	game.debug_fog_countdown = _arg_float("fog-countdown", -1.0)
	game.debug_sky = Vector3(_arg_float("time", NAN), _arg_float("clouds", NAN), _arg_float("storm", NAN))
	game.debug_sky_speed = _arg_float("sky-speed", 1.0)
	game.debug_autogun = _args.has("autogun")
	game.combat_enabled = not _args.has("no-enemies")
	add_child(game)
	game.pause_menu.exit_requested.connect(func() -> void: _back_to_menu(""))
	game.sortie_ended.connect(_on_sortie_ended)

	var err: Error = OK
	match mode:
		"solo":
			err = Net.start_solo()
		"host":
			err = Net.start_host(int(_args.get("port", Net.DEFAULT_PORT)), str(_args.get("bind", "*")))
		"client":
			err = Net.join(address, int(_args.get("port", Net.DEFAULT_PORT)))
	if err != OK:
		_back_to_menu("Could not start %s: %s" % [mode, error_string(err)])
		return
	print("[net] started as %s (peer id %d)" % [mode, multiplayer.get_unique_id()])

	if _args.has("dump-layout"):
		_dump_layout(str(_args.get("dump-layout", "")))
		return

	if mode == "client":
		multiplayer.connection_failed.connect(_on_connection_failed)
		multiplayer.server_disconnected.connect(_on_server_disconnected)
		multiplayer.connected_to_server.connect(func() -> void: print("[net] connected, peer id %d" % multiplayer.get_unique_id()))
		game.level_mismatch.connect(_on_level_mismatch)
	else:
		game.begin_host()

	if str(_args.get("camera", "")) == "outside":
		game.use_outside_camera()
	elif str(_args.get("camera", "")) == "car":
		var c := Vector3(0.0, game.ship.car_floor_y + 1.0, game.ship.car_z)
		game.use_outside_camera(c + Vector3(-8.0, -3.0, -9.0), c)
	elif str(_args.get("camera", "")) == "gondola":
		var gc := game.ship.gondola_centre(1)
		game.use_outside_camera(gc + Vector3(6.5, -1.5, -8.0), gc + Vector3(0.0, 0.0, 0.5))
	elif str(_args.get("camera", "")) == "dorsal":
		var zt := game.ship.dorsal_gun_z
		var top := Vector3(0.0, ShipDims.AXIS_Y + ShipDims.hull_radius(zt), zt - 0.8)
		game.use_outside_camera(top + Vector3(0.0, 3.6, 5.2), top)
	elif str(_args.get("camera", "")) in ["nose", "tail"]:
		var end := -1.0 if str(_args.get("camera", "")) == "nose" else 1.0
		var c := game.ship.end_turret_centre(end)
		game.use_outside_camera(c + Vector3(4.5, 1.2, end * 6.0), c)
	elif str(_args.get("camera", "")) == "bay":
		game.use_outside_camera(Vector3(-9.0, -9.0, BombBay.BAY_Z + 7.0), Vector3(0.0, 0.0, BombBay.BAY_Z))
	elif _args.has("camera-at") and _args.has("camera-look"):
		game.use_outside_camera(_arg_vec3("camera-at"), _arg_vec3("camera-look"))
	if _args.has("perf-off"):
		_perf_off(str(_args["perf-off"]).split(","))
	if _args.has("autotest-shot"):
		_autotest_shot(str(_args["autotest-shot"]), _arg_float("shot-delay", 3.0))
	if _args.has("autotest-net"):
		_autotest_client(_arg_float("autotest-net", 6.0))
	if _args.has("autotest-host"):
		_autotest_host(_arg_float("autotest-host", 10.0))
	if _args.has("autotest-bridge"):
		_autotest_bridge()
	if _args.has("autotest-buoyancy"):
		_autotest_buoyancy()
	if _args.has("autotest-walk"):
		_autotest_walk()
	if _args.has("autotest-dorsal"):
		_autotest_dorsal()
	if _args.has("autotest-comms"):
		_autotest_comms()
	if _args.has("autotest-dc"):
		_autotest_dc()
	if _args.has("autotest-botdeath"):
		_autotest_botdeath()
	if _args.has("autotest-helm"):
		_autotest_helm()
	if _args.has("autotest-chart"):
		_autotest_chart()
	if _args.has("autotest-bases"):
		_autotest_bases()
	if _args.has("autotest-nav"):
		_autotest_nav()
	if _args.has("autotest-gondola"):
		_autotest_gondola()
	if _args.has("autotest-gondola-crew"):
		_autotest_gondola_crew()
	if _args.has("autotest-turret"):
		_autotest_turret()
	if _args.has("autotest-trim"):
		_autotest_trim()
	if _args.has("autotest-bombs"):
		_autotest_bombs()
	if _args.has("autotest-bombsight"):
		_autotest_bombsight()
	if _args.has("autotest-target"):
		_autotest_target()
	if _args.has("autotest-aimer"):
		_autotest_aimer()
	if _args.has("autotest-debug"):
		_autotest_debug()
	if _args.has("autotest-pause"):
		_autotest_pause()
	if _args.has("debug-pause"):
		get_tree().create_timer(1.0).timeout.connect(func() -> void: game.pause_menu.open())
	if _args.has("autotest-pivot"):
		_autotest_pivot()
	if _args.has("autotest-controls"):
		_autotest_controls()
	if _args.has("autotest-holes"):
		_autotest_holes()
	if _args.has("autotest-jam"):
		_autotest_jam()
	if _args.has("autotest-engine"):
		_autotest_engine()
	if _args.has("autotest-crew"):
		_autotest_crew()
	if _args.has("autotest-fog"):
		_autotest_fog()
	if _args.has("debug-engine-fire") and multiplayer.is_server():
		get_tree().create_timer(1.0).timeout.connect(func() -> void: game.engine_damage.sim.ignite(0))
	if _args.has("debug-fin-hits") and multiplayer.is_server():
		var fin_hits := int(_arg_float("debug-fin-hits", 8.0))
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			for k: int in fin_hits:
				game.control_surfaces.register_hit(ControlSurfaceSim.RUDDER)
				game.control_surfaces.register_hit(ControlSurfaceSim.ELEVATOR))
	if _args.has("debug-orbit"):
		get_tree().create_timer(0.5).timeout.connect(func() -> void: game.debug_tools.toggle_orbit())
	if _args.has("debug-over-island") and multiplayer.is_server():
		var sc := game.ship_controller
		var best: Vector4 = game.world.targets[0] if not game.world.targets.is_empty() else game.world.island_tops[0]
		sc.motion.position = Vector3(best.x, best.y + 400.0, best.z)
	if _args.has("debug-bay-doors") and multiplayer.is_server():
		get_tree().create_timer(0.5).timeout.connect(func() -> void: (game.ship.stations["BombRelease"] as BombReleaseStation).set_doors(true))
	if _args.has("debug-drop") and multiplayer.is_server():
		var panel := game.ship.stations["BombRelease"] as BombReleaseStation
		get_tree().create_timer(0.5).timeout.connect(func() -> void: panel.set_doors(true))
		get_tree().create_timer(4.0).timeout.connect(func() -> void: panel.release(panel.sim.data.stick_size))
	if _args.has("debug-holes"):
		_debug_holes_soon()
	if _args.has("debug-bullet-holes") and multiplayer.is_server():
		var count := int(_arg_float("debug-bullet-holes", 700.0))
		get_tree().create_timer(1.0).timeout.connect(func() -> void: _debug_bullet_holes(count))
	if _args.has("autotest-damage"):
		_autotest_damage()
	if _args.has("autotest-gunnery"):
		_autotest_gunnery(_arg_float("autotest-gunnery", 60.0))
	if _args.has("report-after"):
		_report_after(_arg_float("report-after", 5.0))


## Debug (--debug-bullet-holes=N): N holes scattered over the envelope's cover, as if a fight had
## left them (cosmetic only: the gas cells aren't holed).
func _debug_bullet_holes(count: int) -> void:
	if game.bullet_holes == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k: int in count:
		var z := rng.randf_range(-ShipDims.LENGTH * 0.45, ShipDims.LENGTH * 0.45)
		game.bullet_holes.add_hit(BulletHoleGeometry.surface_point(z, rng.randf_range(-PI, PI)))
	print("[debug] %d bullet holes" % game.bullet_holes.count())


func _on_connection_failed() -> void:
	_back_to_menu("Connection failed.")


func _on_server_disconnected() -> void:
	_back_to_menu("Host closed the session.")


## The host is playing another level than this joiner's game was built for: leave, rebuild the
## game for the host's level, and join again.
func _on_level_mismatch(level: String) -> void:
	if _join_address == "" or game == null or not LevelList.is_level_path(level):
		return
	print("[net] the host is playing %s: rejoining with it" % level)
	var address := _join_address
	_rejoin_level = level
	_disconnect_client_signals()
	Net.leave()
	game.queue_free()
	game = null
	await get_tree().process_frame
	start("client", address)


func _disconnect_client_signals() -> void:
	if multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.disconnect(_on_connection_failed)
	if multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.disconnect(_on_server_disconnected)


## A campaign sortie was won or lost: the host (or solo player) records it in its campaign.
func _on_sortie_ended(outcome: int) -> void:
	if _campaign_mission == "" or not multiplayer.is_server():
		return
	_opened = GameState.record_sortie(_campaign_mission, outcome == Game.Outcome.WON)


func _back_to_menu(message: String) -> void:
	print("[net] ", message)
	_rejoin_level = ""
	_disconnect_client_signals()
	# The debrief of a sortie that got under way (not a failed start or join).
	if game != null and game.world != null and (game.net_outcome != Game.Outcome.FLYING or game.sortie_time > 10.0):
		var d := game.debrief()
		d["opened"] = _opened
		GameState.last_debrief = d
	Net.leave()
	if game != null:
		game.queue_free()
		game = null
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_menu()
	_menu.set_status(message)


## The inter-mission screen: the mooring behind the campaign menu, the next mission chosen.
func _show_menu() -> void:
	if _backdrop == null:
		_backdrop = MOORING_SCENE.instantiate() as Node3D
		_backdrop.name = "Mooring"
		if _args.has("mooring-time"):
			(_backdrop as MooringBackdrop).time = _arg_float("mooring-time", 0.0)
		add_child(_backdrop)
		move_child(_backdrop, 0)
	var last := LevelList.index_of(str(GameState.last_debrief.get("level", "")))
	var next := LevelList.index_of(_opened) if _opened != "" else (last if last >= 0 else LevelList.index_of(GameState.progress.current()))
	_menu.refresh()
	_menu.select(next)
	_menu.show()
	_menu.set_status("")


# --- Automation -----------------------------------------------------------------

func _autotest_shot(path: String, delay: float) -> void:
	# Also reports the startup time and the frame's CPU and GPU cost, averaged over the last
	# second before the shot (render time, so vsync doesn't cap it).
	var ready_ms := Time.get_ticks_msec()
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await get_tree().create_timer(maxf(delay - 1.0, 0.0)).timeout
	var cpu := 0.0
	var gpu := 0.0
	var frames := 0
	var t1 := Time.get_ticks_msec() + 1000
	while Time.get_ticks_msec() < t1:
		await RenderingServer.frame_post_draw
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		frames += 1
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	print("SHOT_SAVED %s (%s) ready=%dms cpu=%.2fms gpu=%.2fms draws=%d objects=%d prims=%d" % [path, error_string(err), ready_ms, cpu / maxi(frames, 1), gpu / maxi(frames, 1),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit(0 if err == OK else 1)


## Debug (--perf-off=a,b,...): switch rendering features off 2 s after the start, to measure what
## each costs with --autotest-shot. ssil, ssao, glow, fog, msaa, clouds, sun_shadow, sun_2splits,
## fills, fill_shadow, lamp_shadow, lamps, halos, world, scale75, scale50.
func _perf_off(what: PackedStringArray) -> void:
	await get_tree().create_timer(2.0).timeout
	var env := game.environment
	var vp := get_viewport()
	for w: String in what:
		match w:
			"ssil": env.ssil_enabled = false
			"ssao": env.ssao_enabled = false
			"glow": env.glow_enabled = false
			"fog": env.fog_enabled = false
			"msaa": vp.msaa_3d = Viewport.MSAA_DISABLED
			"clouds": game.world.clouds.visible = false
			"sun_shadow": game.world.sun.shadow_enabled = false
			"sun_2splits": game.world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			"scale75": vp.scaling_3d_scale = 0.75
			"fsr75":
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
				vp.scaling_3d_scale = 0.75
			"smaa": vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
			"scale50": vp.scaling_3d_scale = 0.5
			"sun_casters0": game.world.sun.shadow_caster_mask = 0
			"sun_pcss": game.world.sun.light_angular_distance = 0.0
			"filter_hard": RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			"filter_low": RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
			"world":
				for c: Node in game.world.get_children():
					if c is Node3D and c.name not in ["Sun", "SkyFill", "WorldEnvironment", "Clouds"]:
						(c as Node3D).visible = false
			_:
				pass
	for n: Node in game.world.find_children("*", "DirectionalLight3D", true, false):
		if n.get_parent().name == "SkyFill":
			if "fills" in what:
				(n as DirectionalLight3D).visible = false
			if "fill_blur" in what:
				(n as DirectionalLight3D).shadow_blur = 1.0
			if "fill_shadow" in what:
				(n as DirectionalLight3D).shadow_enabled = false
	for n: Node in game.ship.find_children("*", "OmniLight3D", true, false):
		if "lamps" in what:
			(n as OmniLight3D).visible = false
		if "lamp_shadow" in what:
			(n as OmniLight3D).shadow_enabled = false
	if "halos" in what:
		for n: Node in game.ship.find_children("Halo", "", true, false):
			(n as Node3D).visible = false
	print("[perf-off] ", what)


func _autotest_client(seconds: float) -> void:
	var start_pos := game.ship_controller.display_pose.origin
	await get_tree().create_timer(seconds).timeout
	var count := game.players.get_child_count()
	var moved := game.ship_controller.display_pose.origin.distance_to(start_pos)
	var host_player := game.players.get_node_or_null("1")
	# The host's AI crew replicate, at their posts (a bot's pose matches its station's stand point).
	var bots := game.bots()
	var posted := 0
	for b: CrewBot in bots:
		for st: Station in game.ship.stations.values():
			if st.occupant == b.occupant_id() and b.position.distance_to(st.stand_transform().origin) < 0.3:
				posted += 1
	var ok := count >= 2 and moved > 5.0 and host_player != null and multiplayer.get_unique_id() != 1 and bots.size() >= 1 and posted >= 1
	print("NET_TEST %s players=%d ship_moved=%.1fm host_player=%s peer_id=%d bots=%d at_posts=%d sky=%s bullet_holes=%d" % [
		"PASS" if ok else "FAIL", count, moved, host_player != null, multiplayer.get_unique_id(), bots.size(), posted, game.net_sky,
		game.bullet_holes.count() if game.bullet_holes != null else -1])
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


func _autotest_gunnery(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	var ok := game.net_kills >= 1
	print("GUNNERY_TEST %s kills=%d waves=%d hull_hits=%d bullet_holes=%d rounds_in_flight=%d" % [
		"PASS" if ok else "FAIL", game.net_kills, game.waves.net_wave, game.net_ship_hits,
		game.bullet_holes.count() if game.bullet_holes != null else -1, game.projectiles.count()])
	var guns := PackedStringArray()
	for st: Station in game.ship.stations.values():
		if st is TurretStation:
			guns.append("%s %d%%" % [st.name, int((st as TurretStation).health)])
	var kinds := [0, 0, 0, 0]
	for k: int in game.gas_damage.net_kind:
		kinds[k] += 1
	print("  controls %s" % game.control_surfaces.status_text())
	print("  %s\n  engines %s\n  guns %s\n  holes by patch point: keel %d  ladders %d  dorsal %d  side catwalks %d" % [
		game.ship_controller.buoyancy_text(), game.engine_damage.status_text(), "  ".join(guns), kinds[0], kinds[1], kinds[2], kinds[3]])
	get_tree().quit(0 if ok else 1)


## Host/solo: crews the helm and both telegraphs in turn, rings FLANK, puts the wheel hard to
## starboard, and checks the ship answers (engines acknowledge, speed rises, heading turns).
func _autotest_bridge() -> void:
	await get_tree().create_timer(1.0).timeout
	var st := game.ship.stations
	var sc := game.ship_controller
	for t_name: String in ["Telegraph_Port", "Telegraph_Starboard"]:
		var t := st[t_name] as TelegraphStation
		t.request_enter()
		await get_tree().physics_frame
		t.submit(5)
	var helm := st["Helm"] as WheelStation
	helm.request_enter()
	await get_tree().physics_frame
	helm.submit(1.0)
	var heading0 := sc.heading_deg()
	var speed0 := sc.speed()
	await get_tree().create_timer(25.0).timeout
	var turned := fposmod(sc.heading_deg() - heading0, 360.0)
	var ok := (not sc.net_autopilot) and sc.acknowledged_order(-1) == 5 and sc.acknowledged_order(1) == 5 \
		and sc.speed() > speed0 + 2.0 and turned > 5.0 and turned < 180.0 and helm.occupant == multiplayer.get_unique_id()
	print("BRIDGE_TEST %s autopilot=%s acks=%s speed %.1f->%.1f m/s turned_to_starboard=%.1f deg helm_occupant=%d" % [
		"PASS" if ok else "FAIL", sc.net_autopilot, sc.net_engine_acks, speed0, sc.speed(), turned, helm.occupant])
	get_tree().quit(0 if ok else 1)


func _autotest_buoyancy() -> void:
	await get_tree().create_timer(1.0).timeout
	var st := game.ship.stations
	var sc := game.ship_controller
	var lift0 := sc.net_lift_kg
	var ballast := st["Ballast"] as BallastStation
	ballast.request_enter()
	await get_tree().physics_frame
	ballast.submit(0)
	ballast.submit(1)
	await get_tree().create_timer(30.0).timeout
	var lift_dropped := sc.net_lift_kg
	var climb := sc.motion.vertical_speed
	var valves := st["GasValves"] as GasValveStation
	valves.request_enter()
	await get_tree().physics_frame
	valves.submit(1.0)
	await get_tree().create_timer(15.0).timeout
	valves.submit(0.0)
	await get_tree().create_timer(1.0).timeout
	var lift_vented := sc.net_lift_kg
	var expected_vent := 15.0 * sc.buoyancy.data.vent_rate * sc.buoyancy.data.lift_per_std_m3
	# Refill bag 1 from the panel with the engines running: water comes back, the ship gets heavier.
	valves.request_leave()
	await get_tree().create_timer(0.3).timeout
	ballast.request_enter()
	await get_tree().create_timer(0.3).timeout
	for i: int in sc.engines.count():
		sc.engines.throttles[i] = 1.0
	var water0 := sc.net_ballast[0]
	ballast.submit(-1)
	await get_tree().create_timer(5.0).timeout
	var water1 := sc.net_ballast[0]
	var refilled := sc.net_fill_bag == 0 and water1 > water0 + 2.0 * sc.buoyancy.data.water_recovery_at_full
	# A part-bag drop from the panel's keys: W on bag 3 opens it, W 2 s later shuts it again.
	var w := InputEventAction.new()
	w.action = "move_forward"
	w.pressed = true
	ballast._selected = 2
	ballast.local_input(w)
	await get_tree().create_timer(2.0).timeout
	var draining := sc.ballast_draining(2)
	ballast.local_input(w)
	await get_tree().create_timer(3.0).timeout
	var kept := sc.net_ballast[2]
	var partial := draining and not sc.ballast_draining(2) and kept > 0.6 * sc.buoyancy.data.ballast_bag_mass and kept < 0.85 * sc.buoyancy.data.ballast_bag_mass
	ballast.request_leave()
	await get_tree().create_timer(0.3).timeout
	var ok := absf(lift0) < 5.0 and absf(lift_dropped - lift0 - 2.0 * sc.buoyancy.data.ballast_bag_mass) < 20.0 		and climb > 0.5 and absf(lift_dropped - lift_vented - expected_vent) < expected_vent * 0.15 		and valves.occupant == 0 and ballast.occupant == 0 and refilled and partial
	print("BUOYANCY_TEST %s lift %+.0f -> ballast %+.0f (climb %.2f m/s) -> vented %+.0f (expected -%.0f) -> refilling bag 1 %.0f -> %.0f kg in 5 s -> bag 3 dropped 2 s and stopped=%s, %.0f kg kept, ballast=%s" % [
		"PASS" if ok else "FAIL", lift0, lift_dropped, climb, lift_vented, expected_vent, water0, water1, partial, kept, sc.net_ballast])
	get_tree().quit(0 if ok else 1)


## Walk from the keel down the catwalk into gondola 1, take its engine controls, have the
## bridge ring FLANK on the port telegraph, and check: the stand-in crewed port gondola (3) answers by itself, ours
## doesn't until we move the reply handle, then its throttle follows.
func _autotest_turret() -> void:
	await get_tree().create_timer(1.0).timeout
	var sc := game.ship_controller
	var gun := game.ship.stations["TopTurret"] as TurretStation
	var p := game.local_player()
	# Enemy rounds straight down onto the mount until it's disabled.
	var pose := sc.display_pose
	var hits := ceili(gun.gun.max_health / gun.gun.damage_per_hit) + 2
	for k: int in hits:
		var from := ShipFrame.ship_to_world_point(pose, gun.mount_centre() + Vector3(0.0, 30.0, 0.0))
		var vel := pose.basis * Vector3.DOWN * 500.0 + sc.net_velocity
		game.projectiles.fire(from, vel, ProjectileManager.TEAM_ENEMY, false, 1.0, 0.0, 1.0)
		await get_tree().physics_frame
		pose = sc.display_pose
	await get_tree().create_timer(0.5).timeout
	var disabled := gun.is_disabled()
	# A gunner can't fire it.
	gun.request_enter()
	await get_tree().create_timer(0.5).timeout
	var ammo0 := gun.local_ammo()
	gun.debug_trigger = true
	await get_tree().create_timer(0.5).timeout
	gun.debug_trigger = false
	var wont_fire := gun.local_ammo() == ammo0
	gun.request_leave()
	await get_tree().create_timer(0.5).timeout
	# Repair it from where a gunner stands, looking at the gun.
	var feet := gun.global_transform * gun.stand_offset + Vector3(0.0, 0.02, 0.0)
	p.position = feet
	p.velocity = Vector3.ZERO
	var d := gun.global_transform * gun.interact_point() - (feet + Vector3(0.0, p.head.position.y, 0.0))
	p.rotation.y = atan2(-d.x, -d.z)
	p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var focused := p.focus_hold == gun
	p.debug_hold_interact = true
	var steps := ceili(gun.gun.max_health / gun.gun.repair_amount) + 1
	await get_tree().create_timer(steps * (gun.gun.repair_time + 0.1)).timeout
	p.debug_hold_interact = false
	await get_tree().create_timer(0.3).timeout
	var repaired := not gun.is_disabled() and gun.health >= gun.gun.max_health - 0.01
	var ok := disabled and wont_fire and focused and repaired
	print("TURRET_TEST %s disabled after %d rounds=%s won't fire=%s repair focused=%s repaired=%s (health %.0f)" % [
		"PASS" if ok else "FAIL", hits, disabled, wont_fire, focused, repaired, gun.health])
	get_tree().quit(0 if ok else 1)


func _autotest_bombs() -> void:
	await get_tree().create_timer(1.0).timeout
	var sc := game.ship_controller
	var st := game.ship.stations["BombRelease"] as BombReleaseStation
	var bay := game.ship.bomb_bay
	var bomb := st.sim.data.bomb_mass
	st.request_enter()
	await get_tree().create_timer(0.3).timeout
	var entered := st.occupant == multiplayer.get_unique_id()
	# Ordnance on the host's books (total mass also falls as fuel burns).
	var mass0 := sc.buoyancy.ordnance_mass
	st.submit(1)
	await get_tree().create_timer(0.5).timeout
	var held := st.loaded_count() == 24 and bay.falling_count() == 0
	st.submit(-1)
	await get_tree().create_timer(st.sim.data.door_time + 0.3).timeout
	var opened := st.door_position() >= 0.999
	st.submit(1)
	await get_tree().create_timer(0.3).timeout
	var single := st.loaded_count() == 23 and bay.falling_count() == 1
	var mass1 := sc.buoyancy.ordnance_mass
	st.submit(st.sim.data.stick_size)
	await get_tree().create_timer(st.sim.data.stick_interval * st.sim.data.stick_size + 0.5).timeout
	var stick := st.loaded_count() == 23 - st.sim.data.stick_size
	var mass2 := sc.buoyancy.ordnance_mass
	var dropped := 1 + st.sim.data.stick_size
	var t := 0.0
	while bay.impacts < dropped and t < 40.0:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
	st.submit(-1)
	await get_tree().create_timer(st.sim.data.door_time + 0.3).timeout
	var shut := st.door_position() <= 0.001
	var lighter := absf(mass0 - mass1 - bomb) < 1.0 and absf(mass0 - mass2 - bomb * dropped) < 1.0
	var ok := entered and held and opened and single and stick and lighter and bay.impacts == dropped and bay.falling_count() == 0 and shut
	print("BOMBS_TEST %s entered=%s held shut=%s opened=%s single=%s stick=%s bombs aboard %.0f -> %.0f -> %.0f kg (lighter=%s) impacts %d/%d after %.1f s, doors shut again=%s" % [
		"PASS" if ok else "FAIL", entered, held, opened, single, stick, mass0, mass1, mass2, lighter, bay.impacts, dropped, t, shut])
	get_tree().quit(0 if ok else 1)


func _autotest_bombsight() -> void:
	await get_tree().create_timer(1.0).timeout
	var sight := game.ship.stations["Bombsight"] as BombsightStation
	var panel := game.ship.stations["BombRelease"] as BombReleaseStation
	var bay := game.ship.bomb_bay
	sight.request_enter()
	await get_tree().create_timer(0.3).timeout
	var entered := sight.occupant == multiplayer.get_unique_id() and sight.get_view_camera().current
	sight.submit(-1)
	await get_tree().create_timer(panel.sim.data.door_time + 0.3).timeout
	var opened := panel.door_position() >= 0.999
	await get_tree().physics_frame
	var t := PackedFloat32Array([0.0])
	var predicted := sight.predicted_landing(t)
	sight.submit(1)
	var waited := 0.0
	while bay.impacts < 1 and waited < 40.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
	var miss := Vector2(bay.last_impact.x - predicted.x, bay.last_impact.z - predicted.z).length() if bay.impacts > 0 else INF
	var ok := entered and opened and predicted.x != INF and miss < 5.0
	print("BOMBSIGHT_TEST %s entered=%s doors=%s predicted fall %.1f s, landed %.1f s later, %.2f m from the reticle" % [
		"PASS" if ok else "FAIL", entered, opened, t[0], waited, miss])
	get_tree().quit(0 if ok else 1)


func _autotest_target() -> void:
	await get_tree().create_timer(1.0).timeout
	var sc := game.ship_controller
	var sight := game.ship.stations["Bombsight"] as BombsightStation
	var panel := game.ship.stations["BombRelease"] as BombReleaseStation
	var bay := game.ship.bomb_bay
	var targets := game.world.targets.size()
	var target := game.world.targets[0]
	sight.request_enter()
	sight.submit(-1)
	await get_tree().create_timer(panel.sim.data.door_time + 0.3).timeout
	# Park the ship 400 m over the target, then shift it until the crosshairs sit on the rings.
	sc.motion.position = Vector3(target.x, target.y + 400.0, target.z)
	for k: int in 3:
		await get_tree().physics_frame
		await get_tree().physics_frame
		var p := sight.predicted_landing()
		if p.x != INF:
			sc.motion.position += Vector3(target.x - p.x, 0.0, target.z - p.z)
	await get_tree().physics_frame
	var on := sight.predicted_landing()
	var aim_off := Vector2(on.x - target.x, on.z - target.z).length() if on.x != INF else INF
	sight.submit(1)
	var waited := 0.0
	while bay.impacts < 1 and waited < 40.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
	await get_tree().create_timer(0.2).timeout
	var struck := game.targets_struck() == 1 and game.net_targets_struck[0] == 1
	var won := game.net_outcome == Game.Outcome.WON
	# Striking ring 0 wins only if it is the one required target.
	var ok := targets >= 1 and game.world.island_tops.size() >= 1 and aim_off < 5.0 and struck and won == (game.world.required_count() == 1 and game.world.is_required(0))
	print("TARGET_TEST %s rings=%d crosshairs %.1f m off ring 0, bomb landed %.1f m from its centre, struck=%s (%d/%d) won=%s" % [
		"PASS" if ok else "FAIL", targets, aim_off, Vector2(bay.last_impact.x - target.x, bay.last_impact.z - target.z).length(), struck,
		game.targets_struck(), targets, won])
	get_tree().quit(0 if ok else 1)


func _autotest_aimer() -> void:
	var sight := game.ship.stations["Bombsight"] as BombsightStation
	var panel := game.ship.stations["BombRelease"] as BombReleaseStation
	var sc := game.ship_controller
	var waited := 0.0
	while sight.occupant >= 0 and waited < 20.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
	var manned := sight.occupant < 0
	var crew := game.bots().size()
	# Park the ship 400 m over ring 0. In range, the aimer opens the doors; once they're open, put the
	# crosshairs on the ring (the ship flies on while they open) and let the aimer do the rest.
	var target := game.world.targets[0]
	sc.motion.position = Vector3(target.x, target.y + 400.0, target.z)
	sc.display_pose = sc.motion.get_transform()
	var opened := false
	var t := 0.0
	while not opened and t < 15.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
		opened = panel.door_position() >= 0.999
		sc.motion.position = Vector3(target.x, target.y + 400.0, target.z)
		sc.display_pose = sc.motion.get_transform()
	for k: int in 3:
		# predicted_landing reads display_pose, which follows the motion only on a rendered frame,
		# and this can run before the first one: move it with the ship.
		sc.display_pose = sc.motion.get_transform()
		var p := sight.predicted_landing()
		if p.x != INF:
			sc.motion.position += Vector3(target.x - p.x, 0.0, target.z - p.z)
	sc.display_pose = sc.motion.get_transform()
	t = 0.0
	while game.targets_struck() < 1 and t < 40.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
		opened = opened or panel.door_position() >= 0.999
	var dropped := panel.sim.data.capacity() - panel.loaded_count()
	var ok := manned and crew == 12 and opened and game.targets_struck() == 1 and dropped >= 1 and dropped <= 2
	print("AIMER_TEST %s crew=%d aimer at the sight=%s doors opened=%s struck=%d after %.1f s, bombs used=%d" % [
		"PASS" if ok else "FAIL", crew, manned, opened, game.targets_struck(), t, dropped])
	get_tree().quit(0 if ok else 1)


func _autotest_pivot() -> void:
	var sc := game.ship_controller
	sc.autopilot = false
	await get_tree().create_timer(3.0).timeout
	var port := sc.telegraphs.get(-1) as TelegraphStation
	var stbd := sc.telegraphs.get(1) as TelegraphStation
	port.order = 0  # ASTERN
	stbd.order = 5  # FLANK
	var h0 := sc.heading_deg()
	await get_tree().create_timer(20.0).timeout
	var h1 := sc.heading_deg()
	# Heading counts clockwise, so a swing to port makes it fall.
	var swung := wrapf(h0 - h1, -180.0, 180.0)
	var rate := rad_to_deg(sc.motion.differential_yaw_rate)
	var ok := swung > 30.0 and rate > 2.0 and sc.motion.differential > 0.8
	print("PIVOT_TEST %s heading %.0f -> %.0f: swung %.0f deg to port in 20 s, now %.1f deg/s, split %.2f, speed %.1f m/s" % [
		"PASS" if ok else "FAIL", h0, h1, swung, rate, sc.motion.differential, sc.motion.speed])
	get_tree().quit(0 if ok else 1)


## The inter-mission screen (DESIGN.md §9): a locked mission won't fly; winning the first opens
## the second, is saved, and the way back lands on the mooring with the debrief and the new
## mission chosen. Needs --campaign-save, so the player's own campaign is never touched.
func _autotest_campaign() -> void:
	if not _args.has("campaign-save"):
		print("CAMPAIGN_TEST FAIL: give --campaign-save=PATH (a scratch file)")
		get_tree().quit(1)
		return
	GameState.reset_campaign()
	var first := _id_of(0)
	var second := _id_of(1)
	var fresh := GameState.progress.state(first) == CampaignProgress.State.OPEN and GameState.progress.state(second) == CampaignProgress.State.LOCKED
	await get_tree().create_timer(1.5).timeout
	var cam := get_viewport().get_camera_3d()
	var backdrop_up := _backdrop != null and cam != null and _backdrop.is_ancestor_of(cam) and _menu.visible
	fly_mission("solo", 1)
	var locked_refused := game == null
	fly_mission("solo", 0)
	var flying := game != null and game.level_path == LevelList.path(0) and _backdrop == null and not _menu.visible
	await get_tree().create_timer(2.0).timeout
	# Strike every target: the sortie is won.
	var all := PackedByteArray()
	all.resize(game.world.targets.size())
	all.fill(1)
	game.net_targets_struck = all
	var won := await _wait_for(func() -> bool: return GameState.progress.is_won(first), 5.0)
	var opened := GameState.progress.state(second) == CampaignProgress.State.OPEN
	game.pause_menu.call("_leave", false)
	await get_tree().process_frame
	await get_tree().process_frame
	var d := GameState.last_debrief
	var back := game == null and _backdrop != null and _menu.visible and _menu.selected == 1
	var debriefed := int(d.get("outcome", -1)) == Game.Outcome.WON and str(d.get("opened", "")) == second
	var saved := CampaignProgress.from_dict(GameState.mission_ids(), JSON.parse_string(FileAccess.get_file_as_string(GameState.save_path)) as Dictionary)
	var persisted := saved.is_won(first) and saved.state(second) == CampaignProgress.State.OPEN
	var ok := fresh and backdrop_up and locked_refused and flying and won and opened and back and debriefed and persisted
	print("CAMPAIGN_TEST %s fresh=%s backdrop=%s locked refused=%s flying=%s won=%s next open=%s back at mooring=%s debrief=%s saved=%s" % [
		"PASS" if ok else "FAIL", fresh, backdrop_up, locked_refused, flying, won, opened, back, debriefed, persisted])
	if _args.has("campaign-shot"):
		# A look at the screen you come back to (it quits when saved).
		_autotest_shot(str(_args["campaign-shot"]), 10.0)
		return
	get_tree().quit(0 if ok else 1)


func _id_of(index: int) -> String:
	return str((LevelList.ENTRIES[index] as Dictionary)["file"])


## Solo: the menu pauses the ship and Resume lets it fly again; Return to menu leaves the game.
func _autotest_pause() -> void:
	await get_tree().create_timer(1.0).timeout
	var menu := game.pause_menu
	var sc := game.ship_controller
	var flying := not get_tree().paused
	var a := sc.display_pose.origin
	menu.open()
	var paused := get_tree().paused and menu.is_open()
	await get_tree().create_timer(1.5).timeout
	var held := sc.display_pose.origin.distance_to(a) < 0.01
	menu.close()
	var resumed := not get_tree().paused and not menu.is_open()
	await get_tree().create_timer(1.5).timeout
	var moved := sc.display_pose.origin.distance_to(a) > 1.0
	menu.open()
	menu.call("_leave", false)
	await get_tree().process_frame
	await get_tree().process_frame
	var left := game == null and _menu.visible and not get_tree().paused
	var ok := flying and paused and held and resumed and moved and left
	print("PAUSE_TEST %s flying=%s paused=%s ship held=%s resumed=%s ship moved=%s back at menu=%s" % ["PASS" if ok else "FAIL", flying, paused, held, resumed, moved, left])
	get_tree().quit(0 if ok else 1)


func _autotest_debug() -> void:
	var dt := game.debug_tools
	# Wait for the first wave.
	var t := 0.0
	while game.alive_fighters().is_empty() and t < 30.0:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
	var had := game.alive_fighters().size()
	_press(KEY_F1)
	await get_tree().create_timer(1.0).timeout
	var cleared := game.alive_fighters().is_empty() and not game.waves.enabled
	await get_tree().create_timer(6.0).timeout
	var stayed_clear := game.alive_fighters().is_empty()
	_press(KEY_F2)
	await get_tree().process_frame
	var orbit_on := dt.orbiting() and get_viewport().get_camera_3d().name == "DebugOrbitCamera"
	# The keys still work from outside: take a free bridge station, work it, and the view stays.
	var worked := false
	var kept_view := false
	for n: String in ["Helm", "Elevator", "GasValves"]:
		var s := game.ship.stations.get(n) as Station
		if s == null or s.occupant != 0:
			continue
		s.request_enter()
		await get_tree().create_timer(0.3).timeout
		var before := float(s.get(&"value"))
		Input.action_press("move_forward")
		Input.action_press("move_right")
		await get_tree().create_timer(0.6).timeout
		Input.action_release("move_forward")
		Input.action_release("move_right")
		await get_tree().create_timer(0.2).timeout
		worked = s.occupant == multiplayer.get_unique_id() and not is_equal_approx(float(s.get(&"value")), before)
		kept_view = get_viewport().get_camera_3d().name == "DebugOrbitCamera"
		s.submit(before)
		s.request_leave()
		await get_tree().create_timer(0.3).timeout
		kept_view = kept_view and get_viewport().get_camera_3d().name == "DebugOrbitCamera"
		print("  orbit view: worked %s from outside" % n)
		break
	_press(KEY_F2)
	await get_tree().process_frame
	await get_tree().process_frame
	var back := not dt.orbiting() and get_viewport().get_camera_3d() == game.local_player().camera
	_press(KEY_F3)
	await get_tree().process_frame
	var hud_hidden := not game.hud.visible
	_press(KEY_F1)
	await get_tree().create_timer(0.5).timeout
	var ok := had > 0 and cleared and stayed_clear and orbit_on and worked and kept_view and back and hud_hidden and game.waves.enabled
	print("DEBUG_TEST %s fighters %d -> cleared=%s stayed clear=%s  orbit on=%s station worked from it=%s view kept=%s back=%s  hud hidden=%s  F1 again on=%s" % [
		"PASS" if ok else "FAIL", had, cleared, stayed_clear, orbit_on, worked, kept_view, back, hud_hidden, game.waves.enabled])
	get_tree().quit(0 if ok else 1)


func _press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	Input.parse_input_event(ev)


func _autotest_trim() -> void:
	await get_tree().create_timer(1.0).timeout
	var sc := game.ship_controller
	var level := sc.net_trim_deg
	for bag: int in sc.buoyancy_data.ballast_bag_count:
		if sc.buoyancy_data.ballast_bag_z[bag] < 0.0:
			sc.release_ballast(bag)
	await get_tree().create_timer(30.0).timeout
	var trim := sc.net_trim_deg
	var pitch := rad_to_deg(sc.motion.pitch - sc.motion.elevator * deg_to_rad(sc.motion.data.max_pitch_deg))
	var ok := absf(level) < 0.05 and trim > 1.0 and absf(pitch - trim) < 0.5
	print("TRIM_TEST %s level at start %.2f°, forward ballast dropped: trim %.2f° nose up, ship pitch from trim %.2f°" % [
		"PASS" if ok else "FAIL", level, trim, pitch])
	get_tree().quit(0 if ok else 1)


func _autotest_controls() -> void:
	await get_tree().create_timer(1.0).timeout
	var sc := game.ship_controller
	var cs := game.control_surfaces
	var p := game.local_player()
	# The autopilot holds 0.6 rudder.
	var rudder0 := sc.motion.rudder
	# Rounds straight down through the top fin until the rudder is shot away.
	var top := Vector3(0.0, ShipDims.AXIS_Y + ControlSurfaces.fin_offset(), (ControlSurfaces.FIN_Z0 + ControlSurfaces.FIN_Z1) * 0.5)
	var rounds := ceili(cs.data.max_health / cs.data.damage_per_hit) + 2
	for k: int in rounds:
		var pose := sc.display_pose
		var from := ShipFrame.ship_to_world_point(pose, top + Vector3(0.0, 20.0, float(k % 5) - 2.0))
		game.projectiles.fire(from, pose.basis * Vector3.DOWN * 500.0 + sc.net_velocity, ProjectileManager.TEAM_ENEMY, false, 1.0, 0.0, 1.0)
		await get_tree().physics_frame
	await get_tree().create_timer(0.5).timeout
	var shot_away := cs.health_fraction(ControlSurfaceSim.RUDDER) <= 0.0 and cs.health_fraction(ControlSurfaceSim.ELEVATOR) == 1.0
	var rudder_dead := sc.motion.rudder
	# Repair at the rudder cable quadrant, from the keel walkway.
	var point := ControlSurfaces.repair_point(ControlSurfaceSim.RUDDER)
	p.position = Vector3(0.1, ShipDims.keel_floor_y(point.z) + 0.05, point.z)
	p.velocity = Vector3.ZERO
	for k: int in 3:
		var d := point - (p.position + Vector3(0.0, p.head.position.y, 0.0))
		p.rotation.y = atan2(-d.x, -d.z)
		p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
		await get_tree().physics_frame
	var focused := p.focus_hold == cs and p.focus_hold_id == ControlSurfaceSim.RUDDER
	p.debug_hold_interact = true
	var steps := ceili(cs.data.max_health / cs.data.repair_amount) + 1
	await get_tree().create_timer(steps * (cs.data.repair_time + 0.1)).timeout
	p.debug_hold_interact = false
	await get_tree().create_timer(0.2).timeout
	var repaired := cs.health_fraction(ControlSurfaceSim.RUDDER) > 0.999 and absf(sc.motion.rudder - rudder0) < 0.001
	var ok := rudder0 > 0.1 and shot_away and absf(rudder_dead) < 0.001 and focused and repaired
	print("CONTROLS_TEST %s rudder %.2f -> shot away=%s (%.2f) repair focused=%s repaired=%s (%.2f)" % [
		"PASS" if ok else "FAIL", rudder0, shot_away, rudder_dead, focused, repaired, sc.motion.rudder])
	get_tree().quit(0 if ok else 1)


func _autotest_holes() -> void:
	await get_tree().create_timer(1.0).timeout
	var gd := game.gas_damage
	var sc := game.ship_controller
	var p := game.local_player()
	var z := ShipDims.gas_cell_z(9) - 2.0
	var r := ShipDims.hull_radius(z)
	# One hit high on the starboard flank, one on top, one square on the port flank.
	for hit: Vector3 in [Vector3(r * 0.95, ShipDims.AXIS_Y + 3.0, z), Vector3(-0.5, ShipDims.AXIS_Y + r * 0.97, z), Vector3(-r * 0.99, ShipDims.AXIS_Y + 0.5, z)]:
		game.register_ship_hit(ShipFrame.ship_to_world_point(sc.display_pose, hit))
	await get_tree().physics_frame
	var kinds_ok := gd.net_kind.size() == 3 and gd.kind_of(0) == GasDamage.Kind.FACE and gd.kind_of(1) == GasDamage.Kind.DORSAL \
		and gd.kind_of(2) == GasDamage.Kind.SIDE
	var results := PackedStringArray()
	for id: int in gd.net_points.size():
		var point := gd.net_points[id]
		var feet: Vector3
		if gd.kind_of(id) == GasDamage.Kind.FACE:
			# On the ring ladder, eyes level with the hole.
			var ring := ShipDims.frame_z(9)
			for rl: Vector2 in game.ship.ring_ladders:
				if absf(rl.x - ring) < 0.01:
					feet = Vector3(rl.y * ShipGreybox.SHAFT_X, point.y - p.head.position.y, ring)
		elif gd.kind_of(id) == GasDamage.Kind.SIDE:
			# On the side catwalk opposite the hole.
			feet = Vector3(signf(point.x) * ShipDims.side_catwalk_x(point.z), ShipDims.side_catwalk_y() + 0.05, point.z)
		else:
			# On the dorsal catwalk beside the hole.
			feet = Vector3(signf(point.x) * 0.15, ShipDims.dorsal_floor_y(point.z) + 0.05, point.z + 0.6)
		p.position = feet
		p.velocity = Vector3.ZERO
		for k: int in 3:
			var d := point - (p.position + Vector3(0.0, p.head.position.y, 0.0))
			p.rotation.y = atan2(-d.x, -d.z)
			p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
			await get_tree().physics_frame
		var focused := p.focus_hold == gd and p.focus_hold_id == id
		p.debug_hold_interact = true
		await get_tree().create_timer(sc.buoyancy_data.patch_time + 0.8).timeout
		p.debug_hold_interact = false
		results.append("%s focused=%s patched=%s" % [["keel", "ladder", "dorsal", "side"][gd.kind_of(id)], focused, gd.net_open[id] == 0])
	var ok := kinds_ok and gd.open_count() == 0 and sc.net_open_holes == 0
	print("HOLES_TEST %s kinds ok=%s  %s" % ["PASS" if ok else "FAIL", kinds_ok, "  ".join(results)])
	get_tree().quit(0 if ok else 1)


func _autotest_jam() -> void:
	await get_tree().create_timer(1.0).timeout
	var gun := game.ship.stations["ChinTurret"] as TurretStation
	gun.request_enter()
	await get_tree().create_timer(0.5).timeout
	var entered := gun.occupant == game.local_player().peer_id
	gun.gun.jam_chance_cold = 1.0
	gun.gun.jam_chance_hot = 1.0
	var ammo0 := gun.local_ammo()
	gun.debug_trigger = true
	await get_tree().create_timer(1.0).timeout
	var one_shot := ammo0 - gun.local_ammo() == 1
	var jammed_local := gun.local_jammed()
	var jammed_host := gun.jammed
	gun.gun.jam_chance_cold = 0.0
	gun.gun.jam_chance_hot = 0.0
	gun.debug_hold_reload = true
	await get_tree().create_timer(gun.gun.jam_clear_time + 0.3).timeout
	gun.debug_hold_reload = false
	await get_tree().create_timer(0.7).timeout
	var cleared := not gun.local_jammed() and not gun.jammed
	var fired_again := ammo0 - gun.local_ammo() > 3
	gun.debug_trigger = false
	var ok := entered and one_shot and jammed_local and jammed_host and cleared and fired_again
	print("JAM_TEST %s entered=%s jammed after one shot=%s (host sees it=%s) cleared=%s firing again=%s ammo %d->%d" % [
		"PASS" if ok else "FAIL", entered, one_shot and jammed_local, jammed_host, cleared, fired_again, ammo0, gun.local_ammo()])
	get_tree().quit(0 if ok else 1)


func _autotest_engine() -> void:
	await get_tree().create_timer(1.0).timeout
	var sc := game.ship_controller
	var ed := game.engine_damage
	var i := 1
	ed.sim.data.fire_chance_per_hit = 0.0
	# Enemy rounds fired straight up at gondola i from below.
	var c := game.ship.gondola_centre(i)
	var pose := sc.display_pose
	for k: int in 12:
		var from := ShipFrame.ship_to_world_point(pose, c + Vector3(0.0, -25.0, float(k % 3) - 1.0))
		var vel := pose.basis * Vector3.UP * 500.0 + sc.net_velocity
		game.projectiles.fire(from, vel, ProjectileManager.TEAM_ENEMY, false, 1.0, 0.0, 1.0)
		await get_tree().physics_frame
	await get_tree().create_timer(0.5).timeout
	var after_hits := ed.health_fraction(i)
	var power_hit := sc.engines.power[i]
	var others_ok := ed.health_fraction(0) == 1.0 and ed.health_fraction(2) == 1.0
	# Set it alight and let it burn a while.
	ed.sim.ignite(i)
	await get_tree().create_timer(3.0).timeout
	var burned := ed.is_burning(i) and ed.health_fraction(i) < after_hits - 0.05
	# Put it out and repair it from the inboard side of the engine block.
	var p := game.local_player()
	var side: float = (ShipGreybox.ENGINE_GONDOLAS[i] as Vector2).x
	var block := ed.engine_block_centre(i)
	var feet := Vector3(block.x - side * 0.95, c.y - ShipGreybox.GONDOLA_HALF.y + 0.02, block.z)
	p.position = feet
	p.velocity = Vector3.ZERO
	p.rotation.y = -side * PI * 0.5
	var eye := feet + Vector3(0.0, p.head.position.y, 0.0)
	p.head.rotation.x = atan2(block.y - eye.y, absf(block.x - eye.x))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var focused := p.focus_hold == ed and p.focus_hold_id == i
	p.debug_hold_interact = true
	await get_tree().create_timer(ed.data.extinguish_time + 0.5).timeout
	var out := not ed.is_burning(i)
	var steps := ceili(ed.data.max_health / ed.data.repair_amount) + 1
	await get_tree().create_timer(steps * (ed.data.repair_time + 0.1)).timeout
	p.debug_hold_interact = false
	await get_tree().create_timer(0.2).timeout
	var repaired := ed.health_fraction(i) > 0.999 and sc.engines.power[i] > 0.999
	var ok := after_hits < 1.0 and power_hit < 1.0 and others_ok and burned and focused and out and repaired
	print("ENGINE_TEST %s health after hits %.2f (power %.2f) others untouched=%s burned=%s focused=%s fire out=%s repaired=%s (%.2f)" % [
		"PASS" if ok else "FAIL", after_hits, power_hit, others_ok, burned, focused, out, repaired, ed.health_fraction(i)])
	get_tree().quit(0 if ok else 1)


func _autotest_nav() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var nav := game.nav
	var g := nav.g
	var start := g.nearest(game.ship.spawn_point(0))
	var unreachable := PackedStringArray()
	var longest := 0.0
	for st_name: String in nav.station_points:
		var path := g.path(start, nav.station_points[st_name])
		if path.is_empty():
			unreachable.append(st_name)
		else:
			longest = maxf(longest, g.path_length(path))
	# Floor check: rays down at points along every walked edge must hit within 0.35 m.
	var space := game.ship.get_world_3d().direct_space_state
	var xf := game.ship.global_transform
	var edges := 0
	var floating := PackedStringArray()
	var blocked := PackedStringArray()
	for id: int in range(g.point_count()):
		for n: int in g.neighbours(id):
			if n < id or g.edge_kind(id, n) != ShipNavGraph.Edge.WALK:
				continue
			edges += 1
			var a := g.position(id)
			var b := g.position(n)
			var wq := PhysicsRayQueryParameters3D.create(xf * (a + Vector3(0.0, 1.1, 0.0)), xf * (b + Vector3(0.0, 1.1, 0.0)))
			wq.collision_mask = 1
			var wall := space.intersect_ray(wq)
			if not wall.is_empty():
				blocked.append("%d-%d %s->%s at %s" % [id, n, a, b, xf.affine_inverse() * (wall["position"] as Vector3)])
			for t: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
				# A ladder's end sits over its hole in the floor; only test where the edge leaves it.
				var p := a.lerp(b, t)
				if (_has_climb(g, id) and p.distance_to(a) < 0.55) or (_has_climb(g, n) and p.distance_to(b) < 0.55):
					continue
				var q := PhysicsRayQueryParameters3D.create(xf * (p + Vector3(0.0, 0.5, 0.0)), xf * (p - Vector3(0.0, 0.35, 0.0)))
				q.collision_mask = 1
				if space.intersect_ray(q).is_empty():
					floating.append("%d-%d@%.2f %s" % [id, n, t, p])
					break
	var ok := unreachable.is_empty() and floating.is_empty() and blocked.is_empty() and nav.station_points.size() >= 15
	print("NAV_TEST %s points=%d walk_edges=%d stations=%d unreachable=%s no_floor=%d walled=%d longest_path=%.0fm" % [
		"PASS" if ok else "FAIL", g.point_count(), edges, nav.station_points.size(), unreachable, floating.size(), blocked.size(), longest])
	for w: String in blocked.slice(0, 20):
		print("  wall: ", w)
	for f: String in floating.slice(0, 20):
		print("  no floor: ", f)
	get_tree().quit(0 if ok else 1)


func _autotest_walk() -> void:
	await get_tree().create_timer(0.5).timeout
	var targets := ["NoseTurret", "TopTurret", "Engine_3", "Helm", "TailTurret"]
	var bots: Array[CrewBot] = []
	var sent := 0
	for i: int in targets.size():
		var b := game.spawn_bot(game.ship.spawn_point(i) + Vector3(0.0, 0.0, 3.0))
		bots.append(b)
		if b.send_to_station(targets[i]):
			sent += 1
	var eta := 0.0
	for b: CrewBot in bots:
		eta = maxf(eta, b.walker.time_left())
	Engine.time_scale = 4.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int((eta / 4.0 + 3.0) * 1000.0):
		await get_tree().process_frame
	Engine.time_scale = 1.0
	var crewed := 0
	var report := PackedStringArray()
	for i: int in bots.size():
		var b := bots[i]
		var st := game.ship.stations[targets[i]] as Station
		var at := (game.ship.global_transform.affine_inverse() * st.stand_transform()).origin
		var ok_b := b.crewing() == st and b.position.distance_to(at) < 0.1
		if ok_b:
			crewed += 1
		report.append("%s %s->%s %s" % [b.crew_name, targets[i], "OK" if ok_b else "NO", b.net_task])
	var ok := sent == targets.size() and crewed == targets.size()
	print("WALK_TEST %s sent=%d crewed=%d slowest_eta=%.0fs
  %s" % ["PASS" if ok else "FAIL", sent, crewed, eta, "
  ".join(report)])
	get_tree().quit(0 if ok else 1)


func _autotest_comms() -> void:
	await get_tree().create_timer(1.0).timeout
	var st := game.ship.stations
	var comms := st["Comms"] as CommsStation
	comms.request_enter()
	await get_tree().create_timer(0.3).timeout
	var entered := comms.occupant == multiplayer.get_unique_id()
	var chin := game.bot_for_occupant(st["ChinTurret"].occupant)
	var eng: CrewBot = null
	for b: CrewBot in game.bots():
		if b.gondola == 1:
			eng = b
	var top := game.bot_for_occupant(st["TopTurret"].occupant)
	var panel_ok := comms.panel_text().contains(chin.crew_name) if chin != null else false
	# The chin gunner to the (free) nose turret; the gondola 2 engineer to the dorsal gun (a swap).
	comms.send_order(chin.bot_id, "NoseTurret")
	comms.send_order(eng.bot_id, "TopTurret")
	await get_tree().physics_frame
	var eta := maxf(maxf(chin.walker.time_left(), eng.walker.time_left()), top.walker.time_left())
	Engine.time_scale = 4.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int((eta / 4.0 + 3.0) * 1000.0):
		await get_tree().process_frame
	Engine.time_scale = 1.0
	var moved: bool = st["NoseTurret"].occupant == chin.occupant_id() and st["ChinTurret"].occupant == 0
	var swapped: bool = st["TopTurret"].occupant == eng.occupant_id() and eng.gondola < 0 and top.gondola == 1 \
		and st["GondolaGun_1"].occupant == top.occupant_id()
	var ok: bool = entered and panel_ok and moved and swapped
	print("COMMS_TEST %s entered=%s roster shown=%s chin->nose=%s gondola 2 crew<->dorsal swapped=%s eta=%.0fs" % [
		"PASS" if ok else "FAIL", entered, panel_ok, moved, swapped, eta])
	print(comms.panel_text())
	get_tree().quit(0 if ok else 1)


func _autotest_dc() -> void:
	await get_tree().create_timer(1.0).timeout
	var sc := game.ship_controller
	var gd := game.gas_damage
	var z := ShipDims.gas_cell_z(9) - 2.0
	var r := ShipDims.hull_radius(z)
	var zk := ShipDims.gas_cell_z(5)
	var rk := ShipDims.hull_radius(zk)
	# Holes worked from a ring ladder, the dorsal catwalk, the keel and a side catwalk.
	for hit: Vector3 in [Vector3(r * 0.95, ShipDims.AXIS_Y + 3.0, z), Vector3(-0.5, ShipDims.AXIS_Y + r * 0.97, z),
			Vector3(rk * 0.3, ShipDims.AXIS_Y - rk * 0.95, zk), Vector3(-rk * 0.99, ShipDims.AXIS_Y + 0.5, zk)]:
		game.register_ship_hit(ShipFrame.ship_to_world_point(sc.display_pose, hit))
	game.engine_damage.sim.ignite(1)
	for k: int in 3:
		game.control_surfaces.register_hit(ControlSurfaceSim.RUDDER)
	await get_tree().physics_frame
	var kinds := [gd.kind_of(0), gd.kind_of(1), gd.kind_of(2), gd.kind_of(3)]
	var riggers := 0
	for b: CrewBot in game.bots():
		if b.damage_control:
			riggers += 1
	Engine.time_scale = 4.0
	var t0 := Time.get_ticks_msec()
	var done := false
	while not done and Time.get_ticks_msec() - t0 < 75000:
		await get_tree().create_timer(1.0).timeout
		done = gd.open_count() == 0 and not game.engine_damage.is_burning(1) and game.engine_damage.health_fraction(1) > 0.999 \
			and game.control_surfaces.health_fraction(ControlSurfaceSim.RUDDER) > 0.999
	var sim_s := (Time.get_ticks_msec() - t0) * 4.0 / 1000.0
	Engine.time_scale = 1.0
	var tasks := PackedStringArray()
	for b: CrewBot in game.bots():
		if b.damage_control:
			tasks.append("%s: %s" % [b.crew_name, b.net_task])
	var ok: bool = done and riggers >= 2 and kinds == [GasDamage.Kind.FACE, GasDamage.Kind.DORSAL, GasDamage.Kind.KEEL, GasDamage.Kind.SIDE]
	print("DC_TEST %s riggers=%d hole kinds=%s all fixed=%s in %.0f s (sim)  holes open=%d  engine 2 burning=%s %.2f  rudder %.2f  claims left=%d\n  %s" % [
		"PASS" if ok else "FAIL", riggers, kinds, done, sim_s, gd.open_count(), game.engine_damage.is_burning(1),
		game.engine_damage.health_fraction(1), game.control_surfaces.health_fraction(ControlSurfaceSim.RUDDER), game.job_claims.size(), "\n  ".join(tasks)])
	get_tree().quit(0 if ok else 1)


func _autotest_botdeath() -> void:
	await get_tree().create_timer(1.0).timeout
	var turret := game.ship.stations["ChinTurret"] as TurretStation
	var sc := game.ship_controller
	var bot := game.bot_for_occupant(turret.occupant)
	var crew0 := game.bots().size()
	if bot == null:
		print("BOTDEATH_TEST FAIL no bot at the chin turret")
		get_tree().quit(1)
		return
	var bot_name := bot.crew_name
	var shots := 0
	while not bot.is_dead() and shots < 60:
		var target := ShipFrame.ship_to_world_point(sc.display_pose, bot.position + Vector3(0.0, 1.0, 0.0))
		var from := ShipFrame.ship_to_world_point(sc.display_pose, bot.position + Vector3(0.0, -4.0, -80.0))
		var vel := (target - from).normalized() * 600.0 + sc.net_velocity
		game.projectiles.fire(from, vel, ProjectileManager.TEAM_ENEMY, true, 8.0, 0.0, 2.0)
		shots += 1
		await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(0.3).timeout
	var died := bot.is_dead()
	var freed := turret.occupant == 0
	var listed := game.net_crew_lost.has(bot_name)
	await get_tree().create_timer(bot.data.body_time + 1.0).timeout
	var gone := not is_instance_valid(bot) or bot.is_queued_for_deletion()
	var crew1 := game.bots().size()
	var ok := died and freed and listed and gone and crew1 == crew0 - 1
	print("BOTDEATH_TEST %s %s died_after=%d rounds post_freed=%s listed_lost=%s body_removed=%s crew %d->%d" % [
		"PASS" if ok else "FAIL", bot_name, shots, freed, listed, gone, crew0, crew1])
	get_tree().quit(0 if ok else 1)


func _autotest_chart() -> void:
	await get_tree().create_timer(1.0).timeout
	var sc := game.ship_controller
	var w := game.world
	var table := game.ship.stations["ChartTable"] as ChartTableStation
	var helm := game.ship.stations["Helm"] as WheelStation
	table.request_enter()
	await get_tree().create_timer(0.3).timeout
	var entered := table.occupant == multiplayer.get_unique_id()
	sc.autopilot = false
	for side: int in [-1, 1]:
		(sc.telegraphs[side] as TelegraphStation).order = 4  # FULL
	var objective := Vector2.INF
	for i: int in w.targets.size():
		if w.is_required(i):
			objective = Vector2(w.targets[i].x, w.targets[i].z)
	# Five minutes out on the start heading, eight times as fast.
	Engine.time_scale = 8.0
	await get_tree().create_timer(300.0).timeout
	var track := table.net_track
	var o := sc.display_pose.origin
	var last := track[track.size() - 1] if not track.is_empty() else Vector3(INF, INF, 0.0)
	var on_track := Vector2(last.x - o.x, last.y - o.z).length() < 400.0
	# Lay the course to the objective and pass it to the helm.
	table.cursor = ChartTrack.to_sheet(table.view_area(), objective)
	table.lay_course(objective)
	await get_tree().create_timer(0.5).timeout
	table.pass_to_helm()
	await get_tree().create_timer(0.5).timeout
	var want := ChartTrack.bearing(table.ship_xz(), objective)
	var laid := table.net_course_laid and table.net_course.distance_to(objective) < 1.0
	var ordered := absf(wrapf(helm.order - want, -180.0, 180.0)) < 1.0
	# Four minutes on the new course: the AI helmsman holds the heading, the wind sets her off it.
	await get_tree().create_timer(240.0).timeout
	Engine.time_scale = 1.0
	track = table.net_track
	var ticks := ChartTrack.time_ticks(track, ChartView.TICK_EVERY).size()
	var pencilled := ChartTrack.new()
	pencilled.points = track
	var heading_err := absf(HelmsmanSim.heading_error(helm.order, sc.heading_deg()))
	var drift := HelmsmanSim.heading_error(sc.heading_deg(), sc.ground_track_deg())
	var wind_mph := Vector2(sc.net_wind.x, sc.net_wind.z).length() * 2.23694
	var ok := entered and track.size() >= 20 and on_track and ticks >= 1 and laid and ordered and heading_err < 4.0 and absf(drift) > 3.0
	print("CHART_TEST %s at table=%s track %d points (%.1f km, last %s), %d time ticks; laid=%s helm order %.0f (wanted %.0f); heading %.0f err %.1f, track made good %.0f (drift %+.1f deg, wind %03d at %.0f mph), ground %.1f m/s air %.1f m/s" % [
		"PASS" if ok else "FAIL", entered, track.size(), pencilled.length() / 1000.0, "on the ship" if on_track else "off",
		ticks, laid, helm.order, want, sc.heading_deg(), heading_err, sc.ground_track_deg(), drift, int(WindSim.from_of(sc.net_wind)), wind_mph, sc.ground_speed(), sc.speed()])
	print(table.readings_text())
	if _args.has("chart-shot"):
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(str(_args["chart-shot"]))
		print("SHOT_SAVED %s" % str(_args["chart-shot"]))
	get_tree().quit(0 if ok else 1)



func _autotest_bases() -> void:
	await get_tree().create_timer(1.0).timeout
	var sc := game.ship_controller
	var w := game.world
	var dir := game.waves
	var base := w.base_positions[0]
	var quiet := dir.bases[0].launched == 0
	# Fly her (instantly) to 6 km from the first airfield.
	sc.motion.position = Vector3(base.x - 6000.0, sc.motion.position.y, base.z)
	await get_tree().create_timer(1.0).timeout
	var launched := dir.bases[0].launched
	var near_base := 0
	for f: Fighter in game.alive_fighters():
		if Vector2(f.position.x - base.x, f.position.z - base.z).length() < 1500.0:
			near_base += 1
	# Bomb its airfield, then shoot its squadron down: no more come, even after the rearm time.
	var t := w.targets[w.base_targets[0]]
	game.register_bomb_impact(Vector3(t.x, t.y, t.z))
	await get_tree().create_timer(0.5).timeout
	for f: Fighter in game.alive_fighters():
		f.queue_free()
	Engine.time_scale = 10.0
	await get_tree().create_timer(dir.bases[0].rearm_time + 20.0).timeout
	Engine.time_scale = 1.0
	var stopped := dir.bases[0].knocked_out and dir.bases[0].launched == launched and dir.net_bases_active == w.bases.size() - 1
	var flying_after_optional := game.net_outcome == Game.Outcome.FLYING
	# Strike the objective: that wins.
	for i: int in w.targets.size():
		if w.is_required(i):
			game.register_bomb_impact(Vector3(w.targets[i].x, w.targets[i].y, w.targets[i].z))
	await get_tree().create_timer(0.5).timeout
	var won := game.net_outcome == Game.Outcome.WON
	var ok := quiet and launched == 1 and near_base == dir.bases[0].squadron and stopped and flying_after_optional and won
	print("BASES_TEST %s quiet out of range=%s, squadrons sent in range=%d (%d fighters near the airfield), bombed: knocked out=%s, squadrons %d, active %d/%d; optional strike left it flying=%s, objective won=%s" % [
		"PASS" if ok else "FAIL", quiet, launched, near_base, dir.bases[0].knocked_out, dir.bases[0].launched, dir.net_bases_active, w.bases.size(), flying_after_optional, won])
	get_tree().quit(0 if ok else 1)


func _autotest_helm() -> void:
	await get_tree().create_timer(1.0).timeout
	var st := game.ship.stations
	var sc := game.ship_controller
	var tube := st["Tube_Keel_2"] as CommsStation
	var p := game.local_player()
	p.position = (game.ship.global_transform.affine_inverse() * tube.stand_transform()).origin
	tube.request_enter()
	await get_tree().create_timer(0.3).timeout
	var entered := tube.occupant == p.peer_id
	var riggers: Array[CrewBot] = []
	for b: CrewBot in game.bots():
		if b.damage_control:
			riggers.append(b)
	tube.send_order(riggers[0].bot_id, "Helm")
	tube.send_order(riggers[1].bot_id, "Elevator")
	var course := fposmod(sc.heading_deg() + 60.0, 360.0)
	var alt := sc.altitude() + 80.0
	tube.send_course(course)
	tube.send_altitude(alt)
	var helm := st["Helm"] as WheelStation
	var elev := st["Elevator"] as WheelStation
	Engine.time_scale = 4.0
	var t0 := Time.get_ticks_msec()
	var manned_at := -1.0
	var settled := false
	while not settled and Time.get_ticks_msec() - t0 < 75000:
		await get_tree().create_timer(0.5).timeout
		var manned := helm.occupant == riggers[0].occupant_id() and elev.occupant == riggers[1].occupant_id()
		if manned and manned_at < 0.0:
			manned_at = (Time.get_ticks_msec() - t0) * 4.0 / 1000.0
		settled = manned and absf(HelmsmanSim.heading_error(course, sc.heading_deg())) < 3.0 and absf(sc.altitude() - alt) < 10.0
	var sim_s := (Time.get_ticks_msec() - t0) * 4.0 / 1000.0
	Engine.time_scale = 1.0
	var ok: bool = entered and settled and helm.order_text() == "steer %03d" % int(round(course)) and not sc.net_autopilot
	print("HELM_TEST %s tube=%s wheels manned after %.0f s, on course %03d and %d m after %.0f s (heading %.1f, alt %.1f, autopilot %s)" % [
		"PASS" if ok else "FAIL", entered, manned_at, int(round(course)), int(round(alt)), sim_s, sc.heading_deg(), sc.altitude(), sc.net_autopilot])
	print(tube.panel_text())
	get_tree().quit(0 if ok else 1)


func _has_climb(g: ShipNavGraph, id: int) -> bool:
	for n: int in g.neighbours(id):
		if g.is_climb(id, n):
			return true
	return false


## Walk forward along the dorsal catwalk from amidships, past several ring-ladder landings, and
## check the player covers the distance and is still on the plank.
func _autotest_dorsal() -> void:
	await get_tree().create_timer(1.0).timeout
	var p := game.local_player()
	var z0 := 20.0
	p.position = Vector3(0.0, ShipDims.dorsal_floor_y(z0) + 0.05, z0)
	p.rotation.y = 0.0
	await get_tree().create_timer(0.5).timeout
	p.debug_autowalk = true
	await get_tree().create_timer(8.0).timeout
	p.debug_autowalk = false
	await get_tree().create_timer(0.3).timeout
	var moved := z0 - p.position.z
	var on_plank := absf(p.position.x) <= ShipDims.DORSAL_HALF_WIDTH + 0.05 		and absf(p.position.y - ShipDims.dorsal_floor_y(p.position.z)) < 0.2
	var ok := moved > 15.0 and on_plank
	print("DORSAL_TEST %s walked %.1f m forward, on the plank=%s at %s" % ["PASS" if ok else "FAIL", moved, on_plank, p.position])
	get_tree().quit(0 if ok else 1)


func _autotest_gondola() -> void:
	await get_tree().create_timer(1.0).timeout
	var st := game.ship.stations
	var sc := game.ship_controller
	var p := game.local_player()
	var tele := st["Telegraph_Port"] as TelegraphStation
	var start := game.ship.debug_view("gondola_walk_0")
	p.position = start.origin
	p.rotation.y = start.basis.get_euler().y
	p.debug_autowalk = true
	await get_tree().create_timer(6.0).timeout
	p.debug_autowalk = false
	var c := game.ship.gondola_centre(0)
	var inside := absf(p.position.x - c.x) < 1.4 and absf(p.position.y - (c.y - ShipGreybox.GONDOLA_HALF.y)) < 0.2
	var engine := st["Engine_0"] as EngineStation
	engine.request_enter()
	await get_tree().create_timer(0.5).timeout
	# The bridge rings FLANK (set on the host directly: our one player is busy in the gondola).
	tele._apply(5)
	# Gondola 3's AI crew walk from its gun to the engine controls, then answer after the delay.
	await get_tree().create_timer(sc.engines.ack_delay + 4.0).timeout
	var unanswered := sc.reply_setting(0) == EngineSim.DEFAULT_ORDER and sc.reply_setting(2) == 5
	var throttle0 := sc.engine_throttle(0)
	engine.submit(4)
	await get_tree().physics_frame
	engine.submit(5)
	await get_tree().create_timer(3.0).timeout
	var answered := sc.reply_setting(0) == 5 and sc.engine_throttle(0) > throttle0 + 0.3
	var ok := inside and engine.occupant == p.peer_id and unanswered and answered
	print("GONDOLA_TEST %s walked_in=%s pos=%s crewed=%s stand-in answered alone=%s ours waited=%s answered+spooled=%s throttle %.2f->%.2f" % [
		"PASS" if ok else "FAIL", inside, p.position, engine.occupant == p.peer_id, sc.reply_setting(2) == 5, unanswered, answered, throttle0, sc.engine_throttle(0)])
	get_tree().quit(0 if ok else 1)


## Polls `cond` every 0.1 s (game time) for up to `timeout` s; true once it holds.
func _wait_for(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return bool(cond.call())


## The default crew's gondola 2 hand (DESIGN.md §4.4): starts on the gun; answers a telegraph
## order at the engine controls and goes back to the gun while the engines spool up; leaves a
## lightly damaged engine alone but repairs a badly damaged one to full; and with a fighter in
## the gun's field of fire, stays on the gun and lets an order wait, but leaves it for a fire.
func _autotest_gondola_crew() -> void:
	await get_tree().create_timer(1.0).timeout
	var st := game.ship.stations
	var sc := game.ship_controller
	var ed := game.engine_damage
	var i := 1
	var gun := st["GondolaGun_1"] as TurretStation
	var eng := st["Engine_1"] as EngineStation
	var tele := st["Telegraph_Starboard"] as TelegraphStation
	var bot: CrewBot = null
	for b: CrewBot in game.bots():
		if b.gondola == i:
			bot = b
	if bot == null:
		print("GONDOLA_CREW_TEST FAIL nobody crews gondola 2")
		get_tree().quit(1)
		return
	Engine.time_scale = 4.0
	var on_gun := await _wait_for(func() -> bool: return gun.occupant == bot.occupant_id(), 10.0)
	# An order: the bot goes to the engine controls, answers, and returns to the gun.
	tele._apply(5)
	var at_controls := await _wait_for(func() -> bool: return eng.occupant == bot.occupant_id(), 10.0)
	var answered := await _wait_for(func() -> bool: return sc.reply_setting(i) == 5, 10.0)
	var back := await _wait_for(func() -> bool: return gun.occupant == bot.occupant_id(), 10.0)
	var spooled := await _wait_for(func() -> bool: return sc.engine_throttle(i) > 0.99, 15.0)
	spooled = spooled and eng.occupant == 0
	# Light damage: left alone. Heavy damage: repaired to full, then back to the gun.
	ed.sim.health[i] = ed.data.max_health * (bot.data.gondola_repair_below + 0.2)
	await get_tree().create_timer(3.0).timeout
	var ignored_light := gun.occupant == bot.occupant_id() and bot.gondola_task == "gun"
	ed.sim.health[i] = ed.data.max_health * (bot.data.gondola_repair_below - 0.2)
	var went_repair := await _wait_for(func() -> bool: return bot.gondola_task == "repair", 5.0)
	var repaired := await _wait_for(func() -> bool: return ed.health_fraction(i) > 0.999, 40.0)
	var back2 := await _wait_for(func() -> bool: return gun.occupant == bot.occupant_id(), 10.0)
	# A fighter held in the gun's field of fire, 400 m out and a little below: the bot stays on
	# the gun and the next order waits until it's gone.
	var side: float = (ShipGreybox.ENGINE_GONDOLAS[i] as Vector2).x
	var offset := gun.global_position + Vector3(side * 400.0, -40.0, 0.0)
	game.spawn_fighter(9001, ShipFrame.ship_to_world_point(sc.display_pose, offset), 0.0, 1)
	await get_tree().physics_frame
	var f := game.enemies.get_node_or_null("Fighter_9001") as Fighter
	# Held at the same spot off the beam, flying along with the ship.
	var hold := func() -> void:
		if is_instance_valid(f):
			f.position = ShipFrame.ship_to_world_point(sc.display_pose, offset)
			f.velocity = sc.net_velocity
	if f != null:
		f.hp = 1.0e9
		f.set_physics_process(false)
		get_tree().physics_frame.connect(hold)
	await get_tree().physics_frame
	var in_field := gun.fighter_in_field(bot.data.gunner_range)
	tele._apply(2)
	var left := await _wait_for(func() -> bool: return gun.occupant != bot.occupant_id(), 8.0)
	var held := not left and sc.reply_setting(i) == 5
	# A fire beats the gun: out it goes, then back on the gun while the order still waits.
	ed.sim.ignite(i)
	var to_fire := await _wait_for(func() -> bool: return bot.gondola_task == "fire", 3.0)
	var fire_out := await _wait_for(func() -> bool: return not ed.is_burning(i), 15.0)
	var back3 := await _wait_for(func() -> bool: return gun.occupant == bot.occupant_id(), 10.0)
	var still_waits := sc.reply_setting(i) == 5
	if f != null:
		get_tree().physics_frame.disconnect(hold)
		f.queue_free()
	var answered2 := await _wait_for(func() -> bool: return sc.reply_setting(i) == 2, 15.0)
	Engine.time_scale = 1.0
	var ok := on_gun and at_controls and answered and back and spooled and ignored_light and went_repair and repaired and back2 \
		and in_field and held and to_fire and fire_out and back3 and still_waits and answered2
	print("GONDOLA_CREW_TEST %s %s on gun=%s to controls=%s answered=%s back to gun=%s spooled unattended=%s light damage ignored=%s repairs heavy=%s repaired=%s back=%s fighter in field=%s held the gun=%s left it for a fire=%s fire out=%s back=%s order waited=%s answered after=%s (%s)" % [
		"PASS" if ok else "FAIL", bot.crew_name, on_gun, at_controls, answered, back, spooled, ignored_light, went_repair, repaired, back2, in_field, held, to_fire, fire_out, back3, still_waits, answered2, bot.net_task])
	get_tree().quit(0 if ok else 1)


## Crew the chin turret, rake it with enemy rounds from ahead, and check the gunner dies,
## loses the station, and respawns on the keel amidships at full health.
func _autotest_crew() -> void:
	await get_tree().create_timer(1.0).timeout
	var turret := game.ship.stations["ChinTurret"] as TurretStation
	turret.request_enter()
	await get_tree().create_timer(0.5).timeout
	var p := game.local_player()
	var sc := game.ship_controller
	var was_gunner := turret.occupant == p.peer_id
	var health0 := p.vitals.health
	var shots := 0
	while not p.is_dead() and shots < 60:
		var target := ShipFrame.ship_to_world_point(sc.display_pose, p.position + Vector3(0.0, 1.0, 0.0))
		var from := ShipFrame.ship_to_world_point(sc.display_pose, p.position + Vector3(0.0, -4.0, -80.0))
		var vel := (target - from).normalized() * 600.0 + sc.net_velocity
		game.projectiles.fire(from, vel, ProjectileManager.TEAM_ENEMY, true, 8.0, 0.0, 2.0)
		shots += 1
		await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(0.3).timeout
	var died := p.is_dead()
	# Let go of: an AI gunner may already have taken it over.
	var freed := turret.occupant != p.peer_id
	await get_tree().create_timer(p.data.respawn_delay + 1.0).timeout
	var on_keel := absf(p.position.z) < 3.0 and absf(p.position.y - ShipDims.keel_floor_y(p.position.z)) < 0.3
	var ok := was_gunner and health0 == p.data.max_health and died and freed and not p.is_dead() 		and p.vitals.health == p.data.max_health and on_keel and p.station == null
	print("CREW_TEST %s gunner=%s died_after=%d rounds station_freed=%s respawned=%s on_keel=%s pos=%s health=%.0f" % [
		"PASS" if ok else "FAIL", was_gunner, shots, freed, not p.is_dead(), on_keel, p.position, p.vitals.health])
	get_tree().quit(0 if ok else 1)


## Start low with a short fog clock, vent to sink into the fog, and check the countdown
## runs and the ship is lost when it ends.
func _autotest_fog() -> void:
	await get_tree().create_timer(1.0).timeout
	var sc := game.ship_controller
	var clearance0 := sc.net_fog_clearance
	var valves := game.ship.stations["GasValves"] as GasValveStation
	valves.request_enter()
	await get_tree().physics_frame
	valves.submit(1.0)
	var entered := -1.0
	var t := 0.0
	while t < 120.0 and not sc.net_ship_lost:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
		if sc.net_in_fog and entered < 0.0:
			entered = t
	var lost_after := t - entered
	await get_tree().process_frame
	var failed := game.net_outcome == Game.Outcome.LOST
	var ok := clearance0 > 0.0 and entered > 0.0 and sc.net_ship_lost and absf(lost_after - sc.fog_data.countdown) < 1.5 \
		and not game.waves.enabled and failed
	print("FOG_TEST %s clearance at start %.1f m, entered fog at %.1f s, lost %.1f s later (countdown %.0f s), waves stopped=%s, mission failed=%s" % [
		"PASS" if ok else "FAIL", clearance0, entered, lost_after, sc.fog_data.countdown, not game.waves.enabled, failed])
	get_tree().quit(0 if ok else 1)


## Three hits on the envelope's underside: two close together, one further aft (two holes).
func _make_test_holes() -> void:
	for z: float in [8.0, 9.0, 26.0]:
		var p := Vector3(0.5, ShipDims.AXIS_Y - ShipDims.hull_radius(z) + 0.3, z)
		game.register_ship_hit(ShipFrame.ship_to_world_point(game.ship_controller.display_pose, p))


func _debug_holes_soon() -> void:
	await get_tree().create_timer(1.0).timeout
	_make_test_holes()


func _autotest_damage() -> void:
	await get_tree().create_timer(1.0).timeout
	var sc := game.ship_controller
	var gd := game.gas_damage
	var server := multiplayer.is_server()
	if server:
		_make_test_holes()
		await get_tree().physics_frame
	else:
		for i: int in 100:
			if gd.open_count() >= 2:
				break
			await get_tree().create_timer(0.1).timeout
	var holes := gd.open_count()
	# Measured as gas, not net lift: fuel burn lightens the ship at the same time.
	# Clients don't run the buoyancy sim, so they read the replicated leak rate instead.
	var lift_per := sc.buoyancy_data.lift_per_std_m3
	var gas0 := sc.buoyancy.total_gas()
	await get_tree().create_timer(10.0).timeout
	var leaked := (gas0 - sc.buoyancy.total_gas()) * lift_per if server else sc.net_leak_kg_s * 10.0
	var player := game.local_player()
	for id: int in gd.net_points.size():
		_stand_under(player, gd.net_points[id])
		player.debug_hold_interact = true
		await get_tree().create_timer(sc.buoyancy_data.patch_time + 1.0).timeout
		player.debug_hold_interact = false
	var gas1 := sc.buoyancy.total_gas()
	await get_tree().create_timer(5.0).timeout
	var drift := absf(sc.buoyancy.total_gas() - gas1) * lift_per if server else sc.net_leak_kg_s
	var ok := holes == 2 and leaked > 0.25 and gd.open_count() == 0 and sc.net_open_holes == 0 and drift < 0.01
	print("DAMAGE_TEST %s holes=%d leaked %.1f kg in 10 s, open after patching=%d, lift lost after %.3f kg" % [
		"PASS" if ok else "FAIL", holes, leaked, gd.open_count(), drift])
	get_tree().quit(0 if ok else 1)


## Put the player on the keel just aft of a patch point, looking up at it.
func _stand_under(player: Player, point: Vector3) -> void:
	var feet := Vector3(point.x, ShipDims.keel_floor_y(point.z + 0.9) + 0.02, point.z + 0.9)
	player.position = feet
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0
	var eye := feet + Vector3(0.0, player.head.position.y, 0.0)
	player.head.rotation.x = atan2(point.y - 0.15 - eye.y, eye.z - point.z)


## Prints where the local player ended up (used to check ladders and walking).
func _report_after(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	var p := game.players.get_node_or_null(str(multiplayer.get_unique_id())) as Player
	if p != null:
		print("REPORT ladders=%d pos=(%.2f, %.2f, %.2f) on_floor=%s keel_floor_here=%.2f car_floor=%.2f hatch_z=[%.2f, %.2f]" % [
			p.ladder_count(), p.position.x, p.position.y, p.position.z, p.is_on_floor(), ShipDims.keel_floor_y(p.position.z),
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
	for action: String in INPUT_MOUSE:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var mb := InputEventMouseButton.new()
		mb.button_index = INPUT_MOUSE[action]
		InputMap.action_add_event(action, mb)


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var kv := arg.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1] if kv.size() > 1 else ""


func _arg_vec3(key: String) -> Vector3:
	var parts := str(_args.get(key, "")).split(",")
	if parts.size() != 3:
		return Vector3.ZERO
	return Vector3(parts[0].to_float(), parts[1].to_float(), parts[2].to_float())


func _arg_float(key: String, fallback: float) -> float:
	if not _args.has(key) or str(_args[key]) == "":
		return fallback
	return str(_args[key]).to_float()


func _build_menu() -> void:
	_menu = CampaignMenu.new()
	_menu.name = "CampaignMenu"
	add_child(_menu)
	_menu.fly_requested.connect(fly_mission)
	_menu.join_requested.connect(func(address: String) -> void: start("client", address))
	_menu.quit_requested.connect(func() -> void: get_tree().quit())
	if not (_args.has("solo") or _args.has("host") or _args.has("join")):
		_show_menu()
		if _args.has("level"):
			_menu.select(_mission_index)


## The grey-box layout as JSON, for blender/scripts/build_keel.py and friends.
func _dump_layout(path: String) -> void:
	if path == "" or path == "true":
		path = ProjectSettings.globalize_path("res://").path_join("../blender/data/ship_layout.json").simplify_path()
	# Built first, so a ship that failed to build can't leave the file empty.
	if game == null or game.ship == null or game.ship.layout.is_empty():
		push_error("dump-layout: no ship layout")
		get_tree().quit(1)
		return
	var text := JSON.stringify(game.ship.layout, "	")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("LAYOUT_DUMPED %s" % path)
	get_tree().quit()
