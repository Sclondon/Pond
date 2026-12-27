class_name PondSnails
extends MultiMeshInstance3D
## Great pond snails (models/snail.glb) creeping over the pond's floor, one MultiMesh. `shown` of `most` are
## drawn; each wanders slowly, turning now and then, kept under the water and on the block, tipped to the slope.

const MODEL := preload("res://models/snail.glb")

@export var most := 24
@export var snail_scale := 1.8       ## drawn bigger than life, so they read in the diorama
@export var speed := 0.012           ## metres a second

var ground: PondGround
var shown := 0:
	set(v):
		shown = clampi(v, 0, most)
		if multimesh:
			multimesh.visible_instance_count = shown

var _pos := PackedVector3Array()
var _head := PackedFloat32Array()
var _turn := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()


func setup(new_ground: PondGround) -> void:
	ground = new_ground


func _ready() -> void:
	_rng.seed = 41
	var m := MODEL.instantiate()
	var mi: MeshInstance3D = m.find_children("*", "MeshInstance3D", true, false)[0]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mi.mesh
	mm.instance_count = most
	multimesh = mm
	m.free()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var at := ground.places(7, most, 0.06, 2.0, 0.25)
	for i in most:
		_pos.append(at[i % at.size()])
		_head.append(_rng.randf() * TAU)
		_turn.append(0.0)
	mm.visible_instance_count = shown
	_write(0.0)


func _process(delta: float) -> void:
	_write(delta)


func _write(delta: float) -> void:
	if ground == null:
		return
	for i in shown:
		if _rng.randf() < delta * 0.3:
			_turn[i] = _rng.randf_range(-0.6, 0.6)
		_head[i] += _turn[i] * delta
		var dir := Vector3(-sin(_head[i]), 0.0, -cos(_head[i]))
		var next := _pos[i] + dir * speed * delta
		# keep to the floor under at least a little water, inside the block
		if ground.depth_at(next.x, next.z) < 0.05 or absf(next.x) > ground.half - 0.2 or absf(next.z) > ground.half - 0.2:
			_head[i] += PI * 0.5
			next = _pos[i]
		next.y = ground.height_at(next.x, next.z)
		_pos[i] = next
		var up := ground.normal_at(next.x, next.z)
		var fwd := (dir - up * dir.dot(up)).normalized()
		var b := Basis(up.cross(-fwd).normalized(), up, -fwd).orthonormalized()
		multimesh.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * snail_scale), next))
