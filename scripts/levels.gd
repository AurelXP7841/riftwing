extends RefCounted
# Données des niveaux. Ajouter un niveau = ajouter un dictionnaire.
# length = 0 : niveau infini. types : voir obstacles.gd (répéter un type = plus fréquent).

const LIST := [
	{"name": "Le Fjord", "length": 1800.0, "speed": 38.0, "gap": 95.0,
		"types": ["trees", "trees", "bridge"], "sun": 14.0,
		"sky_top": Color(0.16, 0.36, 0.66), "horizon": Color(0.93, 0.72, 0.55)},
	{"name": "Les Ponts", "length": 2200.0, "speed": 44.0, "gap": 90.0,
		"types": ["bridge", "bridge", "trees", "cables"], "sun": 30.0,
		"sky_top": Color(0.13, 0.42, 0.75), "horizon": Color(0.72, 0.83, 0.90)},
	{"name": "Les Arches", "length": 2600.0, "speed": 48.0, "gap": 90.0,
		"types": ["arch", "rocks", "bridge", "trees"], "sun": 9.0,
		"sky_top": Color(0.18, 0.22, 0.48), "horizon": Color(0.98, 0.55, 0.36)},
	{"name": "Vent du Nord", "length": 3000.0, "speed": 52.0, "gap": 88.0,
		"types": ["turbine", "turbine", "rocks", "cables", "bridge"], "sun": 20.0,
		"sky_top": Color(0.28, 0.40, 0.55), "horizon": Color(0.75, 0.79, 0.83)},
	{"name": "La Fête du Ciel", "length": 3400.0, "speed": 56.0, "gap": 85.0,
		"types": ["balloons", "balloons", "arch", "turbine", "bridge", "trees"], "sun": 6.0,
		"sky_top": Color(0.09, 0.11, 0.30), "horizon": Color(0.95, 0.42, 0.45)},
	{"name": "Infini", "length": 0.0, "speed": 50.0, "gap": 88.0,
		"types": ["trees", "bridge", "cables", "rocks", "arch", "turbine", "balloons"], "sun": 12.0,
		"sky_top": Color(0.12, 0.30, 0.58), "horizon": Color(0.95, 0.68, 0.50)},
]
