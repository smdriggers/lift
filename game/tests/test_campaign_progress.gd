extends TestCase

const MISSIONS: PackedStringArray = ["one", "two", "three"]


func test_only_the_first_mission_is_open_at_the_start() -> void:
	var p := CampaignProgress.new(MISSIONS)
	check(p.state("one") == CampaignProgress.State.OPEN, "first open")
	check(p.state("two") == CampaignProgress.State.LOCKED, "second locked")
	check(p.state("three") == CampaignProgress.State.LOCKED, "third locked")
	check(p.current() == "one", "offers the first")


func test_winning_opens_the_next() -> void:
	var p := CampaignProgress.new(MISSIONS)
	check(p.record("one", true) == "two", "the win opens two")
	check(p.state("one") == CampaignProgress.State.WON, "one won")
	check(p.state("two") == CampaignProgress.State.OPEN, "two open")
	check(p.state("three") == CampaignProgress.State.LOCKED, "three still locked")
	check(p.current() == "two", "offers two next")


func test_a_loss_costs_nothing() -> void:
	var p := CampaignProgress.new(MISSIONS)
	check(p.record("one", false) == "", "a loss opens nothing")
	check(p.state("one") == CampaignProgress.State.OPEN, "still open to try again")
	check(p.state("two") == CampaignProgress.State.LOCKED, "two still locked")
	check(p.attempts("one") == 1, "the attempt is counted")


func test_locked_missions_dont_count() -> void:
	var p := CampaignProgress.new(MISSIONS)
	check(p.record("three", true) == "", "a locked mission can't be won")
	check(not p.is_won("three"), "three not won")
	check(p.attempts("three") == 0, "no attempt counted")
	check(p.record("nowhere", true) == "", "an unknown mission is ignored")


func test_replaying_a_won_mission() -> void:
	var p := CampaignProgress.new(MISSIONS)
	p.record("one", true)
	p.record("two", true)
	check(p.record("one", true) == "", "replaying one opens nothing new")
	check(p.record("one", false) == "", "losing a replay")
	check(p.is_won("one"), "a lost replay keeps the win")
	check(p.attempts("one") == 3, "three sorties in one")
	check(p.state("three") == CampaignProgress.State.OPEN, "three open")


func test_whole_campaign_and_reset() -> void:
	var p := CampaignProgress.new(MISSIONS)
	for id: String in MISSIONS:
		p.record(id, true)
	check(p.is_complete(), "all won")
	check(p.current() == "three", "offers the last when all are won")
	p.reset()
	check(p.won_count() == 0 and p.attempts("one") == 0, "reset clears wins and attempts")
	check(p.state("two") == CampaignProgress.State.LOCKED, "two locked again")


func test_save_round_trip() -> void:
	var p := CampaignProgress.new(MISSIONS)
	p.record("one", false)
	p.record("one", true)
	var d := JSON.parse_string(JSON.stringify(p.to_dict())) as Dictionary
	var q := CampaignProgress.from_dict(MISSIONS, d)
	check(q.is_won("one") and not q.is_won("two"), "wins survive the round trip")
	check(q.attempts("one") == 2, "attempts survive (JSON numbers are floats)")
	check(q.state("two") == CampaignProgress.State.OPEN, "two open after loading")


func test_damaged_or_old_saves_still_load() -> void:
	var q := CampaignProgress.from_dict(MISSIONS, {"won": ["one", "gone", 7], "attempts": {"one": "x", "two": -3}})
	check(q.is_won("one"), "a known win loads")
	check(not q.is_won("gone"), "a mission no longer in the campaign is dropped")
	check(q.attempts("one") == 0 and q.attempts("two") == 0, "bad attempt counts are dropped or clamped")
	var empty := CampaignProgress.from_dict(MISSIONS, {"won": "nonsense"})
	check(empty.won_count() == 0 and empty.state("one") == CampaignProgress.State.OPEN, "junk loads as a fresh campaign")
