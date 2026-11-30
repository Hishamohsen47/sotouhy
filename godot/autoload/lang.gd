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
	_font_fallbacks()

## Fonts fall back to each other, then to DejaVu Sans Bold for symbols (⚔ ☕ ✦ ↓ ▲ and the perk glyphs).
## On Windows Godot finds missing glyphs in system fonts anyway, but the web and Android builds have none,
## so without this English text shows boxes for Arabic words (like the "عربي" button) and symbols.
func _font_fallbacks() -> void:
	var sym: Font = load("res://fonts/DejaVuSans-Bold.ttf")
	var en: Font = load("res://fonts/ComicNeue-Bold.ttf")
	var ar: Font = load("res://fonts/BalooBhaijaan2.ttf")
	var title_en: Font = load("res://fonts/Bangers-Regular.ttf")
	var title_ar: Font = load("res://fonts/Lalezar-Regular.ttf")
	en.fallbacks = [sym]
	title_en.fallbacks = [sym]
	ar.fallbacks = [sym]
	title_ar.fallbacks = [sym]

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
