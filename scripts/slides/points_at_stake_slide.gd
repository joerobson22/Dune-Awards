class_name PointsAtStakeSlide
extends PointsSlide
## The opening screen: every award up for grabs tonight, grouped by the
## points it is worth, highest first. The points table stays blank: the
## totals are only revealed at the close (PointsTallySlide), to keep the
## suspense. Weights are set in Config.AWARD_POINTS.


func header_text() -> Array:
	return ["Before the first honour", "The honours at stake",
		"Every award carries points. The most points at the close takes the Kwisatz Haderach."]


func build() -> void:
	super()
	for p in data.players:
		table.set_cell(p, "points", "?")
	var total := 0
	for e in entries:
		total += e["points"] * e.get("per", 1)
	set_note("The grand prize", "Kwisatz Haderach", [
		"Most points at the close wins. %d to be won." % total,
		"A shared award gives each winner its points.",
		"Level on points? Total VP decides.",
		"The tally stays secret until the end.",
	], Config.GOLD_BRIGHT)
	board.fade_in()
	for n in [table, note]:
		n.modulate.a = 0.0
		tween().tween_property(n, "modulate:a", 1.0, 0.8).set_delay(0.3)
