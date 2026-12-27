extends Node
## Pond (placeholder name): a pond in a 3D diorama whose ecology the player steers by adding and taking away
## species and nudging the conditions. The model (PondModel) ticks on a fixed beat; the view and the UI follow it.

## Real seconds per tick, and the pond's days per tick: one pond day every two seconds.
const TICK := 0.5
const DAYS_PER_TICK := 0.25

var model := PondModel.new()
var view: PondView
var hud: PondHud
var camera: OrbitCamera
var _acc := 0.0
var _ticks := 0


func _ready() -> void:
	view = PondView.new()
	add_child(view)
	camera = OrbitCamera.new()
	camera.fov = 40.0
	add_child(camera)
	camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = PondHud.new()
	layer.add_child(hud)
	camera.blocked = func(p: Vector2) -> bool: return hud.holder.get_global_rect().has_point(p)
	view.bind(model)
	hud.bind(model)
	hud.add_pressed.connect(func(s: int) -> void:
		model.add(s)
		_changed())
	hud.remove_pressed.connect(func(s: int) -> void:
		model.remove(s)
		_changed())
	hud.condition_changed.connect(func(k: String, v: float) -> void:
		model.set(k, v)
		_changed())
	get_viewport().size_changed.connect(_frame)
	_frame.call_deferred()


func _changed() -> void:
	view.refresh()
	hud.refresh()


## Keeps the diorama in the open part of the screen above the tray.
func _frame() -> void:
	camera.lift = hud.tray_share() * 0.5


func _process(delta: float) -> void:
	_acc += delta
	while _acc >= TICK:
		_acc -= TICK
		_ticks += 1
		model.step(DAYS_PER_TICK)
		view.refresh()
		hud.refresh()
