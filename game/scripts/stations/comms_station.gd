class_name CommsStation
extends Station

## The internal comms (DESIGN.md §4.4): the main panel in the nav/comms room, and the speaking
## tubes along the ship (`make_tube`), which work the same. Whoever crews one gives orders:
## - W/S picks a row: a crew member, or the bridge's standing orders for the helm and elevator.
## - On a crew row, A/D picks a post; on an order row, A/D sets the course (10 deg) or
##   altitude (50 m).
## - Space sends.
## The host carries orders out: bots walk to their posts (CrewBot), and an AI at the helm or
## elevator wheel steers for the standing order (WheelStation, HelmsmanSim). Sending a bot to
## a post another bot holds swaps them.

## Pseudo-posts: stand by on the keel amidships; damage control (patch, extinguish, repair).
const POST_KEEL := "@keel"
const POST_REPAIR := "@repair"
const COURSE_STEP := 10.0
const ALTITUDE_STEP := 50.0

## True for a speaking tube (a horn on a pipe) rather than the main panel.
var is_tube: bool = false

var _sel_row: int = 0
## Post picked for each crew row, by bot id (local).
var _sel_posts: Dictionary = {}
## The course and altitude being set on the order rows (local); -1 = not touched yet.
var _course: float = -1.0
var _altitude: float = -1.0
## Local: the last order sent, for the panel.
var _last_order: String = ""


static func make() -> CommsStation:
	var s := CommsStation.new()
	s.name = "Comms"
	s.display_name = "the comms panel"
	return s


## A speaking tube: a brass horn on a pipe, mounted over a walkway. The station sits at the
## horn; its user stands at `stand_offset` (the walkway) facing it.
static func make_tube(p_name: String, p_display: String) -> CommsStation:
	var s := CommsStation.new()
	s.name = p_name
	s.display_name = p_display
	s.is_tube = true
	s.interact_offset = Vector3(0.0, 1.55, 0.0)
	s.interact_size = Vector3(0.35, 0.4, 0.35)
	s.stand_offset = Vector3(0.0, 0.0, 0.7)
	return s


func _init() -> void:
	interact_offset = Vector3(0.0, 1.1, -0.35)
	interact_size = Vector3(0.6, 0.6, 0.5)
	stand_offset = Vector3(0.0, 0.0, 0.6)


func _build() -> void:
	# Modelled speaking tube or telephone board (build_station_props.py), else the grey-box.
	if StationArt.add(self, "Tube_body" if is_tube else "Comms_body") != null:
		return
	var brass := GreyboxBuilder.make_material(Color(0.78, 0.6, 0.3), 1.0, 0.35)
	var black := GreyboxBuilder.make_material(Color(0.1, 0.1, 0.1), 0.3, 0.5)
	if is_tube:
		# Pipe down from overhead, bending into a horn mouth that faces the user.
		var pipe := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.025
		pm.bottom_radius = 0.025
		pm.height = 0.45
		pipe.mesh = pm
		pipe.position = Vector3(0.0, 1.85, 0.0)
		pipe.material_override = brass
		add_child(pipe)
		var horn := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.03
		hm.bottom_radius = 0.09
		hm.height = 0.18
		horn.mesh = hm
		horn.position = Vector3(0.0, 1.55, 0.07)
		horn.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		horn.material_override = brass
		add_child(horn)
		return
	# Switchboard face on the radio set, and a handset on a hook.
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.3, 0.03)
	board.mesh = bm
	board.position = Vector3(0.0, 1.2, -0.27)
	board.material_override = black
	add_child(board)
	var handset := MeshInstance3D.new()
	var hsm := CylinderMesh.new()
	hsm.top_radius = 0.03
	hsm.bottom_radius = 0.03
	hsm.height = 0.22
	handset.mesh = hsm
	handset.position = Vector3(0.22, 1.05, -0.22)
	handset.rotation = Vector3(0.0, 0.0, PI * 0.5)
	handset.material_override = brass
	add_child(handset)


## Every post a bot can be sent to, in panel order (comms points aren't posts).
func posts() -> PackedStringArray:
	var out := PackedStringArray()
	var g := game()
	if g == null:
		return out
	var names: Array = []
	for n: String in g.ship.stations:
		# No AI bomb aimer yet: the release panel isn't a post.
		if not (g.ship.stations[n] is CommsStation or g.ship.stations[n] is BombReleaseStation):
			names.append(n)
	names.sort_custom(func(a: String, b: String) -> bool: return _post_rank(a) < _post_rank(b) or (_post_rank(a) == _post_rank(b) and a < b))
	for n: String in names:
		out.append(n)
	out.append(POST_REPAIR)
	out.append(POST_KEEL)
	return out


static func _post_rank(n: String) -> int:
	if n.begins_with("Engine_"):
		return 0
	if n.ends_with("Turret") or n.begins_with("GondolaGun"):
		return 1
	return 2


func post_label(post: String) -> String:
	if post == POST_KEEL:
		return "stand by on the keel"
	if post == POST_REPAIR:
		return "damage control"
	var st := game().ship.stations.get(post) as Station
	return st.display_name if st != null else post


func _crew_list() -> Array[CrewBot]:
	var list := game().bots()
	list.sort_custom(func(a: CrewBot, b: CrewBot) -> bool: return a.bot_id < b.bot_id)
	return list


func _wheel(helm: bool) -> WheelStation:
	return game().ship.stations.get("Helm" if helm else "Elevator") as WheelStation


# --- Occupant's peer ---------------------------------------------------------------------

func local_entered() -> void:
	_course = -1.0
	_altitude = -1.0


func local_physics(_delta: float) -> void:
	var crew := _crew_list()
	var p := posts()
	var rows := crew.size() + 2
	if Input.is_action_just_pressed("move_forward"):
		_sel_row -= 1
	elif Input.is_action_just_pressed("move_back"):
		_sel_row += 1
	_sel_row = posmod(_sel_row, rows)
	var step := 0
	if Input.is_action_just_pressed("move_left"):
		step = -1
	elif Input.is_action_just_pressed("move_right"):
		step = 1
	_fill_order_rows()
	if _sel_row < crew.size():
		var b := crew[_sel_row]
		if step != 0 and not p.is_empty():
			_sel_posts[b.bot_id] = posmod(int(_sel_posts.get(b.bot_id, 0)) + step, p.size())
		if Input.is_action_just_pressed("jump") and not p.is_empty():
			send_order(b.bot_id, p[posmod(int(_sel_posts.get(b.bot_id, 0)), p.size())])
	elif _sel_row == crew.size():
		_course = fposmod(_course + step * COURSE_STEP, 360.0)
		if Input.is_action_just_pressed("jump"):
			send_course(_course)
	else:
		_altitude = maxf(_altitude + step * ALTITUDE_STEP, 0.0)
		if Input.is_action_just_pressed("jump"):
			send_altitude(_altitude)


## Order rows start from the standing order, or what the ship is doing now.
func _fill_order_rows() -> void:
	var sc := game().ship_controller
	if _course < 0.0:
		var hw := _wheel(true)
		_course = hw.order if hw != null and hw.order >= 0.0 else snappedf(sc.heading_deg(), COURSE_STEP)
	if _altitude < 0.0:
		var ew := _wheel(false)
		_altitude = ew.order if ew != null and ew.order >= 0.0 else snappedf(sc.altitude(), ALTITUDE_STEP)


## Sends an order to the host (Space on a crew row; autotests call it directly).
func send_order(bot_id: int, post: String) -> void:
	var b := game().crew.get_node_or_null("Bot_%d" % bot_id) as CrewBot
	_last_order = "%s -> %s" % [b.crew_name if b != null else "?", post_label(post)]
	submit({"bot": bot_id, "post": post})


func send_course(deg: float) -> void:
	_course = fposmod(deg, 360.0)
	_last_order = "helm: steer %03d" % int(round(deg))
	submit({"course": deg})


func send_altitude(m: float) -> void:
	_altitude = maxf(m, 0.0)
	_last_order = "elevator: hold %d m" % int(round(m))
	submit({"altitude": m})


func hud_text() -> String:
	return "%s   [W/S row   A/D change   Space send]" % display_name.capitalize()


## The crew roster, the bridge's orders, and what's being composed, drawn by the HUD.
func panel_text() -> String:
	var crew := _crew_list()
	var p := posts()
	var lines := PackedStringArray(["SPEAKING TUBE" if is_tube else "INTERNAL COMMS", ""])
	var rows := crew.size() + 2
	_sel_row = posmod(_sel_row, rows)
	if crew.is_empty():
		lines.append("(no AI crew aboard)")
	for i: int in crew.size():
		var b := crew[i]
		var line := "%s %-10s %s" % [">" if i == _sel_row else " ", b.crew_name, b.net_task]
		if i == _sel_row and not p.is_empty():
			line += "\n      send to  < %s >" % post_label(p[posmod(int(_sel_posts.get(b.bot_id, 0)), p.size())])
		lines.append(line)
	lines.append("")
	_fill_order_rows()
	var helm := _wheel(true)
	var elev := _wheel(false)
	lines.append("%s Helm      %-12s order < steer %03d >" % [">" if _sel_row == crew.size() else " ",
		helm.order_text() if helm != null else "-", int(round(_course))])
	lines.append("%s Elevator  %-12s order < hold %d m >" % [">" if _sel_row == crew.size() + 1 else " ",
		elev.order_text() if elev != null else "-", int(round(_altitude))])
	lines.append("  (AI at a wheel steers for its order; send someone there to man it)")
	if _last_order != "":
		lines.append("")
		lines.append("Sent:   %s" % _last_order)
	return "\n".join(lines)


# --- Host ------------------------------------------------------------------------------

func _apply(v: Variant) -> void:
	var d: Dictionary = v
	var g := game()
	if d.has("course"):
		var hw := _wheel(true)
		if hw != null:
			hw.set_order(float(d["course"]))
		return
	if d.has("altitude"):
		var ew := _wheel(false)
		if ew != null:
			ew.set_order(float(d["altitude"]))
		return
	var b := g.crew.get_node_or_null("Bot_%d" % int(d.get("bot", 0))) as CrewBot
	var post := String(d.get("post", ""))
	if b == null:
		return
	if post == POST_KEEL:
		b.order_keel()
		return
	if post == POST_REPAIR:
		b.start_damage_control()
		return
	var st := g.ship.stations.get(post) as Station
	if st == null or st is CommsStation:
		return
	# Another bot at that post (or on its way) swaps with this one.
	var old_post := b.target_station
	for other: CrewBot in g.bots():
		if other != b and other.target_station == st:
			if old_post != null:
				other.send_to_station(String(old_post.name))
			else:
				other.stand_by_on_keel()
	b.send_to_station(post)
