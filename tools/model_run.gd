extends SceneTree
## Runs the pond's model alone for a number of days and prints it every few days (a look at how it behaves while
## tuning; not a test). Conditions after --: sun=0.7 rain=0.3 warmth=0.55 runoff=0.25 days=200 every=10
## "$G" --headless --path . -s res://tools/model_run.gd -- runoff=0.9

func _initialize() -> void:
	var m := PondModel.new()
	var days := 200
	var every := 10
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() != 2:
			continue
		match kv[0]:
			"days": days = int(kv[1])
			"every": every = int(kv[1])
			_: m.set(kv[0], float(kv[1]))
	print("day   algae plants snails larvae frogs fish heron |  N    O2   det")
	for d in days + 1:
		if d % every == 0:
			var s := "%4d " % d
			for k in PondModel.SPECIES:
				s += "%6.1f " % m.amount[k]
			s += "| %4.2f %4.1f %5.1f" % [m.nutrients, m.oxygen, m.detritus]
			print(s)
		m.step(1.0)
	quit()
