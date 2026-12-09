extends LicenceCatalog
## Two credits and two licences, for the "tab with no pager" case of the Licences level.


func build() -> Array[LicenceEntry]:
	return [
		LicenceEntry.make("Game art and audio", "A", true),
		LicenceEntry.make("Voices", "B", true),
		LicenceEntry.make("Godot Engine", "C"),
		LicenceEntry.make("Zlib", "D"),
	]
