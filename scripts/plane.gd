extends Node3D
# Avion : modèle procédural + pilotage. steer = (-1..1, -1..1), y positif = monter.

var vel := Vector2.ZERO
var model := Node3D.new()
var flames: Array = []

func _ready() -> void:
	add_child(model)
	var body := _mat(Color(0.78, 0.80, 0.84), 0.35, 0.75)
	var dark := _mat(Color(0.10, 0.12, 0.16), 0.5, 0.5)
	var accent := _mat(Color(0.95, 0.38, 0.10), 0.4, 0.3)
	var glass := _mat(Color(0.10, 0.45, 0.60), 0.05, 0.9)
	_cyl(0.42, 0.5, 3.0, Vector3(0, 0, 0.2), body)
	_cyl(0.0, 0.42, 1.5, Vector3(0, 0, -2.05), accent)
	_cyl(0.3, 0.42, 0.5, Vector3(0, 0, 1.95), dark)
	var canopy := _part(SphereMesh.new(), Vector3(0, 0.34, -0.55), glass)
	canopy.scale = Vector3(0.55, 0.42, 1.3)
	for s in [-1.0, 1.0]:
		_wing([Vector3(0.35 * s, 0, -0.6), Vector3(2.7 * s, 0, 0.9), Vector3(2.7 * s, 0, 1.35), Vector3(0.35 * s, 0, 1.2)], body)
		_wing([Vector3(0.3 * s, 0.05, 1.3), Vector3(1.35 * s, 0.05, 2.1), Vector3(1.35 * s, 0.05, 2.35), Vector3(0.3 * s, 0.05, 2.0)], accent)
		_wing([Vector3(0.28 * s, 0.25, 0.9), Vector3(0.75 * s, 1.25, 1.85), Vector3(0.75 * s, 1.25, 2.15), Vector3(0.28 * s, 0.25, 1.9)], accent)
	var fire := _mat(Color(1.0, 0.55, 0.2), 1.0, 0.0)
	fire.emission_enabled = true
	fire.emission = Color(1.0, 0.45, 0.1)
	fire.emission_energy_multiplier = 3.0
	flames.append(_cyl(0.0, 0.27, 1.1, Vector3(0, 0, 2.7), fire))
	flames[0].rotation.x = PI / 2.0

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

func _wing(p: Array, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(p[i])
	st.generate_normals()
	_part(st.commit(), Vector3.ZERO, m)

func reset() -> void:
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
	var f: MeshInstance3D = flames[0]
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
