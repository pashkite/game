extends SceneTree

const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const DataIntegrityValidatorScript = preload("res://core/data/data_integrity_validator.gd")
const LocScript = preload("res://core/foundation/loc.gd")

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var check_assets: bool = args.has("--check-assets")
	var strict_scale: bool = not args.has("--no-strict-scale")

	var cat := CatalogRepositoryScript.new()
	var load_res: Dictionary = cat.load_from_dir("res://data")
	if not bool(load_res.get("ok", false)):
		printerr("[DATA_VALIDATOR] Catalog load failed: %s" % str(load_res))
		quit(1)
		return

	var loc := LocScript.new()
	var csv_count: int = loc.load_directory("res://assets/localization")
	print("[DATA_VALIDATOR] Loaded %d localization CSV files (%d ko keys, %d en keys)" % [
		csv_count, loc.get_all_keys("ko").size(), loc.get_all_keys("en").size()
	])

	var res: Dictionary = DataIntegrityValidatorScript.validate(cat, loc, {
		"strict_scale": strict_scale,
		"check_assets": check_assets,
		"check_loc": true,
	})
	var counts: Dictionary = res["data"]["counts"]
	var errors: Array = res["data"]["errors"]
	print("[DATA_VALIDATOR] Catalog counts: %s" % str(counts))
	if not errors.is_empty():
		printerr("[DATA_VALIDATOR] FAILED with %d errors:" % errors.size())
		for i in range(mini(30, errors.size())):
			printerr("  - %s" % str(errors[i]))
		quit(1)
		return
	print("[DATA_VALIDATOR] PASS (0 errors, strict_scale=%s, check_assets=%s)" % [str(strict_scale), str(check_assets)])
	quit(0)
