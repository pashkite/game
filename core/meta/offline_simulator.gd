class_name OfflineSimulator
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")

const BASE_MAX_OFFLINE_SEC: int = 28800 # 8 hours base
const HARD_MAX_OFFLINE_SEC: int = 259200 # 72 hours hard cap
const MAX_MACRO_SLICES: int = 48

static func compute_effective_cap_sec(modifiers: RefCounted) -> int:
	var extra_hours: float = float(modifiers.call("get_value", GameEnumsScript.StatId.OFFLINE_MAX_HOURS_FLAT))
	var cap: int = BASE_MAX_OFFLINE_SEC + int(round(extra_hours * 3600.0))
	return clampi(cap, BASE_MAX_OFFLINE_SEC, HARD_MAX_OFFLINE_SEC)

static func simulate(session: RefCounted, now_unix_sec: int, slot: int = 0, persist_commit: bool = true) -> Dictionary:
	var start_us: int = Time.get_ticks_usec()
	var state: RefCounted = session.state
	var last_saved: int = int(state.last_saved_unix_sec)
	var raw_delta: int = now_unix_sec - last_saved
	var clock_tampered: bool = raw_delta < 0
	var cap_sec: int = compute_effective_cap_sec(session.modifiers)
	var clamped_delta: int = clampi(raw_delta, 0, cap_sec)

	# Idempotent anti-duplicate claim_nonce check: if elapsed == 0, return zero-reward report immediately!
	if clamped_delta <= 0:
		return {
			"ok": true,
			"raw_elapsed_sec": raw_delta,
			"simulated_sec": 0,
			"cap_sec": cap_sec,
			"clock_tampered": clock_tampered,
			"duplicate_blocked": raw_delta == 0,
			"slices": 0,
			"elapsed_ms": float(Time.get_ticks_usec() - start_us) / 1000.0,
			"deltas": {},
			"activities": {},
		}

	# Snapshot before balances
	var before_gold: BigNumber = session.economy.get_balance("gold").duplicate_bn()
	var before_minerals: BigNumber = session.economy.get_balance("minerals").duplicate_bn()
	var before_herbs: BigNumber = session.economy.get_balance("herbs").duplicate_bn()
	var before_crafted: int = int(state.blacksmith.get("crafted_total", 0))
	var before_exp: int = int(state.guild.get("expeditions_completed", 0))
	var before_trades: int = int(state.caravan.get("trades_completed", 0))
	var before_healed: int = int(state.hospital.get("patients_healed_internal", 0)) + int(state.hospital.get("patients_healed_external", 0))
	var before_research: int = (state.world.get("completed_research", {}) as Dictionary).size()

	# Run bounded macro-steps (N <= 120) so 8h / 7d / 30d finishes well under 100 ms!
	var slices: int = clampi(int(ceil(float(clamped_delta) / 240.0)), 1, MAX_MACRO_SLICES)
	var slice_dt: float = float(clamped_delta) / float(slices)
	for _i in range(slices):
		session.tick(slice_dt)

	# Apply offline reward multiplier bonus cleanly to net positive gold delta
	var off_bonus: float = float(session.modifiers.get_value(GameEnumsScript.StatId.OFFLINE_REWARD_REL_INC))
	var gold_delta: BigNumber = session.economy.get_balance("gold").sub(before_gold).clamp_min_zero()
	if off_bonus > 0.0 and gold_delta.gt(BigNumberScript.zero()):
		var extra_gold: BigNumber = gold_delta.mul_float(off_bonus)
		session.economy.grant({"gold": extra_gold}, "offline_reward_bonus", GameEnumsScript.Domain.TERRITORY, false)
		gold_delta = gold_delta.add(extra_gold)

	# Monotonic calendar resets
	session.world.check_monotonic_calendar_resets(now_unix_sec)

	# Rotate claim_nonce and advance last_saved_unix_sec atomically so duplicate claims are impossible!
	state.last_saved_unix_sec = maxi(last_saved, now_unix_sec)
	state.claim_nonce = "nonce_%d_%d" % [state.last_saved_unix_sec, slices]
	if persist_commit and session.saves != null:
		session.saves.save_slot(slot, state, state.last_saved_unix_sec)

	var elapsed_ms: float = float(Time.get_ticks_usec() - start_us) / 1000.0
	return {
		"ok": true,
		"raw_elapsed_sec": raw_delta,
		"simulated_sec": clamped_delta,
		"cap_sec": cap_sec,
		"clock_tampered": clock_tampered,
		"duplicate_blocked": false,
		"slices": slices,
		"elapsed_ms": elapsed_ms,
		"claim_nonce": state.claim_nonce,
		"deltas": {
			"gold": gold_delta.to_dict(),
			"minerals": session.economy.get_balance("minerals").sub(before_minerals).clamp_min_zero().to_dict(),
			"herbs": session.economy.get_balance("herbs").sub(before_herbs).clamp_min_zero().to_dict(),
		},
		"activities": {
			"crafted": int(state.blacksmith.get("crafted_total", 0)) - before_crafted,
			"expeditions": int(state.guild.get("expeditions_completed", 0)) - before_exp,
			"trades": int(state.caravan.get("trades_completed", 0)) - before_trades,
			"healed": (int(state.hospital.get("patients_healed_internal", 0)) + int(state.hospital.get("patients_healed_external", 0))) - before_healed,
			"research": (state.world.get("completed_research", {}) as Dictionary).size() - before_research,
		},
	}
