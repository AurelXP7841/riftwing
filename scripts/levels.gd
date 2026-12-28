extends RefCounted
# 100 niveaux générés à partir de 10 mondes de 10 niveaux, plus un mode infini (index 100).
# Déterministe : get_level(i) donne toujours le même niveau.

const COUNT := 100
const INFINITE := 100

# sky : ciel photo (assets/sky_<nom>.hdr). new : obstacle introduit par ce monde.
const WORLDS := [
	{"name": "Le Fjord", "sky": "day", "tint": Color(1, 1, 1), "new": "trees", "fog": Color(0.66, 0.76, 0.86)},
	{"name": "Les Ponts", "sky": "day", "tint": Color(0.92, 0.98, 1.08), "new": "bridge", "fog": Color(0.70, 0.82, 0.92)},
	{"name": "Gorges Rouges", "sky": "sunset", "tint": Color(1.08, 0.95, 0.9), "new": "rocks", "fog": Color(0.86, 0.60, 0.45)},
	{"name": "Fils d'Acier", "sky": "day", "tint": Color(0.95, 0.95, 0.98), "new": "cables", "fog": Color(0.70, 0.74, 0.80)},
	{"name": "Les Arches", "sky": "sunset", "tint": Color(1, 1, 1), "new": "arch", "fog": Color(0.90, 0.64, 0.50)},
	{"name": "Vent du Nord", "sky": "dusk", "tint": Color(0.85, 0.95, 1.15), "new": "turbine", "fog": Color(0.52, 0.62, 0.78)},
	{"name": "Fête du Ciel", "sky": "sunset", "tint": Color(1.05, 0.9, 1.05), "new": "balloons", "fog": Color(0.82, 0.55, 0.66)},
	{"name": "Crépuscule", "sky": "dusk", "tint": Color(1, 0.95, 1), "new": "arch", "fog": Color(0.55, 0.42, 0.58)},
	{"name": "La Tempête", "sky": "dusk", "tint": Color(0.55, 0.62, 0.72), "new": "turbine", "fog": Color(0.30, 0.35, 0.44)},
	{"name": "Légende", "sky": "sunset", "tint": Color(1.15, 0.92, 0.85), "new": "cables", "fog": Color(0.92, 0.52, 0.38)},
]

static func get_level(i: int) -> Dictionary:
	if i >= INFINITE:
		return endless(1)
	var w := i / 10
	var n := i % 10
	var world: Dictionary = WORLDS[w]
	var types := ["trees"]
	for k in w + 1:
		if not types.has(WORLDS[k]["new"]):
			types.append(WORLDS[k]["new"])
	# L'obstacle vedette du monde revient plus souvent.
	types.append(world["new"])
	types.append(world["new"])
	var boss := n == 9
	return {
		"name": "%d. %s%s" % [i + 1, world["name"], " — ÉPREUVE" if boss else ""],
		"world": w,
		"types": types,
		"length": 900.0 + w * 180.0 + n * 60.0 + (500.0 if boss else 0.0),
		"speed": 36.0 + i * 0.42,
		"gap": 104.0 - w * 2.0 - n * 0.9 - (6.0 if boss else 0.0),
	}

const STAGE_LENGTH := 700.0

# Mode infini : niveau 1, 2, 3... sans limite. Un nouveau monde tous les 5 niveaux.
static func endless(stage: int) -> Dictionary:
	var w := ((stage - 1) / 5) % WORLDS.size()
	var types := ["trees", "bridge"]
	var pool := ["rocks", "cables", "arch", "turbine", "balloons"]
	for k in mini(stage - 1, pool.size()):
		types.append(pool[k])
	var speed := endless_speed(stage)
	return {"name": "∞ Niveau %d" % stage, "length": 0.0, "speed": speed, "world": w, "types": types,
		"gap": maxf(104.0 - stage * 2.0, 78.0)}

# Monte vite au début, puis doucement ; plafonnée pour rester jouable.
static func endless_speed(stage: int) -> float:
	var s := stage - 1
	return minf(44.0 + mini(s, 12) * 3.0 + maxi(s - 12, 0) * 1.0, 115.0)
