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
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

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
	var white := Color(1, 1, 1, 0.55)
	if _stick_id != -1:
		draw_circle(_origin, RADIUS, Color(1, 1, 1, 0.10))
		draw_arc(_origin, RADIUS, 0, TAU, 48, white, 3.0, true)
		draw_circle(_knob, 42.0, white)
	else:
		draw_arc(Vector2(190.0 + _margin(), size.y - 170.0), RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.25), 3.0, true)
	draw_circle(boost_center(), 95.0, Color(1.0, 0.45, 0.1, 0.65 if boost else 0.32))
	var font := ThemeDB.fallback_font
	draw_string(font, boost_center() + Vector2(-60, 11), "BOOST", HORIZONTAL_ALIGNMENT_CENTER, 120, 32)
	var c := pause_center()
	draw_circle(c, 40.0, Color(0, 0, 0, 0.35))
	draw_rect(Rect2(c + Vector2(-14, -16), Vector2(9, 32)), Color.WHITE)
	draw_rect(Rect2(c + Vector2(5, -16), Vector2(9, 32)), Color.WHITE)
