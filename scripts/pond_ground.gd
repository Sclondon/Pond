class_name PondGround
extends RefCounted
## The diorama's ground as numbers: its heights (written by tools/build_pond_ground.py next to the model), the
## water's level, and places on it to put things (on the bank, in the shallows, on the bottom).

const MODEL := "res://models/pond_ground.glb"
const HEIGHTS := "res://models/pond_ground_heights.json"

var half := 2.2
var cells := 110
var water := -0.12
var bottom := -1.25
var centre := Vector2(0.0, 0.75)
var _h := PackedFloat32Array()


func _init() -> void:
	var text := FileAccess.get_file_as_string(HEIGHTS)
	var d: Dictionary = JSON.parse_string(text)
	half = d.half
	cells = int(d.cells)
	water = d.water
	bottom = d.bottom
	centre = Vector2(d.centre[0], d.centre[1])
	_h = PackedFloat32Array(d.heights)


## The ground's height at world x, z (bilinear between the built points); outside the block, its edge.
func height_at(x: float, z: float) -> float:
	var step := 2.0 * half / cells
	var fx := clampf((x + half) / step, 0.0, cells - 0.001)
	var fz := clampf((z + half) / step, 0.0, cells - 0.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var n := cells + 1
	var a := _h[j * n + i]
	var b := _h[j * n + i + 1]
	var c := _h[(j + 1) * n + i]
	var e := _h[(j + 1) * n + i + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, e, tx), tz)


func depth_at(x: float, z: float) -> float:
	return water - height_at(x, z)


func normal_at(x: float, z: float) -> Vector3:
	var e := 0.04
	var dx := height_at(x + e, z) - height_at(x - e, z)
	var dz := height_at(x, z + e) - height_at(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()


## `count` places where the water is between `least` and `most` deep (negative: above the water, on land), the
## same every time for the same `seed`, nearest the pond's middle first is not promised. Kept `margin` in from the
## block's edges.
func places(seed: int, count: int, least: float, most: float, margin := 0.15) -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := PackedVector3Array()
	var tries := 0
	while out.size() < count and tries < count * 400:
		tries += 1
		var x := rng.randf_range(-half + margin, half - margin)
		var z := rng.randf_range(-half + margin, half - margin)
		var d := depth_at(x, z)
		if d >= least and d <= most:
			out.append(Vector3(x, height_at(x, z), z))
	return out
