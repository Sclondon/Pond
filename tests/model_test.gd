extends SceneTree
## The pond's model alone: the same inputs give the same pond; nothing goes negative or invalid at any corner of the
## sliders; every species can be taken to nothing and brought back; too much runoff in the heat kills the fish;
## herons come to plenty and leave when it is gone. Prints PASSED or FAILED.
## "$G" --headless --path . -s res://tests/model_test.gd </dev/null

var fails := 0


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _sane(m: PondModel) -> bool:
	for s in PondModel.SPECIES:
		if not is_finite(m.amount[s]) or m.amount[s] < 0.0 or m.amount[s] > PondModel.MOST[s] + 0.001:
			return false
	return is_finite(m.nutrients) and is_finite(m.oxygen) and is_finite(m.detritus) and m.nutrients >= 0.0 and m.oxygen >= 0.0 and m.detritus >= 0.0


func _run(m: PondModel, days: int) -> void:
	for d in days * 4:
		m.step(0.25)


func _initialize() -> void:
	# the same pond twice
	var a := PondModel.new()
	var b := PondModel.new()
	_run(a, 150)
	_run(b, 150)
	_check(a.snapshot() == b.snapshot(), "deterministic: two runs of 150 days match")

	# every corner of the sliders, and the middle
	var bad := []
	for corner in 16:
		var m := PondModel.new()
		m.sun = float(corner & 1)
		m.rain = float((corner >> 1) & 1)
		m.warmth = float((corner >> 2) & 1)
		m.runoff = float((corner >> 3) & 1)
		for d in 400:
			m.step(1.0)
			if not _sane(m):
				bad.append(corner)
				break
	_check(bad.is_empty(), "slider extremes: 16 corners x 400 days stay finite and in range %s" % [bad])

	# each species taken to nothing stays gone (but algae, which rain washes in), and + brings it back
	for s in PondModel.SPECIES:
		var m := PondModel.new()
		m.rain = 0.0
		while m.amount[s] > 0.0:
			m.remove(s)
		_run(m, 20)
		var gone := m.amount[s] == 0.0
		m.add(s)
		var back := m.amount[s] > 0.0
		_check(gone and back, "%s: gone stays gone, + brings it back" % PondModel.KEYS[s])

	# runoff in the heat: bloom, oxygen crash, no fish
	var hot := PondModel.new()
	hot.runoff = 1.0
	hot.rain = 0.7
	hot.warmth = 0.9
	_run(hot, 60)
	_check(hot.amount[PondModel.ALGAE] > 60.0 and hot.amount[PondModel.FISH] == 0.0, "hot runoff: bloom %.0f, fish %.1f, dawn O2 %.1f" % [hot.amount[PondModel.ALGAE], hot.amount[PondModel.FISH], hot.dawn_oxygen()])

	# herons: come to plenty, leave when the fish and frogs are gone
	var rich := PondModel.new()
	rich.amount[PondModel.FISH] = 60.0
	rich.amount[PondModel.FROGS] = 40.0
	rich.amount[PondModel.PLANTS] = 5.0
	var came := -1
	for d in 120:
		rich.step(1.0)
		rich.amount[PondModel.FISH] = 60.0
		if rich.amount[PondModel.HERONS] >= 1.0:
			came = d
			break
	_check(came >= 0, "a heron comes to plenty (day %d)" % came)
	rich.amount[PondModel.FISH] = 0.0
	rich.amount[PondModel.FROGS] = 0.0
	var left := -1
	for d in 60:
		rich.step(1.0)
		if rich.amount[PondModel.HERONS] < 0.5:
			left = d
			break
	_check(left >= 0, "the heron leaves when nothing is left (day %d)" % left)

	print("PASSED" if fails == 0 else "FAILED (%d)" % fails)
	quit(0 if fails == 0 else 1)
