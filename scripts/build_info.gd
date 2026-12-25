## The build stamp a player sees on the title. Pure: no nodes, tested.
## CI writes res://build.txt as "<sha7> <yyyy-mm-dd> #<run>"; the run number is the build number.

## "BUILD 217  ·  1a2b3c4" from that stamp; "DEV BUILD" for a local run with no stamp.
static func tag(raw: String) -> String:
	var parts := raw.strip_edges().split(" ", false)
	if parts.is_empty():
		return "DEV BUILD"
	var sha: String = parts[0]
	var run := ""
	for part in parts:
		if part.begins_with("#"):
			run = part.substr(1)
	return ("BUILD %s  ·  %s" % [run, sha]) if run != "" else "BUILD " + sha
