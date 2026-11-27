class_name SaveSerializer
extends RefCounted

# Normalizes numeric types across GDScript int/float JSON roundtrips so
# SHA-256 over canonical JSON is 100% invariant before and after JSON.parse_string().
static func _normalize_value(v: Variant) -> Variant:
	match typeof(v):
		TYPE_DICTIONARY:
			var out: Dictionary = {}
			var keys: Array = (v as Dictionary).keys()
			keys.sort()
			for k in keys:
				out[str(k)] = _normalize_value(v[k])
			return out
		TYPE_ARRAY:
			var arr: Array = []
			for el in (v as Array):
				arr.append(_normalize_value(el))
			return arr
		TYPE_INT:
			return float(v)
		TYPE_FLOAT:
			var f: float = float(v)
			if is_nan(f) or is_inf(f):
				return 0.0
			return snappedf(f, 1e-12) if absf(f) < 1e6 else f
		_:
			return v

static func canonical_json(value: Variant) -> String:
	return JSON.stringify(_normalize_value(value), "", true, false)

static func sha256_hex(text: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode()

static func pack_envelope(state_dict: Dictionary, save_version: int, saved_at_unix: int, claim_nonce: String) -> String:
	var norm_payload: Variant = _normalize_value(state_dict)
	var payload_json: String = JSON.stringify(norm_payload, "", true, false)
	var checksum: String = sha256_hex(payload_json)
	var envelope := {
		"save_version": save_version,
		"saved_at_unix": saved_at_unix,
		"claim_nonce": claim_nonce,
		"checksum_sha256": checksum,
		"payload": norm_payload,
	}
	return JSON.stringify(envelope, "", true, false)

static func unpack_and_verify(raw_text: String) -> Dictionary:
	if raw_text.strip_edges().is_empty():
		return {"ok": false, "code": "EMPTY_SAVE"}
	var json := JSON.new()
	if json.parse(raw_text) != OK:
		return {"ok": false, "code": "CORRUPT_JSON"}
	var parsed: Variant = json.data
	if not (parsed is Dictionary):
		return {"ok": false, "code": "CORRUPT_JSON"}
	var env: Dictionary = parsed
	if not env.has("payload") or not (env["payload"] is Dictionary):
		return {"ok": false, "code": "MISSING_PAYLOAD"}
	var expected_checksum: String = str(env.get("checksum_sha256", ""))
	if expected_checksum.length() != 64:
		return {"ok": false, "code": "INVALID_CHECKSUM_FORMAT"}
	var actual_checksum: String = sha256_hex(canonical_json(env["payload"]))
	if actual_checksum != expected_checksum:
		return {"ok": false, "code": "CHECKSUM_MISMATCH"}
	return {
		"ok": true,
		"save_version": int(env.get("save_version", 1)),
		"saved_at_unix": int(env.get("saved_at_unix", 0)),
		"claim_nonce": str(env.get("claim_nonce", "")),
		"payload": env["payload"],
	}
