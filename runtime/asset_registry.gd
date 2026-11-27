extends Node

const MAX_CACHE_ENTRIES: int = 160

var _tex_cache: Dictionary = {}
var _lru_keys: Array[String] = []
var _audio_cache: Dictionary = {}

func get_texture(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _tex_cache.has(res_path):
		_lru_keys.erase(res_path)
		_lru_keys.append(res_path)
		return _tex_cache[res_path]
	if not ResourceLoader.exists(res_path):
		return null
	var tex: Resource = ResourceLoader.load(res_path)
	if tex is Texture2D:
		_tex_cache[res_path] = tex
		_lru_keys.append(res_path)
		while _lru_keys.size() > MAX_CACHE_ENTRIES:
			var oldest: String = _lru_keys.pop_front()
			_tex_cache.erase(oldest)
		return tex as Texture2D
	return null

func get_audio(res_path: String) -> AudioStream:
	if res_path.is_empty():
		return null
	if _audio_cache.has(res_path):
		return _audio_cache[res_path]
	if not ResourceLoader.exists(res_path):
		return null
	var st: Resource = ResourceLoader.load(res_path)
	if st is AudioStream:
		_audio_cache[res_path] = st
		return st as AudioStream
	return null

func clear_cache() -> void:
	_tex_cache.clear()
	_lru_keys.clear()
	_audio_cache.clear()

func _exit_tree() -> void:
	clear_cache()
