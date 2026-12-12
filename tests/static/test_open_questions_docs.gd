extends GutTest


func test_no_open_blocking_mvp_question_exists() -> void:
	var source: String = FileAccess.get_file_as_string(
		"res://docs/prd/21_OPEN_QUESTIONS_AND_FIXES.md"
	)
	var start_heading := "## 9. Current Open Questions"
	var end_heading := "## 10. Resolved Fixes and Accepted Decisions"
	var start: int = source.find(start_heading)
	var end: int = source.find(end_heading)
	assert_gte(start, 0, "Missing current open questions section")
	assert_gt(end, start, "Missing end of current open questions section")
	if start < 0 or end <= start:
		return
	var open_section: String = source.substr(start, end - start)
	var blocking := RegEx.new()
	assert_eq(blocking.compile("(?im)^\\s*\\*?\\s*Blocking:\\s*`?yes\\b"), OK)
	assert_null(blocking.search(open_section), "The MVP has a blocking open question")
	var closed_statuses := ["`resolved`", "`moved_to_owner_module`", "`rejected`"]
	for line: String in open_section.split("\n"):
		if line.begins_with("| OQ-"):
			var status: String = line.get_slice("|", 1).get_slice("·", 1).strip_edges()
			assert_has(closed_statuses, status, "Unresolved decision in active register: %s" % line)


func test_project_gdscript_has_no_untracked_ambiguity_markers() -> void:
	var scanned_files: int = 0
	for root_path: String in [
		"res://autoload", "res://logic", "res://data", "res://tests",
	]:
		for path: String in StaticScanHelper.get_gd_files_under(root_path):
			if path.ends_with("test_open_questions_docs.gd"):
				continue
			scanned_files += 1
			var source: String = FileAccess.get_file_as_string(path)
			for marker: String in [
				"TO" + "DO",
				"TB" + "D",
				"FIX" + "ME",
				"??" + "?",
			]:
				if source.contains(marker):
					assert_true(
						source.contains("OQ-"),
						"Untracked %s in %s" % [marker, path]
					)
	assert_gt(scanned_files, 0)
