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
	var trunk := mat(Color(0.30, 0.18, 0.10), 1.0)
	var leaf := mat(Color(0.08, 0.27, 0.16), 0.95)
	_add(o.node, cyl_mesh(0.6, 0.9, h * 0.4), Vector3(x, h * 0.2, z - o.z), trunk)
	for i in 3:
		var r := h * (0.24 - i * 0.05)
		_add(o.node, cyl_mesh(0.0, r, h * 0.36), Vector3(x, h * (0.42 + i * 0.22), z - o.z), leaf)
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
		var mi := _add(o.node, cyl_mesh(r * 0.55, r * 1.25, h), Vector3(x, h * 0.5 - 1.0, zz - z), rock)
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
			_add(arm, box_mesh(Vector3(0.9, 9.0, 0.25)), Vector3(0, 4.5, 0), white)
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
		_add(b, s, Vector3.ZERO, mat(colors[rng.randi() % colors.size()], 0.4))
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
