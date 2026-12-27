extends SceneTree
## The preview film's run: 24 s of the pond turning slowly while things are added and the weather changes, quits by
## itself. Recorded at 30 fps with Movie Maker (portrait 360x640 through a temporary override.cfg), then cut into three
## staggered 16 s columns side by side for the arcade's landscape film.
## "$G" --path . --audio-driver Dummy --fixed-fps 30 --write-movie <dir>/f.png -s res://tests/attract.gd

const SECONDS := 24.0

var main
var t := 0.0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _press(s: int, times: int) -> void:
	main.hud.selected = s
	for i in times:
		main.model.add(s)
	main.view.refresh()
	main.hud.refresh()


func _run() -> void:
	await process_frame
	var cam: OrbitCamera = main.camera
	cam.set_view(0.2, 0.6, 11.0)
	var frames := int(SECONDS * 30.0)
	for f in frames:
		var s := f / 30.0
		# a slow turn the whole way, closing in for the middle and pulling back at the end
		cam._goal_yaw = 0.15 + s * 0.035
		cam._goal_pitch = lerpf(0.65, 0.5, smoothstep(4.0, 12.0, s)) + 0.15 * smoothstep(18.0, 23.0, s)
		cam._goal_distance = lerpf(11.0, 8.0, smoothstep(2.0, 12.0, s)) + 3.0 * smoothstep(18.0, 23.0, s)
		if f == 60:
			_press(PondModel.FISH, 3)
		elif f == 150:
			_press(PondModel.FROGS, 3)
		elif f == 260:
			_press(PondModel.HERONS, 1)
		elif f == 400:
			main.model.rain = 0.85
			main.model.runoff = 0.9
			main.hud.refresh()
		elif f == 480:
			main.model.amount[PondModel.ALGAE] = 80.0
			main.view.refresh()
		await process_frame
	quit()
