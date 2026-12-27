class_name Maps
const NAMES := ["Gray", "Portage", "Kernel panic", "Git merge", "Dependency hell", "Screensaver", "Pipeline", "GRUB"]
const SONGS := {"Gray": "free_software_song", "Portage": "urban_battle", "Kernel panic": "heavy_boss_battle", "Git merge": "heat_battle",
	"Dependency hell": "hard_battle", "Screensaver": "cynic_battle", "Pipeline": "heavy_battle", "GRUB": "character_selection"}

# The name of a map that is there, or of what GRUB is running.
static func name_of(a: Arena) -> String:
	if a is Grub:
		return name_of(a.inner) if a.inner else "GRUB"
	return "Portage" if a is Emerge else "Kernel panic" if a is Panic else "Git merge" if a is Merge else "Dependency hell" if a is Depends \
		else "Screensaver" if a is Saver else "Pipeline" if a is Pipeline else "Gray"

static func make(map: String) -> Arena:
	match map:
		"Portage": return Emerge.new()
		"Kernel panic": return Panic.new()
		"Git merge": return Merge.new()
		"Dependency hell": return Depends.new()
		"Screensaver": return Saver.new()
		"Pipeline": return Pipeline.new()
		"GRUB": return Grub.new()
	return Arena.new()
