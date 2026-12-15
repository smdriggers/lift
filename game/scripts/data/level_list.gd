class_name LevelList
extends RefCounted

## The campaign's missions, in the order they're played (DESIGN.md §9.1, IMPLEMENTATION.md §16):
## the inter-mission screen lists them and winning one opens the next (CampaignProgress, saved by
## GameState by scene name, so keep a mission's "file" once players have saves). `--level=NAME`
## can still load any scene in scenes/levels/. Solo and host pick one; joiners play the host's.

const DIR := "res://scenes/levels/"

const ENTRIES: Array[Dictionary] = [
	{
		"file": "halvard_raid",
		"title": "1. Halvard Raid",
		"blurb": "Day. One objective 40 km out of sight, found with the chart table; two airfields and a target of opportunity on the way.",
	},
	{
		"file": "kestrel_pass",
		"title": "2. Kestrel Pass",
		"blurb": "Morning. Two objectives close together, a stubborn headwind, and three big fighter patrols you can't avoid.",
	},
	{
		"file": "black_harbour",
		"title": "3. Black Harbour",
		"blurb": "Night. One objective past a scatter of well-stocked airfields that are hard to evade. Light, changeful winds.",
	},
	{
		"file": "long_grey",
		"title": "4. The Long Grey",
		"blurb": "Rain all the way. One distant target 72 km out, seven waves of fighters and two airfields between.",
	},
]


static func path(index: int) -> String:
	return DIR + str((ENTRIES[clampi(index, 0, ENTRIES.size() - 1)] as Dictionary)["file"]) + ".tscn"


## The index of the entry whose scene is `level` (a name or a res:// path), or -1.
static func index_of(level: String) -> int:
	for i: int in ENTRIES.size():
		if level == str((ENTRIES[i] as Dictionary)["file"]) or level == path(i):
			return i
	return -1


## Is `level_path` a level scene a host may ask a joiner to load?
static func is_level_path(level_path: String) -> bool:
	return level_path.begins_with(DIR) and level_path.ends_with(".tscn") and ResourceLoader.exists(level_path)
