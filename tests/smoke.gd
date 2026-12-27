extends SceneTree
## Loads the game, lets the pond run a while, presses add and take-away and moves a condition, prints PASSED or
## FAILED. "$G" --headless --path . --audio-driver Dummy --fixed-fps 60 -s res://tests/smoke.gd </dev/null

func _initialize() -> void:
	_run()


func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 120:
		await process_frame
	var fish_before: float = main.model.amount[PondModel.FISH]
	main.hud.add_pressed.emit(PondModel.FISH)
	main.hud.add_pressed.emit(PondModel.HERONS)
	main.hud.condition_changed.emit("rain", 0.8)
	for i in 600:
		await process_frame
	main.hud.remove_pressed.emit(PondModel.HERONS)
	for i in 120:
		await process_frame
	var m: PondModel = main.model
	var ok: bool = m.day >= 3.0 and fish_before > 0.0
	for s in PondModel.SPECIES:
		ok = ok and is_finite(m.amount[s]) and m.amount[s] >= 0.0
	print("day %.1f amounts %s O2 %.1f N %.2f" % [m.day, Array(m.amount), m.oxygen, m.nutrients])
	print("PASSED" if ok else "FAILED")
	quit(0 if ok else 1)
