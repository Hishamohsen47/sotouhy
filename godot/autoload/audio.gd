extends Node
## Music and sound effects (autoload "Audio"). The files in audio/ are rendered from the web game's own
## procedural synth by tools/render_audio.js, so it's the same maqam music and the same sounds.
##
## Music: song("downtown") plays a track. District tracks have two stems of the same length, "explore" and
## "fight", that play together in sync; set_combat(0..1) crossfades between them like Music.combat on the web.
## Sounds: sfx("hit") plays a sound with a small random pitch change, like rp() on the web.
## Volumes follow Save.settings.music and .sfx (0–100), read every frame so the settings menu works live.
##
## Buses (made in code): "Music" has a low-pass filter that muffles the music indoors (3200 Hz) and underground
## (950 Hz) like G.room on the web; "SFX" has a reverb that is dry on the roofs, a little roomy indoors and
## echoes underground (Godot only). set_room("roof"|"in"|"under") picks them; both glide over about a second.

const FADE := 0.8

## Teta's radio (STATIONS, STATION_EN/AR and DJ on the web). "auto" plays each district's own theme with its
## fight stem; every other station is one track (audio/music/st_<id>.ogg) that plays in every district.
const STATIONS := ["auto", "cassette", "mawwal", "pop90", "tarab", "shaabi", "mahraganat", "takht", "sufi", "signal", "afareet"]
const SignalMusic = preload("res://autoload/signal_music.gd")
const STATION_NAME := {
	"auto": ["Auto", "أوتوماتيك"], "cassette": ["Radio Zahma", "إذاعة الزحمة"], "mawwal": ["Mawwal FM", "موّال إف إم"],
	"pop90": ["Nostalgia 90", "نوستالجيا ٩٠"], "tarab": ["Sahrat Tarab", "سهرة طرب"], "shaabi": ["Sha'bi", "شعبي"],
	"mahraganat": ["Mahraganat", "مهرجانات"], "takht": ["Takht", "تخت"], "sufi": ["Hadra Nights", "ليالي الحضرة"],
	"signal": ["Between Roofs", "بين السطوح"], "afareet": ["Afareet Radio", "إذاعة العفاريت"]}
const DJ := {
	"auto": ["Teta's radio finds the right station for every district.", "راديو تيتا بيلاقي المحطة المناسبة لكل منطقة."],
	"cassette": ["Radio Zahma: a tape from the taxi glovebox. Traffic's crawling, the org isn't.", "إذاعة الزحمة: شريط من درج التاكسي. العربيات واقفة، بس الأورج ماشي."],
	"mawwal": ["Mawwal FM: first the mawwal, slow and sweet. Then the tabla comes in.", "موّال إف إم: الأول الموّال، على مهله. وبعدين الطبلة تدخل."],
	"pop90": ["Nostalgia 90: straight from the Walkman days. Turn it up!", "نوستالجيا ٩٠: من أيام الووكمان والكاسيت. علّي الصوت!"],
	"tarab": ["Sahrat Tarab: it's late, the violins are doing the talking. Allah!", "سهرة طرب: الوقت اتأخر، والكمنجات هي اللي بتتكلم. الله!"],
	"shaabi": ["Sha'bi tonight: accordion, tabla and a street wedding two roofs over.", "شعبي الليلة: أكورديون وطبلة وفرح في الشارع على بعد سطحين."],
	"mahraganat": ["Mahraganat: the 808 is loud and the neighbours have given up.", "مهرجانات: الـ٨٠٨ عالي والجيران استسلموا."],
	"takht": ["Takht: oud, ney and a maqsum rhythm, like a café in the old city.", "تخت: عود وناي وإيقاع مقسوم، زي قهوة في البلد القديمة."],
	"sufi": ["Hadra Nights: the ney breathes, the daf keeps turning, and the whole roof starts to sway.", "ليالي الحضرة: الناي بيتنفّس، والدف بيلف، والسطح كله بيتمايل."],
	"signal": ["Between Roofs: a Bayati tune from Salma's rooftop station.", "بين السطوح: لحن بياتي من محطة سلمى فوق السطح."],
	"afareet": ["If you hear pigeons at midnight, count the wings before you count the birds.", "لو سمعت حمام نص الليل، عدّ الجناحات قبل ما تعدّ الحمام."]}
const DISTRICT_SONGS := ["downtown", "islamic", "zamalek", "giza", "maadi", "helwan", "shobak", "shobak", "helwan", "maadi", "helwan", "zamalek", "giza", "shobak"]
var _district := -1   # the district whose music is playing, or -1 (title, kiosk, boss)
var _a: AudioStreamPlayer     # explore stem (or the only stem)
var _b: AudioStreamPlayer     # fight stem
var _old: AudioStreamPlayer   # the previous track, fading out
var _old_b: AudioStreamPlayer
var _song := ""
var _song_request := 0
var _combat := 0.0
var _combat_target := 0.0
var _fade_in := 1.0
var _cache := {}
var _pool: Array[AudioStreamPlayer] = []
var _voice_cursor := 0
var _sfx_gain := -1.0
var _lp: AudioEffectLowPassFilter
var _verb: AudioEffectReverb
var _room := "roof"
var _cut := 18000.0
var _wet := 0.0
const ROOM_CUT := {"roof": 18000.0, "in": 3200.0, "under": 950.0}
const ROOM_WET := {"roof": 0.0, "in": 0.12, "under": 0.3}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	_a = _player(); _b = _player(); _old = _player(); _old_b = _player()
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)

func _make_buses() -> void:
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
		_lp = AudioEffectLowPassFilter.new()
		_lp.cutoff_hz = 18000.0
		AudioServer.add_bus_effect(AudioServer.bus_count - 1, _lp)
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")
		_verb = AudioEffectReverb.new()
		_verb.room_size = 0.55; _verb.damping = 0.6; _verb.dry = 1.0; _verb.wet = 0.0; _verb.predelay_msec = 40.0
		AudioServer.add_bus_effect(AudioServer.bus_count - 1, _verb)

## the kind of room Sotouhy is in ("roof", "in" or "under")
func set_room(kind: String) -> void:
	_room = kind if ROOM_CUT.has(kind) else "roof"

func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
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
	return clampf(sv.settings[kind] / 100.0, 0.0, 1.0) if sv else 1.0

static func _db(v: float) -> float:
	return linear_to_db(maxf(v, 0.0001))

## play a music track; the same track again does nothing
func song(name: String) -> void:
	if not (name in DISTRICT_SONGS or name.begins_with("st_")):
		_district = -1   # title, kiosk or boss: the station doesn't apply
	if name in ["title", "menu_theme", "kiosk", "broadcast_reprise"]:
		set_room("roof")
	if name == _song:
		return
	_song = name
	_song_request += 1
	if OS.has_feature("pages_music") and not name.is_empty() and not _generated_song(name):
		_request_pages_song(name, _song_request)
		return
	_start_song(name)

## Build the same waveform silently while the startup poster covers the world.
func prepare_menu_theme() -> void:
	_generated_track("menu_theme")

func _generated_track(name: String) -> AudioStreamWAV:
	if not _cache.has(name):
		_cache[name] = SignalMusic.render(name == "broadcast_reprise", name == "menu_theme", name == "st_afareet")
	return _cache[name]

func _start_song(name: String, explore: AudioStream = null, fight: AudioStream = null) -> void:
	# the playing track becomes the fading one
	var t := _old; _old = _a; _a = t
	t = _old_b; _old_b = _b; _b = t
	if _generated_song(name):
		_a.stream = _generated_track(name)
		_b.stream = null
	elif OS.has_feature("pages_music"):
		_a.stream = explore
		_b.stream = fight
	else:
		_a.stream = _load("res://audio/music/%s.ogg" % name)
		_b.stream = _load("res://audio/music/%s_fight.ogg" % name)
	_fade_in = 0.0
	_combat = 0.0; _combat_target = 0.0
	if _a.stream:
		_a.play()
	if _b.stream:
		_b.play()   # starts with the explore stem, so the two stay sample-aligned

static func _generated_song(name: String) -> bool:
	return name in ["st_signal", "broadcast_reprise", "menu_theme", "st_afareet"]

func _request_pages_song(name: String, generation: int) -> void:
	var music_root: String = str(JavaScriptBridge.eval("new URL('music/', document.baseURI).href"))
	var has_fight := name in DISTRICT_SONGS or name == "ramadan"
	var request := {generation = generation, name = name, pending = 2 if has_fight else 1, explore = null, fight = null}
	_fetch_pages_stem(music_root + name + ".ogg", request, "explore")
	if has_fight:
		_fetch_pages_stem(music_root + name + "_fight.ogg", request, "fight")

func _fetch_pages_stem(url: String, request: Dictionary, stem: String) -> void:
	var download := HTTPRequest.new()
	download.timeout = 15.0
	add_child(download)
	download.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		download.queue_free()
		var stream: AudioStreamOggVorbis
		if request.generation == _song_request and result == HTTPRequest.RESULT_SUCCESS and code == 200:
			stream = AudioStreamOggVorbis.load_from_buffer(body)
			if stream:
				stream.loop = true
		_finish_pages_stem(request, stem, stream)
	, CONNECT_ONE_SHOT)
	if download.request(url) != OK:
		download.queue_free()
		_finish_pages_stem(request, stem, null)

func _finish_pages_stem(request: Dictionary, stem: String, stream: AudioStream) -> void:
	if request.generation != _song_request:
		return
	request[stem] = stream
	request.pending -= 1
	if request.pending == 0:
		_start_song(request.name, request.explore, request.fight if request.explore != null else null)

## the current station id (saved in the settings)
func station() -> String:
	var sv := get_node_or_null("/root/Save")
	var s: String = sv.settings.get("station", "auto") if sv else "auto"
	return s if s in STATIONS else "auto"

## a district's music on the current station
func district_song(di: int) -> void:
	_district = di
	var st := station()
	if st in ["signal", "afareet"]:
		song("st_" + st)
		return
	song(DISTRICT_SONGS[di] if st == "auto" or (not OS.has_feature("pages_music") and not ResourceLoader.exists("res://audio/music/st_%s.ogg" % st)) else "st_" + st)

## the next station (N or L3 while playing); returns the new station id
func next_station() -> String:
	var st: String = STATIONS[(STATIONS.find(station()) + 1) % STATIONS.size()]
	var sv := get_node_or_null("/root/Save")
	if sv:
		sv.settings.station = st
		sv.save_settings()
	if _district >= 0:
		district_song(_district)
	return st

func stop_music() -> void:
	song("")

## how much fighting is going on (0 calm, 1 full fight)
func set_combat(v: float) -> void:
	_combat_target = clampf(v, 0, 1)

func _process(dt: float) -> void:
	_fade_in = minf(1.0, _fade_in + dt / FADE)
	_combat = move_toward(_combat, _combat_target, dt * 1.2)
	var k := 1.0 - exp(-dt / 0.35)   # setTargetAtTime(…, 0.35) on the web
	_cut = lerpf(_cut, ROOM_CUT[_room], k)
	_wet = lerpf(_wet, ROOM_WET[_room], k)
	if _lp:
		_lp.cutoff_hz = _cut
	if _verb:
		_verb.wet = _wet
	var sfx_gain := _vol("sfx")
	if not is_equal_approx(sfx_gain, _sfx_gain):
		_sfx_gain = sfx_gain
		var bus := AudioServer.get_bus_index("SFX")
		AudioServer.set_bus_mute(bus, is_zero_approx(sfx_gain))
		AudioServer.set_bus_volume_db(bus, _db(sfx_gain))
	var m := _vol("music")
	var has_b: bool = _b.stream != null
	_a.volume_db = _db(m * _fade_in * (1.0 - _combat if has_b else 1.0))
	_b.volume_db = _db(m * _fade_in * _combat)
	for p in [_old, _old_b]:
		if p.playing:
			var gain := minf(m, move_toward(db_to_linear(p.volume_db), 0.0, dt / FADE))
			p.volume_db = _db(gain)
			if gain <= 0.001:
				p.stop()

## play a sound effect
func sfx(name: String, vol := 1.0, pitch_spread := 0.08) -> void:
	if _vol("sfx") <= 0.0:
		return
	var path := "res://audio/sfx/%s.ogg" % name
	if name in ["teasip", "coinchime", "bosswake", "wingbeat", "ticket_snap"]:
		path = "res://audio/sfx/%s.wav" % name
	var s := _load(path)
	if s == null:
		return
	var p: AudioStreamPlayer = null
	for q in _pool:
		if not q.playing:
			p = q
			break
	if p == null:
		p = _pool[_voice_cursor]
		_voice_cursor = (_voice_cursor + 1) % _pool.size()
	p.stream = s
	p.pitch_scale = 1.0 + randf_range(-pitch_spread, pitch_spread)
	p.volume_db = _db(clampf(vol, 0.0, 1.0))
	p.play()
