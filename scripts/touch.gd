extends Control
# Contrôles tactiles : joystick flottant (apparaît sous le doigt, partie gauche 65 %),
# gros bouton BOOST à droite, pause en haut à droite. Multi-touch par index.

signal pause_pressed

var steer := Vector2.ZERO
var boost := false
var sensitivity := 1.0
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

func _draw() -> void:
	var line := Color(1, 1, 1, 0.85)
	var active := _stick_id != -1
	var base := _origin if active else stick_home()
	var knob := _knob if active else base
	draw_circle(base, RADIUS + 14.0, Color(0.02, 0.07, 0.13, 0.42))
	draw_arc(base, RADIUS + 14.0, 0, TAU, 64, line, 4.0, true)
	for i in 4:
		var d := Vector2.UP.rotated(i * PI / 2.0)
		var side := d.orthogonal() * 16.0
		var tip := base + d * (RADIUS - 6.0)
		draw_colored_polygon(PackedVector2Array([tip, tip - d * 22.0 + side, tip - d * 22.0 - side]), line)
	draw_circle(knob, 52.0, Color(0.55, 0.85, 1.0, 0.9 if active else 0.6))
	draw_arc(knob, 52.0, 0, TAU, 40, Color.WHITE, 4.0, true)
	var b := boost_center()
	draw_circle(b, 100.0, Color(1.0, 0.45, 0.08, 0.92 if boost else 0.6))
	draw_arc(b, 100.0, 0, TAU, 64, Color.WHITE, 5.0, true)
	var font := ThemeDB.fallback_font
	draw_string(font, b + Vector2(-80, 13), "BOOST", HORIZONTAL_ALIGNMENT_CENTER, 160, 38)
	var c := pause_center()
	draw_circle(c, 46.0, Color(0.02, 0.07, 0.13, 0.6))
	draw_arc(c, 46.0, 0, TAU, 40, line, 3.0, true)
	draw_rect(Rect2(c + Vector2(-15, -18), Vector2(10, 36)), Color.WHITE)
	draw_rect(Rect2(c + Vector2(5, -18), Vector2(10, 36)), Color.WHITE)
