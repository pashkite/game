class_name Loc
extends RefCounted

const BigNumberScript = preload("res://core/foundation/big_number.gd")

var _locale: String = "ko"
var _tables: Dictionary = {
	"ko": {},
	"en": {},
}
var _tr_resources: Dictionary = {
	"ko": [],
	"en": [],
}

func set_locale(locale: String) -> void:
	var norm: String = locale.to_lower()
	if norm.begins_with("en"):
		_locale = "en"
	else:
		_locale = "ko"

func get_locale() -> String:
	return _locale

func add_entry(key: String, ko_text: String, en_text: String) -> void:
	_tables["ko"][key] = ko_text
	_tables["en"][key] = en_text

func _lookup_in_locale(loc_name: String, key: String) -> String:
	var tbl: Dictionary = _tables.get(loc_name, {})
	if tbl.has(key) and not str(tbl[key]).is_empty():
		return str(tbl[key])
	for tr_obj in _tr_resources.get(loc_name, []):
		var msg: String = str((tr_obj as Translation).get_message(key))
		if not msg.is_empty():
			return msg
	return ""

func has_key(key: String, locale: String = "") -> bool:
	var loc_name: String = _locale if locale.is_empty() else locale
	return not _lookup_in_locale(loc_name, key).is_empty()

func get_all_keys(locale: String = "ko") -> Array[String]:
	var out: Array[String] = []
	if not _tables.has(locale):
		return out
	for k in (_tables[locale] as Dictionary).keys():
		out.append(str(k))
	return out

func load_csv(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var is_header: bool = true
	var key_idx: int = 0
	var ko_idx: int = 1
	var en_idx: int = 2
	while not f.eof_reached():
		var row: PackedStringArray = f.get_csv_line()
		if row.is_empty() or (row.size() == 1 and row[0].strip_edges().is_empty()):
			continue
		if is_header:
			is_header = false
			for i in range(row.size()):
				var col: String = row[i].strip_edges().to_lower()
				if col == "keys" or col == "key":
					key_idx = i
				elif col == "ko":
					ko_idx = i
				elif col == "en":
					en_idx = i
			continue
		if row.size() <= key_idx:
			continue
		var key: String = row[key_idx].strip_edges()
		if key.is_empty():
			continue
		var ko_val: String = row[ko_idx] if ko_idx < row.size() else ""
		var en_val: String = row[en_idx] if en_idx < row.size() else ""
		_tables["ko"][key] = ko_val
		_tables["en"][key] = en_val
	f.close()
	return true

const DEFAULT_LOC_STEMS := [
	"ui",
	"items",
	"world",
	"augments",
	"quests",
	"narrative",
]

func load_translation_resource(path: String, locale_code: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var res: Resource = ResourceLoader.load(path)
	if res is Translation:
		if not _tr_resources.has(locale_code):
			_tr_resources[locale_code] = []
		(_tr_resources[locale_code] as Array).append(res)
		return true
	return false

func load_directory(dir_path: String) -> int:
	var loaded_stems: Dictionary = {}
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir != null:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir() and file_name.ends_with(".csv"):
				if load_csv(dir_path.path_join(file_name)):
					loaded_stems[file_name.get_basename()] = true
			file_name = dir.get_next()
		dir.list_dir_end()
	# Fallback for exported Android APK/AAB where Godot compiles .csv into .{ko,en}.translation
	for stem in DEFAULT_LOC_STEMS:
		if loaded_stems.has(stem):
			continue
		if load_csv(dir_path.path_join(stem + ".csv")):
			loaded_stems[stem] = true
			continue
		var ok_ko: bool = load_translation_resource(dir_path.path_join(stem + ".ko.translation"), "ko")
		var ok_en: bool = load_translation_resource(dir_path.path_join(stem + ".en.translation"), "en")
		if ok_ko or ok_en:
			loaded_stems[stem] = true
	return loaded_stems.size()

func t(key: String) -> String:
	var primary: String = _lookup_in_locale(_locale, key)
	if not primary.is_empty():
		return primary
	var fallback: String = _lookup_in_locale("ko", key)
	if not fallback.is_empty():
		return fallback
	return key

func fmt(key: String, params: Dictionary = {}) -> String:
	var template: String = t(key)
	for k in params.keys():
		var val: Variant = params[k]
		var str_val: String = ""
		if val is BigNumber:
			str_val = (val as BigNumber).format(_locale)
		else:
			str_val = str(val)
		template = template.replace("{" + str(k) + "}", str_val)
	return template

func fmt_num(bn: BigNumber) -> String:
	if bn == null:
		return "0"
	return bn.format(_locale)

func extract_placeholders(text: String) -> Array[String]:
	var found: Array[String] = []
	var regex := RegEx.new()
	regex.compile("\\{([a-zA-Z0-9_]+)\\}")
	for m in regex.search_all(text):
		var token: String = m.get_string(1)
		if not found.has(token):
			found.append(token)
	found.sort()
	return found
