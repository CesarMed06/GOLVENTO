class_name UiKit
extends RefCounted

const BG := Color("0f1b13")
const BG_DEEP := Color("0a140e")
const TEXT := Color("eef3e6")
const SOFT := Color("d5e1d6")
const MUTED := Color("b3c7b6")
const GOLD := Color("e3c063")
const GOLD_LIGHT := Color("f6e2a4")
const DARK_TEXT := Color("1c1508")
const DIM := Color("859b89")

const BODY_FONT := preload("res://assets/fonts/PixelifySans.ttf")
const HEADING_FONT := preload("res://assets/fonts/Silkscreen-Bold.ttf")
const HEADING_PLAIN_FONT := preload("res://assets/fonts/Silkscreen-Regular.ttf")

const PANEL_TEXTURE := preload("res://assets/ui/panel.png")
const PANEL_DARK_TEXTURE := preload("res://assets/ui/panel_dark.png")
const BTN_GOLD := preload("res://assets/ui/btn_gold.png")
const BTN_GOLD_HOVER := preload("res://assets/ui/btn_gold_hover.png")
const BTN_GOLD_PRESSED := preload("res://assets/ui/btn_gold_pressed.png")
const BTN_GOLD_DISABLED := preload("res://assets/ui/btn_gold_disabled.png")
const BTN_GREEN := preload("res://assets/ui/btn_green.png")
const BTN_GREEN_HOVER := preload("res://assets/ui/btn_green_hover.png")
const BTN_GREEN_PRESSED := preload("res://assets/ui/btn_green_pressed.png")
const BTN_GREEN_DISABLED := preload("res://assets/ui/btn_green_disabled.png")
const EMBLEM_TEXTURE := preload("res://assets/sprites/emblem.png")
const CREST_PATTERN := "res://assets/sprites/crests/club_%02d.png"

static func make_theme() -> Theme:
	var new_theme := Theme.new()
	new_theme.default_font = BODY_FONT
	new_theme.default_font_size = 18
	new_theme.set_color("font_color", "Label", TEXT)
	new_theme.set_stylebox("panel", "PanelContainer", panel_box())
	new_theme.set_stylebox("panel", "Panel", panel_box())
	new_theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	return new_theme

static func label(text: String, size: int = 18, color: Color = TEXT, heading: bool = false) -> Label:
	var new_label := Label.new()
	new_label.text = text
	new_label.add_theme_font_override("font", HEADING_FONT if heading else BODY_FONT)
	new_label.add_theme_font_size_override("font_size", size)
	new_label.add_theme_color_override("font_color", color)
	return new_label

static func panel_box(dark: bool = false, pad_h: int = 14, pad_v: int = 12) -> StyleBoxTexture:
	return _box(PANEL_DARK_TEXTURE if dark else PANEL_TEXTURE, pad_h, pad_v, pad_h, pad_v)

static func make_button(text: String, variant: String = "green", font_size: int = 16, heading: bool = true) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 44)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", HEADING_FONT if heading else BODY_FONT)
	button.add_theme_font_size_override("font_size", font_size)
	style_button(button, variant)
	button.pressed.connect(func() -> void: Sfx.play("click"))
	return button

static func make_row_button(min_height: float = 40.0) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0.0, min_height)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", _flat_box(Color(1.0, 1.0, 1.0, 0.06)))
	button.add_theme_stylebox_override("pressed", _flat_box(Color(1.0, 1.0, 1.0, 0.10)))
	button.add_theme_stylebox_override("hover_pressed", _flat_box(Color(1.0, 1.0, 1.0, 0.10)))
	button.pressed.connect(func() -> void: Sfx.play("click"))
	return button

static func click_through(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		click_through(child)

static func style_button(button: Button, variant: String = "green") -> void:
	var gold := variant == "gold"
	button.add_theme_stylebox_override("normal", _box(_button_texture("normal", gold), 16, 8, 16, 10))
	button.add_theme_stylebox_override("hover", _box(_button_texture("hover", gold), 16, 8, 16, 10))
	button.add_theme_stylebox_override("pressed", _box(_button_texture("pressed", gold), 16, 8, 16, 10))
	button.add_theme_stylebox_override("hover_pressed", _box(_button_texture("pressed", gold), 16, 8, 16, 10))
	button.add_theme_stylebox_override("disabled", _box(_button_texture("disabled", gold), 16, 8, 16, 10))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if gold:
		button.add_theme_color_override("font_color", DARK_TEXT)
		button.add_theme_color_override("font_hover_color", DARK_TEXT)
		button.add_theme_color_override("font_pressed_color", DARK_TEXT)
		button.add_theme_color_override("font_hover_pressed_color", DARK_TEXT)
		button.add_theme_color_override("font_focus_color", DARK_TEXT)
		button.add_theme_color_override("font_disabled_color", Color("c9c2a8"))
	else:
		button.add_theme_color_override("font_color", TEXT)
		button.add_theme_color_override("font_hover_color", Color("f8fbf4"))
		button.add_theme_color_override("font_pressed_color", Color("cfdfd2"))
		button.add_theme_color_override("font_hover_pressed_color", Color("cfdfd2"))
		button.add_theme_color_override("font_focus_color", TEXT)
		button.add_theme_color_override("font_disabled_color", Color("7d9182"))

static var _arrow_textures: Dictionary = {}

static func arrow_texture(up: bool = true) -> Texture2D:
	var key := "up" if up else "down"
	if _arrow_textures.has(key):
		return _arrow_textures[key] as Texture2D
	var rows := ["00100", "01110", "11111", "00100", "00100"] if up else ["00100", "00100", "11111", "01110", "00100"]
	var image := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 0.0))
	for y in range(rows.size()):
		var row: String = rows[y]
		for x in range(row.length()):
			if row[x] == "1":
				image.set_pixel(x, y, Color.WHITE)
	var texture := ImageTexture.create_from_image(image)
	_arrow_textures[key] = texture
	return texture

static func crest_texture(club_id: int) -> Texture2D:
	return load(CREST_PATTERN % clampi(club_id, 1, 24)) as Texture2D

static func crest(club_id: int, width: float = 44.0) -> TextureRect:
	var crest_rect := TextureRect.new()
	crest_rect.texture = crest_texture(club_id)
	crest_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest_rect.custom_minimum_size = Vector2(width, round(width * 28.0 / 24.0))
	crest_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crest_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	crest_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return crest_rect

static func emblem_rect(size: float = 48.0) -> TextureRect:
	var emblem := TextureRect.new()
	emblem.texture = EMBLEM_TEXTURE
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size = Vector2(size, size)
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emblem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return emblem

static func spacer(expand_h: bool = false, expand_v: bool = false) -> Control:
	var gap := Control.new()
	if expand_h:
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if expand_v:
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap

static func clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

static func _flat_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	return box

static func _button_texture(state: String, gold: bool) -> Texture2D:
	if gold:
		match state:
			"hover":
				return BTN_GOLD_HOVER
			"pressed":
				return BTN_GOLD_PRESSED
			"disabled":
				return BTN_GOLD_DISABLED
		return BTN_GOLD
	match state:
		"hover":
			return BTN_GREEN_HOVER
		"pressed":
			return BTN_GREEN_PRESSED
		"disabled":
			return BTN_GREEN_DISABLED
	return BTN_GREEN

static func _box(texture: Texture2D, left: float, top: float, right: float, bottom: float) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = texture
	box.texture_margin_left = 8.0
	box.texture_margin_top = 8.0
	box.texture_margin_right = 8.0
	box.texture_margin_bottom = 8.0
	box.content_margin_left = left
	box.content_margin_top = top
	box.content_margin_right = right
	box.content_margin_bottom = bottom
	return box
