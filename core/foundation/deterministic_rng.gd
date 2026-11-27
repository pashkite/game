class_name DeterministicRNG
extends RefCounted

var _rng: RandomNumberGenerator
var _seed_value: int = 12345

func _init(p_seed: int = 12345) -> void:
	_rng = RandomNumberGenerator.new()
	_seed_value = p_seed
	_rng.seed = p_seed

func get_seed() -> int:
	return _seed_value

func next_float() -> float:
	return _rng.randf()

func next_float_range(lo: float, hi: float) -> float:
	if hi <= lo:
		return lo
	return _rng.randf_range(lo, hi)

func next_int_range(lo: int, hi: int) -> int:
	if hi <= lo:
		return lo
	return _rng.randi_range(lo, hi)

func roll_chance(p: float) -> bool:
	if p <= 0.0:
		return false
	if p >= 1.0:
		return true
	return _rng.randf() < p

func weighted_pick(weights: Array) -> int:
	if weights.is_empty():
		return -1
	var total: float = 0.0
	for w in weights:
		var fv: float = maxf(0.0, float(w))
		total += fv
	if total <= 0.0:
		return 0
	var roll: float = _rng.randf() * total
	var acc: float = 0.0
	for i in range(weights.size()):
		acc += maxf(0.0, float(weights[i]))
		if roll < acc:
			return i
	return weights.size() - 1

func shuffle(arr: Array) -> Array:
	var copy: Array = arr.duplicate()
	for i in range(copy.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Variant = copy[i]
		copy[i] = copy[j]
		copy[j] = tmp
	return copy

func to_dict() -> Dictionary:
	return {
		"seed": _seed_value,
		"state": str(_rng.state),
	}

func from_dict(d: Dictionary) -> void:
	_seed_value = int(d.get("seed", 12345))
	_rng.seed = _seed_value
	if d.has("state"):
		var s: String = str(d["state"])
		if s.is_valid_int():
			_rng.state = s.to_int()
