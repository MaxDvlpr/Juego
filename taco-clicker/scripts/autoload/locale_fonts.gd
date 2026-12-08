extends Node
## Cambia la fuente de toda la interfaz según el idioma. Español, inglés y el resto
## usan el Theme del proyecto (Fusion Pixel 10 px). Chino, japonés y coreano usan
## Fusion Pixel 12 px porque sus caracteres necesitan más píxeles.

## Idioma -> fuente de 12 px. Primero se busca el idioma completo (zh_TW) y,
## si no está, solo la lengua (zh).
const CJK_FONTS: Dictionary[String, String] = {
	"zh": "res://assets/fonts/fusion-pixel-12px-proportional-zh_hans.ttf",
	"zh_TW": "res://assets/fonts/fusion-pixel-12px-proportional-zh_hant.ttf",
	"zh_HK": "res://assets/fonts/fusion-pixel-12px-proportional-zh_hant.ttf",
	"ja": "res://assets/fonts/fusion-pixel-12px-proportional-ja.ttf",
	"ko": "res://assets/fonts/fusion-pixel-12px-proportional-ko.ttf",
}
const CJK_SIZE: int = 12
## Variación del Theme de los textos grandes: siempre el doble del tamaño normal.
const LARGE_TYPE: StringName = &"LargeLabel"

## Fuente aplicada ahora ("" = la del Theme del proyecto).
var _current_path: String = ""


func _ready() -> void:
	_apply_for_locale()


func _notification(what: int) -> void:
	# La notificación puede llegar antes de _ready.
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_apply_for_locale()


## Ruta de la fuente de 12 px para un idioma, o "" si usa la normal.
func font_path_for(locale: String) -> String:
	if CJK_FONTS.has(locale):
		return CJK_FONTS[locale]
	return CJK_FONTS.get(locale.get_slice("_", 0), "")


func _apply_for_locale() -> void:
	var path: String = font_path_for(TranslationServer.get_locale())
	if path == _current_path:
		return
	_current_path = path
	# El Theme de la ventana raíz va por encima del Theme del proyecto;
	# con null vuelve a usarse el del proyecto.
	get_tree().root.theme = _make_cjk_theme(path) if path != "" else null


func _make_cjk_theme(path: String) -> Theme:
	var font: Font = load(path) as Font
	if font == null:
		push_error("LocaleFonts: no se pudo cargar %s" % path)
		return null
	var theme: Theme = ThemeDB.get_project_theme().duplicate() as Theme
	theme.default_font = font
	theme.default_font_size = CJK_SIZE
	theme.set_font_size(&"font_size", LARGE_TYPE, CJK_SIZE * 2)
	return theme
