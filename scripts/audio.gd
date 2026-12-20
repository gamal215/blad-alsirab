extends Node



var music: AudioStreamPlayer
var narration: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []
var _next: = 0
var _cache: = {}

const MUSIC_PATH: = "res://audio/ambient.ogg"
const NARRATION_PATH: = "res://audio/narration.ogg"
const SFX: = {
	"swing": "res://audio/sfx_swing.ogg", 
	"hit": "res://audio/sfx_hit.ogg", 
	"step": "res://audio/sfx_step.ogg", 
	"coin": "res://audio/sfx_coin.ogg", 
	"ui": "res://audio/sfx_ui.ogg", 
	"roar": "res://audio/sfx_roar.ogg", 
	"hoof": "res://audio/sfx_hoof.ogg", 
	"hurt": "res://audio/sfx_hurt.ogg", 
}

func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	music = AudioStreamPlayer.new()
	music.name = "Music"
	music.volume_db = -14.0
	add_child(music)
	narration = AudioStreamPlayer.new()
	narration.name = "Narration"
	narration.volume_db = 0.0
	add_child(narration)
	for i in 10:
		var p: = AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_pool.append(p)
	if ResourceLoader.exists(MUSIC_PATH):
		var s = load(MUSIC_PATH)
		if s is AudioStreamOggVorbis:
			s.loop = true
		elif s is AudioStreamWAV:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		music.stream = s
		music.play()

func apply_volume(v: float) -> void :
	var db: = linear_to_db(clampf(v, 0.0, 1.0))
	AudioServer.set_bus_volume_db(0, db)

func play_sfx(key: String, pitch: = 1.0, db: = -8.0) -> void :
	var path: String = SFX.get(key, "")
	if path == "" or not ResourceLoader.exists(path):
		return
	if not _cache.has(path):
		_cache[path] = load(path)
	var p: = _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _cache[path]
	p.pitch_scale = clampf(pitch, 0.4, 2.4)
	p.volume_db = db
	p.play()

func has_narration() -> bool:
	return ResourceLoader.exists(NARRATION_PATH)

func narration_length() -> float:
	if not has_narration():
		return 0.0
	var s = load(NARRATION_PATH)
	if s == null:
		return 0.0
	return s.get_length()

func play_narration() -> bool:
	if not has_narration():
		return false
	if _cache.has(NARRATION_PATH):
		narration.stream = _cache[NARRATION_PATH]
	else:
		narration.stream = load(NARRATION_PATH)
		_cache[NARRATION_PATH] = narration.stream
	narration.play()
	return true

func stop_narration() -> void :
	narration.stop()

func duck_music(on: bool) -> void :
	music.volume_db = -26.0 if on else -14.0
