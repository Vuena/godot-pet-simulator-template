class_name Hud
extends CanvasLayer
## The on-screen interface, built in code so it is easy to read and restyle.
##   top left:      one card per pet with its food and love bars and its mood
##   bottom centre: the "E  Fill the food bowl" prompt
##   bottom left:   the controls (H hides them)
##   top right:     short messages ("Mochi is hungry")
## Colours and the font are at the top; change them to restyle everything.

const FONT := preload("res://assets/fonts/Fredoka-Bold.ttf")
const INK := Color(0.09, 0.10, 0.17, 0.82)     # panel background
const INK_LINE := Color(1, 1, 1, 0.10)
const TEXT := Color("fff8ef")
const TEXT_DIM := Color(1, 0.97, 0.93, 0.62)
const FOOD_COLOR := Color("ffb44c")
const LOVE_COLOR := Color("ff6f9d")
const KEY_COLOR := Color("ffe7a8")

const CONTROLS := [
	["WASD", "move"], ["Shift", "run"], ["Space", "jump"], ["Click", "pet"],
	["E", "fill bowl"], ["Z / X", "camera"], ["C", "character"], ["H", "hide help"],
]

var _cards := {}          # Pet -> {food: ProgressBar, love: ProgressBar, mood: Label}
var _card_list: VBoxContainer
var _prompt: PanelContainer
var _prompt_label: Label
var _help: PanelContainer
var _toasts: VBoxContainer
var _theme := Theme.new()


func _ready() -> void:
	_theme.default_font = FONT
	_theme.default_font_size = 18
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme
	add_child(root)

	_card_list = VBoxContainer.new()
	_card_list.position = Vector2(18, 16)
	_card_list.add_theme_constant_override("separation", 8)
	root.add_child(_card_list)

	_prompt = _panel(Color(0.09, 0.10, 0.17, 0.88), 14)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.offset_bottom = -96
	var prompt_row := HBoxContainer.new()
	prompt_row.add_theme_constant_override("separation", 10)
	prompt_row.add_child(_key_cap("E"))
	_prompt_label = _label("Fill the food bowl", 20, TEXT)
	prompt_row.add_child(_prompt_label)
	_prompt.add_child(prompt_row)
	_prompt.visible = false
	root.add_child(_prompt)

	_help = _panel(INK, 12)
	_help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.offset_left = 18
	_help.offset_bottom = -16
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	for entry: Array in CONTROLS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(_key_cap(entry[0], 14))
		row.add_child(_label(entry[1], 15, TEXT_DIM))
		grid.add_child(row)
	_help.add_child(grid)
	root.add_child(_help)

	_toasts = VBoxContainer.new()
	_toasts.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toasts.offset_right = -18
	_toasts.offset_top = 16
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toasts.add_theme_constant_override("separation", 6)
	root.add_child(_toasts)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_help"):
		_help.visible = not _help.visible


## Adds a card for `pet` and keeps it up to date.
func add_pet(pet: Pet) -> void:
	var card := _panel(INK, 10)
	card.custom_minimum_size.x = 268
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	var header := HBoxContainer.new()
	var name_label := _label(pet.display_name, 20, TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)
	var mood := _label("", 15, TEXT_DIM)
	header.add_child(mood)
	column.add_child(header)
	var food := _bar_row(column, "food", FOOD_COLOR)
	var love := _bar_row(column, "heart", LOVE_COLOR)
	card.add_child(column)
	_card_list.add_child(card)
	_cards[pet] = {"food": food, "love": love, "mood": mood, "was_needy": false}
	pet.needs_changed.connect(_refresh_pet.bind(pet))
	_refresh_pet(pet)


## Shows or hides the bottom prompt. `text` = what pressing E does right now.
func show_prompt(text: String) -> void:
	_prompt.visible = text != ""
	if text != "":
		_prompt_label.text = text


## A message in the top right corner that fades out after a few seconds.
func toast(text: String, color := TEXT) -> void:
	var panel := _panel(INK, 8)
	panel.add_child(_label(text, 17, color))
	_toasts.add_child(panel)
	var tween := panel.create_tween()
	tween.tween_interval(2.6)
	tween.tween_property(panel, "modulate:a", 0.0, 0.5)
	tween.tween_callback(panel.queue_free)


func _refresh_pet(pet: Pet) -> void:
	var card: Dictionary = _cards[pet]
	(card["food"] as ProgressBar).value = pet.food
	(card["love"] as ProgressBar).value = pet.love
	var mood := pet.mood()
	var mood_label: Label = card["mood"]
	if mood_label.text != mood:
		mood_label.text = mood
		var needy := mood == "Hungry" or mood == "Wants a pat"
		mood_label.add_theme_color_override("font_color", Color("ffcf7a") if needy else TEXT_DIM)
		if needy and not card["was_needy"]:
			toast("%s %s" % [pet.display_name, "is hungry" if mood == "Hungry" else "wants a pat"],
					FOOD_COLOR if mood == "Hungry" else LOVE_COLOR)
		card["was_needy"] = needy


# --- small builders ----------------------------------------------------------
func _bar_row(parent: Control, icon_kind: String, color: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.texture = Effects.icon(icon_kind)
	icon.custom_minimum_size = Vector2(21, 18)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(icon)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var background := StyleBoxFlat.new()
	background.bg_color = Color(1, 1, 1, 0.12)
	background.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	parent.add_child(row)
	return bar


func _panel(color: Color, padding: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(12)
	style.set_content_margin_all(padding)
	style.content_margin_left = padding + 4
	style.content_margin_right = padding + 4
	style.border_color = INK_LINE
	style.set_border_width_all(1)
	style.shadow_color = Color(0, 0, 0, 0.18)
	style.shadow_size = 6
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _key_cap(text: String, size := 18) -> PanelContainer:
	var cap := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = KEY_COLOR
	style.set_corner_radius_all(6)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 0
	style.content_margin_bottom = 1
	style.border_color = Color("c99a4a")
	style.border_width_bottom = 3
	cap.add_theme_stylebox_override("panel", style)
	cap.add_child(_label(text, size, Color("3a2a12")))
	return cap
