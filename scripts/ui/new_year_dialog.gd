class_name NewYearDialog
extends FormDialog
## "Start a new year" on the opening screen: names a new year and makes
## its folder in the data folder (GameData.new_year). New games and core
## stats save to the newest year unless another is picked.

signal created(year: String)

var _name: LineEdit


func _init(game_data: GameData) -> void:
	super(game_data)
	card_size = Vector2(1000, 440)


func heading() -> Array:
	return ["Another set of awards", "Start a new year"]


func primary_text() -> String:
	return "Create"


func first_focus() -> Control:
	return _name


func build_body() -> void:
	var l := UI.eyebrow("Name", 12, Config.SAND_DIM)
	l.position = Vector2(PAD, body_top())
	l.size = Vector2(300, 20)
	_card.add_child(l)
	_name = LineEdit.new()
	_name.text = GameData.next_year_name()
	_name.max_length = 40
	_name.select_all_on_focus = true
	_name.add_theme_font_override("font", UI.font(UI.Face.SERIF))
	_name.add_theme_font_size_override("font_size", 28)
	_name.position = Vector2(PAD, body_top() + 28)
	_name.size = Vector2(320, 52)
	_name.text_changed.connect(func(_t): refresh())
	_card.add_child(_name)


func refresh() -> void:
	var n := _name.text.strip_edges()
	var err := GameData.check_year_name(n)
	if err != "":
		set_status("[color=#%s]%s[/color]" % [Config.RECORD_COLOUR.to_html(false), err], false)
	else:
		set_status("Starts [b]%s[/b] with no games. New games and core stats save to it unless you pick another year." % n, true)


func submit() -> void:
	var n := _name.text.strip_edges()
	var err := GameData.new_year(n)
	if err != "":
		show_error(err)
		return
	created.emit(n)
	close()
