class_name PointsBoard
extends Control
## Every award that scores points, in clustered rows by what it is worth:
## the 10-point awards first, then 5, 3 and 1 (whatever values are set in
## Config.AWARD_POINTS). Used by the opening "honours at stake" screen and
## the closing tally, so the two screens match.
##
## Set position and size, add it to the slide, then call setup(). On the
## tally, reveal(i) fills card i with its winners and their points.

const LABEL_W := 128.0
const GAP := 12.0
const TIER_GAP := 22.0
const MAX_CARD_H := 100.0
const MIN_CARD_H := 84.0
const PAD := 22.0

var data: GameData
## One per award, top tier first: {entry, panel, style, about, result, tier}
var cards := []
var _tiers := []     # {points, label, rule}


func setup(game_data: GameData, tiers: Array) -> void:
	data = game_data
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tiers.is_empty():
		return
	var area_w := size.x - LABEL_W
	var cols := _columns(tiers)
	var card_h := _card_h(tiers, cols)
	var y := 0.0
	for t in tiers.size():
		var list: Array = tiers[t]["entries"]
		var tier_cols := mini(list.size(), cols)
		var card_w := (area_w - GAP * (tier_cols - 1)) / tier_cols
		var rows := ceili(list.size() / float(tier_cols))
		var tier_h := rows * card_h + (rows - 1) * GAP
		# One title size per tier, so a long name doesn't stand out smaller.
		var title_px := 30 if t == 0 else 27
		for e in list:
			title_px = mini(title_px, _fit(e["title"], UI.Face.SERIF_BOLD, title_px, 18, card_w - PAD * 2))
		var label := "???" if tiers[t].get("mystery", false) else str(tiers[t]["points"])
		_tiers.append(_make_tier_label(label, tiers[t]["points"], y, tier_h, t == 0))
		for i in list.size():
			var rect := Rect2(LABEL_W + (i % tier_cols) * (card_w + GAP),
				y + (i / tier_cols) * (card_h + GAP), card_w, card_h)
			cards.append(_make_card(list[i], rect, t, title_px))
		y += tier_h + TIER_GAP


## The fewest columns that still fit every row at a readable height.
func _columns(tiers: Array) -> int:
	for c in range(2, 7):
		if _card_h(tiers, c) >= MIN_CARD_H:
			return c
	return 6


func _card_h(tiers: Array, cols: int) -> float:
	var rows := 0
	for t in tiers:
		rows += ceili(t["entries"].size() / float(mini(t["entries"].size(), cols)))
	var gaps := TIER_GAP * (tiers.size() - 1) + GAP * (rows - tiers.size())
	return minf(MAX_CARD_H, (size.y - gaps) / rows)


func _make_tier_label(text: String, points: int, y: float, h: float, top: bool) -> Dictionary:
	var box := Control.new()
	box.position = Vector2(0, y)
	box.size = Vector2(LABEL_W - 24, h)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	# The numeral's cap height lines up with the first row of cards.
	var f := UI.font(UI.Face.NUMBER)
	var num_h := f.get_height(60)
	var cap_top := f.get_ascent(60) - 0.7 * 60
	var n := UI.label(text, UI.Face.NUMBER, 60 if text.is_valid_int() else 40, Color.WHITE if top else Config.GOLD,
		HORIZONTAL_ALIGNMENT_LEFT)
	if top:
		n.material = UI.gold_material()
	n.position = Vector2(-2, 12 - cap_top)
	if not text.is_valid_int():
		# "???" is set smaller, with its top level with the cards.
		n.position.y = 12 - (f.get_ascent(40) - 0.7 * 40)
		n.size.y = f.get_height(40)
	n.size = Vector2(LABEL_W - 24, num_h)
	box.add_child(n)
	var e := UI.eyebrow("point" if points == 1 else "points", 12, Config.SAND_DIM)
	e.position = Vector2(0, 12 + 0.7 * 60 + 8)
	e.size = Vector2(LABEL_W - 24, 20)
	box.add_child(e)
	# A gold hairline joins the tier's cards to its number.
	var rule := ColorRect.new()
	rule.color = Color(Config.GOLD, 0.35)
	rule.position = Vector2(LABEL_W - 14, y + 4)
	rule.size = Vector2(1, h - 8)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)
	return {"points": points, "box": box, "rule": rule, "numeral": n, "cap_top": cap_top, "num_h": num_h}


## Is tier t still showing "???"?
func is_masked(t: int) -> bool:
	return not _tiers[t]["numeral"].text.is_valid_int()


## Turns tier t's "???" into its points, with a flourish. Returns the tween.
func unmask(t: int) -> Tween:
	var tier: Dictionary = _tiers[t]
	var n: Label = tier["numeral"]
	var tw := create_tween()
	tw.tween_property(n, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func(): _set_numeral(t))
	tw.tween_property(n, "modulate:a", 1.0, 0.5)
	tw.parallel().tween_property(n, "scale", Vector2.ONE, 0.6).from(Vector2(1.4, 1.4)) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func():
		var b: Control = tier["box"]
		add_child(GoldBurst.new(Rect2(b.position + Vector2(0, 10), Vector2(LABEL_W - 24, 60)), 120)))
	return tw


## The end state of unmask(t), for a click that skips the animation.
func finish_unmask(t: int) -> void:
	_set_numeral(t)
	var n: Label = _tiers[t]["numeral"]
	n.modulate.a = 1.0
	n.scale = Vector2.ONE


func _set_numeral(t: int) -> void:
	var tier: Dictionary = _tiers[t]
	var n: Label = tier["numeral"]
	n.text = str(tier["points"])
	n.add_theme_font_size_override("font_size", 60)
	n.position.y = 12 - tier["cap_top"]
	n.size.y = tier["num_h"]
	n.pivot_offset = Vector2(24, tier["num_h"] * 0.5)


func _make_card(e: Dictionary, r: Rect2, tier: int, title_px: int) -> Dictionary:
	var st := UI.panel_style(Config.GOLD, 0.45 if tier == 0 else 0.22, 0.85)
	st.shadow_size = 8
	var panel := UI.panel(r, st)
	panel.clip_contents = true
	add_child(panel)
	var inner_w := r.size.x - PAD * 2
	var title_h := UI.font(UI.Face.SERIF_BOLD).get_height(title_px)
	var line_h := UI.font(UI.Face.ITALIC).get_height(22)
	var tuck := 6.0
	var y0 := (r.size.y - (title_h + line_h - tuck)) * 0.5
	var t := UI.label(e["title"], UI.Face.SERIF_BOLD, title_px, Config.SAND)
	t.position = Vector2(PAD, y0)
	t.size = Vector2(inner_w, title_h)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	panel.add_child(t)
	var line_y := y0 + title_h - tuck
	# Shrink a long line a little before trimming it.
	var about := UI.label(e["about"], UI.Face.ITALIC, _fit(e["about"], UI.Face.ITALIC, 22, 19, inner_w - 2), Config.SAND_DIM)
	about.position = Vector2(PAD + 1, line_y)
	about.size = Vector2(inner_w, line_h)
	about.clip_text = true
	about.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	panel.add_child(about)
	var result := _make_result(e, Rect2(PAD, line_y, inner_w, line_h))
	result.modulate.a = 0.0
	panel.add_child(result)
	# Winner colours along the left edge, shown with the result.
	var edge := VBoxContainer.new()
	edge.add_theme_constant_override("separation", 0)
	edge.position = Vector2(0, 0)
	edge.size = Vector2(3, r.size.y)
	edge.modulate.a = 0.0
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for p in _order(e):
		var bar := ColorRect.new()
		bar.color = data.colour_of(p)
		bar.custom_minimum_size = Vector2(3, 0)
		bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
		edge.add_child(bar)
	panel.add_child(edge)
	return {"entry": e, "panel": panel, "style": st, "about": about, "result": result,
		"edge": edge, "tier": tier}


## Winners, most points first.
func _order(e: Dictionary) -> Array:
	var w: Dictionary = e["winners"]
	var ps := w.keys()
	ps.sort_custom(func(a, b): return w[a] > w[b] if w[a] != w[b] else data.players.find(a) < data.players.find(b))
	return ps


## The line that replaces "about" once the winner is revealed: the names
## in their colours and "+N" at the right. Per-item awards (core stats)
## show a colour chip and points for each player instead.
func _make_result(e: Dictionary, r: Rect2) -> Control:
	var root := Control.new()
	root.position = r.position
	root.size = r.size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w: Dictionary = e["winners"]
	var ps := _order(e)
	if ps.is_empty():
		var none := UI.label("No winner", UI.Face.ITALIC, 22, Config.SAND_DIM)
		none.size = r.size
		root.add_child(none)
		return root
	if e.has("per"):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		row.size = r.size
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for p in ps:
			var chip := HBoxContainer.new()
			chip.add_theme_constant_override("separation", 7)
			var sw := ColorRect.new()
			sw.color = data.colour_of(p)
			sw.custom_minimum_size = Vector2(4, 20)
			sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			chip.add_child(sw)
			chip.add_child(UI.label("+%d" % w[p], UI.Face.NUMBER, 22, Config.GOLD_BRIGHT))
			row.add_child(chip)
		root.add_child(row)
		return root
	# "+3" at the right, with "each" beside it when the award is shared.
	var pts: int = w[ps[0]]
	var badge := HBoxContainer.new()
	badge.add_theme_constant_override("separation", 6)
	badge.alignment = BoxContainer.ALIGNMENT_END
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plus := "+%d" % pts
	var badge_w := UI.font(UI.Face.NUMBER).get_string_size(plus, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	badge.add_child(UI.label(plus, UI.Face.NUMBER, 24, Config.GOLD_BRIGHT))
	if ps.size() > 1:
		badge.add_child(UI.label("each", UI.Face.ITALIC, 22, Config.SAND_DIM))
		badge_w += 6 + UI.font(UI.Face.ITALIC).get_string_size("each", HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	badge.position = Vector2(r.size.x - badge_w - 2, 0)
	badge.size = Vector2(badge_w + 2, r.size.y)
	root.add_child(badge)
	# Names in their colours, joined by "&", shrunk to fit beside the badge.
	# Too many to fit: a colour chip each and "shared by N" instead.
	var room := r.size.x - badge_w - 18
	var names := ps.map(func(p): return data.name_of(p))
	var joined := " & ".join(names)
	var px := _fit(joined, UI.Face.SERIF_BOLD, 24, 18, room)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.size = Vector2(room, r.size.y)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if UI.font(UI.Face.SERIF_BOLD).get_string_size(joined, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		row.add_theme_constant_override("separation", 7)
		for p in ps:
			var sw := ColorRect.new()
			sw.color = data.colour_of(p)
			sw.custom_minimum_size = Vector2(4, 20)
			sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(sw)
		row.add_child(UI.label(" shared by %d" % ps.size(), UI.Face.ITALIC, 22, Config.SAND))
	else:
		for i in ps.size():
			if i > 0:
				row.add_child(UI.label(" & ", UI.Face.ITALIC, px, Config.SAND_DIM))
			row.add_child(UI.label(names[i], UI.Face.SERIF_BOLD, px, data.colour_of(ps[i])))
	root.add_child(row)
	return root


## Largest size from `big` down to `small` at which text fits `width`.
func _fit(text: String, face: UI.Face, big: int, small: int, width: float) -> int:
	var f := UI.font(face)
	var px := big
	while px > small and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px


## Fills card i with its winners. Returns the tween so a slide can let a
## click finish it early (see finish()).
func reveal(i: int) -> Tween:
	var c: Dictionary = cards[i]
	var st: StyleBoxFlat = c["style"]
	var result: Control = c["result"]
	result.position.x -= 12
	var tw := create_tween().set_parallel()
	tw.tween_property(st, "border_color", Color(Config.GOLD_BRIGHT, 0.9), 0.35)
	tw.tween_property(c["about"], "modulate:a", 0.0, 0.25)
	tw.tween_property(result, "modulate:a", 1.0, 0.6).set_delay(0.2)
	tw.tween_property(result, "position:x", result.position.x + 12, 0.7).set_delay(0.2) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c["edge"], "modulate:a", 1.0, 0.5).set_delay(0.2)
	tw.tween_property(st, "border_color", Color(Config.GOLD, 0.6), 0.8).set_delay(0.6)
	var p: Panel = c["panel"]
	tw.tween_callback(func(): add_child(GoldBurst.new(Rect2(p.position + Vector2(20, 10), p.size - Vector2(40, 20)), 70))) \
		.set_delay(0.2)
	return tw


## Puts card i in its revealed state at once.
func finish(i: int) -> void:
	var c: Dictionary = cards[i]
	c["about"].modulate.a = 0.0
	var result: Control = c["result"]
	result.modulate.a = 1.0
	result.position.x = PAD
	c["edge"].modulate.a = 1.0
	c["style"].border_color = Color(Config.GOLD, 0.6)


## Fades the tiers in from the top, one after another.
func fade_in(delay := 0.2) -> void:
	var by_tier := {}
	for c in cards:
		c["panel"].modulate.a = 0.0
		by_tier[c["tier"]] = by_tier.get(c["tier"], []) + [c["panel"]]
	for t in _tiers.size():
		var nodes: Array = [_tiers[t]["box"], _tiers[t]["rule"]] + by_tier.get(t, [])
		var k := 0
		for n in nodes:
			n.modulate.a = 0.0
			create_tween().tween_property(n, "modulate:a", 1.0, 0.6).set_delay(delay + t * 0.35 + k * 0.05)
			k += 1
