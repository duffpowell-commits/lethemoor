extends RefCounted
## One-time settings migration for user://lethemoor.cfg (Dec 2, 2026, Duff authorized).
##
## Builds before the onboarding pass had a turning chart by default AND wrote
## controls/map_north_up=false on every save, whether or not the player chose it.
## So every existing tester carries "false" and never sees the north-up default.
##
## Rules (additive and reversible):
## - Runs once per file: meta/settings_migration records the version done.
## - Only flips controls/map_north_up false -> true. Every other section and key
##   (record, unlocks, hints seen, audio, graphics, fps, pad) is left exactly as it was.
## - The old value is kept in meta/map_north_up_before_v1, so the change can be undone
##   (undo() below), and MENU -> MAP still switches back to TURNS WITH YOU, which sticks.
## - Files written by this build carry the marker, so a later TURNS WITH YOU is never flipped.

const VERSION := 1
const SECTION := "meta"
const KEY := "settings_migration"
const BEFORE_KEY := "map_north_up_before_v1"


## Applies the migration to a loaded config. Returns true if it changed anything
## (the caller then saves the file).
static func migrate(cfg: ConfigFile) -> bool:
	if int(cfg.get_value(SECTION, KEY, 0)) >= VERSION:
		return false
	if cfg.has_section_key("controls", "map_north_up"):
		var old = cfg.get_value("controls", "map_north_up")
		cfg.set_value(SECTION, BEFORE_KEY, old)
		if typeof(old) == TYPE_BOOL and not old:   # a damaged non-bool value is left alone (and not an error)
			cfg.set_value("controls", "map_north_up", true)
	cfg.set_value(SECTION, KEY, VERSION)
	return true


## Marks a config written by this build as already migrated.
static func mark(cfg: ConfigFile) -> void:
	cfg.set_value(SECTION, KEY, max(VERSION, int(cfg.get_value(SECTION, KEY, 0))))


## Reverses migrate(): restores the stored chart setting and drops the meta keys.
static func undo(cfg: ConfigFile) -> void:
	if cfg.has_section_key(SECTION, BEFORE_KEY):
		cfg.set_value("controls", "map_north_up", cfg.get_value(SECTION, BEFORE_KEY))
	if cfg.has_section(SECTION):
		cfg.erase_section(SECTION)
