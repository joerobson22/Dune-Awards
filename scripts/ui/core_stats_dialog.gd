class_name CoreStatsDialog
extends FormDialog
## The "Change core stats" form on the stats overview: every stat in a
## year's core_stats.csv, one row each, with a box per player, and a
## "Games played" row for each group. Pick the year top right.
##
## The app only shows lifetime numbers, so the boxes take what it shows:
##   • The first year: lifetime is the year, so the boxes are the year's
##     stats. "Games played" is kept for next year's sums.
##   • A later year: type the app's lifetime numbers as they are now. The
##     line under each box is this year's own figure, worked out from them
##     and last year's (GameData.year_figure_for), and that is what the
##     Muad'Dib and alliance slides show. Fave Alliance is this year's pick.
## Blank "Games played" boxes use the games on record instead.

signal saved(message: String, year: String)

const STAT_W := 340.0
const COL_GAP := 22.0
const ROW_H := 54.0
## A later year's rows also hold the "this year" line under each box.
const ROW_H_SUMS := 76.0
const GROUP_H := 44.0
const FIELD_H := 42.0
const HEAD_Y := 166.0

## Stat name in the CSV -> name shown on screen, and stats where lower
## wins: read from the Muad'Dib slide so both say the same thing.
var labels := {}
var lower_wins: Array = []

## Every box: {kind: "stat" or "games", stat (index into core_stats, -1
## for games), group, name, player, control, original, numeric, caption}
var _fields: Array = []
var _by_key := {}        # "group|stat|player" -> field
var _body: Control
## Last year, when this year's figures come from the app's lifetime numbers.
var _prev: GameData
var _recorded := {}      # "group|player" -> games on record up to this year


func _init(game_data: GameData, stat_labels := {}, lower: Array = []) -> void:
	super(game_data)
	card_size = Vector2(1306, 1000)
	labels = stat_labels
	lower_wins = lower


func wants_year() -> bool:
	return true


func heading() -> Array:
	return ["Muad'Dib and favourite alliances", "Change core stats"]


func primary_text() -> String:
	return "Save"


func first_focus() -> Control:
	for f in _fields:
		if f["kind"] == "stat" and f["numeric"]:
			return f["control"]
	return null


func year_changed() -> void:
	_body.free()
	_fields.clear()
	_by_key.clear()
	_recorded.clear()
	build_body()
	for b in _footer_buttons:
		_card.move_child(b, -1)
	update_heading()
	refresh()
	var f := first_focus()
	if f:
		f.grab_focus()


## True when this year's figures are worked out from lifetime numbers.
func _sums() -> bool:
	return _prev != null


func _row_h() -> float:
	return ROW_H_SUMS if _sums() else ROW_H


func _col_x(i: int) -> float:
	var w := _col_w()
	return PAD + STAT_W + COL_GAP + i * (w + COL_GAP)


func _col_w() -> float:
	var n := maxi(1, data.players.size())
	return (inner_w() - STAT_W - COL_GAP * n) / n


func build_body() -> void:
	_prev = null
	var before := GameData.year_before(data.year)
	if before != "":
		_prev = GameData.new()
		var err := _prev.load_all(before)
		if err != "":
			_prev = null
			push_error(err)
	for s in data.core_stats:
		for p in data.players:
			_recorded["%s|%s" % [s["group"], p]] = data.recorded_games(s["group"], p)

	_body = Control.new()
	_body.size = card_size
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_body)

	# Column headers: "Stat", then each player over their column.
	var sh := UI.eyebrow("App's lifetime numbers" if _sums() else "Stat", 12, Config.SAND_DIM)
	sh.position = Vector2(PAD, HEAD_Y)
	sh.size = Vector2(STAT_W, 30)
	_body.add_child(sh)
	for i in data.players.size():
		var p := data.players[i]
		var nm := UI.label(data.name_of(p), UI.Face.SERIF_BOLD, 24, Config.SAND, HORIZONTAL_ALIGNMENT_CENTER)
		nm.position = Vector2(_col_x(i), HEAD_Y - 6)
		nm.size = Vector2(_col_w(), 32)
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_body.add_child(nm)
		var bar := ColorRect.new()
		bar.color = data.colour_of(p)
		bar.size = Vector2(minf(_col_w() * 0.6, 120.0), 3)
		bar.position = Vector2(_col_x(i) + (_col_w() - bar.size.x) * 0.5, HEAD_Y + 28)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(bar)
	add_rule(HEAD_Y + 40)

	# The rows scroll under the fixed headers.
	var top := HEAD_Y + 48
	var sc := ScrollContainer.new()
	sc.position = Vector2(PAD, top)
	sc.size = Vector2(inner_w() + 30, status_y() - 12 - top)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	_body.add_child(sc)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	list.custom_minimum_size = Vector2(inner_w(), 0)
	sc.add_child(list)

	var group := ""
	for si in data.core_stats.size():
		var s: Dictionary = data.core_stats[si]
		if s["group"] != group:
			group = s["group"]
			list.add_child(_group_row(group))
			list.add_child(_games_row(group))
		list.add_child(_stat_row(si, s))


func _group_row(group: String) -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(inner_w(), GROUP_H)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name: String = "Core" if group == "Core" else data.expansion_name(group)
	var l := UI.eyebrow(name, 12, Config.GOLD)
	l.position = Vector2(0, GROUP_H - 26)
	l.size = Vector2(inner_w(), 22)
	row.add_child(l)
	return row


## The stat's name on the left of a row, with a faint hint after it.
func _row_name(row: Control, label: String, hint: String) -> void:
	var nm := UI.label(label, UI.Face.SERIF_BOLD, 24, Config.SAND)
	var nw := UI.font(UI.Face.SERIF_BOLD).get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	nm.position = Vector2(0, 0)
	nm.size = Vector2(minf(nw + 2, STAT_W), ROW_H)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(nm)
	if hint != "" and nw + 12 < STAT_W - 40:
		var h := UI.label(hint, UI.Face.ITALIC, 18, Config.SAND_FAINT)
		h.position = Vector2(nw + 12, 2)
		h.size = Vector2(STAT_W - nw - 12, ROW_H)
		h.clip_text = true
		h.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(h)


func _row_line(row: Control, h: float) -> void:
	var line := ColorRect.new()
	line.color = Color(Config.GOLD, 0.08)
	line.position = Vector2(0, h - 1)
	line.size = Vector2(inner_w(), 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)


## Lifetime games in the group, from the app. A blank box uses the games
## on record, shown faintly in it.
func _games_row(group: String) -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(inner_w(), ROW_H)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row_name(row, "Games played", "lifetime, from the app")
	var fy := (ROW_H - FIELD_H) * 0.5
	var saved: Dictionary = data.app_totals.get(group + "|" + GameData.GAMES_PLAYED, {})
	for i in data.players.size():
		var p := data.players[i]
		var f := number_field(Rect2(_col_x(i) - PAD, fy, _col_w(), FIELD_H), false, 5)
		f.text = saved.get(p, "")
		f.placeholder_text = str(_recorded.get("%s|%s" % [group, p], 0))
		f.select_all_on_focus = true
		row.add_child(f)
		_add_field({"kind": "games", "stat": -1, "group": group, "name": GameData.GAMES_PLAYED,
			"player": p, "control": f, "original": f.text, "numeric": true, "caption": null})
	_row_line(row, ROW_H)
	return row


func _stat_row(si: int, s: Dictionary) -> Control:
	var rh := _row_h()
	var row := Control.new()
	row.custom_minimum_size = Vector2(inner_w(), rh)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stat: String = s["stat"]
	var numeric := _is_numeric(s)
	var hint := ""
	if stat.begins_with("%"):
		hint = "percent"
	elif stat.begins_with("Avg."):
		hint = "average"
	if stat in lower_wins:
		hint += ("  ·  " if hint != "" else "") + "lowest wins"
	if not numeric and _sums():
		hint = "%s only" % data.year
	_row_name(row, labels.get(stat, stat.trim_prefix("Avg. ")), hint)
	var fy := (ROW_H - FIELD_H) * 0.5
	var saved: Dictionary = data.app_totals.get(s["group"] + "|" + stat, {})
	for i in data.players.size():
		var p := data.players[i]
		# A later year's number boxes hold the app's lifetime value; text
		# (and the first year) holds the year's own value.
		var value: String = saved.get(p, "") if _sums() and numeric else s["values"].get(p, "")
		var rect := Rect2(_col_x(i) - PAD, fy, _col_w(), FIELD_H)
		var c: Control
		var caption: Label = null
		if numeric:
			var f := number_field(rect, true, 7)
			f.text = value
			f.select_all_on_focus = true
			if _sums():
				# Last year's lifetime number, as a guide.
				f.placeholder_text = _prev.lifetime(s["group"], stat, p)
				caption = UI.label("", UI.Face.ITALIC, 18, Config.SAND_DIM, HORIZONTAL_ALIGNMENT_CENTER)
				caption.position = Vector2(rect.position.x, fy + FIELD_H + 2)
				caption.size = Vector2(rect.size.x, 24)
				caption.clip_text = true
				caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				row.add_child(caption)
			c = f
		elif stat == "Fave Alliance":
			c = _alliance_pick(rect, value)
		else:
			var t := LineEdit.new()
			t.position = rect.position
			t.size = rect.size
			t.alignment = HORIZONTAL_ALIGNMENT_CENTER
			t.add_theme_font_override("font", UI.font(UI.Face.SERIF))
			t.add_theme_font_size_override("font_size", 22)
			t.text = value
			t.text_changed.connect(func(_t): refresh())
			c = t
		row.add_child(c)
		_add_field({"kind": "stat", "stat": si, "group": s["group"], "name": stat, "player": p,
			"control": c, "original": value, "numeric": numeric, "caption": caption})
	_row_line(row, rh)
	return row


func _add_field(f: Dictionary) -> void:
	# Faint hints (last year's number, the record's games) so they never
	# pass for a typed value.
	if f["control"] is LineEdit:
		f["control"].add_theme_color_override("font_placeholder_color", Color(Config.SAND_FAINT, 0.75))
	_fields.append(f)
	_by_key["%s|%s|%s" % [f["group"], f["name"], f["player"]]] = f


## Averages, percentages and any stat whose values are all numbers.
func _is_numeric(s: Dictionary) -> bool:
	if s["stat"] == "Fave Alliance":
		return false
	if GameData.is_average(s["stat"]):
		return true
	var any := false
	for p in s["values"]:
		var v: String = s["values"][p]
		if v != "" and not v.is_valid_float():
			return false
		any = any or v != ""
	return any


## A drop-down of the alliances in config.gd (plus the current value if
## it is something else). Blank until one is picked.
func _alliance_pick(rect: Rect2, value: String) -> OptionButton:
	var pick := OptionButton.new()
	var names: Array = Config.ALLIANCES.map(func(a): return a["name"])
	if value != "" and value not in names:
		names.append(value)
	for n in names:
		pick.add_item(n)
	pick.select(names.find(value))
	pick.position = rect.position
	pick.size = rect.size
	pick.clip_text = true
	pick.fit_to_longest_item = false
	pick.alignment = HORIZONTAL_ALIGNMENT_CENTER
	pick.add_theme_font_size_override("font_size", 22)
	pick.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pick.item_selected.connect(func(_i): refresh())
	return pick


func _value_of(f: Dictionary) -> String:
	var c: Control = f["control"]
	if c is OptionButton:
		return c.get_item_text(c.selected) if c.selected >= 0 else ""
	var t: String = c.text.strip_edges()
	if f["numeric"] and t.ends_with("."):
		t = t.trim_suffix(".")
	return t


## Lifetime games for a group and player: the box, or the record if blank.
func _games_now(group: String, player: String) -> int:
	var v := _value_of(_by_key["%s|%s|%s" % [group, GameData.GAMES_PLAYED, player]])
	return int(v) if v.is_valid_int() else _recorded.get("%s|%s" % [group, player], 0)


## This year's figure for a later year's number box, from what is typed.
func _figure(f: Dictionary) -> String:
	var share: String = Config.CORE_STAT_SHARE_OF_GAMES.get(f["name"], "")
	var share_f: Dictionary = _by_key.get("%s|%s|%s" % [f["group"], share, f["player"]], {})
	return data.year_figure_for(_prev, f["group"], f["name"], f["player"], _value_of(f),
		_games_now(f["group"], f["player"]), _value_of(share_f) if not share_f.is_empty() else "")


func refresh() -> void:
	var changed := 0
	var bad := 0
	var blank := 0
	var asked := 0
	for f in _fields:
		var v := _value_of(f)
		if v != f["original"]:
			changed += 1
		var ok := true
		if f["kind"] == "stat":
			asked += 1
			if v == "":
				blank += 1
				ok = not f["numeric"]   # an alliance can wait to be picked
			elif f["numeric"] and (not v.is_valid_float() or (f["name"].begins_with("%") and float(v) > 100.0)):
				ok = false
		if not ok:
			bad += 1
		var c: Control = f["control"]
		if c is LineEdit:
			if not ok and v != "":
				c.add_theme_stylebox_override("normal", UI.box(Color(Config.RECORD_COLOUR, 0.1), Config.RECORD_COLOUR, 12, 4))
			elif v != f["original"]:
				c.add_theme_stylebox_override("normal", UI.box(Color(Config.GOLD, 0.1), Config.GOLD, 12, 4))
			else:
				c.remove_theme_stylebox_override("normal")
		if f["caption"]:
			_set_caption(f, ok and v != "")
	var red := Config.RECORD_COLOUR.to_html(false)
	var gold := Config.GOLD_BRIGHT.to_html(false)
	if _sums() and blank == asked:
		set_status("Type the lifetime numbers the app shows now. The line under each box is [b]%s's own figure[/b], worked out from %s's." \
			% [data.year, _prev.year], false)
	elif bad > 0:
		set_status("[color=#%s]%s empty or over 100%%. Every stat needs a number for each player.[/color]"
			% [red, "1 box is" if bad == 1 else "%d boxes are" % bad], false)
	elif changed == 0:
		set_status("Change any number, then save. Changed boxes are outlined in gold.", false)
	else:
		var what := "Muad'Dib and the favourite alliances"
		var msg := "[color=#%s]%s changed.[/color]  Saving updates %s for %s." \
			% [gold, UI.plural(changed, "value"), what, data.year]
		var guessed := _guessed_games()
		if guessed != "":
			msg += "  " + guessed
		set_status(msg, true)


## The line under a later year's box: this year's figure, or why not.
func _set_caption(f: Dictionary, typed: bool) -> void:
	var cap: Label = f["caption"]
	if not typed:
		cap.text = ""
		return
	var v := _figure(f)
	if v != "":
		cap.text = "%s%s in %s" % [v, "%" if f["name"].begins_with("%") else "", data.year]
		cap.add_theme_color_override("font_color", Config.GOLD_BRIGHT)
	elif _games_now(f["group"], f["player"]) <= _prev.lifetime_games(f["group"], f["player"])["value"]:
		cap.text = "no games in %s" % data.year
		cap.add_theme_color_override("font_color", Config.SAND_FAINT)
	else:
		cap.text = "%s's number missing" % _prev.year
		cap.add_theme_color_override("font_color", Config.RECORD_COLOUR)


## A note when this year's games come from the app but last year's are
## the record's count, as the two may not match.
func _guessed_games() -> String:
	if not _sums():
		return ""
	for f in _fields:
		if f["kind"] == "games" and _value_of(f) != "" \
				and not _prev.lifetime_games(f["group"], f["player"])["typed"]:
			return "%s has no games-played numbers saved, so its record is used." % _prev.year
	return ""


func submit() -> void:
	var changed := 0
	for f in _fields:
		if _value_of(f) != f["original"]:
			changed += 1
	# The app's numbers as typed: kept for next year's sums.
	var totals := []
	var by_stat := {}
	for f in _fields:
		if not f["numeric"]:
			continue
		var key: String = f["group"] + "|" + f["name"]
		if not by_stat.has(key):
			by_stat[key] = {"group": f["group"], "stat": f["name"], "values": {}}
			totals.append(by_stat[key])
		by_stat[key]["values"][f["player"]] = _value_of(f)
	var err := data.save_app_totals(totals)
	if err != "":
		show_error(err)
		return
	# The year's own stats: typed in the first year, worked out after it.
	var stats := []
	for s in data.core_stats:
		stats.append({"group": s["group"], "stat": s["stat"], "values": s["values"].duplicate()})
	for f in _fields:
		if f["kind"] != "stat":
			continue
		stats[f["stat"]]["values"][f["player"]] = _figure(f) if _sums() and f["numeric"] else _value_of(f)
	err = data.save_core_stats(stats)
	if err == "":
		err = GameData.update_year_after(data.year)
	if err != "":
		show_error(err)
		return
	saved.emit("%s core stats saved: %s changed." % [data.year, UI.plural(changed, "value")], data.year)
	close()
