class_name CampaignProgress
extends RefCounted

## Which story missions have been won and which may be flown (DESIGN.md §9.1). Missions are played
## in order: the first is open from the start, and winning one opens the next. A loss costs
## nothing: the mission stays open. Won missions can be flown again. Saved as a Dictionary
## (to_dict / from_dict) by the GameState autoload.

enum State { LOCKED, OPEN, WON }

const SAVE_VERSION := 1

## The mission ids in campaign order (LevelList's scene names).
var missions: PackedStringArray = PackedStringArray()
## id -> true, for every mission won at least once.
var _won: Dictionary = {}
## id -> how many sorties have ended (won or lost) in it.
var _attempts: Dictionary = {}


func _init(p_missions: PackedStringArray = PackedStringArray()) -> void:
	missions = p_missions


func is_won(id: String) -> bool:
	return _won.has(id)


## May mission `id` be flown? The first always may; any other once the one before it is won.
func is_open(id: String) -> bool:
	var i := missions.find(id)
	if i < 0:
		return false
	return i == 0 or is_won(id) or is_won(missions[i - 1])


func state(id: String) -> State:
	if is_won(id):
		return State.WON
	return State.OPEN if is_open(id) else State.LOCKED


func attempts(id: String) -> int:
	return int(_attempts.get(id, 0))


## A sortie in mission `id` ended. Returns the id of a mission this win opened, or "".
## A mission that isn't open (or isn't in the campaign) doesn't count.
func record(id: String, won: bool) -> String:
	if not is_open(id):
		return ""
	_attempts[id] = attempts(id) + 1
	if not won or is_won(id):
		return ""
	_won[id] = true
	var i := missions.find(id)
	if i + 1 < missions.size() and not is_won(missions[i + 1]):
		return missions[i + 1]
	return ""


## The mission to offer first: the earliest open one not yet won, or the last if all are won.
func current() -> String:
	for id: String in missions:
		if is_open(id) and not is_won(id):
			return id
	return missions[missions.size() - 1] if not missions.is_empty() else ""


func won_count() -> int:
	var n := 0
	for id: String in missions:
		if is_won(id):
			n += 1
	return n


func is_complete() -> bool:
	return not missions.is_empty() and won_count() == missions.size()


## Start the campaign over.
func reset() -> void:
	_won.clear()
	_attempts.clear()


func to_dict() -> Dictionary:
	var won: Array = []
	for id: String in missions:
		if is_won(id):
			won.append(id)
	var tries := {}
	for id: String in _attempts:
		tries[id] = attempts(id)
	return {"version": SAVE_VERSION, "won": won, "attempts": tries}


## Progress through `p_missions` from a saved Dictionary. Ids no longer in the campaign and
## malformed entries are dropped, so an old or damaged save still loads.
static func from_dict(p_missions: PackedStringArray, d: Dictionary) -> CampaignProgress:
	var p := CampaignProgress.new(p_missions)
	var won: Variant = d.get("won", [])
	if won is Array:
		for id: Variant in won as Array:
			if id is String and p_missions.has(id as String):
				p._won[id as String] = true
	var tries: Variant = d.get("attempts", {})
	if tries is Dictionary:
		for id: Variant in (tries as Dictionary):
			var n: Variant = (tries as Dictionary)[id]
			if id is String and p_missions.has(id as String) and (n is int or n is float):
				p._attempts[id as String] = maxi(int(n), 0)
	return p
