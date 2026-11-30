extends Node
## English / Egyptian Arabic switch. Same idea as tr('English','مصري') in the web game:
## call Lang.t("English", "مصري"). (Godot already uses the name tr() for its own translation system.)
## Arabic is Egyptian colloquial (Masri), never MSA. Copy lines from the web tables; don't re-translate.

signal changed

const SETTINGS := "user://settings.cfg"
var lang := "en"

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		lang = cfg.get_value("game", "lang", "en")
	TranslationServer.set_locale(lang)

func t(en: String, ar: String) -> String:
	return ar if lang == "ar" else en

func is_ar() -> bool:
	return lang == "ar"

func toggle() -> void:
	lang = "en" if lang == "ar" else "ar"
	TranslationServer.set_locale(lang)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("game", "lang", lang)
	cfg.save(SETTINGS)
	changed.emit()
