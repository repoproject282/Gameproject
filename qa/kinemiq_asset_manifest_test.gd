extends SceneTree
const Manifest = preload("res://scripts/kinemiq_asset_manifest.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures := 0
	var clips: Array = Manifest.REQUIRED_CLIPS.duplicate()
	clips.append("KinemIQ_Mannequin.glb")
	var all := Manifest.evaluate_names(clips)
	failures += _expect(all.pack_ready, "Expected curated pack should be ready.")
	for required in Manifest.REQUIRED_CLIPS:
		var list: Array = clips.duplicate()
		list.erase(required)
		var result := Manifest.evaluate_names(list)
		failures += _expect(result.missing_clips.has(required) and not result.pack_ready, "Each required clip should be individually required: " + required)
	var no_model: Array = clips.duplicate()
	no_model.erase("KinemIQ_Mannequin.glb")
	failures += _expect(not Manifest.evaluate_names(no_model).pack_ready, "Mannequin must be present.")
	if failures == 0:
		print("KINEMIQ_ASSET_MANIFEST_QA: PASS (14 assertions)")
	else:
		push_error("KINEMIQ_ASSET_MANIFEST_QA: FAIL (%d)" % failures)
	quit(failures)

func _expect(ok: bool, message: String) -> int:
	if ok:
		return 0
	push_error(message)
	return 1
