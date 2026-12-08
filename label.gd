extends Label3D
# Текст, который читается с обеих сторон: сзади стоит копия, развёрнутая на 180°.
const MAIN = preload("res://fonts/Quicksand-Bold.ttf")
# в Quicksand нет русских букв, для них берётся похожий круглый Comfortaa Bold
const CYRILLIC = preload("res://fonts/Comfortaa-Bold.ttf")
static var shared: Font

var back: Label3D

static func game_font() -> Font:
	if shared == null:
		var f := FontVariation.new()
		f.base_font = MAIN
		f.fallbacks = [CYRILLIC, ThemeDB.fallback_font]
		shared = f
	return shared

func _ready() -> void:
	double_sided = false
	back = Label3D.new()
	back.rotation.y = PI
	back.double_sided = false
	add_child(back)
	_process(0.0)

func _process(_delta: float) -> void:
	# у «билбордов» задней стороны нет: они всегда повёрнуты к игроку
	back.visible = billboard == BaseMaterial3D.BILLBOARD_DISABLED
	for key in ["text", "font", "font_size", "outline_size", "pixel_size", "modulate", "alpha_cut", "visibility_range_end", "no_depth_test", "render_priority"]:
		if back.get(key) != get(key):
			back.set(key, get(key))
