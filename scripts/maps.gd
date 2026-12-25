class_name Maps
const NAMES := ["Gray", "Portage", "Kernel panic", "Git merge", "Dependency hell", "Screensaver", "Pipeline"]
const SONGS := {"Gray": "free_software_song", "Portage": "urban_battle", "Kernel panic": "heavy_boss_battle", "Git merge": "heat_battle",
	"Dependency hell": "hard_battle", "Screensaver": "cynic_battle", "Pipeline": "heavy_battle"}

static func make(map: String) -> Arena:
	match map:
		"Portage": return Emerge.new()
		"Kernel panic": return Panic.new()
		"Git merge": return Merge.new()
		"Dependency hell": return Depends.new()
		"Screensaver": return Saver.new()
		"Pipeline": return Pipeline.new()
	return Arena.new()
