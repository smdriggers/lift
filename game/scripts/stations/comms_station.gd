class_name CommsStation
extends Station

## The internal comms panel in the nav/comms room (DESIGN.md §4.4): whoever crews it assigns
## AI crew to posts. W/S picks a crew member, A/D picks a post, Space sends the order. The
## host carries it out: the bot walks there (CrewBot). Sending a bot to a post another bot
## holds swaps them; "the keel" stands a bot by amidships.

## Pseudo-posts: stand by on the keel amidships; damage control (patch, extinguish, repair).
const POST_KEEL := "@keel"
const POST_REPAIR := "@repair"

var _sel_bot: int = 0
var _sel_post: int = 0
## Local: the last order sent, for the panel.
var _last_order: String = ""


static func make() -> CommsStation:
	var s := CommsStation.new()
	s.name = "Comms"
	s.display_name = "the comms panel"
	return s


func _init() -> void:
	interact_offset = Vector3(0.0, 1.1, -0.35)
	interact_size = Vector3(0.6, 0.6, 0.5)
	stand_offset = Vector3(0.0, 0.0, 0.6)


func _build() -> void:
	var brass := GreyboxBuilder.make_material(Color(0.78, 0.6, 0.3), 1.0, 0.35)
	var black := GreyboxBuilder.make_material(Color(0.1, 0.1, 0.1), 0.3, 0.5)
	# Switchboard face on the radio set, and a handset on a hook.
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.3, 0.03)
	board.mesh = bm
	board.position = Vector3(0.0, 1.2, -0.27)
	board.material_override = black
	add_child(board)
	var handset := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.03
	hm.bottom_radius = 0.03
	hm.height = 0.22
	handset.mesh = hm
	handset.position = Vector3(0.22, 1.05, -0.22)
	handset.rotation = Vector3(0.0, 0.0, PI * 0.5)
	handset.material_override = brass
	add_child(handset)


## Every post a bot can be sent to, in panel order.
func posts() -> PackedStringArray:
	var out := PackedStringArray()
	var g := game()
	if g == null:
		return out
	var names: Array = g.ship.stations.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return _post_rank(a) < _post_rank(b) or (_post_rank(a) == _post_rank(b) and a < b))
	for n: String in names:
		if n != name:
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


# --- Occupant's peer ---------------------------------------------------------------------

func local_physics(_delta: float) -> void:
	var crew := _crew_list()
	var p := posts()
	if crew.is_empty() or p.is_empty():
		return
	if Input.is_action_just_pressed("move_forward"):
		_sel_bot -= 1
	elif Input.is_action_just_pressed("move_back"):
		_sel_bot += 1
	if Input.is_action_just_pressed("move_left"):
		_sel_post -= 1
	elif Input.is_action_just_pressed("move_right"):
		_sel_post += 1
	_sel_bot = posmod(_sel_bot, crew.size())
	_sel_post = posmod(_sel_post, p.size())
	if Input.is_action_just_pressed("jump"):
		send_order(crew[_sel_bot].bot_id, p[_sel_post])


## Sends an order to the host (the panel's Space key; autotests call it directly).
func send_order(bot_id: int, post: String) -> void:
	var b := game().crew.get_node_or_null("Bot_%d" % bot_id) as CrewBot
	_last_order = "%s -> %s" % [b.crew_name if b != null else "?", post_label(post)]
	submit({"bot": bot_id, "post": post})


func hud_text() -> String:
	return "Comms panel   [W/S crew   A/D post   Space send order]"


## The crew roster and the order being composed, drawn by the HUD beside the view.
func panel_text() -> String:
	var crew := _crew_list()
	var p := posts()
	var lines := PackedStringArray(["INTERNAL COMMS", ""])
	if crew.is_empty():
		lines.append("(no AI crew aboard)")
		return "\n".join(lines)
	_sel_bot = posmod(_sel_bot, crew.size())
	_sel_post = posmod(_sel_post, maxi(p.size(), 1))
	for i: int in crew.size():
		var b := crew[i]
		lines.append("%s %-10s %s" % [">" if i == _sel_bot else " ", b.crew_name, b.net_task])
	lines.append("")
	if not p.is_empty():
		lines.append("Order:  %s  ->  < %s >" % [crew[_sel_bot].crew_name, post_label(p[_sel_post])])
	if _last_order != "":
		lines.append("Sent:   %s" % _last_order)
	return "\n".join(lines)


# --- Host ------------------------------------------------------------------------------

func _apply(v: Variant) -> void:
	var d: Dictionary = v
	var g := game()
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
	if st == null:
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
