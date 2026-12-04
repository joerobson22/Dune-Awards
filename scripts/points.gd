class_name Points
extends RefCounted
## The points race for the Kwisatz Haderach. Reads every award the
## ceremony hands out (each slide's get_scored_awards()), weighs it with
## Config.AWARD_POINTS, and adds up who has what.
##
## The weights themselves live in scripts/config.gd.

## Every scored award in the ceremony, in running order:
##   [{title, about, points, winners: {player -> points earned}}]
## `points` is what the award is worth to one winner. Awards that score
## per item (the core stats) carry `per` = how many items there are.
static func entries(ceremony: Array) -> Array:
	var out := []
	for s in ceremony:
		if not (s is Slide):
			continue
		for a in s.get_scored_awards():
			out.append(_entry(a))
	return out


static func _entry(a: Dictionary) -> Dictionary:
	var key: String = a.get("points_key", a["title"])
	var pts := worth(key)
	var winners := {}
	if a.has("counts"):
		# One lot of points per item won, e.g. per core stat led.
		for p in a["counts"]:
			if a["counts"][p] > 0:
				winners[p] = a["counts"][p] * pts
	else:
		for p in a["winners"]:
			winners[p] = pts
	var e := {"title": a["title"], "about": a.get("about", ""), "points": pts, "winners": winners}
	if a.has("per"):
		e["per"] = a["per"]
	return e


## What one award is worth, from Config.AWARD_POINTS.
static func worth(key: String) -> int:
	if Config.AWARD_POINTS.has(key):
		return int(Config.AWARD_POINTS[key])
	push_warning("No points set for \"%s\" in Config.AWARD_POINTS; using %d." \
		% [key, Config.DEFAULT_AWARD_POINTS])
	return Config.DEFAULT_AWARD_POINTS


## player -> total points, from entries(). Everyone starts at 0.
static func totals(list: Array, players: Array) -> Dictionary:
	var t := {}
	for p in players:
		t[p] = 0
	for e in list:
		for p in e["winners"]:
			t[p] = t.get(p, 0) + e["winners"][p]
	return t


## Entries grouped by what they are worth, highest first:
##   [{points, entries: [...]}]. Running order is kept within a tier.
static func tiers(list: Array) -> Array:
	var by := {}
	for e in list:
		if not by.has(e["points"]):
			by[e["points"]] = []
		by[e["points"]].append(e)
	var values := by.keys()
	values.sort()
	values.reverse()
	return values.map(func(v): return {"points": v, "entries": by[v]})
