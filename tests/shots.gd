extends SceneTree
## Pictures of the pond at the window's size.
## "$G" --path . --audio-driver Dummy --position 400,1500 --resolution 390x844 -s res://tests/shots.gd -- --out=<dir>

var out := "user://shots"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var s := DisplayServer.window_get_size()
	var path := "%s/%dx%d_%s.png" % [out, s.x, s.y, name]
	img.save_png(path)
	print("SHOT ", path)


func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.model.add(PondModel.HERONS)
	main.view.refresh()
	await _frames(240)
	await _shot("pond")
	main.camera.set_view(0.0, 0.22, 6.0)
	await _frames(30)
	await _shot("front")
	main.camera.set_view(0.15, 0.05, 3.2)
	await _frames(30)
	await _shot("front_low")
	main.model.rain = 0.9
	main.model.amount[PondModel.ALGAE] = 90.0
	main.model.amount[PondModel.PLANTS] = 5.0
	main.hud.bind(main.model)
	main.view.refresh()
	main.camera.set_view(0.45, 0.55, 11.0)
	await _frames(60)
	await _shot("bloom_rain")
	quit()
