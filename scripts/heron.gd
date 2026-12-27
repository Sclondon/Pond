class_name Heron
extends Node3D
## One grey heron (models/heron.glb, animated in Blender: idle, walk, strike). It walks in from the back of the
## diorama to a spot in the shallows, stands, stabs now and then, moves to another spot, and walks off when told
## to `leave()`. The fish flee its head (group `flock_predators`).

signal gone

const MODEL := preload("res://models/heron.glb")
const WALK_SPEED := 0.22

var ground: PondGround
var spots := PackedVector3Array()
var _anim: AnimationPlayer
var _state := 0            # 0 walking to a spot, 1 standing, 2 striking, 3 leaving
var _goal := Vector3.ZERO
var _timer := 0.0
var _rng := RandomNumberGenerator.new()
var _head: Node3D
var _shown := 0.0


func _ready() -> void:
	var m := MODEL.instantiate()
	add_child(m)
	_anim = m.find_child("AnimationPlayer", true, false)
	for n in ["idle", "walk"]:
		if _anim.has_animation(n):
			_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_head = Node3D.new()
	_head.position = Vector3(0, 0.5, -0.25)
	add_child(_head)
	_head.add_to_group(&"flock_predators")
	_rng.seed = hash(name)
	_pick_spot()


func setup(new_ground: PondGround, new_spots: PackedVector3Array, from: Vector3, seed: int) -> void:
	ground = new_ground
	spots = new_spots
	position = from
	_rng.seed = seed


func leave() -> void:
	_state = 3
	_goal = Vector3(position.x, 0.0, -ground.half + 0.1)
	_play("walk")


func leaving() -> bool:
	return _state == 3


func _pick_spot() -> void:
	if spots.is_empty():
		return
	_goal = spots[_rng.randi() % spots.size()]
	_state = 0
	_play("walk")


func _play(n: String) -> void:
	if _anim and _anim.has_animation(n) and _anim.current_animation != n:
		_anim.play(n, 0.25)


func _process(delta: float) -> void:
	if ground == null:
		return
	match _state:
		0, 3:
			var to := Vector3(_goal.x - position.x, 0.0, _goal.z - position.z)
			if _state == 3 and _shown <= 0.0:
				gone.emit()
				queue_free()
				return
			if to.length() < 0.03:
				if _state == 3:
					pass       # at the edge: it shrinks away below
				else:
					_state = 1
					_timer = _rng.randf_range(2.5, 6.0)
					_play("idle")
			else:
				var step := to.normalized() * minf(WALK_SPEED * delta, to.length())
				position += step
				var want := atan2(-to.x, -to.z)      # its nose is -Z
				rotation.y = lerp_angle(rotation.y, want, 1.0 - exp(-5.0 * delta))
		1:
			_timer -= delta
			if _timer <= 0.0:
				if _rng.randf() < 0.65:
					_state = 2
					_timer = 1.3
					_anim.play("strike", 0.1)
				else:
					_pick_spot()
		2:
			_timer -= delta
			if _timer <= 0.0:
				_state = 1
				_timer = _rng.randf_range(2.5, 6.0)
				_play("idle")
	# stand on the ground (wading: the ground under the water)
	var x := clampf(position.x, -ground.half, ground.half)
	var z := clampf(position.z, -ground.half, ground.half)
	position.y = ground.height_at(x, z)
	# it comes and goes at the back edge by growing in and shrinking away (a placeholder: there is no flying clip yet)
	_shown = clampf(_shown + delta * (-2.5 if _state == 3 and to_edge() < 0.25 else 2.5), 0.0, 1.0)
	scale = Vector3.ONE * maxf(_shown, 0.001)


func to_edge() -> float:
	return position.z + ground.half
