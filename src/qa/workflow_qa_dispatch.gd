extends Node
## Explicit launch dispatcher for modular workflow QA that was not wired to standard clips.

const WorldClipQA = preload("res://src/qa/world_clip_qa.gd")
const WORLD_CACHE_ARG := "--capture-world-cache-qa"

func _ready() -> void:
	if not OS.get_cmdline_user_args().has(WORLD_CACHE_ARG):
		queue_free()
		return
	_run_world_cache_qa.call_deferred()

func _run_world_cache_qa() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var result: Dictionary = await WorldClipQA.run(get_tree())
	var passed := bool(result.get("passed", false))
	var checks: Array = result.get("checks", [])
	var failed_names: Array[String] = []
	for check_value in checks:
		if check_value is Dictionary and not bool(check_value.get("passed", false)):
			failed_names.append(str(check_value.get("name", "unnamed")))
	print("WORKFLOW_WORLD_CACHE_QA_HANDOFF=%s|CHECKS=%d|FAILED=%s" % [
		"PASS" if passed else "FAIL",
		checks.size(),
		",".join(failed_names)
	])
	if not passed:
		push_error("Workflow world cache QA failed: %s" % str(failed_names))
	get_tree().quit(0 if passed else 1)
