extends LicenceCatalog
## Licences with a title of about 315 dp: too wide for two columns at the floors, whole in one.


func build() -> Array[LicenceEntry]:
	return [
		LicenceEntry.make("Google Play billing plugin v2", "A"),
		LicenceEntry.make("Zlib", "B"),
		LicenceEntry.make("Godot Engine", "C"),
		LicenceEntry.make("Mesa", "D"),
	]
