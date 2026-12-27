extends RefCounted
# Chaque obstacle : {"node": Node3D, "z": float, "cols": Array, + animation}
# Collisions maison (pas de PhysicsServer) :
#   {"t":"box","min":Vector3,"max":Vector3}  {"t":"sph","c":Vector3,"r":float}
#   {"t":"cap","a":Vector3,"b":Vector3,"r":float}   (coordonnées monde)

var _mats := {}
var _meshes := {}

func mat(color: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [color.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]

func _add(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = material
	parent.add_child(mi)
	return mi

# Surface lisse reliant des anneaux de points (même nombre de points par anneau).
static func loft(rings: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var n: int = rings[0].size()
	for ring in rings:
		for p in ring:
			st.add_vertex(p)
	for j in rings.size() - 1:
		for i in n:
			var a: int = j * n + i
			var b: int = j * n + (i + 1) % n
			for k in [a, b, a + n, b, b + n, a + n]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()

static func ring_y(y: float, radius: float, n: int, jitter := 0.0, seed_value := 0) -> Array:
	var out := []
	for i in n:
		var a := TAU * i / n
		var r := radius * (1.0 + jitter * sin(i * 12.9898 + seed_value * 78.233))
		out.append(Vector3(cos(a) * r, y, sin(a) * r))
	return out

# Sapin à étages déchiquetés, hauteur 7, base à y = 0.
func pine_mesh() -> ArrayMesh:
	if not _meshes.has("pine"):
		var profile := [[0.0, 0.25], [1.1, 0.25], [1.15, 2.1], [2.5, 0.8], [2.55, 1.75], [3.9, 0.65], [3.95, 1.35], [5.3, 0.45], [5.35, 0.9], [7.0, 0.02]]
		var rings := []
		for i in profile.size():
			var radius: float = profile[i][1]
			rings.append(ring_y(profile[i][0], radius, 14, 0.22 if radius > 0.7 else 0.0, i))
		_meshes["pine"] = loft(rings)
	return _meshes["pine"]

func foliage() -> StandardMaterial3D:
	var m := mat(Color(0.06, 0.24, 0.12), 0.85)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# Piton rocheux bosselé.
func rock_mesh(r: float, h: float, seed_value: int) -> ArrayMesh:
	var rings := []
	for j in 10:
		var f := j / 9.0
		rings.append(ring_y((f - 0.5) * h, r * lerpf(1.3, 0.35, f), 16, 0.18, seed_value + j))
	rings.append(ring_y(h * 0.52, 0.05, 16))
	return loft(rings)

func box_mesh(size: Vector3) -> BoxMesh:
	var key := "b%s" % size
	if not _meshes.has(key):
		var m := BoxMesh.new()
		m.size = size
		_meshes[key] = m
	return _meshes[key]

func cyl_mesh(top: float, bottom: float, h: float) -> CylinderMesh:
	var key := "c%s_%s_%s" % [top, bottom, h]
	if not _meshes.has(key):
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = h
		m.radial_segments = 10
		m.rings = 1
		_meshes[key] = m
	return _meshes[key]

func _box(o: Dictionary, center: Vector3, size: Vector3, material: Material) -> void:
	_add(o.node, box_mesh(size), center - o.node.position, material)
	o.cols.append({"t": "box", "min": center - size * 0.5, "max": center + size * 0.5})

func build(type: String, z: float, rng: RandomNumberGenerator) -> Dictionary:
	var node := Node3D.new()
	node.position = Vector3(0, 0, z)
	var o := {"node": node, "z": z, "cols": [], "type": type, "rotors": [], "bobs": []}
	match type:
		"bridge": _bridge(o, z, rng)
		"cables": _cables(o, z, rng)
		"trees": _trees(o, z, rng)
		"rocks": _rocks(o, z, rng)
		"arch": _arch(o, z, rng)
		"turbine": _turbine(o, z, rng)
		"balloons": _balloons(o, z, rng)
	return o

func _bridge(o: Dictionary, z: float, rng: RandomNumberGenerator) -> void:
	var h := rng.randf_range(10.0, 17.0)
	var p := rng.randf_range(10.0, 17.0)
	var stone := mat(Color(0.55, 0.50, 0.45), 0.9)
	var deck := mat(Color(0.36, 0.20, 0.16), 0.7, 0.1)
	_box(o, Vector3(0, h, z), Vector3(84, 1.8, 6), deck)
	for x in [-p, p]:
		_box(o, Vector3(x, h * 0.5 - 1.0, z), Vector3(2.6, h + 2.0, 3.5), stone)
	for x in [-p, p]:
		_add(o.node, box_mesh(Vector3(4.2, 1.0, 5.0)), Vector3(x, h - 1.3, 0), stone)
		_add(o.node, box_mesh(Vector3(4.4, 1.6, 5.4)), Vector3(x, 0.4, 0), stone)
	var lamp := mat(Color(1.0, 0.75, 0.35), 0.4)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.65, 0.25)
	lamp.emission_energy_multiplier = 2.5
	for i in range(-20, 20):
		var brace := _add(o.node, box_mesh(Vector3(0.2, 2.0, 0.2)), Vector3(i * 2.0 + 1.0, h - 1.5, 2.6), deck)
		brace.rotation.z = 0.8 if i % 2 == 0 else -0.8
	_add(o.node, box_mesh(Vector3(84, 0.25, 0.25)), Vector3(0, h - 2.2, 2.6), deck)
	for i in range(-3, 4):
		_add(o.node, box_mesh(Vector3(0.5, 0.5, 0.5)), Vector3(i * 12.0, h + 2.6, 2.8), lamp)
	for i in range(-6, 7):
		_add(o.node, box_mesh(Vector3(0.3, 1.4, 0.3)), Vector3(i * 6.0, h + 1.5, 2.8), deck)
	_add(o.node, box_mesh(Vector3(84, 0.25, 0.25)), Vector3(0, h + 2.2, 2.8), deck)

func _cables(o: Dictionary, z: float, rng: RandomNumberGenerator) -> void:
	# Pont suspendu : pylônes hauts + tablier bas, on passe entre les pylônes.
	var h := rng.randf_range(5.0, 7.0)
	var p := rng.randf_range(11.0, 15.0)
	var cx := rng.randf_range(-9.0, 9.0)
	var red := mat(Color(0.75, 0.22, 0.12), 0.45, 0.4)
	_box(o, Vector3(0, h, z), Vector3(84, 1.2, 5), red)
	for side in [-1.0, 1.0]:
		var x: float = cx + p * side
		_box(o, Vector3(x, 16, z), Vector3(2.0, 34, 2.0), red)
		for k in range(1, 7):
			var xx: float = x + side * k * 3.2
			var top := 31.0 - k * 3.6
			if top > h + 1.0:
				_box(o, Vector3(xx, (top + h) * 0.5, z), Vector3(0.35, top - h, 0.35), red)

func _pine(o: Dictionary, x: float, z: float, h: float) -> void:
	var pine := _add(o.node, pine_mesh(), Vector3(x, 0, z - o.z), foliage())
	pine.scale = Vector3.ONE * (h / 7.0)
	pine.rotation.y = fmod(x * 7.3, TAU)
	var w := h * 0.17
	o.cols.append({"t": "box", "min": Vector3(x - w, 0, z - w), "max": Vector3(x + w, h * 0.65, z + w)})
	o.cols.append({"t": "cap", "a": Vector3(x, h * 0.6, z), "b": Vector3(x, h * 0.95, z), "r": h * 0.06})

func _trees(o: Dictionary, z: float, rng: RandomNumberGenerator) -> void:
	var sand := mat(Color(0.62, 0.53, 0.36), 1.0)
	var first := rng.randf_range(-20.0, 20.0)
	var spots := [first]
	if rng.randf() < 0.6:
		spots.append(first - 24.0 if first > 0.0 else first + 24.0)
	for cx in spots:
		_add(o.node, cyl_mesh(6.0, 8.0, 2.0), Vector3(cx, 0.0, 0), sand)
		for i in rng.randi_range(2, 3):
			_pine(o, cx + (i - 1) * 3.6, z + rng.randf_range(-2.5, 2.5), rng.randf_range(12.0, 23.0))

func _rocks(o: Dictionary, z: float, rng: RandomNumberGenerator) -> void:
	var rock := mat(Color(0.38, 0.33, 0.30), 0.95)
	var x := rng.randf_range(-24.0, -10.0)
	for i in 3:
		var h := rng.randf_range(10.0, 28.0)
		var r := rng.randf_range(2.0, 3.6)
		var zz := z + rng.randf_range(-4.0, 4.0)
		var mi := _add(o.node, rock_mesh(r, h, rng.randi() % 100), Vector3(x, h * 0.5 - 1.0, zz - z), rock)
		mi.rotation.y = rng.randf() * TAU
		o.cols.append({"t": "cap", "a": Vector3(x, 0, zz), "b": Vector3(x, h - 2.0, zz), "r": r * 0.8})
		x += rng.randf_range(14.0, 19.0)

func _arch(o: Dictionary, z: float, rng: RandomNumberGenerator) -> void:
	var rock := mat(Color(0.52, 0.34, 0.24), 0.95)
	var cx := rng.randf_range(-12.0, 12.0)
	var cy := rng.randf_range(9.0, 15.0)
	var hw := 9.0
	var hh := 6.5
	var top := 26.0
	var left := cx - hw
	var right := cx + hw
	_box(o, Vector3((-42.0 + left) * 0.5, top * 0.5 - 1.0, z), Vector3(left + 42.0, top + 2.0, 4), rock)
	_box(o, Vector3((42.0 + right) * 0.5, top * 0.5 - 1.0, z), Vector3(42.0 - right, top + 2.0, 4), rock)
	_box(o, Vector3(cx, (top + cy + hh) * 0.5, z), Vector3(hw * 2.0, top - cy - hh, 4), rock)
	_box(o, Vector3(cx, (cy - hh) * 0.5 - 1.0, z), Vector3(hw * 2.0, cy - hh + 2.0, 4), rock)

func _turbine(o: Dictionary, z: float, rng: RandomNumberGenerator) -> void:
	var white := mat(Color(0.88, 0.89, 0.92), 0.35, 0.2)
	var first := rng.randf_range(-20.0, 20.0)
	var spots := [first]
	if rng.randf() < 0.5:
		spots.append(first - 26.0 if first > 0.0 else first + 26.0)
	for x in spots:
		var h := rng.randf_range(13.0, 19.0)
		_add(o.node, cyl_mesh(0.6, 1.3, h), Vector3(x, h * 0.5, 0), white)
		o.cols.append({"t": "cap", "a": Vector3(x, 0, z), "b": Vector3(x, h, z), "r": 1.0})
		var rotor := Node3D.new()
		rotor.position = Vector3(x, h, 1.6)
		o.node.add_child(rotor)
		for i in 3:
			var arm := Node3D.new()
			arm.rotation.z = TAU * i / 3.0
			rotor.add_child(arm)
			var blade := _add(arm, cyl_mesh(0.12, 0.65, 9.0), Vector3(0, 4.5, 0), white)
			blade.scale.z = 0.25
		o.rotors.append({"node": rotor, "speed": rng.randf_range(0.8, 1.5), "len": 9.0})

func _balloons(o: Dictionary, z: float, rng: RandomNumberGenerator) -> void:
	var colors := [Color(0.9, 0.2, 0.2), Color(1.0, 0.7, 0.1), Color(0.2, 0.5, 0.9), Color(0.6, 0.25, 0.7)]
	var x := rng.randf_range(-25.0, -16.0)
	for i in 3:
		var y := rng.randf_range(8.0, 24.0)
		var b := Node3D.new()
		b.position = Vector3(x, y, rng.randf_range(-5.0, 5.0))
		o.node.add_child(b)
		var s := SphereMesh.new()
		s.radius = 3.4
		s.height = 7.6
		s.radial_segments = 48
		s.rings = 24
		_add(b, s, Vector3.ZERO, mat(colors[rng.randi() % colors.size()], 0.3, 0.1))
		for k in 4:
			var stripe := _add(b, s, Vector3.ZERO, mat(Color(0.95, 0.92, 0.85), 0.3, 0.1))
			stripe.scale = Vector3(1.012, 1.004, 0.16)
			stripe.rotation.y = k * PI / 4.0
		for dx in [-0.7, 0.7]:
			_add(b, box_mesh(Vector3(0.08, 2.0, 0.08)), Vector3(dx, -4.2, 0), mat(Color(0.2, 0.15, 0.1), 1.0))
		_add(b, box_mesh(Vector3(1.6, 1.2, 1.6)), Vector3(0, -5.4, 0), mat(Color(0.35, 0.22, 0.12), 1.0))
		var col := {"t": "sph", "c": b.position + Vector3(0, 0, z), "r": 3.3}
		o.cols.append(col)
		o.bobs.append({"node": b, "col": col, "y": y, "phase": rng.randf() * TAU})
		x += rng.randf_range(17.0, 23.0)

func animate(o: Dictionary, t: float) -> void:
	for r in o.rotors:
		r.node.rotation.z = t * r.speed
	for b in o.bobs:
		b.node.position.y = b.y + sin(t * 1.3 + b.phase) * 3.0
		b.col.c.y = b.node.position.y

static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	return p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b))

func hits(o: Dictionary, p: Vector3, r: float) -> bool:
	for c in o.cols:
		if c.t == "box":
			if p.distance_squared_to(p.clamp(c.min, c.max)) < r * r:
				return true
		elif c.t == "sph":
			if p.distance_to(c.c) < r + c.r:
				return true
		elif _seg_dist(p, c.a, c.b) < r + c.r:
			return true
	for rot in o.rotors:
		var hub: Vector3 = o.node.position + rot.node.position
		for i in 3:
			var a: float = rot.node.rotation.z + TAU * i / 3.0
			var tip: Vector3 = hub + Vector3(-sin(a), cos(a), 0) * rot.len
			if _seg_dist(p, hub, tip) < r + 0.45:
				return true
	return false
