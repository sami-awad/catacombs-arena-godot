extends Node
## Small pooled 2D sound player. Voices are stolen round-robin and the same
## sound cannot stack faster than 20 ms, so twelve players firing at once
## does not clip.

const IDS := ["pistol", "smg", "shotgun", "rocket", "explosion", "blade", "hit",
	"hurt", "death", "pickup", "jetpack", "click", "round_end", "spawn"]
const POOL := 18
const MIN_GAP := 0.02

var _streams := {}
var _pool: Array[AudioStreamPlayer2D] = []
var _next := 0
var _last := {}
var _clock := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in IDS:
		var p := "res://assets/audio/%s.wav" % id
		if ResourceLoader.exists(p):
			_streams[id] = load(p)
	for i in POOL:
		var ap := AudioStreamPlayer2D.new()
		ap.max_distance = 2400.0
		ap.attenuation = 0.55
		ap.bus = "Master"
		add_child(ap)
		_pool.append(ap)


func _process(delta: float) -> void:
	_clock += delta


func play(id: String, pos = null, db: float = 0.0, pitch_jitter: float = 0.07) -> void:
	var s = _streams.get(id)
	if s == null:
		return
	var last: float = _last.get(id, -10.0)
	if _clock - last < MIN_GAP:
		return
	_last[id] = _clock
	var ap := _pool[_next]
	_next = (_next + 1) % _pool.size()
	ap.stream = s
	if pos is Vector2:
		ap.position = pos
	else:
		ap.position = Vector2.ZERO
	ap.volume_db = db
	ap.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	ap.play()


func loop_stream(id: String):
	var s = _streams.get(id)
	if s == null:
		return null
	var d = s.duplicate()
	if d is AudioStreamWAV:
		d.loop_mode = AudioStreamWAV.LOOP_FORWARD
		d.loop_begin = 0
		d.loop_end = int(d.get_length() * d.mix_rate)
	return d
