extends Node

## The campaign on this machine (DESIGN.md §9.1, IMPLEMENTATION.md §16): which missions are won
## and open (CampaignProgress), saved to `save_path` as JSON, and the debrief of the last sortie
## for the inter-mission screen. Only sorties started from the campaign screen by a solo player or
## a host count: in co-op the host's save decides what can be flown. --campaign-save=PATH uses
## another file (tests).

signal changed

const DEFAULT_SAVE := "user://campaign.json"

var save_path: String = DEFAULT_SAVE
var progress: CampaignProgress
## The last sortie's result for the debrief panel (Game.debrief()), {} if there's none to show.
## Not saved: it's only for the screen you come back to.
var last_debrief: Dictionary = {}


func _ready() -> void:
	load_save(save_path)


## The campaign's missions in order: LevelList's scene names.
static func mission_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for entry: Dictionary in LevelList.ENTRIES:
		ids.append(str(entry["file"]))
	return ids


func load_save(path: String) -> void:
	save_path = path
	var data := {}
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				data = parsed as Dictionary
			else:
				push_warning("campaign save %s is unreadable: starting a fresh campaign" % path)
	progress = CampaignProgress.from_dict(mission_ids(), data)
	changed.emit()


func save() -> void:
	DirAccess.make_dir_recursive_absolute(save_path.get_base_dir())
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_error("could not write the campaign save %s: %s" % [save_path, error_string(FileAccess.get_open_error())])
		return
	f.store_string(JSON.stringify(progress.to_dict(), "\t"))
	f.close()


## A campaign sortie in `mission` ended. Returns the mission the win opened, or "".
func record_sortie(mission: String, won: bool) -> String:
	var opened := progress.record(mission, won)
	save()
	changed.emit()
	print("[campaign] %s %s%s" % [mission, "won" if won else "lost", (": %s is open" % opened) if opened != "" else ""])
	return opened


func reset_campaign() -> void:
	progress.reset()
	last_debrief = {}
	save()
	changed.emit()
