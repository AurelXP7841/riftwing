extends Node3D
# Vallée : morceaux de terrain générés devant l'avion, eau, forêts, obstacles, anneaux.

const Obstacles = preload("res://scripts/obstacles.gd")
const CHUNK := 120.0
const HALF_W := 190.0

# Réglages par qualité : 0 Bas, 1 Moyen, 2 Haut, 3 Extrême
const Q := [
	{"cell": 8.0, "ahead": 5, "trees": 40, "water": 90, "waves": 6, "clouds": 0},
	{"cell": 5.5, "ahead": 6, "trees": 120, "water": 160, "waves": 14, "clouds": 8},
	{"cell": 3.6, "ahead": 8, "trees": 380, "water": 280, "waves": 30, "clouds": 16},
	{"cell": 2.6, "ahead": 9, "trees": 800, "water": 384, "waves": 48, "clouds": 34},
]
const TEXTURES := ["rock_diff", "rock_nor", "grass_diff", "grass_nor", "snow_diff", "sand_diff"]

var obstacles_lib := Obstacles.new()
var quality := 1
var level := {}
var chunks := {}
var obstacles: Array = []
var rings: Array = []
var noise := FastNoiseLite.new()
var warp := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var terrain_mat := ShaderMaterial.new()
var water_mat := ShaderMaterial.new()
var cloud_mat := ShaderMaterial.new()
var water: MeshInstance3D
var clouds: Array = []
var next_spawn := 0.0
var rings_total := 0
var cur_speed := 0.0
var job := {}
var time := 0.0

func setup(level_data: Dictionary, q: int, seed_value: int) -> void:
	level = level_data
	quality = q
	for c in get_children():
		c.queue_free()
	chunks.clear()
	obstacles.clear()
	rings.clear()
	clouds.clear()
	rings_total = 0
	cur_speed = 0.0
	job = {}
	rng.seed = seed_value
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 4
	noise.frequency = 0.008
	warp.seed = seed_value + 7
	warp.frequency = 0.02
	terrain_mat.shader = load("res://shaders/terrain.gdshader")
	water_mat.shader = load("res://shaders/water.gdshader")
	water_mat.set_shader_parameter("waves", Q[q].waves)
	water_mat.set_shader_parameter("use_mirror", q >= 2)
	water_mat.set_shader_parameter("sky_color", level.fog)
	var textured := true
	for t in TEXTURES:
		var path := "res://assets/%s.jpg" % t
		if ResourceLoader.exists(path):
			terrain_mat.set_shader_parameter(t, load(path))
		else:
			textured = false
	terrain_mat.set_shader_parameter("textured", textured and q > 0)
	cloud_mat.shader = load("res://shaders/cloud.gdshader")
	cloud_mat.set_shader_parameter("tint", level.fog.lerp(Color.WHITE, 0.6))
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALF_W * 2.0, 1100.0)
	plane.subdivide_width = int(Q[q].water * 0.6)
	plane.subdivide_depth = Q[q].water
	water = MeshInstance3D.new()
	water.mesh = plane
	water.material_override = water_mat
	water.layers = 2
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	for i in Q[q].clouds:
		var quad := QuadMesh.new()
		quad.size = Vector2(rng.randf_range(26, 55), rng.randf_range(10, 18))
		var cl := MeshInstance3D.new()
		cl.mesh = quad
		cl.material_override = cloud_mat
		cl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cl.position = Vector3(rng.randf_range(-70, 70), rng.randf_range(36, 70), -rng.randf_range(20, 700))
		add_child(cl)
		clouds.append(cl)
	next_spawn = -190.0
	update_world(0.0, 0.0, true)

func height(x: float, z: float) -> float:
	var wx := x + warp.get_noise_2d(x, z) * 14.0
	var wz := z + warp.get_noise_2d(z, x) * 14.0
	var d := absf(wx) - 37.0
	if d < -3.0:
		return -5.0
	var rise := smoothstep(-3.0, 55.0, d)
	var ridge := noise.get_noise_2d(wx, wz) * 0.5 + 0.5
	return -4.0 + rise * (18.0 + ridge * 68.0) + smoothstep(0.0, 8.0, d) * 3.0

# Un morceau se calcule en plusieurs images (quelques rangées à la fois) pour éviter les saccades.
func _start_chunk(index: int) -> Dictionary:
	var cell: float = Q[quality].cell
	var nz := int(ceil(CHUNK / cell))
	var nx := int(ceil(HALF_W * 2.0 / cell))
	var hs := PackedFloat32Array()
	hs.resize((nx + 3) * (nz + 3))
	return {"index": index, "nx": nx, "nz": nz, "dx": HALF_W * 2.0 / nx, "dz": CHUNK / nz, "row": 0, "hs": hs}

func _step_chunk(rows: int) -> void:
	var w: int = job.nx + 3
	var dx: float = job.dx
	var dz: float = job.dz
	var index: int = job.index
	var z0 := -(index + 1) * CHUNK
	var hs: PackedFloat32Array = job.hs
	var row: int = job.row
	var last := mini(row + rows, job.nz + 3)
	for j in range(row, last):
		for i in w:
			hs[j * w + i] = height(-HALF_W + (i - 1) * dx, z0 + (j - 1) * dz)
	job.hs = hs
	job.row = last
	if last >= job.nz + 3:
		chunks[index] = _finish_chunk()
		job = {}

func _finish_chunk() -> Node3D:
	var nx: int = job.nx
	var nz: int = job.nz
	var dx: float = job.dx
	var dz: float = job.dz
	var hs: PackedFloat32Array = job.hs
	var index: int = job.index
	var z0 := -(index + 1) * CHUNK
	var w := nx + 3
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in nz + 1:
		for i in nx + 1:
			var k := (j + 1) * w + i + 1
			verts.append(Vector3(-HALF_W + i * dx, hs[k], z0 + j * dz))
			normals.append(Vector3((hs[k - 1] - hs[k + 1]) / (2.0 * dx), 1.0, (hs[k - w] - hs[k + w]) / (2.0 * dz)).normalized())
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			var c := a + nx + 1
			idx.append_array(PackedInt32Array([a, a + 1, c, a + 1, c + 1, c]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = terrain_mat
	root.add_child(mi)
	_forest(root, z0)
	add_child(root)
	return root

func _forest(root: Node3D, z0: float) -> void:
	var forest_rng := RandomNumberGenerator.new()
	forest_rng.seed = noise.seed + int(z0)
	var spots: Array = []
	for i in int(Q[quality].trees) * 3:
		if spots.size() >= int(Q[quality].trees):
			break
		var x := forest_rng.randf_range(34.0, 110.0) * (1.0 if forest_rng.randf() < 0.5 else -1.0)
		var z := z0 + forest_rng.randf() * CHUNK
		var h := height(x, z)
		if h > 0.8 and h < 30.0:
			spots.append(Vector3(x, h, z))
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = obstacles_lib.pine_mesh()
	mm.instance_count = spots.size()
	for i in spots.size():
		var s := forest_rng.randf_range(0.6, 1.4)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), spots[i] + Vector3(0, -0.3, 0)))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = obstacles_lib.foliage()
	root.add_child(inst)

func _spawn(z: float) -> void:
	var types: Array = level.types
	var type: String = types[rng.randi() % types.size()]
	var o := obstacles_lib.build(type, z, rng)
	add_child(o.node)
	obstacles.append(o)
	# Anneau bonus entre deux obstacles
	if rng.randf() < 0.55:
		var t := TorusMesh.new()
		t.inner_radius = 2.6
		t.outer_radius = 3.2
		var ring := MeshInstance3D.new()
		ring.mesh = t
		var m := obstacles_lib.mat(Color(1.0, 0.75, 0.15), 0.2, 0.8)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.6, 0.1)
		m.emission_energy_multiplier = 1.8
		ring.material_override = m
		ring.rotation.x = PI / 2.0
		ring.position = Vector3(rng.randf_range(-20, 20), rng.randf_range(5, 22), z + float(level.gap) * 0.5)
		add_child(ring)
		rings.append(ring)
		rings_total += 1

# Retourne le nombre d'obstacles dépassés pendant cette frame.
func update_world(pz: float, delta: float, instant := false) -> int:
	time += delta
	var current := int(floor(-pz / CHUNK))
	var wanted := range(current - 1, current + int(Q[quality].ahead))
	if instant:
		for i in wanted:
			if not chunks.has(i):
				job = _start_chunk(i)
				_step_chunk(100000)
	else:
		if job.is_empty():
			for i in wanted:
				if not chunks.has(i):
					job = _start_chunk(i)
					break
		if not job.is_empty():
			_step_chunk(4)
	for i in chunks.keys():
		if i < current - 1:
			chunks[i].queue_free()
			chunks.erase(i)
	var step := 1100.0 / (int(Q[quality].water) + 1)
	water.position.z = snappedf(pz - 470.0, step)
	var horizon := pz - CHUNK * (int(Q[quality].ahead) - 1.5)
	var end_z := -float(level.length) if float(level.length) > 0.0 else -INF
	while next_spawn > horizon and next_spawn > end_z + 60.0:
		_spawn(next_spawn)
		# Au moins une seconde de réaction, même à très grande vitesse.
		next_spawn -= maxf(float(level.gap), cur_speed * 1.05) * rng.randf_range(0.95, 1.25)
	var passed := 0
	for o in obstacles.duplicate():
		obstacles_lib.animate(o, time)
		if not o.has("done") and o.z > pz + 3.0:
			o["done"] = true
			passed += 1
		if o.z > pz + 40.0:
			o.node.queue_free()
			obstacles.erase(o)
	for r in rings.duplicate():
		if r.position.z > pz + 30.0:
			r.queue_free()
			rings.erase(r)
	for c in clouds:
		if c.position.z > pz + 20.0:
			c.position.z -= 700.0
	return passed

func collides(p: Vector3, r: float) -> bool:
	if absf(p.x) > 24.0 and height(p.x, p.z) > p.y - r * 0.5:
		return true
	for o in obstacles:
		if absf(o.z - p.z) < 14.0 and obstacles_lib.hits(o, p, r):
			return true
	return false

# Nombre d'obstacles frôlés pour la première fois (prise de risque récompensée).
func near_misses(p: Vector3) -> int:
	var count := 0
	for o in obstacles:
		if not o.has("near") and absf(o.z - p.z) < 6.0 and obstacles_lib.hits(o, p, 3.4):
			o["near"] = true
			count += 1
	return count

func collect_rings(prev: Vector3, p: Vector3) -> int:
	var got := 0
	for r in rings.duplicate():
		if prev.z >= r.position.z and p.z < r.position.z:
			if Vector2(p.x - r.position.x, p.y - r.position.y).length() < 3.6:
				got += 1
				r.queue_free()
				rings.erase(r)
	return got
