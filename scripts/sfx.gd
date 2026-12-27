extends Node
# Sons synthétisés au démarrage : aucun fichier audio.

var engine := AudioStreamPlayer.new()
var ring := AudioStreamPlayer.new()
var hit := AudioStreamPlayer.new()

func _ready() -> void:
	for p in [engine, ring, hit]:
		add_child(p)
	engine.stream = _wave(1.0, func(t: float) -> float: return sin(TAU * 70.0 * t) * 0.25 + sin(TAU * 141.0 * t) * 0.12 + randf_range(-0.12, 0.12), true)
	ring.stream = _wave(0.35, func(t: float) -> float: return sin(TAU * (880.0 if t < 0.1 else 1320.0) * t) * 0.4 * (1.0 - t / 0.35), false)
	hit.stream = _wave(0.6, func(t: float) -> float: return randf_range(-0.7, 0.7) * (1.0 - t / 0.6), false)
	engine.volume_db = -14.0

func _wave(seconds: float, f: Callable, loop: bool) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * seconds)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v: float = f.call(float(i) / rate)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = n
	return s
