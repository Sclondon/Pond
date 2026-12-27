class_name OrbitCamera
extends Camera3D
## Turns round the diorama and zooms: one finger (or the mouse) drags to turn and tilt, two fingers pinch to zoom
## and turn, the wheel zooms. It tilts from well above to below the waterline (looking in through the pond's
## cut front). Touches are read in `_input` (the arcade notes: a Control must not be able to take them first), and
## `blocked` says which screen points belong to the UI: a finger that goes down there never turns the camera.

@export var target := Vector3(0.0, -0.25, 0.4)
@export var yaw := 0.45                  ## radians round the up axis; 0 looks from the front (+z)
@export var pitch := 0.55                ## radians above level; negative looks up from below
@export var distance := 11.0
@export var min_distance := 1.4
@export var max_distance := 14.0
@export var min_pitch := -0.35
@export var max_pitch := 1.35
@export var turn_speed := 0.008          ## radians a pixel dragged
## Where the diorama sits on the screen: shifts the picture up (a share of the view's height) so the UI at the
## bottom does not cover it.
@export var lift := 0.0

## Callable(Vector2) -> bool: true where the UI is (touches starting there are left alone).
var blocked: Callable
var _touches := {}
var _ignored := {}
var _pinch_from := 0.0
var _pinch_angle := 0.0
var _goal_yaw := 0.0
var _goal_pitch := 0.0
var _goal_distance := 0.0


func _ready() -> void:
	_goal_yaw = yaw
	_goal_pitch = pitch
	_goal_distance = distance
	_place()


func _over_ui(p: Vector2) -> bool:
	return blocked.is_valid() and blocked.call(p)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _over_ui(event.position):
				_ignored[event.index] = true
				return
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
			_ignored.erase(event.index)
		if _touches.size() == 2:
			var p: Array = _touches.values()
			_pinch_from = (p[0] as Vector2).distance_to(p[1])
			_pinch_angle = ((p[1] as Vector2) - (p[0] as Vector2)).angle()
	elif event is InputEventScreenDrag:
		if _ignored.has(event.index):
			return
		if not _touches.has(event.index):
			# a finger whose going-down was lost (iPhones do this): take it up, unless it is on the UI
			if _over_ui(event.position):
				_ignored[event.index] = true
				return
			_touches[event.index] = event.position
		if _touches.size() == 1:
			_turn(event.relative)
		elif _touches.size() == 2:
			_touches[event.index] = event.position
			var p: Array = _touches.values()
			var now := (p[0] as Vector2).distance_to(p[1])
			var ang := ((p[1] as Vector2) - (p[0] as Vector2)).angle()
			if _pinch_from > 1.0 and now > 1.0:
				_goal_distance = clampf(_goal_distance * _pinch_from / now, min_distance, max_distance)
			_goal_yaw -= wrapf(ang - _pinch_angle, -PI, PI)
			_pinch_from = now
			_pinch_angle = ang
		else:
			_touches[event.index] = event.position
	elif event is InputEventMouseButton and event.pressed and not _over_ui(event.position):
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1.0 / 0.9)


func zoom(by: float) -> void:
	_goal_distance = clampf(_goal_distance * by, min_distance, max_distance)


func _turn(by: Vector2) -> void:
	_goal_yaw -= by.x * turn_speed
	_goal_pitch = clampf(_goal_pitch + by.y * turn_speed, min_pitch, max_pitch)


func _process(delta: float) -> void:
	var k := 1.0 - exp(-12.0 * delta)
	yaw = lerp_angle(yaw, _goal_yaw, k)
	pitch = lerpf(pitch, _goal_pitch, k)
	distance = lerpf(distance, _goal_distance, k)
	_place()


func _place() -> void:
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	position = target + dir * distance
	look_at(target, Vector3.UP)
	v_offset = -lift * distance * tan(deg_to_rad(fov) * 0.5) * 2.0


## Jumps straight to a view (for pictures and tests).
func set_view(new_yaw: float, new_pitch: float, new_distance: float) -> void:
	yaw = new_yaw
	pitch = new_pitch
	distance = new_distance
	_goal_yaw = yaw
	_goal_pitch = pitch
	_goal_distance = distance
	_place()
