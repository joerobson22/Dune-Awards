class_name KwisatzSlide
extends RankingRevealSlide
## The overall award: most points from every award tonight. What each
## award is worth is set in Config.AWARD_POINTS. Level on points? Total
## VP across every game decides, as for the other awards.

func _init() -> void:
	super({"eyebrow": "He who sees possible realities all at once",
		"title": "Kwisatz Haderach",
		"subtitle": "Most points from tonight's honours", "unit": "point"})


## The Haderach is decided by the other awards' points; it scores none.
func get_scored_awards() -> Array:
	return []


func _rank() -> Array:
	opts["values"] = Points.totals(Points.entries(ceremony), data.players)
	opts["tiebreak"] = data.total_vp()
	opts["tiebreak_name"] = "total VP"
	return super()
