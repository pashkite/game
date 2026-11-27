class_name BigNumber
extends RefCounted

# High-precision large number representation (mantissa * 10^exponent)
# Safely handles numbers well beyond IEEE-754 float limits (1e600+ and up to int64 exponent)
var mantissa: float = 0.0
var exponent: int = 0
var _valid: bool = true

const MAX_DIFF_EXP: int = 15
const LOG10_INV: float = 0.4342944819032518

func _init(p_mantissa: float = 0.0, p_exponent: int = 0, p_valid: bool = true) -> void:
	if not p_valid or is_nan(p_mantissa) or is_inf(p_mantissa):
		mantissa = 0.0
		exponent = 0
		_valid = false
		return
	mantissa = p_mantissa
	exponent = p_exponent
	_valid = true
	_normalize()

func _normalize() -> void:
	if not _valid:
		mantissa = 0.0
		exponent = 0
		return
	if is_nan(mantissa) or is_inf(mantissa):
		mantissa = 0.0
		exponent = 0
		_valid = false
		return
	if absf(mantissa) < 1e-300:
		mantissa = 0.0
		exponent = 0
		return
	var sign_val: float = -1.0 if mantissa < 0.0 else 1.0
	var abs_m: float = absf(mantissa)
	var shift: int = int(floor(log(abs_m) * LOG10_INV))
	if shift != 0:
		var scale: float = pow(10.0, float(shift))
		if is_inf(scale) or scale == 0.0:
			# Step-wise normalization fallback for extreme float magnitudes
			while abs_m >= 10.0:
				abs_m *= 0.1
				exponent += 1
			while abs_m > 0.0 and abs_m < 1.0:
				abs_m *= 10.0
				exponent -= 1
		else:
			abs_m /= scale
			exponent += shift
	while abs_m >= 10.0:
		abs_m *= 0.1
		exponent += 1
	while abs_m > 0.0 and abs_m < 1.0:
		abs_m *= 10.0
		exponent -= 1
	mantissa = sign_val * abs_m

static func zero() -> BigNumber:
	return BigNumber.new(0.0, 0, true)

static func one() -> BigNumber:
	return BigNumber.new(1.0, 0, true)

static func invalid() -> BigNumber:
	return BigNumber.new(0.0, 0, false)

static func from_float(v: float) -> BigNumber:
	if is_nan(v) or is_inf(v):
		return invalid()
	return BigNumber.new(v, 0, true)

static func from_int(v: int) -> BigNumber:
	return BigNumber.new(float(v), 0, true)

static func from_string(s: String) -> BigNumber:
	var trimmed: String = s.strip_edges().replace(",", "")
	if trimmed.is_empty():
		return invalid()
	var lower: String = trimmed.to_lower()
	if lower == "nan" or lower == "inf" or lower == "+inf" or lower == "-inf" or lower == "infinity":
		return invalid()
	var parts: PackedStringArray = lower.split("e")
	if parts.size() == 1:
		if not parts[0].is_valid_float():
			return invalid()
		return from_float(parts[0].to_float())
	elif parts.size() == 2:
		if not parts[0].is_valid_float() or not parts[1].is_valid_int():
			return invalid()
		return BigNumber.new(parts[0].to_float(), parts[1].to_int(), true)
	return invalid()

static func from_dict(d: Dictionary) -> BigNumber:
	if not d.has("m") or not d.has("e"):
		return zero()
	var m_val: Variant = d["m"]
	var e_val: Variant = d["e"]
	if (typeof(m_val) != TYPE_FLOAT and typeof(m_val) != TYPE_INT) or (typeof(e_val) != TYPE_INT and typeof(e_val) != TYPE_FLOAT):
		return invalid()
	return BigNumber.new(float(m_val), int(e_val), true)

static func coerce(v: Variant) -> BigNumber:
	if v is BigNumber:
		return (v as BigNumber).duplicate_bn()
	if typeof(v) == TYPE_INT:
		return from_int(v)
	if typeof(v) == TYPE_FLOAT:
		return from_float(v)
	if typeof(v) == TYPE_STRING:
		return from_string(v)
	if typeof(v) == TYPE_DICTIONARY:
		return from_dict(v)
	return zero()

func duplicate_bn() -> BigNumber:
	return BigNumber.new(mantissa, exponent, _valid)

func is_valid() -> bool:
	return _valid and not is_nan(mantissa) and not is_inf(mantissa)

func is_zero() -> bool:
	return _valid and mantissa == 0.0

func is_negative() -> bool:
	return _valid and mantissa < 0.0

func negate() -> BigNumber:
	if not _valid:
		return invalid()
	return BigNumber.new(-mantissa, exponent, true)

func abs_bn() -> BigNumber:
	if not _valid:
		return invalid()
	return BigNumber.new(absf(mantissa), exponent, true)

func clamp_min_zero() -> BigNumber:
	if not _valid or mantissa <= 0.0:
		return zero()
	return duplicate_bn()

func add(other: BigNumber) -> BigNumber:
	if not is_valid() or other == null or not other.is_valid():
		return invalid()
	if is_zero():
		return other.duplicate_bn()
	if other.is_zero():
		return duplicate_bn()
	var diff: int = exponent - other.exponent
	if diff > MAX_DIFF_EXP:
		return duplicate_bn()
	if diff < -MAX_DIFF_EXP:
		return other.duplicate_bn()
	if diff >= 0:
		var scaled_other: float = other.mantissa * pow(10.0, float(-diff))
		return BigNumber.new(mantissa + scaled_other, exponent, true)
	else:
		var scaled_self: float = mantissa * pow(10.0, float(diff))
		return BigNumber.new(scaled_self + other.mantissa, other.exponent, true)

func sub(other: BigNumber) -> BigNumber:
	if other == null or not other.is_valid():
		return invalid()
	return add(other.negate())

func mul(other: BigNumber) -> BigNumber:
	if not is_valid() or other == null or not other.is_valid():
		return invalid()
	if is_zero() or other.is_zero():
		return zero()
	return BigNumber.new(mantissa * other.mantissa, exponent + other.exponent, true)

func mul_float(factor: float) -> BigNumber:
	if is_nan(factor) or is_inf(factor):
		return invalid()
	return mul(from_float(factor))

func div(other: BigNumber) -> BigNumber:
	if not is_valid() or other == null or not other.is_valid():
		return invalid()
	if other.is_zero():
		return zero()
	if is_zero():
		return zero()
	return BigNumber.new(mantissa / other.mantissa, exponent - other.exponent, true)

func cmp(other: BigNumber) -> int:
	if not is_valid() or other == null or not other.is_valid():
		return 0
	if is_zero() and other.is_zero():
		return 0
	if mantissa < 0.0 and other.mantissa >= 0.0:
		return -1
	if mantissa >= 0.0 and other.mantissa < 0.0:
		return 1
	var sign_mult: int = -1 if mantissa < 0.0 else 1
	if exponent != other.exponent:
		return (1 if exponent > other.exponent else -1) * sign_mult
	var delta: float = absf(mantissa) - absf(other.mantissa)
	if absf(delta) <= 1e-12:
		return 0
	return (1 if delta > 0.0 else -1) * sign_mult

func eq(other: BigNumber) -> bool:
	return cmp(other) == 0

func gt(other: BigNumber) -> bool:
	return cmp(other) > 0

func gte(other: BigNumber) -> bool:
	return cmp(other) >= 0

func lt(other: BigNumber) -> bool:
	return cmp(other) < 0

func lte(other: BigNumber) -> bool:
	return cmp(other) <= 0

func to_dict() -> Dictionary:
	return {"m": mantissa, "e": exponent}

func to_float_clamped(max_abs: float = 1e300) -> float:
	if not is_valid() or is_zero():
		return 0.0
	if exponent > 300:
		return max_abs if mantissa > 0.0 else -max_abs
	if exponent < -300:
		return 0.0
	var val: float = mantissa * pow(10.0, float(exponent))
	return clampf(val, -max_abs, max_abs)

func to_int_clamped(max_val: int = 9223372036854775000) -> int:
	if not is_valid() or is_zero():
		return 0
	if exponent >= 18:
		return max_val if mantissa > 0.0 else -max_val
	return int(round(to_float_clamped(float(max_val))))

static func _format_with_commas(n: int) -> String:
	var neg: bool = n < 0
	var s: String = str(abs(n))
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return ("-" + out) if neg else out

static func _trim_decimals(val: float, max_decimals: int = 2) -> String:
	var s: String = ("%." + str(max_decimals) + "f") % val
	if s.contains("."):
		while s.ends_with("0"):
			s = s.substr(0, s.length() - 1)
		if s.ends_with("."):
			s = s.substr(0, s.length() - 1)
	return s

func format(locale: String = "ko") -> String:
	if not is_valid():
		return "0"
	if is_zero():
		return "0"
	var sign_prefix: String = "-" if mantissa < 0.0 else ""
	var abs_m: float = absf(mantissa)
	var loc_lower: String = locale.to_lower()
	if loc_lower.begins_with("ko"):
		if exponent < 4:
			var v: float = abs_m * pow(10.0, float(exponent))
			if exponent < 0:
				return sign_prefix + _trim_decimals(v, 2)
			return sign_prefix + _format_with_commas(int(floor(v + 1e-9)))
		var ko_units := ["", "만", "억", "조", "경", "해"]
		var tier: int = int(floor(float(exponent) / 4.0))
		if tier >= 1 and tier < ko_units.size():
			var rem: int = exponent - tier * 4
			var display_val: float = abs_m * pow(10.0, float(rem))
			return sign_prefix + _trim_decimals(display_val, 2) + ko_units[tier]
		return "%s%.2fe%d" % [sign_prefix, abs_m, exponent]
	else:
		if exponent < 3:
			var v: float = abs_m * pow(10.0, float(exponent))
			if exponent < 0:
				return sign_prefix + _trim_decimals(v, 2)
			return sign_prefix + _format_with_commas(int(floor(v + 1e-9)))
		var en_units := ["", "K", "M", "B", "T", "Qa"]
		var tier: int = int(floor(float(exponent) / 3.0))
		if tier >= 1 and tier < en_units.size():
			var rem: int = exponent - tier * 3
			var display_val: float = abs_m * pow(10.0, float(rem))
			return sign_prefix + _trim_decimals(display_val, 2) + en_units[tier]
		return "%s%.2fe%d" % [sign_prefix, abs_m, exponent]

func _to_string() -> String:
	return format("en")
