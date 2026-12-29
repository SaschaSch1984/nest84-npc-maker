extends RefCounted
## Set the locale before opening a scene. No import step or external files.
static func code() -> String:
	var primary := TranslationServer.get_locale().get_slice("_", 0).get_slice("-", 0).to_lower()
	return "de" if primary == "de" else "en"
