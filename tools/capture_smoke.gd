extends SceneTree

const DEFAULT_OUTPUT := "build/smoke_portrait.png"
const DEFAULT_FRAMES := 5
const DEFAULT_SCENE := "res://scenes/main/boot_smoke.tscn"


func _initialize() -> void:
	_run_capture.call_deferred()


func _run_capture() -> void:
	var config: Dictionary = _parse_args()
	var scene_path: String = String(config["scene"])
	var output_path: String = _resolve_output_path(String(config["output"]))
	var frames: int = maxi(3, int(config["frames"]))

	var packed: PackedScene = ResourceLoader.load(scene_path) as PackedScene
	if packed == null:
		printerr("CAPTURE_FAIL: Unable to load PackedScene at '%s' (run --headless --import first)" % scene_path)
		quit(1)
		return

	var scene_instance: Node = packed.instantiate()
	if scene_instance == null:
		printerr("CAPTURE_FAIL: Failed to instantiate scene '%s'" % scene_path)
		quit(1)
		return

	root.add_child(scene_instance)
	current_scene = scene_instance

	for _i in range(frames):
		await process_frame
	await RenderingServer.frame_post_draw

	var viewport_tex: ViewportTexture = root.get_texture()
	if viewport_tex == null:
		printerr("CAPTURE_FAIL: root viewport texture is null")
		_cleanup_and_quit(scene_instance, 1)
		return

	var img: Image = viewport_tex.get_image()
	if img == null or img.is_empty():
		printerr("CAPTURE_FAIL: captured viewport image is null or empty")
		_cleanup_and_quit(scene_instance, 1)
		return

	var w: int = img.get_width()
	var h: int = img.get_height()
	if w <= 0 or h <= 0 or h <= w:
		printerr("CAPTURE_FAIL: expected portrait dimensions (height > width), got %dx%d" % [w, h])
		_cleanup_and_quit(scene_instance, 1)
		return

	var variance_check: Dictionary = _check_non_blank(img)
	if not bool(variance_check["non_blank"]):
		printerr(
			"CAPTURE_FAIL: image appears blank/flat (distinct_colors=%d, lum_span=%.4f)"
			% [int(variance_check["distinct"]), float(variance_check["lum_span"])]
		)
		_cleanup_and_quit(scene_instance, 1)
		return

	var out_dir: String = output_path.get_base_dir()
	var dir_err: Error = DirAccess.make_dir_recursive_absolute(out_dir)
	if dir_err != OK:
		printerr("CAPTURE_FAIL: failed to create output directory '%s' (err=%d)" % [out_dir, dir_err])
		_cleanup_and_quit(scene_instance, 1)
		return

	var save_err: Error = img.save_png(output_path)
	if save_err != OK:
		printerr("CAPTURE_FAIL: save_png failed for '%s' (err=%d)" % [output_path, save_err])
		_cleanup_and_quit(scene_instance, 1)
		return

	print(
		"CAPTURE_OK path=%s size=%dx%d aspect=%.4f distinct_samples=%d lum_span=%.4f"
		% [
			output_path,
			w,
			h,
			float(w) / float(h),
			int(variance_check["distinct"]),
			float(variance_check["lum_span"]),
		]
	)
	_cleanup_and_quit(scene_instance, 0)


func _cleanup_and_quit(scene_instance: Node, exit_code: int) -> void:
	if is_instance_valid(scene_instance):
		if scene_instance.get_parent() != null:
			scene_instance.get_parent().remove_child(scene_instance)
		scene_instance.free()
	current_scene = null
	quit(exit_code)


func _parse_args() -> Dictionary:
	var output := OS.get_environment("CAPTURE_OUTPUT_PATH").strip_edges()
	if output.is_empty():
		output = DEFAULT_OUTPUT
	var scene := String(ProjectSettings.get_setting("application/run/main_scene", DEFAULT_SCENE))
	if scene.is_empty():
		scene = DEFAULT_SCENE
	var frames := DEFAULT_FRAMES

	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	var i := 0
	while i < user_args.size():
		var arg: String = user_args[i]
		if arg.begins_with("--output="):
			output = arg.substr("--output=".length())
		elif arg == "--output" and i + 1 < user_args.size():
			i += 1
			output = user_args[i]
		elif arg.begins_with("--scene="):
			scene = arg.substr("--scene=".length())
		elif arg == "--scene" and i + 1 < user_args.size():
			i += 1
			scene = user_args[i]
		elif arg.begins_with("--frames="):
			frames = int(arg.substr("--frames=".length()))
		elif arg == "--frames" and i + 1 < user_args.size():
			i += 1
			frames = int(user_args[i])
		i += 1

	return {
		"output": output,
		"scene": scene,
		"frames": frames,
	}


func _resolve_output_path(raw_path: String) -> String:
	if raw_path.begins_with("res://") or raw_path.begins_with("user://"):
		return ProjectSettings.globalize_path(raw_path)
	if raw_path.is_absolute_path():
		return raw_path
	return ProjectSettings.globalize_path("res://").path_join(raw_path)


func _check_non_blank(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_lum := 1.0
	var max_lum := 0.0
	var seen: Dictionary = {}
	var cols := 16
	var rows := 16
	for gy in range(rows):
		var py: int = clampi(int((float(gy) + 0.5) * float(h) / float(rows)), 0, h - 1)
		for gx in range(cols):
			var px: int = clampi(int((float(gx) + 0.5) * float(w) / float(cols)), 0, w - 1)
			var c: Color = img.get_pixel(px, py)
			var lum: float = c.get_luminance()
			min_lum = minf(min_lum, lum)
			max_lum = maxf(max_lum, lum)
			var key := "%d,%d,%d" % [int(c.r8 / 8), int(c.g8 / 8), int(c.b8 / 8)]
			seen[key] = true
	var lum_span: float = max_lum - min_lum
	return {
		"non_blank": seen.size() >= 4 and lum_span > 0.05,
		"distinct": seen.size(),
		"lum_span": lum_span,
	}
