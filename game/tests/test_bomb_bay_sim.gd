extends TestCase


func _open(b: BombBaySim) -> void:
	b.set_doors(true)
	for i: int in int(b.data.door_time * 60.0) + 2:
		b.step(1.0 / 60.0)


func test_full_load() -> void:
	var b := BombBaySim.new()
	check(b.count_loaded() == 24, "four racks of six: 24 bombs")
	check_near(b.data.load_mass(), 24.0 * b.data.bomb_mass, 1e-3, "load mass")
	check(b.order.size() == 24, "every slot is in the release order")


func test_slot_numbering() -> void:
	var s := BombBaySim.slot(3, 2, 1)
	check(s == 23, "last slot")
	check(BombBaySim.rack_of(s) == 3 and BombBaySim.row_of(s) == 2 and BombBaySim.col_of(s) == 1, "slot decodes")
	check(BombBaySim.side_of(BombBaySim.slot(1, 0, 0)) < 0.0 and BombBaySim.side_of(BombBaySim.slot(2, 0, 0)) > 0.0, "racks 0-1 port, 2-3 starboard")


func test_no_release_with_doors_shut() -> void:
	var b := BombBaySim.new()
	b.release(1)
	var out := b.step(0.1)
	check(out.is_empty() and b.count_loaded() == 24, "shut doors hold the bombs")
	b.set_doors(true)
	b.step(b.data.door_time * 0.5)
	b.release(1)
	check(b.step(0.016).is_empty(), "half-open doors hold them too")


func test_doors_take_door_time() -> void:
	var b := BombBaySim.new()
	b.set_doors(true)
	b.step(b.data.door_time * 0.5)
	check_near(b.door, 0.5, 1e-3, "half open after half the time")
	b.step(b.data.door_time)
	check(b.doors_open(), "fully open")
	b.set_doors(false)
	b.step(b.data.door_time)
	check_near(b.door, 0.0, 1e-4, "shut again")


func test_single_release_bottom_row_first() -> void:
	var b := BombBaySim.new()
	_open(b)
	b.release(1)
	var out := b.step(0.016)
	check(out.size() == 1 and b.count_loaded() == 23, "one bomb gone")
	check(BombBaySim.row_of(out[0]) == 0, "from the bottom row")
	check(b.step(1.0).is_empty(), "and no more")


func test_stick_spacing_and_sides() -> void:
	var b := BombBaySim.new()
	_open(b)
	b.release(b.data.stick_size)
	var dropped := PackedInt32Array()
	var times: Array[float] = []
	var t := 0.0
	for i: int in 300:
		for s: int in b.step(1.0 / 60.0):
			dropped.append(s)
			times.append(t)
		t += 1.0 / 60.0
	check(dropped.size() == b.data.stick_size, "a stick of %d" % b.data.stick_size)
	check(absf(times[1] - times[0] - b.data.stick_interval) < 0.02, "spaced by the stick interval")
	check(BombBaySim.side_of(dropped[0]) != BombBaySim.side_of(dropped[1]), "alternating port and starboard")
	for s: int in dropped:
		check(BombBaySim.row_of(s) == 0, "a six-bomb stick empties the bottom rows first")


func test_cannot_drop_more_than_loaded() -> void:
	var b := BombBaySim.new()
	_open(b)
	b.release(100)
	for i: int in 2000:
		b.step(1.0 / 60.0)
	check(b.count_loaded() == 0 and b.queued == 0, "racks empty, nothing left queued")
	check(b.next_slot() == -1, "no next slot")


func test_closing_doors_cancels_stick() -> void:
	var b := BombBaySim.new()
	_open(b)
	b.release(6)
	b.step(0.016)
	b.set_doors(false)
	for i: int in 300:
		b.step(1.0 / 60.0)
	check(b.count_loaded() == 23 and b.queued == 0, "only the first bomb fell")
