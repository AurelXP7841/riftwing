extends Control
# Contrôles tactiles : joystick flottant (apparaît sous le doigt, partie gauche 65 %),
# gros bouton BOOST à droite, pause en haut à droite. Multi-touch par index.

signal pause_pressed

var steer := Vector2.ZERO
var boost := false
var sensitivity := 1.0
var energy := 1.0
var fever := false
var _time := 0.0
var _glow := GradientTexture2D.new()
var invert_y := false
var _stick_id := -1
var _boost_id := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
const RADIUS := 110.0

func _ready() -> void:
	# Ancres ET offsets : sinon le Control garde une taille nulle et tout sort de l'écran.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	visibility_changed.connect(queue_redraw)
	# Halo doux : dégradé radial blanc vers transparent.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	_glow.gradient = g
	_glow.width = 128
	_glow.height = 128
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)

func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		queue_redraw()

func stick_home() -> Vector2:
	return Vector2(210.0 + _margin(), size.y - 190.0)

func release() -> void:
	_stick_id = -1
	_boost_id = -1
	steer = Vector2.ZERO
	boost = false
	queue_redraw()

# Marges pour encoches et coins arrondis, en coordonnées d'interface.
func _margin() -> float:
	var screen := Vector2(DisplayServer.screen_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if screen.x <= 0.0 or safe.size.x <= 0:
		return 0.0
	return maxf(safe.position.x, screen.x - safe.end.x) * size.x / screen.x

func boost_center() -> Vector2:
	return Vector2(size.x - 170.0 - _margin(), size.y - 170.0)

func pause_center() -> Vector2:
	return Vector2(size.x - 70.0 - _margin(), 70.0)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if event.pressed:
			if p.distance_to(pause_center()) < 60.0:
				pause_pressed.emit()
			elif p.distance_to(boost_center()) < 140.0:
				_boost_id = event.index
				boost = true
			elif p.x < size.x * 0.65 and _stick_id == -1:
				_stick_id = event.index
				_origin = p
				_knob = p
		elif event.index == _stick_id:
			_stick_id = -1
			steer = Vector2.ZERO
		elif event.index == _boost_id:
			_boost_id = -1
			boost = false
		queue_redraw()
	elif event is InputEventScreenDrag and event.index == _stick_id:
		var d: Vector2 = event.position - _origin
		# Le centre suit le pouce s'il dépasse : inverser de direction reste immédiat.
		if d.length() > RADIUS:
			_origin += d - d.limit_length(RADIUS)
			d = d.limit_length(RADIUS)
		_knob = _origin + d
		var v := d / RADIUS * sensitivity
		v.y = v.y if invert_y else -v.y
		steer = v.limit_length(1.0) if v.length() > 0.08 else Vector2.ZERO
		queue_redraw()

func _halo(c: Vector2, r: float, color: Color) -> void:
	draw_texture_rect(_glow, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, color)

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 4.0)
	var cyan := Color(0.25, 0.85, 1.0)
	var pink := Color(1.0, 0.3, 0.65)
	var tone := pink if fever else cyan
	# Joystick : halo, anneaux tournants, chevrons, bille brillante.
	var active := _stick_id != -1
	var base := _origin if active else stick_home()
	var knob := _knob if active else base
	_halo(base, RADIUS * 1.7, Color(tone, 0.22 + (0.12 if active else 0.0)))
	draw_circle(base, RADIUS + 10.0, Color(0.02, 0.06, 0.14, 0.45))
	for k in 3:
		var from := _time * 1.4 + k * TAU / 3.0
		draw_arc(base, RADIUS + 14.0, from, from + 1.5, 24, Color(tone, 0.95), 6.0, true)
	draw_arc(base, RADIUS - 8.0, 0, TAU, 64, Color(1, 1, 1, 0.18), 2.0, true)
	for i in 4:
		var d := Vector2.UP.rotated(i * PI / 2.0)
		var side := d.orthogonal() * 17.0
		var lit := clampf(Vector2(steer.x, -steer.y).dot(d), 0.0, 1.0)
		var tip := base + d * (RADIUS - 14.0 + pulse * 4.0)
		draw_polyline(PackedVector2Array([tip - d * 17.0 + side, tip, tip - d * 17.0 - side]), Color(1, 1, 1, 0.45 + 0.55 * lit), 7.0, true)
	if active and knob.distance_to(base) > 10.0:
		draw_line(base, knob, Color(tone, 0.55), 12.0, true)
	_halo(knob, 100.0, Color(tone, 0.8 if active else 0.45))
	draw_circle(knob, 50.0, tone.darkened(0.35))
	draw_circle(knob, 40.0, tone)
	_halo(knob + Vector2(-13, -15), 30.0, Color(1, 1, 1, 0.9))
	draw_arc(knob, 50.0, 0, TAU, 48, Color.WHITE, 4.0, true)
	# BOOST : bouton à flamme avec jauge d'énergie circulaire.
	var b := boost_center()
	var ready := energy > 0.15
	var fire := Color(1.0, 0.5, 0.08) if ready else Color(0.45, 0.48, 0.55)
	var r := 92.0 * (0.92 if boost else 1.0 + 0.03 * pulse * energy)
	_halo(b, r * (2.0 if boost else 1.6), Color(fire, 0.75 if boost else 0.25 + 0.2 * pulse * energy))
	draw_circle(b, r, fire.darkened(0.45))
	draw_circle(b, r - 10.0, fire)
	_halo(b + Vector2(0, -r * 0.4), r * 0.75, Color(1.0, 0.95, 0.6, 0.65))
	draw_arc(b, r + 16.0, 0, TAU, 72, Color(0.02, 0.06, 0.14, 0.7), 14.0, true)
	if energy > 0.01:
		var gauge := cyan if not fever else pink
		draw_arc(b, r + 16.0, -PI / 2.0, -PI / 2.0 + TAU * energy, 72, gauge, 12.0, true)
		_halo(b + Vector2.from_angle(-PI / 2.0 + TAU * energy) * (r + 16.0), 22.0, Color.WHITE)
	if boost:
		var wave := fmod(_time * 2.2, 1.0)
		draw_arc(b, r + 25.0 + wave * 45.0, 0, TAU, 64, Color(1.0, 0.7, 0.3, 1.0 - wave), 5.0, true)
	# Deux chevrons qui montent.
	for i in 2:
		var y := b.y - 34.0 + i * 24.0 - (fmod(_time * 30.0, 8.0) if boost else 0.0)
		draw_polyline(PackedVector2Array([Vector2(b.x - 28, y + 16), Vector2(b.x, y - 6), Vector2(b.x + 28, y + 16)]), Color.WHITE, 9.0, true)
	var font := ThemeDB.fallback_font
	draw_string_outline(font, b + Vector2(-80, 52), "BOOST", HORIZONTAL_ALIGNMENT_CENTER, 160, 34, 8, Color(0.25, 0.08, 0.0, 0.8))
	draw_string(font, b + Vector2(-80, 52), "BOOST", HORIZONTAL_ALIGNMENT_CENTER, 160, 34)
	# Pause.
	var c := pause_center()
	_halo(c, 75.0, Color(cyan, 0.25))
	draw_circle(c, 44.0, Color(0.02, 0.07, 0.14, 0.7))
	draw_arc(c, 44.0, 0, TAU, 48, cyan, 4.0, true)
	draw_rect(Rect2(c + Vector2(-14, -17), Vector2(9, 34)), Color.WHITE)
	draw_rect(Rect2(c + Vector2(5, -17), Vector2(9, 34)), Color.WHITE)
