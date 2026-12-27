class_name PondModel
extends RefCounted
## The pond's ecology at population level: how much algae and water plant there is (0..100, a share of what the
## pond can hold), how many snails, insect larvae, frogs, fish and herons, and the water's nutrients, oxygen and
## dead matter. Stepped on a fixed tick (`step(days)`), deterministic (no randomness), and nothing here draws:
## the view reads it (scripts/pond_view.gd) and tests can run it alone.
##
## The model (Claude's pick, see CLAUDE.md "Decision: population model"): an NPZ-style box model (nutrients ->
## producers -> grazers) with dissolved oxygen and detritus added, as water-quality box models do, and a
## Holling type II (Rosenzweig-MacArthur) feeding curve for every eater, so a predator's take levels off when prey
## is plentiful. Small numbers below half an animal go extinct (an aggregate model would otherwise let 0.01 of a
## frog breed back).
##
## The food web:
##   algae  <- sun, nutrients, warmth; shaded and outcompeted by plants; eaten by snails and larvae
##   plants <- sun (through the algae), nutrients, warmth; give shelter (fish and frogs hide from herons)
##   snails <- algae and dead matter;  eaten by fish
##   larvae <- algae and dead matter;  eaten by fish and frogs (the adults are the dragonflies seen flying)
##   frogs  <- larvae;  eaten by herons
##   fish   <- larvae and snails;  eaten by herons; die when oxygen runs low
##   herons <- fish and frogs;  visit when there is food, leave when there is not
## Oxygen comes from the producers in the light and from the air, and is used by animals and by rotting matter:
## too much nutrient runoff -> an algae bloom -> it dies back -> rotting -> oxygen crash -> fish die.

enum { ALGAE, PLANTS, SNAILS, LARVAE, FROGS, FISH, HERONS }
const SPECIES := [ALGAE, PLANTS, SNAILS, LARVAE, FROGS, FISH, HERONS]
const KEYS := ["algae", "plants", "snails", "larvae", "frogs", "fish", "herons"]
## What one press of + or - adds or takes away, and the most there can be.
const BATCH := [10.0, 10.0, 8.0, 80.0, 2.0, 3.0, 1.0]
const MOST := [100.0, 100.0, 300.0, 3000.0, 60.0, 80.0, 3.0]
## Days of history kept per species (for the little graphs).
const HISTORY := 60

# --- conditions, 0..1, set by the player
var sun := 0.7
var rain := 0.3
var warmth := 0.55        ## 0 is 2 C, 1 is 30 C
var runoff := 0.25

# --- the state
var amount := PackedFloat64Array([30.0, 40.0, 40.0, 400.0, 8.0, 10.0, 0.0])
var nutrients := 0.8      ## mg/L, as nitrogen and phosphorus together
var oxygen := 8.5         ## mg/L
var detritus := 10.0      ## dead matter, the same units as algae
## Herons come and go whole: these fill toward 1 with days of plenty, or of hunger.
var heron_coming := 0.0
var heron_going := 0.0
var day := 0.0
## How each species did on the last step: its growth rate a day (+ growing, - falling), and what is holding it
## back most (`STRESS_*`).
var rate := PackedFloat64Array([0, 0, 0, 0, 0, 0, 0])
var stress := PackedInt32Array([0, 0, 0, 0, 0, 0, 0])
var history: Array[PackedFloat32Array] = []

enum { STRESS_NONE, STRESS_FOOD, STRESS_OXYGEN, STRESS_EATEN, STRESS_LIGHT, STRESS_COLD, STRESS_CROWDED }

var _last_day := -1
var _used := 0.0


func _init() -> void:
	for s in SPECIES:
		history.append(PackedFloat32Array())
	_record()


func celsius() -> float:
	return 2.0 + 28.0 * warmth


## Oxygen the water can hold at its warmth (mg/L; Benson and Krause's curve, simplified).
func oxygen_saturation() -> float:
	var t := celsius()
	return 14.6 - 0.41 * t + 0.008 * t * t


## The lowest oxygen of the day: the model steps whole days, but at night nothing makes oxygen and everything
## still uses it, so the dawn low is what kills fish in a bloom.
func dawn_oxygen() -> float:
	return maxf(oxygen - 0.5 * _used, 0.0)


func light() -> float:
	return sun * (1.0 - 0.45 * rain)


## Light reaching the bottom: algae cloud the water.
func light_under() -> float:
	return light() * exp(-amount[ALGAE] / 45.0)


## How green and cloudy the water is, 0 clear .. 1 pea soup (for the view).
func murk() -> float:
	return clampf(amount[ALGAE] / 100.0, 0.0, 1.0)


func add(species: int) -> void:
	amount[species] = minf(amount[species] + BATCH[species], MOST[species])


func remove(species: int) -> void:
	amount[species] = maxf(amount[species] - BATCH[species], 0.0)


## Whole animals to show (algae and plants: 0..100).
func count(species: int) -> int:
	return int(round(amount[species]))


func step(days: float) -> void:
	# fixed sub-steps of a quarter day, so the result does not depend on how the frames fall
	var n := maxi(1, int(ceil(days / 0.25)))
	var dt := days / n
	for i in n:
		_step(dt)
	day += days
	if int(day) != _last_day:
		_record()


func _record() -> void:
	_last_day = int(day)
	for s in SPECIES:
		var h: PackedFloat32Array = history[s]
		h.append(amount[s])
		if h.size() > HISTORY:
			h = h.slice(h.size() - HISTORY)
		history[s] = h


func _holling(prey: float, attack: float, handling: float) -> float:
	# Holling type II: the take per eater per day
	return attack * prey / (1.0 + attack * handling * prey)


func _step(dt: float) -> void:
	var t := celsius()
	var q := pow(2.0, (t - 20.0) / 10.0)              # Q10 of 2: rates double for every 10 C
	var cold := clampf((t - 4.0) / 6.0, 0.0, 1.0)      # animals all but stop below about 4 C
	var A := amount[ALGAE]
	var P := amount[PLANTS]
	var S := amount[SNAILS]
	var I := amount[LARVAE]
	var F := amount[FROGS]
	var Fi := amount[FISH]
	var H := amount[HERONS]
	var N := nutrients
	var lit := light()
	var lit_under := light_under()
	var shelter := clampf(P / 100.0, 0.0, 1.0)
	var low := dawn_oxygen()
	var ox_fish := clampf((low - 2.5) / 2.5, 0.0, 1.0)
	var ox_small := clampf((low - 1.0) / 2.0, 0.0, 1.0)

	# producers
	# (algae need far more nutrient than rooted plants, which also feed from the mud: runoff favours algae)
	var g_algae := 2.6 * q * cold * lit * N / (N + 2.0) * (1.0 - 0.5 * shelter * 0.6 / (N + 0.6)) * A * (1.0 - A / 100.0)
	var g_plants := 0.3 * q * lit_under * N / (N + 0.15) * P * (1.0 - P / 100.0)
	var die_algae := (0.08 + 0.25 * maxf(A - 70.0, 0.0) / 30.0) * q * A   # blooms crash on themselves
	var die_plants := (0.02 + 0.06 * (1.0 - cold)) * P

	# grazers: snails and larvae on algae and dead matter
	# rich water favours bloom algae that grazers cannot eat (blue-green scums), so only part of it is food
	var edible := A / (1.0 + N / 3.0)
	var food_small := edible + 0.6 * detritus
	var eat_snail := _holling(food_small, 0.004, 5.0) * cold         # algae units a snail a day
	var eat_larva := _holling(food_small, 0.0005, 80.0) * cold
	var grazed := (eat_snail * S + eat_larva * I) * dt
	var share_a := edible / maxf(food_small, 0.001)

	# frogs on larvae
	var eat_frog := _holling(I, 0.01, 0.3) * cold                     # larvae a frog a day
	# fish on larvae and snails
	var prey_fish := I + 2.0 * S
	var eat_fish := _holling(prey_fish, 0.01, 0.3) * cold * (0.3 + 0.7 * ox_fish)
	var fish_on_larvae := eat_fish * (I / maxf(prey_fish, 0.001))
	var fish_on_snails := eat_fish * (2.0 * S / maxf(prey_fish, 0.001)) / 2.0
	# herons on fish and frogs, less where plants hide them
	var hide := 1.0 - 0.6 * shelter
	var prey_heron := (Fi + F) * hide
	var eat_heron := _holling(prey_heron, 0.08, 0.6)                  # animals a heron a day
	var heron_on_fish := eat_heron * (Fi * hide / maxf(prey_heron, 0.001))
	var heron_on_frogs := eat_heron * (F * hide / maxf(prey_heron, 0.001))

	# births (food turned into young) and deaths
	var slow := 0.25 + 0.75 * cold   # cold animals idle: they eat little, and die little
	var r_snail := 0.18 * minf(eat_snail / 0.1, 1.0) * ox_small - 0.04 * slow - (1.0 - ox_small) * 0.4 - 0.0015 * S
	var r_larva := 0.3 * minf(eat_larva / 0.006, 1.0) * ox_small - 0.04 * slow - (1.0 - ox_small) * 0.4 - 0.0003 * I
	var r_frog := 0.06 * minf(eat_frog / 3.0, 1.0) - 0.012 * cold - 0.003 * F
	var r_fish := 0.08 * minf(eat_fish / 2.5, 1.0) * ox_fish - 0.015 * slow - (1.0 - ox_fish) * 0.6 - 0.004 * Fi
	var fed_heron := minf(eat_heron / 0.6, 1.0)

	var dA := g_algae - die_algae - grazed * share_a / dt
	var dP := g_plants - die_plants - 0.002 * Fi * P / 100.0
	var dS := r_snail * S - fish_on_snails * Fi
	var dI := r_larva * I - eat_frog * F - fish_on_larvae * Fi
	var dF := r_frog * F - heron_on_frogs * H
	var dFi := r_fish * Fi - heron_on_fish * H
	# herons: come when there is food (one at a time), go when there is not
	var food_index := (Fi + 0.8 * F) * hide
	# herons are whole birds: one comes once enough days of plenty have added up, one goes after hungry days
	if H < MOST[HERONS]:
		heron_coming += 0.06 * clampf((food_index - 10.0 - 15.0 * H) / 15.0, 0.0, 1.0) * dt
	if H > 0.5:
		heron_going += 0.4 * (1.0 - fed_heron) * dt
	var dH := 0.0

	amount[ALGAE] = clampf(A + dA * dt, 0.0, 100.0)
	amount[PLANTS] = clampf(P + dP * dt, 0.0, 100.0)
	amount[SNAILS] = clampf(S + dS * dt, 0.0, MOST[SNAILS])
	amount[LARVAE] = clampf(I + dI * dt, 0.0, MOST[LARVAE])
	amount[FROGS] = clampf(F + dF * dt, 0.0, MOST[FROGS])
	amount[FISH] = clampf(Fi + dFi * dt, 0.0, MOST[FISH])
	amount[HERONS] = H
	if heron_coming >= 1.0:
		heron_coming = 0.0
		heron_going = 0.0
		amount[HERONS] = minf(H + 1.0, MOST[HERONS])
	elif heron_going >= 1.0:
		heron_going = 0.0
		amount[HERONS] = maxf(H - 1.0, 0.0)
	# rain washes a few algae in from outside: an empty pond greens again
	amount[ALGAE] = minf(amount[ALGAE] + 0.05 * rain * dt, 100.0)
	var before := [A, P, S, I, F, Fi, H]
	for s in [SNAILS, LARVAE, FROGS, FISH, HERONS]:
		if amount[s] < 0.5 and amount[s] < before[s]:
			amount[s] = 0.0      # half an animal and falling: gone
	if amount[PLANTS] < 0.2:
		amount[PLANTS] = 0.0

	# dead matter: what died, less what rots and what was eaten
	var dead := die_algae + die_plants + 0.5 * (0.04 * S + 0.06 * I) * 0.05
	var rot := 0.12 * q * detritus
	detritus = maxf(detritus + (dead - rot) * dt - grazed * (1.0 - share_a), 0.0)
	# nutrients: runoff (more in rain), what rots, less what plants and algae take up
	var inflow := runoff * (0.05 + 0.35 * rain)
	nutrients = maxf(N + (inflow + 0.012 * rot - 0.008 * g_algae - 0.006 * g_plants - 0.03 * N) * dt, 0.0)
	# oxygen: made in the light, used by breathing and rotting, and evened toward the air's
	var made := 5.0 * lit * (0.6 * A + 0.9 * P) / 100.0
	var used := 0.8 * rot + 0.6 * A / 100.0 * q + (0.002 * S + 0.0008 * I + 0.02 * Fi) * q
	var air := 0.7 * (1.0 + 0.6 * rain) * (oxygen_saturation() - oxygen)
	oxygen = clampf(oxygen + (made - used + air) * dt, 0.0, 20.0)
	_used = used

	# what is holding each back
	var rates := [dA, dP, dS, dI, dF, dFi, dH]
	var olds := [A, P, S, I, F, Fi, H]
	for s in SPECIES:
		rate[s] = rates[s] / maxf(olds[s], 1.0)
	stress[ALGAE] = STRESS_LIGHT if lit < 0.25 else (STRESS_EATEN if grazed / dt > g_algae * 0.6 else (STRESS_FOOD if N < 0.15 else STRESS_NONE))
	stress[PLANTS] = STRESS_LIGHT if lit_under < 0.2 else (STRESS_FOOD if N < 0.1 else (STRESS_COLD if cold < 0.5 else STRESS_NONE))
	stress[SNAILS] = STRESS_OXYGEN if ox_small < 0.6 else (STRESS_EATEN if fish_on_snails * Fi > 0.1 * S + 0.5 else (STRESS_FOOD if eat_snail < 0.2 else STRESS_NONE))
	stress[LARVAE] = STRESS_OXYGEN if ox_small < 0.6 else (STRESS_EATEN if eat_frog * F + fish_on_larvae * Fi > 0.15 * I + 1.0 else (STRESS_FOOD if eat_larva < 0.1 else STRESS_NONE))
	stress[FROGS] = STRESS_COLD if cold < 0.3 else (STRESS_EATEN if heron_on_frogs * H > 0.05 * F + 0.05 else (STRESS_FOOD if eat_frog < 1.5 else STRESS_NONE))
	stress[FISH] = STRESS_OXYGEN if ox_fish < 0.7 else (STRESS_EATEN if heron_on_fish * H > 0.05 * Fi + 0.05 else (STRESS_FOOD if eat_fish < 1.2 else STRESS_NONE))
	stress[HERONS] = STRESS_FOOD if H > 0.5 and fed_heron < 0.6 else STRESS_NONE


## A copy of the state and conditions, for saving or for tests to compare runs.
func snapshot() -> Dictionary:
	return {"day": day, "amount": Array(amount), "nutrients": nutrients, "oxygen": oxygen, "detritus": detritus,
		"sun": sun, "rain": rain, "warmth": warmth, "runoff": runoff}
