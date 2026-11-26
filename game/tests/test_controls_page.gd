extends TestCase
## User: "update the controls now group them so they dont mix together".


func test_controls_are_grouped_and_every_key_listed_once() -> void:
	var groups: Array = PauseMenu.CONTROL_GROUPS
	assert_true(groups.size() >= 4, "several groups")
	var seen := {}
	for g in groups:
		assert_true((g[3] as Array).size() > 0, "%s has keys" % g[0])
		for row in g[3]:
			assert_true(not seen.has(row[0]), "%s listed once (again in %s)" % [row[0], g[0]])
			seen[row[0]] = g[0]
	for k in ["W A S D", "Left click", "B", "N", "C", "Y", "G", "Esc", "Ctrl", "Tab", "Right mouse (hold)", "Shift", "O"]:
		assert_true(seen.has(k), "%s is on the page" % k)
