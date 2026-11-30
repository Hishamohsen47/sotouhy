extends Node
## Music and sound effects (autoload "Audio"). The files in audio/ are rendered from the web game's own
## procedural synth by tools/render_audio.js, so it's the same maqam music and the same sounds.
##
## Music: song("downtown") plays a track. District tracks have two stems of the same length, "explore" and
## "fight", that play together in sync; set_combat(0..1) crossfades between them like Music.combat on the web.
## Sounds: sfx("hit") plays a sound with a small random pitch change, like rp() on the web.
## Volumes follow Save.settings.music and .sfx (0–100), read every frame so the settings menu works live.

const FADE := 0.8
var _a: AudioStreamPlayer     # explore stem (or the only stem)
var _b: AudioStreamPlayer     # fight stem
var _old: AudioStreamPlayer   # the previous track, fading out
var _old_b: AudioStreamPlayer
var _song := ""
var _combat := 0.0
var _combat_target := 0.0
var _fade_in := 1.0
var _cache := {}
var _pool: Array[AudioStreamPlayer] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_a = _player(); _b = _player(); _old = _player(); _old_b = _player()
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)

func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	add_child(p)
	return p

func _load(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if s is AudioStreamOggVorbis:
		s.loop = path.contains("/music/")
	_cache[path] = s
	return s

func _vol(kind: String) -> float:
	var sv := get_node_or_null("/root/Save")
	return (sv.settings[kind] / 100.0) if sv else 1.0

static func _db(v: float) -> float:
	return linear_to_db(maxf(v, 0.0001))

## play a music track; the same track again does nothing
func song(name: String) -> void:
	if name == _song:
		return
	_song = name
	# the playing track becomes the fading one
	var t := _old; _old = _a; _a = t
	t = _old_b; _old_b = _b; _b = t
	_a.stream = _load("res://audio/music/%s.ogg" % name)
	_b.stream = _load("res://audio/music/%s_fight.ogg" % name)
	_fade_in = 0.0
	_combat = 0.0; _combat_target = 0.0
	if _a.stream:
		_a.play()
	if _b.stream:
		_b.play()   # starts with the explore stem, so the two stay sample-aligned

func stop_music() -> void:
	song("")

## how much fighting is going on (0 calm, 1 full fight)
func set_combat(v: float) -> void:
	_combat_target = clampf(v, 0, 1)

func _process(dt: float) -> void:
	_fade_in = minf(1.0, _fade_in + dt / FADE)
	_combat = move_toward(_combat, _combat_target, dt * 1.2)
	var m := _vol("music")
	var has_b: bool = _b.stream != null
	_a.volume_db = _db(m * _fade_in * (1.0 - _combat if has_b else 1.0))
	_b.volume_db = _db(m * _fade_in * _combat)
	for p in [_old, _old_b]:
		if p.playing:
			p.volume_db = _db(db_to_linear(p.volume_db) - dt / FADE * m)
			if db_to_linear(p.volume_db) <= 0.001:
				p.stop()

## play a sound effect
func sfx(name: String, vol := 1.0, pitch_spread := 0.08) -> void:
	var s := _load("res://audio/sfx/%s.ogg" % name)
	if s == null:
		return
	var p: AudioStreamPlayer = null
	for q in _pool:
		if not q.playing:
			p = q
			break
	if p == null:
		p = _pool[0]
	p.stream = s
	p.pitch_scale = 1.0 + randf_range(-pitch_spread, pitch_spread)
	p.volume_db = _db(_vol("sfx") * vol)
	p.play()
