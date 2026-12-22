class_name YearPicker
extends Control
## The opening screen, before the title slide: pick which year's awards
## to present, or start a new year. Begin (or Enter) runs the show with
## that year's files. A year with no games yet offers its first game.
## The title slide's "Change year" button comes back here.

signal begin(year: String)

const CARD := Vector2(860, 470)
const PAD := FormDialog.PAD
const BUTTON_H := FormDialog.BUTTON_H

## The year picked when the screen opens ("" = the newest).
var start_year := ""
var _card: Panel
var _pick: OptionButton
var _summary: Label
var _note: Label
var _status: Label
var _primary: Button
var _dialog: FormDialog
var _data: GameData   # the picked year


func _init(year := "") -> void:
	start_year = year


func _ready() -> void:
	size = Vector2(1920, 1080)
	theme = UI.form_theme()
	var st := UI.panel_style(Config.GOLD, 0.8, 0.92)
	st.set_border_width_all(2)
	st.shadow_size = 60
	st.shadow_color = Color(0, 0, 0, 0.6)
	_card = UI.panel(Rect2((size - CARD) * 0.5, CARD), st)
	add_child(_card)
	var inner := CARD.x - PAD * 2

	var e := UI.eyebrow("A ceremony of the Imperium", 14, Config.SAND_DIM)
	e.position = Vector2(PAD, 44)
	e.size = Vector2(inner, 22)
	_card.add_child(e)
	var t := UI.label("CHOOSE A YEAR", UI.Face.DISPLAY, 34, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 5)
	t.material = UI.gold_material()
	t.position = Vector2(PAD - 2, 68)
	t.size = Vector2(inner, 52)
	_card.add_child(t)
	var o := Ornament.new(420)
	o.position = Vector2(PAD, 124)
	_card.add_child(o)

	var l := UI.eyebrow("Present the awards for", 12, Config.SAND_DIM)
	l.position = Vector2(PAD, 160)
	l.size = Vector2(inner, 20)
	_card.add_child(l)
	_pick = OptionButton.new()
	_pick.position = Vector2(PAD, 188)
	_pick.size = Vector2(320, 56)
	_pick.fit_to_longest_item = false
	_pick.add_theme_font_size_override("font_size", 28)
	_pick.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_pick.item_selected.connect(func(_i): _show_year())
	_card.add_child(_pick)

	_summary = UI.label("", UI.Face.ITALIC, 28, Config.SAND)
	_summary.position = Vector2(PAD, 262)
	_summary.size = Vector2(inner, 38)
	_card.add_child(_summary)
	_note = UI.label("", UI.Face.ITALIC, 22, Config.SAND_DIM)
	_note.position = Vector2(PAD, 300)
	_note.size = Vector2(inner, 32)
	_card.add_child(_note)
	_status = UI.label("", UI.Face.ITALIC, 22, Config.RECORD_COLOUR)
	_status.position = Vector2(PAD, 334)
	_status.size = Vector2(inner, 32)
	_status.clip_text = true
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_card.add_child(_status)

	var by := CARD.y - 44.0 - BUTTON_H
	var add := Button.new()
	add.text = "Start a new year"
	add.size = Vector2(230, BUTTON_H)
	add.position = Vector2(PAD, by)
	add.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add.pressed.connect(_open_new_year)
	_card.add_child(add)
	_primary = Button.new()
	_primary.size = Vector2(230, BUTTON_H)
	_primary.position = Vector2(CARD.x - PAD - 230, by)
	_primary.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_primary.pressed.connect(_on_primary)
	_card.add_child(_primary)

	_fill(start_year)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)
	_pick.grab_focus()


## Lists the years, picking `select` (or the newest).
func _fill(select: String) -> void:
	_pick.clear()
	var list := GameData.years()
	for y in list:
		_pick.add_item(y)
	var i := list.find(select)
	_pick.select(i if i >= 0 else list.size() - 1)
	_show_year()


func _year() -> String:
	return _pick.get_item_text(_pick.selected) if _pick.selected >= 0 else ""


func _show_year() -> void:
	var y := _year()
	_data = GameData.new()
	var err := _data.load_all(y)
	_status.text = err
	var n := _data.games.size()
	if n == 0:
		_summary.text = "No games yet"
	else:
		var stats := _data.core_stats.any(func(s): return s["values"].values().any(func(v): return v != ""))
		_summary.text = "%s  ·  %s  ·  %s" % [UI.plural(n, "game"),
			UI.plural(_data.expansion_spans().size(), "expansion"),
			"core stats saved" if stats else "no core stats yet"]
	var newest := GameData.years()[-1]
	if y == newest:
		_note.text = "The newest year: new games are saved here."
	else:
		_note.text = "New games are saved to %s unless you pick this year." % newest
	_primary.text = "Add first game" if n == 0 else "Begin"
	_primary.disabled = err != ""


func _on_primary() -> void:
	if _primary.disabled or is_instance_valid(_dialog):
		return
	if _data.games.is_empty():
		var d := AddGameDialog.new(_data)
		d.start_year = _year()
		d.saved.connect(func(_game, _message, year): _fill(year))
		_open(d)
	else:
		begin.emit(_year())


func _open_new_year() -> void:
	if is_instance_valid(_dialog):
		return
	var d := NewYearDialog.new(_data)
	d.created.connect(_fill)
	_open(d)


## Opens a form in place of the card (the card would peek out behind it).
func _open(d: FormDialog) -> void:
	_dialog = d
	_card.visible = false
	add_child(d)
	d.tree_exiting.connect(func():
		_card.visible = true
		_pick.grab_focus())


## True while a form is open: the show leaves the keys alone.
func busy() -> bool:
	return is_instance_valid(_dialog)


func _input(event: InputEvent) -> void:
	if busy() or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not _pick.get_popup().visible:
		get_viewport().set_input_as_handled()
		_on_primary()
