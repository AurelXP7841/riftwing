extends Node3D
# Avion : modèle procédural + pilotage. steer = (-1..1, -1..1), y positif = monter.

const Geo = preload("res://scripts/obstacles.gd")

const SKINS := [
	{"name": "Faucon", "price": 0, "body": Color(0.62, 0.66, 0.72), "accent": Color(0.92, 0.24, 0.04)},
	{"name": "Lagon", "price": 150, "body": Color(0.85, 0.90, 0.95), "accent": Color(0.02, 0.55, 0.75)},
	{"name": "Ombre", "price": 400, "body": Color(0.06, 0.07, 0.09), "accent": Color(0.55, 0.15, 0.85)},
	{"name": "Sakura", "price": 800, "body": Color(0.95, 0.78, 0.84), "accent": Color(0.90, 0.12, 0.42)},
	{"name": "Légende d'or", "price": 2000, "body": Color(1.0, 0.72, 0.25), "accent": Color(0.55, 0.05, 0.05)},
]

var vel := Vector2.ZERO
var paints := {}
var trails: Array = []
var model := Node3D.new()
var flames: Array = []

func _ready() -> void:
	add_child(model)
	var body := _paint(Color(0.62, 0.66, 0.72), 0.22, 0.85)
	var dark := _paint(Color(0.07, 0.08, 0.11), 0.35, 0.7)
	var accent := _paint(Color(0.92, 0.24, 0.04), 0.18, 0.55)
	var glass := _paint(Color(0.95, 0.62, 0.18), 0.02, 1.0)
	paints = {"body": body, "accent": accent}
	# Fuselage : sections elliptiques [z, demi-largeur, demi-hauteur, y].
	_fuselage([[-3.3, 0.01, 0.01, 0.0], [-2.9, 0.13, 0.11, 0.0], [-2.2, 0.28, 0.25, 0.01], [-1.4, 0.40, 0.36, 0.03],
		[-0.4, 0.62, 0.42, 0.02], [0.6, 0.78, 0.40, 0.0], [1.5, 0.74, 0.34, 0.0], [2.2, 0.60, 0.28, 0.0]], body)
	_fuselage([[-1.9, 0.02, 0.02, 0.24], [-1.4, 0.22, 0.20, 0.34], [-0.8, 0.29, 0.29, 0.40], [-0.1, 0.24, 0.22, 0.38], [0.6, 0.03, 0.03, 0.30]], glass)
	for s in [-1.0, 1.0]:
		# Aile : emplanture, corde, saumon, corde, épaisseur.
		_foil(Vector3(0.55 * s, 0, -0.75), 2.1, Vector3(2.75 * s, -0.04, 0.85), 0.55, 0.13, body)
		_foil(Vector3(0.4 * s, 0.02, -1.6), 1.2, Vector3(0.95 * s, 0.02, -0.55), 0.3, 0.08, body)
		_foil(Vector3(0.62 * s, 0, 1.45), 0.95, Vector3(1.55 * s, 0, 2.3), 0.35, 0.07, accent)
		_foil(Vector3(0.52 * s, 0.22, 1.15), 1.05, Vector3(0.95 * s, 1.35, 2.1), 0.42, 0.07, accent)
		# Entrées d'air, tuyères, missiles de saumon, feux.
		var intake := _part(BoxMesh.new(), Vector3(0.62 * s, -0.14, 0.0), dark)
		intake.scale = Vector3(0.30, 0.30, 1.5)
		_cyl(0.30, 0.24, 0.55, Vector3(0.36 * s, 0, 2.4), dark)
		_cyl(0.09, 0.09, 1.3, Vector3(2.78 * s, -0.04, 1.0), body)
		_cyl(0.0, 0.09, 0.3, Vector3(2.78 * s, -0.04, 0.2), accent)
		var lamp := _glow(Color(1.0, 0.1, 0.1) if s < 0.0 else Color(0.1, 1.0, 0.3), 4.0)
		var bulb := _part(SphereMesh.new(), Vector3(2.78 * s, -0.04, 1.7), lamp)
		bulb.scale = Vector3.ONE * 0.12
		var flame := _cyl(0.0, 0.22, 1.5, Vector3(0.36 * s, 0, 3.4), _glow(Color(1.0, 0.45, 0.12), 4.0))
		flame.rotation.x = PI / 2.0
		flames.append(flame)
		trails.append(_trail(Vector3(2.78 * s, -0.04, 1.6), Color(1, 1, 1, 0.45), 0.09))
		trails.append(_trail(Vector3(0.36 * s, 0, 3.2), Color(1.0, 0.5, 0.15, 0.7), 0.16))

# Traînées : particules laissées dans le monde.
func _trail(pos: Vector3, color: Color, radius: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	mesh.material = m
	particles.mesh = mesh
	particles.position = pos
	particles.local_coords = false
	particles.amount = 60
	particles.lifetime = 0.5
	particles.spread = 3.0
	particles.gravity = Vector3.ZERO
	particles.initial_velocity_min = 0.0
	particles.initial_velocity_max = 0.5
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	particles.color_ramp = fade
	model.add_child(particles)
	return particles

func set_skin(i: int) -> void:
	var skin: Dictionary = SKINS[clampi(i, 0, SKINS.size() - 1)]
	paints.body.albedo_color = skin.body
	paints.accent.albedo_color = skin.accent

func set_effects(quality: int) -> void:
	for t in trails:
		t.emitting = quality >= 2
		t.visible = quality >= 2

func _paint(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := _mat(c, rough, metal)
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.08
	return m

func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var m := _mat(c, 1.0, 0.0)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

func _fuselage(sections: Array, m: Material) -> void:
	var rings := []
	for s in sections:
		var ring := []
		for i in 32:
			var a := TAU * i / 32.0
			ring.append(Vector3(cos(a) * s[1], sin(a) * s[2] + s[3], s[0]))
		rings.append(ring)
	_part(Geo.loft(rings), Vector3.ZERO, m)

# Aile profilée entre deux sections (bord d'attaque arrondi, bord de fuite fin).
func _foil(root_le: Vector3, root_chord: float, tip_le: Vector3, tip_chord: float, thick: float, m: Material) -> void:
	var span := (tip_le - root_le).normalized()
	var up := span.cross(Vector3(0, 0, 1)).normalized()
	var rings := []
	for section in [[root_le, root_chord, thick], [tip_le, tip_chord, thick * 0.45], [tip_le + span * 0.03, tip_chord * 0.9, 0.005]]:
		var le: Vector3 = section[0]
		var chord: float = section[1]
		var t: float = section[2]
		var ring := []
		for i in 24:
			var a := TAU * i / 24.0
			var u := (1.0 - cos(a)) * 0.5
			ring.append(le + Vector3(0, 0, u * chord) + up * (sin(a) * t * (1.0 - u * 0.7)))
		rings.append(ring)
	_part(Geo.loft(rings), Vector3.ZERO, m)

func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _part(mesh: Mesh, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = m
	model.add_child(mi)
	return mi

func _cyl(top: float, bottom: float, h: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 16
	var mi := _part(c, pos, m)
	mi.rotation.x = -PI / 2.0
	return mi

func reset() -> void:
	for t in trails:
		if t.emitting:
			t.restart()
	position = Vector3(0, 12, 0)
	vel = Vector2.ZERO
	model.rotation = Vector3.ZERO
	visible = true

func fly(delta: float, steer: Vector2, speed: float, boost: bool) -> void:
	vel = vel.lerp(steer * Vector2(30.0, 22.0), 1.0 - exp(-7.0 * delta))
	position.x = clampf(position.x + vel.x * delta, -35.0, 35.0)
	position.y = clampf(position.y + vel.y * delta, 1.6, 34.0)
	position.z -= speed * delta
	model.rotation.z = -vel.x / 30.0 * 0.85
	model.rotation.x = vel.y / 22.0 * 0.35
	model.rotation.y = -vel.x / 30.0 * 0.15
	for f in flames:
		f.scale = Vector3(1, (1.9 if boost else 1.0) * randf_range(0.85, 1.15), 1)

# Points de collision : fuselage, nez, deux bouts d'aile (suivent l'inclinaison).
func hit_points() -> Array:
	var right := Vector3(cos(model.rotation.z), sin(model.rotation.z), 0)
	return [
		[position, 0.75],
		[position + Vector3(0, 0, -2.0), 0.4],
		[position + right * 2.2 + Vector3(0, 0, 1.0), 0.3],
		[position - right * 2.2 + Vector3(0, 0, 1.0), 0.3],
	]
