extends SceneTree
## Fake touches in a real window (headless Godot scales touches out of place): every species card, + and -, every
## slider, a drag on the pond (turns the camera), a drag that starts on the tray (must not), a pinch (zooms).
## Prints PASSED or FAILED.
## "$G" --path . --audio-driver Dummy --position 400,1500 --resolution 390x844 -s res://tests/touch_test.gd </dev/null

var main
var fails := 0


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_run()


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## A point in the game's view (the stretched UI space) to window pixels.
func _px(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func _touch(i: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = _px(at)
	e.pressed = down
	Input.parse_input_event(e)


func _drag(i: int, from: Vector2, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = _px(to)
	e.relative = _px(to) - _px(from)
	Input.parse_input_event(e)


func _tap(at: Vector2) -> void:
	_touch(0, at, true)
	await _frames(2)
	_touch(0, at, false)
	await _frames(2)


func _centre(c: Control) -> Vector2:
	return main.hud.screen_rect(c).get_center()


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(20)
	var hud: PondHud = main.hud
	var m: PondModel = main.model
	main.set_process(false)          # hold the pond still while the controls are pressed

	for s in PondModel.SPECIES:
		await _tap(_centre(hud.cards[s]))
		_check(hud.selected == s, "card %s selects it" % PondModel.KEYS[s])
		var before: float = m.amount[s]
		await _tap(_centre(hud.add_button))
		var added: float = m.amount[s]
		await _tap(_centre(hud.remove_button))
		_check(added > before and m.amount[s] < added, "%s: + adds (%.0f -> %.0f), - takes away (-> %.0f)" % [PondModel.KEYS[s], before, added, m.amount[s]])

	for k in PondHud.CONDITIONS:
		var sl: Control = hud.sliders[k]
		var t: Rect2 = sl._track()
		var at: Vector2 = main.hud.screen_rect(sl).position + t.position + Vector2(t.size.x * 0.2, t.size.y * 0.5)
		await _tap(at)
		_check(absf(float(m.get(k)) - 0.2) < 0.03, "slider %s set to %.2f" % [k, float(m.get(k))])
		var to := at + Vector2(t.size.x * 0.6, 0.0)
		_touch(0, at, true)
		await _frames(1)
		_drag(0, at, to)
		await _frames(1)
		_touch(0, to, false)
		await _frames(2)
		_check(absf(float(m.get(k)) - 0.8) < 0.05, "slider %s dragged to %.2f" % [k, float(m.get(k))])

	var cam: OrbitCamera = main.camera
	var yaw0 := cam._goal_yaw
	var tray_point := hud.holder.get_global_rect().position + Vector2(40, 10)
	_touch(0, tray_point, true)
	await _frames(1)
	_drag(0, tray_point, tray_point + Vector2(-200, -300))
	await _frames(1)
	_touch(0, tray_point + Vector2(-200, -300), false)
	await _frames(2)
	_check(is_equal_approx(cam._goal_yaw, yaw0), "a drag starting on the tray leaves the camera alone")

	var sky := Vector2(hud.size.x * 0.5, hud.size.y * 0.25)
	_touch(0, sky, true)
	await _frames(1)
	_drag(0, sky, sky + Vector2(150, 0))
	await _frames(1)
	_touch(0, sky + Vector2(150, 0), false)
	await _frames(2)
	_check(not is_equal_approx(cam._goal_yaw, yaw0), "a drag on the pond turns it")

	var d0 := cam._goal_distance
	var a := sky + Vector2(-40, 0)
	var b := sky + Vector2(40, 0)
	_touch(0, a, true)
	_touch(1, b, true)
	await _frames(1)
	_drag(0, a, a + Vector2(-120, 0))
	_drag(1, b, b + Vector2(120, 0))
	await _frames(1)
	_touch(0, a + Vector2(-120, 0), false)
	_touch(1, b + Vector2(120, 0), false)
	await _frames(2)
	_check(cam._goal_distance < d0 * 0.8, "a pinch apart zooms in (%.1f -> %.1f)" % [d0, cam._goal_distance])

	print("PASSED" if fails == 0 else "FAILED (%d)" % fails)
	quit(0 if fails == 0 else 1)
