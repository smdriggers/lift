class_name CampaignMenu
extends Control

## The inter-mission screen's menu (DESIGN.md §9.2, IMPLEMENTATION.md §16), over the mooring
## backdrop: the campaign's missions with each one's state (GameState, CampaignProgress), the
## chosen one's briefing, Fly solo / Host co-op, joining a host, Reset campaign and Quit, and the
## debrief of the last sortie. Main starts the sortie it asks for.

## Fly mission `index` (LevelList) as "solo" or "host".
signal fly_requested(mode: String, index: int)
signal join_requested(address: String)
signal quit_requested

const PANEL_BG := Color(0.045, 0.05, 0.065, 0.8)
const ACCENT := Color(0.86, 0.66, 0.34)
const WON_COLOUR := Color(0.62, 0.82, 0.56)
const OPEN_COLOUR := Color(0.95, 0.85, 0.6)
const LOCKED_COLOUR := Color(0.5, 0.5, 0.52)

var selected: int = 0
var _rows: Array[Button] = []
var _states: Array[Label] = []
var _brief_title: Label
var _brief_text: Label
var _brief_state: Label
var _fly: Button
var _host: Button
var _address: LineEdit
var _status: Label
var _summary: Label
var _debrief: PanelContainer
var _debrief_title: Label
var _debrief_text: Label
var _confirm_reset: ConfirmationDialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	GameState.changed.connect(refresh)
	select(LevelList.index_of(GameState.progress.current()))
	refresh()


## The address typed for joining.
func join_address() -> String:
	return _address.text.strip_edges()


func set_status(text: String) -> void:
	_status.text = text


func select(index: int) -> void:
	selected = clampi(index, 0, LevelList.ENTRIES.size() - 1)
	if selected < _rows.size():
		_rows[selected].button_pressed = true
	_show_briefing()


## Redraw every mission's state, the briefing and the debrief from GameState.
func refresh() -> void:
	var prog := GameState.progress
	for i: int in _rows.size():
		var id := _id(i)
		var tag := _states[i]
		match prog.state(id):
			CampaignProgress.State.WON:
				tag.text = "WON"
				tag.modulate = WON_COLOUR
				_rows[i].modulate = Color.WHITE
			CampaignProgress.State.OPEN:
				tag.text = "NEXT" if id == prog.current() else "OPEN"
				tag.modulate = OPEN_COLOUR
				_rows[i].modulate = Color.WHITE
			_:
				tag.text = "LOCKED"
				tag.modulate = LOCKED_COLOUR
				_rows[i].modulate = Color(1.0, 1.0, 1.0, 0.6)
	_summary.text = "Campaign complete: every mission won." if prog.is_complete() \
		else "%d of %d missions won" % [prog.won_count(), prog.missions.size()]
	_show_briefing()
	_show_debrief()


func _id(i: int) -> String:
	return str((LevelList.ENTRIES[i] as Dictionary)["file"])


func _title(i: int) -> String:
	return str((LevelList.ENTRIES[i] as Dictionary)["title"])


func _show_briefing() -> void:
	if _brief_title == null:
		return
	var prog := GameState.progress
	var id := _id(selected)
	_brief_title.text = _title(selected)
	var open := prog.is_open(id)
	_brief_text.text = str((LevelList.ENTRIES[selected] as Dictionary)["blurb"]) if open \
		else "Orders for this sortie will come once the mission before it is won."
	var tries := prog.attempts(id)
	match prog.state(id):
		CampaignProgress.State.WON:
			_brief_state.text = "Won. Fly it again if you like (%d sortie%s flown)." % [tries, "" if tries == 1 else "s"]
		CampaignProgress.State.OPEN:
			_brief_state.text = "Open." if tries == 0 else "Open: %d sortie%s flown, not yet won." % [tries, "" if tries == 1 else "s"]
		_:
			_brief_state.text = "Locked: win %s first." % _title(selected - 1)
	_fly.disabled = not open
	_host.disabled = not open


func _show_debrief() -> void:
	var d := GameState.last_debrief
	_debrief.visible = not d.is_empty()
	if d.is_empty():
		return
	var outcome := int(d.get("outcome", Game.Outcome.FLYING))
	_debrief_title.text = {Game.Outcome.WON: "MISSION COMPLETE", Game.Outcome.LOST: "MISSION FAILED"}.get(outcome, "SORTIE ABANDONED")
	_debrief_title.modulate = WON_COLOUR if outcome == Game.Outcome.WON else (Color(0.95, 0.5, 0.42) if outcome == Game.Outcome.LOST else OPEN_COLOUR)
	var i := LevelList.index_of(str(d.get("level", "")))
	var lines := PackedStringArray()
	lines.append(_title(i) if i >= 0 else str(d.get("level", "")))
	var secs := int(float(d.get("seconds", 0.0)))
	lines.append("Time aloft: %d:%02d" % [secs / 60, secs % 60])
	lines.append("Fighters downed: %d" % int(d.get("kills", 0)))
	lines.append("Hits taken: %d" % int(d.get("ship_hits", 0)))
	var lost: Variant = d.get("crew_lost", PackedStringArray())
	var lost_names := PackedStringArray(lost as Array) if lost is Array else lost as PackedStringArray
	lines.append("Crew lost: %d%s" % [lost_names.size(), (" (%s)" % ", ".join(lost_names)) if not lost_names.is_empty() else ""])
	lines.append("Objectives struck: %d of %d" % [int(d.get("required_struck", 0)), int(d.get("required_total", 0))])
	var opened := str(d.get("opened", ""))
	if opened != "":
		var j := LevelList.index_of(opened)
		lines.append("")
		lines.append("New orders: %s is open." % (_title(j) if j >= 0 else opened))
	if outcome == Game.Outcome.LOST:
		lines.append("")
		lines.append("The mission stays open: try it again.")
	_debrief_text.text = "\n".join(lines)


# --- Layout ----------------------------------------------------------------------

func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = Color(ACCENT, 0.55)
	sb.border_width_left = 3
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(22.0)
	panel.add_theme_stylebox_override("panel", sb)
	return panel


func _label(text: String, size: int = 16, colour: Color = Color(0.92, 0.9, 0.85)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	return l


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	margin.offset_right = 520.0
	for side: String in ["left", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var panel := _panel()
	margin.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	box.add_child(_label("LIFT", 54, ACCENT))
	box.add_child(_label("At the mooring, between sorties", 15, Color(0.75, 0.74, 0.7)))
	box.add_child(HSeparator.new())

	box.add_child(_label("MISSIONS", 13, ACCENT))
	var group := ButtonGroup.new()
	for i: int in LevelList.ENTRIES.size():
		var row := Button.new()
		row.toggle_mode = true
		row.button_group = group
		row.custom_minimum_size = Vector2(0.0, 38.0)
		row.focus_mode = Control.FOCUS_ALL
		var idx := i
		row.pressed.connect(func() -> void: select(idx))
		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 12.0
		hb.offset_right = -12.0
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(hb)
		var name_l := _label(_title(i), 17)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.size_flags_vertical = Control.SIZE_FILL
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(name_l)
		var tag := _label("", 13)
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.size_flags_vertical = Control.SIZE_FILL
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(tag)
		box.add_child(row)
		_rows.append(row)
		_states.append(tag)
	_summary = _label("", 13, Color(0.7, 0.69, 0.65))
	box.add_child(_summary)
	box.add_child(HSeparator.new())

	box.add_child(_label("BRIEFING", 13, ACCENT))
	_brief_title = _label("", 22)
	box.add_child(_brief_title)
	_brief_text = _label("", 15, Color(0.85, 0.84, 0.8))
	_brief_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_brief_text.custom_minimum_size = Vector2(0.0, 66.0)
	box.add_child(_brief_text)
	_brief_state = _label("", 14, Color(0.72, 0.71, 0.67))
	_brief_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_brief_state)

	var fly_row := HBoxContainer.new()
	fly_row.add_theme_constant_override("separation", 8)
	box.add_child(fly_row)
	_fly = Button.new()
	_fly.text = "Fly solo"
	_fly.custom_minimum_size = Vector2(0.0, 40.0)
	_fly.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fly.pressed.connect(func() -> void: fly_requested.emit("solo", selected))
	fly_row.add_child(_fly)
	_host = Button.new()
	_host.text = "Host co-op (port %d)" % Net.DEFAULT_PORT
	_host.custom_minimum_size = Vector2(0.0, 40.0)
	_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host.pressed.connect(func() -> void: fly_requested.emit("host", selected))
	fly_row.add_child(_host)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	box.add_child(HSeparator.new())
	box.add_child(_label("JOIN A HOST (you fly the host's mission)", 13, ACCENT))
	var join_row := HBoxContainer.new()
	box.add_child(join_row)
	_address = LineEdit.new()
	_address.text = "127.0.0.1"
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(_address)
	var join := Button.new()
	join.text = "Join"
	join.pressed.connect(func() -> void: join_requested.emit(join_address()))
	join_row.add_child(join)

	var bottom := HBoxContainer.new()
	box.add_child(bottom)
	var reset := Button.new()
	reset.text = "Reset campaign"
	reset.pressed.connect(func() -> void: _confirm_reset.popup_centered())
	bottom.add_child(reset)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(gap)
	var quit := Button.new()
	quit.text = "Quit"
	quit.pressed.connect(func() -> void: quit_requested.emit())
	bottom.add_child(quit)
	_status = _label("", 14, Color(0.95, 0.6, 0.5))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)

	_confirm_reset = ConfirmationDialog.new()
	_confirm_reset.title = "Reset campaign"
	_confirm_reset.dialog_text = "Start the campaign over? Every mission but the first will be locked again."
	_confirm_reset.ok_button_text = "Reset"
	_confirm_reset.confirmed.connect(func() -> void:
		GameState.reset_campaign()
		select(0))
	add_child(_confirm_reset)

	# The debrief of the last sortie, bottom right.
	var dmargin := MarginContainer.new()
	dmargin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dmargin.add_theme_constant_override("margin_right", 36)
	dmargin.add_theme_constant_override("margin_bottom", 36)
	dmargin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dmargin)
	var corner := VBoxContainer.new()
	corner.alignment = BoxContainer.ALIGNMENT_END
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dmargin.add_child(corner)
	var corner_row := HBoxContainer.new()
	corner_row.alignment = BoxContainer.ALIGNMENT_END
	corner_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_child(corner_row)
	_debrief = _panel()
	_debrief.custom_minimum_size = Vector2(360.0, 0.0)
	corner_row.add_child(_debrief)
	var dbox := VBoxContainer.new()
	dbox.add_theme_constant_override("separation", 6)
	_debrief.add_child(dbox)
	dbox.add_child(_label("DEBRIEF", 13, ACCENT))
	_debrief_title = _label("", 26)
	dbox.add_child(_debrief_title)
	_debrief_text = _label("", 15, Color(0.86, 0.85, 0.8))
	_debrief_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dbox.add_child(_debrief_text)
	var dismiss := Button.new()
	dismiss.text = "Dismiss"
	dismiss.size_flags_horizontal = Control.SIZE_SHRINK_END
	dismiss.pressed.connect(func() -> void:
		GameState.last_debrief = {}
		_show_debrief())
	dbox.add_child(dismiss)
