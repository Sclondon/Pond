class_name PondView
extends Node3D
## The diorama: the ground block, its water, the bank grass, the sky and weather, and the living things, drawn
## from the model's numbers. Each species shows a capped number of animals (or plants) that follows its count:
## `shown(count, cap)` keeps small numbers one to one and lets big ones still grow the crowd a little.

const CAP := {
	PondModel.PLANTS: 70,      # tufts of tape grass under the water
	PondModel.SNAILS: 24,
	PondModel.LARVAE: 10,      # the dragonflies flying over it
	PondModel.FROGS: 16,
	PondModel.FISH: 18,
	PondModel.HERONS: 3,
	PondModel.ALGAE: 900,      # drifting diatom specks
}

var ground := PondGround.new()
var model: PondModel
var water: Water
var grass: Grass
var weed: SeaGrassBed
var algae: PlanktonCloud
var frogs: PondFrogs
var flies: InsectSwarm
var fish: Flock
var snails: PondSnails
var weather: WeatherRig
var herons: Array[Heron] = []

var _weed_places := PackedVector3Array()
var _weed_heights := PackedFloat32Array()
var _weed_shown := -1
var _algae_shown := -1
var _clock := 0.0
var _rain_set := -1.0
var _heron_seed := 0

const CLEAR_SHALLOW := Color(0.33, 0.55, 0.5)
const CLEAR_DEEP := Color(0.06, 0.18, 0.2)
const GREEN_SHALLOW := Color(0.42, 0.55, 0.16)
const GREEN_DEEP := Color(0.13, 0.22, 0.05)


static func shown(count: float, cap: int) -> int:
	if count <= 0.0:
		return 0
	return clampi(int(round(cap * (1.0 - exp(-count / cap)))), 1, cap)


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)

	weather = WeatherRig.new()
	weather.hour = 15.0
	weather.quality = 0
	weather.cloud_type = WeatherRig.Clouds.CUMULUS
	weather.environment = env.environment
	add_child(weather)

	var block := (load(PondGround.MODEL) as PackedScene).instantiate()
	add_child(block)

	water = Water.new()
	water.size = Vector3(3.3, 0.8, 3.04)
	water.position = Vector3(0.0, ground.water, 0.67)
	water.depth_range = 0.7
	water.swell_height = 0.004
	water.swell_length = 1.2
	water.line_size = 0.35
	water.caustic_size = 0.3
	water.foam_width = 0.04
	water.glint_size = 0.02
	water.murk = 0.6
	water.lines = 0.18
	water.mirror = 0.3
	add_child(water)

	grass = Grass.field(self, Rect2(-ground.half, -ground.half, ground.half * 2.0, ground.half * 2.0), 1.6, {
		"mask": func(p: Vector2) -> float:
			if absf(p.x) > ground.half - 0.03 or absf(p.y) > ground.half - 0.03:
				return 0.0
			return clampf((ground.height_at(p.x, p.y) - 0.0) / 0.04, 0.0, 1.0),
		"height": func(p: Vector2) -> float: return ground.height_at(p.x, p.y),
		"blade_height": 0.2,
		"blade_width": 0.012,
		"chunk": 2.2,
		"flowers": 0.02,
		"seed": 5,
		"wind": 0.3,
		"gust_size": 3.0,
		"gust_speed": 1.2,
	})
	grass.fill_near(Vector3.ZERO, 10.0)

	# water plants: tape grass (GameCommon's eelgrass, which it looks like), planted from the middle outward
	weed = SeaGrassBed.new()
	weed.current = Vector2(0.05, 0.02)
	weed.sway = 0.6
	weed.cell = 4.0
	add_child(weed)
	var spots := ground.places(11, CAP[PondModel.PLANTS], 0.12, 0.6, 0.3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for p in spots:
		_weed_places.append(p)
		_weed_heights.append(minf(rng.randf_range(0.25, 0.55), ground.depth_at(p.x, p.z) * 0.95))

	# algae: drifting diatom chains in the water, a squashed ball of them
	algae = PlanktonCloud.new()
	algae.mix = Vector4(0.0, 1.0, 0.0, 0.0)
	algae.speck_size = 2.5
	algae.drift = 0.08
	algae.position = Vector3(0.0, -0.45, 0.95)
	algae.scale = Vector3(1.15, 0.28, 1.15)
	add_child(algae)

	# frogs: on the bank just above the water, each with its own spot to leap in to
	frogs = PondFrogs.new()
	frogs.pool = false
	frogs.voice = false
	frogs.frog_size = Vector2(0.09, 0.13)
	frogs.dive_range = 0.5
	frogs.hush_range = 1.0
	for seat in ground.places(23, CAP[PondModel.FROGS], -0.07, -0.01, 0.3):
		var to_mid := Vector3(ground.centre.x - seat.x, 0.0, ground.centre.y - seat.z).normalized()
		var into := seat
		for k in 30:
			into += to_mid * 0.03
			if ground.depth_at(into.x, into.z) > 0.08:
				break
		frogs.banks.append([seat, Vector3(into.x, ground.water + 0.01, into.z)])
	add_child(frogs)

	# insects: the larvae live in the water; what is seen of them is the dragonflies they become
	flies = InsectSwarm.new()
	flies.kind = InsectLook.Kind.DRAGONFLY
	flies.count = CAP[PondModel.LARVAE]
	flies.swarm_seed = 4
	flies.centre = Vector3(0.0, ground.water, 0.9)
	flies.radius = 1.1
	flies.patrol_height = Vector2(0.12, 0.55)
	flies.spread_height = Vector2(0.05, 0.6)
	flies.wingspan = Vector2(0.08, 0.11)
	flies.speed = 0.9
	add_child(flies)

	# fish: yellow perch (GameCommon's, its baked paint) schooling under the surface, fleeing herons
	fish = Flock.new()
	var r := FlockRules.fish_school()
	r.body = FlockRules.Body.CUSTOM
	r.count = 1
	r.size = 1.0
	r.size_variation = 0.15
	r.colour = Color.WHITE
	r.colour_variation = 0.05
	r.max_speed = 0.45
	r.min_speed = 0.08
	r.cruise_speed = 0.2
	r.max_force = 0.6
	r.perception = 0.7
	r.separation_distance = 0.22
	r.bounds = FlockRules.Bounds.BOX
	r.bounds_size = Vector3(0.75, 0.2, 0.95)
	r.bounds_margin = 0.2
	r.bounds_force = 1.5
	r.ground_clearance = 0.08
	r.ground_margin = 0.06
	r.seek = 0.0
	r.flee_radius = 0.7
	fish.rules = r
	fish.custom_mesh = load("res://creatures/yellow_perch/baked/yellow_perch_0_da508b93.res")
	fish.custom_texture = load("res://creatures/yellow_perch/baked/yellow_perch_paint.png")
	fish.custom_texture_custom0 = true
	fish.position = Vector3(0.0, -0.45, 1.0)
	fish.ground_at = func(p: Vector3) -> float: return ground.height_at(p.x, p.z)
	add_child(fish)

	snails = PondSnails.new()
	snails.setup(ground)
	add_child(snails)


func bind(new_model: PondModel) -> void:
	model = new_model
	refresh()


## Brings what is drawn in line with the model (call after each tick, and after the player changes anything).
func refresh() -> void:
	if model == null:
		return
	var m := model
	# algae: the water greens and clouds, and specks drift in it
	var g := m.murk()
	water.shallow = CLEAR_SHALLOW.lerp(GREEN_SHALLOW, g)
	water.deep = CLEAR_DEEP.lerp(GREEN_DEEP, g)
	water.depth_range = lerpf(0.7, 0.18, g)
	var a := shown(m.amount[PondModel.ALGAE], CAP[PondModel.ALGAE])
	if absi(a - _algae_shown) > 20 or (a == 0) != (_algae_shown == 0):
		_algae_shown = a
		algae.fill(Vector3.ZERO, 1.0, maxi(a, 1))
		algae.visible = a > 0
	var w := shown(m.amount[PondModel.PLANTS], CAP[PondModel.PLANTS])
	if w != _weed_shown:
		_weed_shown = w
		weed.plant(_weed_places.slice(0, w), _weed_heights.slice(0, w))
	snails.shown = shown(m.amount[PondModel.SNAILS], CAP[PondModel.SNAILS])
	_show(frogs, shown(m.amount[PondModel.FROGS], CAP[PondModel.FROGS]))
	_show(flies, shown(m.amount[PondModel.LARVAE] / 40.0, CAP[PondModel.LARVAE]))
	var f := shown(m.amount[PondModel.FISH], CAP[PondModel.FISH])
	if fish.rules.count != maxi(f, 1):
		fish.rules.count = maxi(f, 1)
	fish.visible = f > 0
	_herons(m.count(PondModel.HERONS))
	# conditions: the sky's cloud and rain
	weather.cover = clampf(1.0 - m.sun, 0.05, 1.0)
	var wet := snappedf(m.rain, 0.1)
	if wet != _rain_set:
		_rain_set = wet
		weather.precip = WeatherRig.Precip.RAIN if wet >= 0.2 else WeatherRig.Precip.NONE
		weather.intensity = clampf((wet - 0.1) * 1.2, 0.05, 1.0)


## Shows the first n of a component's MultiMesh (its first MultiMeshInstance3D).
func _show(node: Node, n: int) -> void:
	for c in node.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (c as MultiMeshInstance3D).multimesh
		if mm:
			mm.visible_instance_count = mini(n, mm.instance_count)
		return


func _herons(want: int) -> void:
	var staying: Array[Heron] = []
	for h in herons:
		if is_instance_valid(h) and not h.leaving():
			staying.append(h)
	while staying.size() > want:
		var h: Heron = staying.pop_back()
		h.leave()
	while staying.size() < want:
		_heron_seed += 1
		var h := Heron.new()
		h.name = "Heron%d" % _heron_seed
		var from := Vector3(-1.2 + 0.8 * (_heron_seed % 3), 0.0, -ground.half + 0.15)
		h.setup(ground, ground.places(31 + _heron_seed, 12, 0.03, 0.13, 0.3), from, _heron_seed)
		add_child(h)
		herons.append(h)
		staying.append(h)
	herons.assign(herons.filter(func(x: Variant) -> bool: return is_instance_valid(x)))


func _process(delta: float) -> void:
	_clock += delta
	RenderingServer.global_shader_parameter_set(&"water_clock", _clock)
