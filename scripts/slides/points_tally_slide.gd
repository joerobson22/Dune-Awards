class_name PointsTallySlide
extends PointsSlide
## The closing tally, a callback to the opening "honours at stake" screen.
## Each click reveals one award's winner and their points, from the
## 1-point awards up to the biggest, while the points table on the right
## climbs and re-sorts. A mystery award (Config.MYSTERY_AWARDS) comes
## last: one click reveals its name, the next its winner. The
## final click crowns the Kwisatz Haderach with the winner's card.

var _score := {}
var _order := []     # card indices in reveal order: smallest awards first


func header_text() -> Array:
	return ["The reckoning", "The tally",
		"Every honour, its winner and its points. The most points takes the Kwisatz Haderach."]


func build() -> void:
	super()
	for p in data.players:
		_score[p] = 0
		table.set_cell(p, "points", "0")
	for i in range(board.cards.size() - 1, -1, -1):
		_order.append(i)
	# Bottom tier first; within a tier, keep the running order.
	# Mystery awards go after everything else.
	_order.sort_custom(func(a, b):
		var ma: bool = board.is_masked(a)
		var mb: bool = board.is_masked(b)
		if ma != mb:
			return mb
		var ta: int = board.cards[a]["tier"]
		var tb: int = board.cards[b]["tier"]
		return ta > tb if ta != tb else a < b)
	set_note("%d honours to count" % board.cards.size(), "Who leads?",
		["Click to reveal each winner, from the smallest honours to the greatest."])
	for k in _order.size():
		if board.is_masked(_order[k]):
			add_step(_unmask.bind(k))
		add_step(_reveal.bind(k))
	add_award_card_steps([Points.haderach_award(entries, data)])


func _unmask(k: int) -> void:
	var i: int = _order[k]
	var e: Dictionary = board.cards[i]["entry"]
	var tw := board.unmask(i)
	set_note("The mystery honour", e["title"],
		[e["about"], "Worth %s. Who takes it?" % UI.plural(e["points"], "point")], Config.GOLD_BRIGHT)
	play(tw, func(): board.finish_unmask(i))


func _reveal(k: int) -> void:
	var i: int = _order[k]
	var e: Dictionary = board.cards[i]["entry"]
	var tw := board.reveal(i)
	var w: Dictionary = e["winners"]
	for p in w:
		_score[p] += w[p]
	_update_table(w)
	_note_for(e, k)
	play(tw, func(): board.finish(i))


func _update_table(gained: Dictionary) -> void:
	for p in data.players:
		var cap := "+%d" % gained[p] if gained.has(p) else ""
		table.set_cell(p, "points", str(_score[p]), cap)
		if gained.has(p):
			table.flash_cell(p, "points", Config.GOLD_BRIGHT)
	table.sort_by(_score)


func _note_for(e: Dictionary, k: int) -> void:
	var w: Dictionary = e["winners"]
	var tier := "%s%s  ·  %d of %d" % [UI.plural(e["points"], "point"), " each" if e.has("per") else "",
		k + 1, _order.size()]
	if w.is_empty():
		set_note(tier, e["title"], ["No winner, no points."])
		return
	var ps := w.keys()
	ps.sort_custom(func(a, b): return w[a] > w[b])
	var lines := []
	if e.has("per"):
		for p in ps:
			lines.append("%s  +%d" % [data.name_of(p), w[p]])
		set_note(tier, e["title"], lines)
		return
	var names := " & ".join(ps.map(func(p): return data.name_of(p)))
	lines.append(e["title"] + ("  ·  shared, %d points each" % w[ps[0]] if ps.size() > 1 else ""))
	if k == _order.size() - 1:
		lines.append("Every honour is counted. Next, the Kwisatz Haderach.")
	set_note(tier, names, lines, data.colour_of(ps[0]) if ps.size() == 1 else Config.SAND,
		"+%d" % w[ps[0]])
