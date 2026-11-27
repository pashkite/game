extends Node

const BGM_PATHS := {
	"main": "res://assets/audio/bgm/bgm_main.ogg",
	"forge": "res://assets/audio/bgm/bgm_forge.ogg",
	"adventure": "res://assets/audio/bgm/bgm_adventure.ogg",
	"kingdom": "res://assets/audio/bgm/bgm_kingdom.ogg",
}

const SFX_POOL_SIZE: int = 8

var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _active_bgm_player: AudioStreamPlayer
var _current_bgm_key: String = ""
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _last_sfx_ms: Dictionary = {}

func _ready() -> void:
	_bgm_a = AudioStreamPlayer.new()
	_bgm_a.bus = &"BGM"
	add_child(_bgm_a)
	_bgm_b = AudioStreamPlayer.new()
	_bgm_b.bus = &"BGM"
	add_child(_bgm_b)
	_active_bgm_player = _bgm_a

	for _i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_sfx_pool.append(p)

func play_bgm(track_key: String) -> void:
	if track_key == _current_bgm_key and _active_bgm_player.playing:
		return
	var path: String = str(BGM_PATHS.get(track_key, ""))
	if path.is_empty():
		return
	var stream: AudioStream = AssetRegistry.get_audio(path)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_current_bgm_key = track_key
	var next_p: AudioStreamPlayer = _bgm_b if _active_bgm_player == _bgm_a else _bgm_a
	var old_p: AudioStreamPlayer = _active_bgm_player
	next_p.stream = stream
	next_p.volume_db = -24.0
	next_p.play()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(next_p, "volume_db", 0.0, 0.65)
	if old_p.playing:
		tw.tween_property(old_p, "volume_db", -30.0, 0.55)
		tw.chain().tween_callback(old_p.stop)
	_active_bgm_player = next_p

func play_sfx(sfx_name: String, min_interval_ms: int = 45) -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - int(_last_sfx_ms.get(sfx_name, 0)) < min_interval_ms:
		return
	_last_sfx_ms[sfx_name] = now_ms
	var path: String = "res://assets/audio/sfx/%s.wav" % sfx_name
	var stream: AudioStream = AssetRegistry.get_audio(path)
	if stream == null:
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % SFX_POOL_SIZE
	p.stream = stream
	p.play()

func pause_all(paused: bool) -> void:
	_bgm_a.stream_paused = paused
	_bgm_b.stream_paused = paused
