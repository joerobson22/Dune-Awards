class_name Awards
extends RefCounted
## ════════════════════════════════════════════════════════════════════
##  ★ THE RUNNING ORDER ★
##  Every slide in the ceremony, top to bottom. To add an award, add a
##  line to this list. To drop or reorder one, move or delete its line.
##  README.md has worked examples.
## ════════════════════════════════════════════════════════════════════

static func running_order(data: GameData) -> Array[Slide]:
	return _in_play(data, [
		TitleSlide.new(),
		PointsAtStakeSlide.new(),  # every award and its points, by tier

		SectionSlide.new("Part one", "The players",
			"Loyalties, misfortunes and the minds behind the moves"),
		FaveAllianceSlide.new(),  # one column per alliance, revealed in turn
		HonoursSlide.new([      # silly awards
			{"eyebrow": "Fed to the worm", "title": "Most 4th places",
				"values": data.finishes(4), "unit": "4th place"},
			{"eyebrow": "Bronze, again", "title": "Most 3rd places",
				"values": data.finishes(3), "unit": "3rd place"},
			{"eyebrow": "So close, so far", "title": "Most 2nd places",
				"values": data.finishes(2), "unit": "2nd place"},
			{"eyebrow": "A bad day on Arrakis", "title": "Lowest VP finish",
				"values": _lowest_vp(data), "unit": "victory point", "lowest_wins": true,
				"detail": func(p): return _lowest_detail(data, p)},
		]),
		CoreStatsSlide.new(muad_dib_options()),  # Muad'Dib: a point per core stat

		SectionSlide.new("Part two", "The long war",
			"Honours earned across every game"),
		WinsRaceSlide.new(),      # Lisan Al-Gaib · Points the Way · Chaumurky
		VpRaceSlide.new(),        # Shai Hulud · Treachery

		SectionSlide.new("Part three", "The four boxes",
			"One honour for each era of the Imperium"),
		_mode_award(data, "Base", "Duke of Arrakis"),
		_mode_award(data, "IX", "Leader of IX"),
		_mode_award(data, "Immortality", "Tleilax Master"),
		_mode_award(data, "Uprising", "Imperium Lord"),
		
		LeaderAwardsSlide.new(["Baron", "Rabban", "Paul", "Leto", "Ariana", "Memnon", "Ilban"], "Base Leader Award"),
		# Second award on this slide: best win rate as Rhombur (3+ games).
		LeaderAwardsSlide.new(["Ilesa", "Armand", "Tessia", "Rhombur", "Yuna", "Hundro"], "IX Leader Award",
			["Rhombur"], "Rhombur-Vernius Special Recognition Award"),
		LeaderAwardsSlide.new(["Muad'Dib", "Corrino", "Irulan", "Margot", "Feyd-Rautha", "Gurney", "Amber", "Staban", "Jessica"], "Uprising Leader Award"),

		# ── Add new award slides here ──────────────────────────────
		# RankingRevealSlide.new({
		#     "eyebrow": "House Atreides",
		#     "title": "The Kwisatz Haderach",
		#     "subtitle": "Most games played as Paul",
		#     "values": data.leader_plays("Paul"),
		#     "unit": "game",
		# }),
		# ───────────────────────────────────────────────────────────

		# Every award again, winners revealed with their points and a live
		# points table. Ends with the Kwisatz Haderach card: most points.
		# (FinaleSlide.new() shows every winner on one screen, without points.)
		PointsTallySlide.new(),

		# Leaderboards, the game record and "Add new game". S jumps here.
		StatsOverviewSlide.new(),
	])


## The Muad'Dib slide's options: names shown for the app's stats, and
## the stats where lower wins. "Change core stats" uses the same names.
static func muad_dib_options() -> Dictionary:
	return {
		"labels": {
			"Avg. SMF": "Spice Must Flow",
			"Avg. Spice Remaining": "Spice left over",
			"% Games w/ SM": "Games with Swordmaster",
			"% Games w/ HC": "Games with High Council",
			"Avg. Swordmaster": "Swordmaster round",
			"Avg. High Council": "High Council round",
		},
		# The round you got it in: earlier is better.
		"lower_wins": ["Avg. Swordmaster", "Avg. High Council"],
	}


## Drops awards with nothing to give this year: an expansion with no
## games, a Leader Award where none of its leaders were played, or core
## stats and favourite alliances not saved yet. Their points then leave
## the honours-at-stake screen and the tally too.
static func _in_play(data: GameData, order: Array) -> Array[Slide]:
	var out: Array[Slide] = []
	for s in order:
		if s == null:
			continue
		s.data = data
		var empty: bool = (s is LeaderAwardsSlide and not s.leaders.any(
				func(l): return data.leader_plays(l).values().any(func(n): return n > 0))) \
			or (s is CoreStatsSlide and s.get_awards().is_empty()) \
			or (s is FaveAllianceSlide and s._fans().is_empty())
		if empty:
			s.free()
			continue
		out.append(s)
	# A part heading with none of its awards left goes too.
	for i in range(out.size() - 1, -1, -1):
		if out[i] is SectionSlide and (i == out.size() - 1 or out[i + 1] is SectionSlide
				or out[i + 1] is PointsTallySlide or out[i + 1] is StatsOverviewSlide):
			out[i].free()
			out.remove_at(i)
	return out


## Most wins in one expansion, revealed 4th to 1st. Level scores are
## split by total VPs in that expansion. Left out (null) if the year has
## no games in that expansion.
static func _mode_award(data: GameData, code: String, title: String) -> RankingRevealSlide:
	var n := data.games_in(code).size()
	if n == 0:
		return null
	var vp := data.total_vp(code)
	return RankingRevealSlide.new({
		"eyebrow": data.expansion_name(code),
		"title": title,
		"subtitle": "Most wins in %s  ·  %s played" % [data.expansion_name(code), UI.plural(n, "game")],
		"values": data.wins(code),
		"unit": "win",
		"tiebreak": vp,
		"tiebreak_name": "total VP",
		"about": "Most wins in %s" % data.expansion_name(code),
		"detail": func(p): return _mode_detail(data, code, vp, p),
	})


static func _mode_detail(data: GameData, code: String, vp: Dictionary, p: String) -> String:
	var n := data.games_in(code).size()
	var fav := data.favourite_winning_leader(p, code)
	var line := "%d VP across %s" % [vp[p], UI.plural(n, "game")]
	return line + ("  ·  most wins as %s" % fav if fav != "" else "")


## Win rate (0–100) with one leader; -1 for players who never played them.
static func _rate(data: GameData, leader: String) -> Dictionary:
	var d := {}
	var rec := data.leader_record(leader)
	for p in rec:
		d[p] = 100.0 * rec[p]["wins"] / rec[p]["plays"] if rec[p]["plays"] > 0 else -1.0
	return d


static func _record_detail(data: GameData, leader: String, p: String) -> String:
	var r: Dictionary = data.leader_record(leader)[p]
	return "never played" if r["plays"] == 0 else "%d of %d won" % [r["wins"], r["plays"]]


## Flip a score so fewer counts as better in a tie-break.
static func _neg(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = -d[k]
	return out


static func _lowest_vp(data: GameData) -> Dictionary:
	var d := {}
	for p in data.players:
		d[p] = data.lowest_game_of(p)["vp"]
	return d


static func _lowest_detail(data: GameData, p: String) -> String:
	var g := data.lowest_game_of(p)
	return "as %s, game %d" % [g["leader"], g["game"]]
