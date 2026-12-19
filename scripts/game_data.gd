class_name GameData
extends RefCounted
## Loads one year's games.csv and core_stats.csv (with the shared
## players.csv), and answers questions about them.
## Every award reads its numbers from the helpers in the STATS section,
## so a new award usually needs one of these, or a new one beside them.

## Each game: {number, expansion, results: Array[Dictionary], winner: Dictionary}
## Each result: {player, leader, vp, spice, solari, water, chaumurky, winner, win_method}
## Missing tie-break numbers are stored as -1.
var games: Array[Dictionary] = []
var players: Array[String] = []
var display_names := {}
var colours := {}
## Real name -> player tag, from the "person" column of players.csv.
var person_to_player := {}
## The app's per-person stats, in file order:
## [{group, stat, values: {player tag -> String}}]
var core_stats: Array[Dictionary] = []
## The year loaded: the name of its folder in the data folder.
var year := ""
## The app's lifetime numbers as last typed into "Change core stats" for
## this year: "group|stat" -> {player tag -> String}. Each group also has
## a "Games played" entry. Empty if never saved.
var app_totals := {}

const GAMES_HEADER := "game,expansion,player,leader,vp,spice,solari,water,chaumurky,winner,win_method"
const GAMES_PLAYED := "Games played"

const _FALLBACK_COLOURS := ["#D9483B", "#4FAE6E", "#5B83E0", "#E6C437", "#C98AD8", "#E0B04A"]


# ════════════════════════════════════════════════════════════════════
#  LOADING
# ════════════════════════════════════════════════════════════════════

## Loads one year's files (the newest year if `which` is empty or
## unknown). Returns "" on success, or a message describing what went wrong.
## A year with no games yet loads without error: check `games`.
func load_all(which := "") -> String:
	var err := prepare_data_dir()
	if err != "":
		return err
	var list := years()
	if list.is_empty():
		return "No years found in %s." % data_folder()
	year = which if which in list else list[-1]
	err = _load_players(Config.PLAYERS_CSV)
	if err != "":
		return err
	err = _load_games(games_path(year))
	if err != "":
		return err
	err = _load_core_stats(core_stats_path(year))
	if err != "":
		return err
	if core_stats.is_empty():
		_core_stats_template()
	return _load_app_totals(app_totals_path(year))


## Makes the data folder and fills in anything it is missing: players.csv
## from the project's data/ folder, and a first year. The first year takes
## the games.csv and core_stats.csv the data folder held before years
## (or, on a new install, the project's own). This is how the data moves
## into a new install.
static func prepare_data_dir() -> String:
	DirAccess.make_dir_recursive_absolute(Config.DATA_DIR)
	var err := _seed(Config.PLAYERS_CSV, Config.SEED_DIR + "players.csv")
	if err != "" or not years().is_empty():
		return err
	var y := Config.FIRST_YEAR
	DirAccess.make_dir_recursive_absolute(year_dir(y))
	for file in [Config.GAMES_FILE, Config.CORE_STATS_FILE]:
		var old: String = Config.DATA_DIR + file
		if FileAccess.file_exists(old) and DirAccess.rename_absolute(old, year_dir(y) + file) == OK:
			continue
		err = _seed(year_dir(y) + file, Config.SEED_DIR + file)
		if err != "":
			return err
	if not FileAccess.file_exists(games_path(y)):
		err = write_file(games_path(y), GAMES_HEADER + "\n")
	return err if err != "" else _save_years([y])


## Copies `source` to `path` if `path` does not exist yet.
static func _seed(path: String, source: String) -> String:
	if FileAccess.file_exists(path) or not FileAccess.file_exists(source):
		return ""
	var out := FileAccess.open(path, FileAccess.WRITE)
	if out == null:
		return "Could not create %s (%s)." % [ProjectSettings.globalize_path(path),
			error_string(FileAccess.get_open_error())]
	out.store_buffer(FileAccess.get_file_as_bytes(source))
	out.close()
	return ""


## Where the data folder is on this computer, as a normal path.
static func data_folder() -> String:
	return ProjectSettings.globalize_path(Config.DATA_DIR)


# ── Years ────────────────────────────────────────────────────────────

## Every year, oldest first: the order of years.txt, then any year folder
## added by hand (one with a games.csv), by name.
static func years() -> Array[String]:
	var out: Array[String] = []
	if FileAccess.file_exists(Config.YEARS_LIST):
		for line in FileAccess.get_file_as_string(Config.YEARS_LIST).split("\n"):
			var y := line.strip_edges()
			if y != "" and y not in out and FileAccess.file_exists(games_path(y)):
				out.append(y)
	var extra := []
	for d in DirAccess.get_directories_at(Config.DATA_DIR):
		if d not in out and FileAccess.file_exists(games_path(d)):
			extra.append(d)
	extra.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
	out.append_array(extra)
	return out


static func year_dir(y: String) -> String:
	return Config.DATA_DIR + y + "/"


static func games_path(y: String) -> String:
	return year_dir(y) + Config.GAMES_FILE


static func core_stats_path(y: String) -> String:
	return year_dir(y) + Config.CORE_STATS_FILE


static func app_totals_path(y: String) -> String:
	return year_dir(y) + Config.APP_TOTALS_FILE


## The year before `y`, or "" for the first year.
static func year_before(y: String) -> String:
	var list := years()
	var i := list.find(y)
	return list[i - 1] if i > 0 else ""


## A suggested name for the next year: one on from the newest, if it is a number.
static func next_year_name() -> String:
	var list := years()
	if not list.is_empty() and list[-1].is_valid_int():
		return str(int(list[-1]) + 1)
	return str(Time.get_date_dict_from_system()["year"])


## Why `name` can't be a new year's name, or "" if it can.
static func check_year_name(name: String) -> String:
	var n := name.strip_edges()
	if n == "":
		return "Give the year a name."
	for c in n:
		if not (c.is_valid_identifier() or c.is_valid_int() or c in " -_'"):
			return "Use letters, numbers, spaces and dashes only."
	for y in years():
		if y.to_lower() == n.to_lower():
			return "%s already exists." % y
	return ""


## Starts a new, empty year: a folder with a games.csv holding only the
## header. Its core stats start blank. Returns "" on success.
static func new_year(name: String) -> String:
	var n := name.strip_edges()
	var err := check_year_name(n)
	if err != "":
		return err
	var made := DirAccess.make_dir_recursive_absolute(year_dir(n))
	if made != OK:
		return "Could not make the %s folder (%s)." % [n, error_string(made)]
	err = write_file(games_path(n), GAMES_HEADER + "\n")
	if err != "":
		return err
	var list := years()
	list.erase(n)
	list.append(n)
	return _save_years(list)


static func _save_years(list: Array) -> String:
	return write_file(Config.YEARS_LIST, "\n".join(list) + "\n")


## Replaces a data file in one go: writes a temporary copy, then swaps it in,
## so a crash part-way through can never leave half a file.
static func write_file(path: String, text: String) -> String:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "Could not save %s (%s)." % [path.get_file(), error_string(FileAccess.get_open_error())]
	f.store_string(text)
	f.close()
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK and FileAccess.file_exists(path):
		# Some systems won't rename over an existing file.
		DirAccess.remove_absolute(path)
		err = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		return "Could not save %s (%s)." % [path.get_file(), error_string(err)]
	return ""


static func _read_csv(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var header := f.get_csv_line()
	for i in header.size():
		header[i] = header[i].strip_edges().to_lower()
	var rows := []
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() == 1 and line[0].strip_edges() == "":
			continue
		var row := {}
		for i in header.size():
			row[header[i]] = line[i].strip_edges() if i < line.size() else ""
		rows.append(row)
	return rows


func _load_players(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""  # optional: tags are used as names and colours are picked
	for row in _read_csv(path):
		var tag: String = row.get("player", "")
		if tag == "":
			continue
		players.append(tag)
		var shown: String = row.get("display_name", "")
		display_names[tag] = shown if shown != "" else tag
		var person: String = row.get("person", "")
		if person != "":
			person_to_player[person] = tag
		var hex: String = row.get("colour", row.get("color", ""))
		if hex != "" and Color.html_is_valid(hex):
			colours[tag] = Color.html(hex)
	return ""


func _load_games(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "Could not find %s" % path
	var by_number := {}
	var line_no := 1
	for row in _read_csv(path):
		line_no += 1
		if not row.get("game", "").is_valid_int() or not row.get("vp", "").is_valid_int():
			return "games.csv line %d: 'game' and 'vp' must be whole numbers." % line_no
		var n := int(row["game"])
		var tag: String = row.get("player", "")
		if tag == "":
			return "games.csv line %d: the player column is empty." % line_no
		if not by_number.has(n):
			by_number[n] = {"number": n, "expansion": row.get("expansion", ""), "results": [], "winner": {}}
		by_number[n]["results"].append({
			"player": tag,
			"leader": row.get("leader", ""),
			"vp": int(row["vp"]),
			"spice": _num(row.get("spice", "")),
			"solari": _num(row.get("solari", "")),
			"water": _num(row.get("water", "")),
			"chaumurky": row.get("chaumurky", "") in ["1", "yes", "true", "y"],
			"winner": row.get("winner", "") in ["1", "yes", "true", "y"],
			"win_method": row.get("win_method", ""),
		})
		if tag not in players:
			players.append(tag)
	var numbers := by_number.keys()
	numbers.sort()
	for n in numbers:
		var g: Dictionary = by_number[n]
		var marked: Array = g["results"].filter(func(r): return r["winner"])
		if marked.is_empty():
			_decide_winner(g)
		else:
			g["winner"] = marked[0]
			if g["winner"]["win_method"] == "":
				g["winner"]["win_method"] = "VP"
		games.append(g)
	for i in players.size():
		var tag := players[i]
		if not display_names.has(tag):
			display_names[tag] = tag
		if not colours.has(tag):
			colours[tag] = Color.html(_FALLBACK_COLOURS[i % _FALLBACK_COLOURS.size()])
	return ""


## core_stats.csv: person,group,stat,value — one row per person per stat.
## People are matched to player tags through players.csv.
func _load_core_stats(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""  # optional
	var by_stat := {}
	for row in _read_csv(path):
		var person: String = row.get("person", "")
		var tag: String = person_to_player.get(person, "")
		if tag == "":
			return "%s: '%s' has no matching player. Add them to the person column of players.csv." \
				% [path.get_file(), person]
		var stat: String = row.get("stat", "")
		if not by_stat.has(stat):
			by_stat[stat] = {"group": row.get("group", ""), "stat": stat, "values": {}}
			core_stats.append(by_stat[stat])
		by_stat[stat]["values"][tag] = row.get("value", "")
	return ""


## A year with no core stats yet gets the stats of the latest year that
## has some, with every value blank, so "Change core stats" can fill them in.
func _core_stats_template() -> void:
	var list := years()
	for i in range(list.find(year) - 1, -1, -1):
		var other := GameData.new()
		other.person_to_player = person_to_player
		if other._load_core_stats(core_stats_path(list[i])) != "" or other.core_stats.is_empty():
			continue
		for s in other.core_stats:
			var blank := {}
			for p in s["values"]:
				blank[p] = ""
			core_stats.append({"group": s["group"], "stat": s["stat"], "values": blank})
		return


## app_totals.csv: the same layout as core_stats.csv.
func _load_app_totals(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	for row in _read_csv(path):
		var tag: String = person_to_player.get(row.get("person", ""), "")
		if tag == "":
			continue
		var key: String = row.get("group", "") + "|" + row.get("stat", "")
		if not app_totals.has(key):
			app_totals[key] = {}
		app_totals[key][tag] = row.get("value", "")
	return ""


func _num(s: String) -> int:
	return int(s) if s.is_valid_int() else -1


## Applies the game's rules when no winner is marked in the CSV.
func _decide_winner(g: Dictionary) -> void:
	var d := decide_winner(g["results"])
	var w: Dictionary = g["results"][d["index"]]
	w["winner"] = true
	w["win_method"] = d["method"]
	g["winner"] = w


## The game's rules: most VPs, then Chaumurky, then spice, solari and
## water. `results` is one game's rows ({vp, chaumurky, spice, solari,
## water}, -1 for a blank number). Returns {index, method}.
func decide_winner(results: Array) -> Dictionary:
	var top: int = results.map(func(r): return r["vp"]).max()
	var tied: Array = range(results.size()).filter(func(i): return results[i]["vp"] == top)
	var method := "VP"
	if tied.size() > 1:
		var holder: Array = tied.filter(func(i): return results[i]["chaumurky"])
		if not holder.is_empty():
			tied = holder
			method = "Chaumurky"
		else:
			for key in Config.TIEBREAK_ORDER:
				if tied.size() == 1:
					break
				var best: int = tied.map(func(i): return results[i][key]).max()
				tied = tied.filter(func(i): return results[i][key] == best)
				method = key.capitalize()
	return {"index": tied[0], "method": method}


## Which tie-break numbers a new game needs, following decide_winner().
## Returns [{index, key, required}]: `required` is true when the number
## decides the winner, false when it only splits a lower place.
## Every row needs a vp first.
func tiebreak_requests(results: Array) -> Array:
	var out := []
	var by_vp := {}
	for i in results.size():
		by_vp[results[i]["vp"]] = by_vp.get(results[i]["vp"], []) + [i]
	var top: int = by_vp.keys().max()
	for vp in by_vp:
		var group: Array = by_vp[vp]
		if group.size() < 2:
			continue
		var deciding: bool = vp == top
		var holder: Array = group.filter(func(i): return results[i]["chaumurky"])
		if deciding and not holder.is_empty():
			group = group.filter(func(i): return i not in holder)
			deciding = false
		_split_tie(results, group, 0, deciding, out)
	return out


func _split_tie(results: Array, group: Array, depth: int, deciding: bool, out: Array) -> void:
	if group.size() < 2 or depth >= Config.TIEBREAK_ORDER.size():
		return
	var key: String = Config.TIEBREAK_ORDER[depth]
	for i in group:
		out.append({"index": i, "key": key, "required": deciding})
	if group.any(func(i): return results[i][key] < 0):
		return  # the next number is only asked once this one is filled in
	var by_value := {}
	for i in group:
		by_value[results[i][key]] = by_value.get(results[i][key], []) + [i]
	var best: int = by_value.keys().max()
	for v in by_value:
		_split_tie(results, by_value[v], depth + 1, deciding and v == best, out)


## Adds a game to the end of this year's games.csv. `rows`: one per player,
## {player, leader, vp, spice, solari, water, chaumurky} (-1 = blank).
## The winner is worked out by decide_winner(). Returns "" on success.
## Reload the data afterwards (main.gd does) to see it everywhere.
func append_game(expansion: String, rows: Array) -> String:
	var path := games_path(year)
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	if f == null:
		return "Could not open %s for writing (%s)." \
			% [ProjectSettings.globalize_path(path), error_string(FileAccess.get_open_error())]
	var n := next_game_number()
	var d := decide_winner(rows)
	var length := f.get_length()
	if length > 0:
		f.seek(length - 1)
		var ends_cleanly := f.get_8() == 10
		f.seek_end()
		if not ends_cleanly:
			f.store_string("\n")
	for i in rows.size():
		var r: Dictionary = rows[i]
		var won: bool = i == d["index"]
		f.store_csv_line(PackedStringArray([str(n), expansion, r["player"], r["leader"],
			str(r["vp"]), _cell(r["spice"]), _cell(r["solari"]), _cell(r["water"]),
			"1" if r["chaumurky"] else "0", "1" if won else "0", d["method"] if won else ""]))
	f.close()
	return ""


## Saves every core stat to this year's core_stats.csv: one row per
## person per stat, stat by stat. `stats` is the same shape as
## `core_stats`: [{group, stat, values: {player tag -> String}}].
## Returns "" on success. Reload the data afterwards to see it.
func save_core_stats(stats: Array) -> String:
	return write_file(core_stats_path(year), _stats_csv(stats))


## Saves the app's lifetime numbers for this year, in the same layout
## (`totals` is the same shape as `core_stats`, "Games played" rows too).
func save_app_totals(totals: Array) -> String:
	return write_file(app_totals_path(year), _stats_csv(totals))


func _stats_csv(stats: Array) -> String:
	var person_of := {}
	for person in person_to_player:
		person_of[person_to_player[person]] = person
	var lines := PackedStringArray(["person,group,stat,value"])
	for s in stats:
		for p in players:
			if not s["values"].has(p) or not person_of.has(p):
				continue
			lines.append(",".join([_csv(person_of[p]), _csv(s["group"]), _csv(s["stat"]),
				_csv(s["values"][p])]))
	return "\n".join(lines) + "\n"


# ── A year's core stats from the app's lifetime numbers ──────────────
#
# The app only shows lifetime figures. With last year's lifetime average
# A₀ over N₀ games, and this year's lifetime average A₁ over N₁ games:
#     this year's average = (A₁·N₁ − A₀·N₀) / (N₁ − N₀)
# Averages over only some games (the Swordmaster round, say) use the
# number of those games instead: N × "% of games with it" ÷ 100.

## The app's lifetime value of a stat for a player at the end of this
## year: as typed into "Change core stats", or for the first year (where
## the year is the lifetime), its core stat. "" if not known.
func lifetime(group: String, stat: String, player: String) -> String:
	var typed: String = app_totals.get(group + "|" + stat, {}).get(player, "")
	if typed != "" or year_before(year) != "":
		return typed
	for s in core_stats:
		if s["group"] == group and s["stat"] == stat:
			return s["values"].get(player, "")
	return ""


## Lifetime games played in a group ("Core" = every game, otherwise an
## expansion code) by the end of this year: as typed from the app, or,
## if blank, counted from the games on record up to this year.
## Returns {value: int, typed: bool}.
func lifetime_games(group: String, player: String) -> Dictionary:
	var typed: String = app_totals.get(group + "|" + GAMES_PLAYED, {}).get(player, "")
	if typed.is_valid_int():
		return {"value": int(typed), "typed": true}
	return {"value": recorded_games(group, player), "typed": false}


## Games on record in a group for a player, from the first year to this one.
func recorded_games(group: String, player: String) -> int:
	var n := 0
	for y in years():
		for row in _read_csv(games_path(y)):
			if row.get("player", "") == player and (group == "Core" or row.get("expansion", "") == group):
				n += 1
		if y == year:
			break
	return n


## This year's figure for one player's stat, worked out from `a1`, the
## app's lifetime value now, over `n1` lifetime games (and `share1`, the
## lifetime "% of games" value for stats in CORE_STAT_SHARE_OF_GAMES),
## and `prev`'s lifetime values at the end of last year. "" when the
## player has no games this year, or a number is missing.
func year_figure_for(prev: GameData, group: String, stat: String, player: String,
		a1: String, n1: float, share1 := "") -> String:
	if not a1.is_valid_float():
		return ""
	var n0: float = prev.lifetime_games(group, player)["value"]
	var a0 := prev.lifetime(group, stat, player)
	if not a0.is_valid_float():
		if n0 > 0:
			return ""  # last year's number is missing, so this year's can't be split out
		a0 = "0"
	var share: String = Config.CORE_STAT_SHARE_OF_GAMES.get(stat, "")
	var share0 := prev.lifetime(group, share, player) if share != "" else ""
	return year_figure(stat, float(a1), games_counted(stat, n1, share1), float(a0),
		games_counted(stat, n0, share0))


## This year's figure for one stat, from the lifetime values at the end
## of this year (a1, over n1 games) and of last year (a0, over n0 games).
## Averages and percentages are weighted by games; other numbers are
## totals, so last year's is taken away. Returns "" when there were no
## games this year. Rounded as the app rounds: 1 decimal place for a
## percentage, 2 for anything else.
static func year_figure(stat: String, a1: float, n1: float, a0: float, n0: float) -> String:
	var v: float
	if is_average(stat):
		var games := n1 - n0
		if games <= 0.0001:
			return ""
		v = (a1 * n1 - a0 * n0) / games
	else:
		v = a1 - a0
	# The app rounds what it shows, so a small year can land a hair out of range.
	v = maxf(0.0, v)
	if stat.begins_with("%"):
		v = minf(100.0, v)
	var text := "%.1f" % v if stat.begins_with("%") else "%.2f" % v
	return text.rstrip("0").trim_suffix(".")


static func is_average(stat: String) -> bool:
	return stat.begins_with("Avg.") or stat.begins_with("%")


## How many games a stat is averaged over: every game played, or for a
## stat in CORE_STAT_SHARE_OF_GAMES, the share of them in `share_pct`.
static func games_counted(stat: String, games: float, share_pct: String) -> float:
	if not Config.CORE_STAT_SHARE_OF_GAMES.has(stat) or not share_pct.is_valid_float():
		return games
	return games * float(share_pct) / 100.0


## Every core stat for this year, with the numbers worked out from the
## app's lifetime numbers saved for this year and `prev` (last year).
## Text stats such as Fave Alliance are kept as they are.
func derived_core_stats(prev: GameData) -> Array:
	var out := []
	for s in core_stats:
		var key: String = s["group"] + "|" + s["stat"]
		var values: Dictionary = s["values"].duplicate()
		if app_totals.has(key):
			var share: String = Config.CORE_STAT_SHARE_OF_GAMES.get(s["stat"], "")
			for p in players:
				var share1: String = app_totals.get(s["group"] + "|" + share, {}).get(p, "")
				values[p] = year_figure_for(prev, s["group"], s["stat"], p, app_totals[key].get(p, ""),
					lifetime_games(s["group"], p)["value"], share1)
		out.append({"group": s["group"], "stat": s["stat"], "values": values})
	return out


## After a year's lifetime numbers change, the year after it is worked
## out again from them (if its own have been saved). Returns "" on success.
static func update_year_after(y: String) -> String:
	var list := years()
	var i := list.find(y)
	if i < 0 or i == list.size() - 1 or not FileAccess.file_exists(app_totals_path(list[i + 1])):
		return ""
	var prev := GameData.new()
	var next := GameData.new()
	var err := prev.load_all(y)
	if err == "":
		err = next.load_all(list[i + 1])
	if err == "":
		err = next.save_core_stats(next.derived_core_stats(prev))
	return err


## The expansion of the newest game in any year ("" if none yet).
static func last_expansion() -> String:
	var list := years()
	for i in range(list.size() - 1, -1, -1):
		var rows := _read_csv(games_path(list[i]))
		if not rows.is_empty():
			return rows[-1].get("expansion", "")
	return ""


## Every leader played in any year, A to Z: the leader list for a new game.
static func leaders_all_years() -> Array[String]:
	var out: Array[String] = []
	for y in years():
		for row in _read_csv(games_path(y)):
			var l: String = row.get("leader", "")
			if l != "" and l not in out:
				out.append(l)
	out.sort()
	return out


## Quotes a CSV cell if it needs it.
func _csv(v: String) -> String:
	if v.contains(",") or v.contains("\"") or v.contains("\n"):
		return "\"%s\"" % v.replace("\"", "\"\"")
	return v


func _cell(v: int) -> String:
	return str(v) if v >= 0 else ""


# ════════════════════════════════════════════════════════════════════
#  STATS — each returns a Dictionary of player tag -> value
#  Pass an expansion code ("Base", "IX", ...) to look at one box only.
# ════════════════════════════════════════════════════════════════════

func games_in(expansion := "") -> Array[Dictionary]:
	if expansion == "":
		return games
	var out: Array[Dictionary] = []
	for g in games:
		if g["expansion"] == expansion:
			out.append(g)
	return out


func _zeroes() -> Dictionary:
	var d := {}
	for p in players:
		d[p] = 0
	return d


func wins(expansion := "") -> Dictionary:
	var d := _zeroes()
	for g in games_in(expansion):
		d[g["winner"]["player"]] += 1
	return d


func total_vp(expansion := "") -> Dictionary:
	var d := _zeroes()
	for g in games_in(expansion):
		for r in g["results"]:
			d[r["player"]] += r["vp"]
	return d


## Wins that came from a tie-break (spice, solari, water or Chaumurky).
func tiebreak_wins(expansion := "") -> Dictionary:
	var d := _zeroes()
	for g in games_in(expansion):
		if g["winner"]["win_method"] != "VP":
			d[g["winner"]["player"]] += 1
	return d


## Longest run of consecutive wins.
func longest_streak(expansion := "") -> Dictionary:
	var best := _zeroes()
	var run := _zeroes()
	for g in games_in(expansion):
		var w: String = g["winner"]["player"]
		for p in players:
			run[p] = run[p] + 1 if p == w else 0
			best[p] = maxi(best[p], run[p])
	return best


## Where each player's longest streak happened: {length, first, last}
## with game numbers. The earliest streak wins when two are equal.
func streak_spans(expansion := "") -> Dictionary:
	var out := {}
	var start := {}
	var run := _zeroes()
	for p in players:
		out[p] = {"length": 0, "first": 0, "last": 0}
	for g in games_in(expansion):
		var w: String = g["winner"]["player"]
		for p in players:
			if p == w:
				if run[p] == 0:
					start[p] = g["number"]
				run[p] += 1
				if run[p] > out[p]["length"]:
					out[p] = {"length": run[p], "first": start[p], "last": g["number"]}
			else:
				run[p] = 0
	return out


## Finishing place of every player in a game (1 = winner). Players are
## ordered by VP, then the winner, then spice, solari and water. Anyone
## still level shares the better place.
func placements(g: Dictionary) -> Dictionary:
	var keyed := []
	for r in g["results"]:
		keyed.append({"player": r["player"], "key": [r["vp"], 1 if r["winner"] else 0,
			r["spice"], r["solari"], r["water"]]})
	var out := {}
	for a in keyed:
		var better := 0
		for b in keyed:
			if _key_greater(b["key"], a["key"]):
				better += 1
		out[a["player"]] = better + 1
	return out


func _key_greater(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i] != b[i]:
			return a[i] > b[i]
	return false


## How many times each player finished in a given place (e.g. 4 = last).
func finishes(place: int, expansion := "") -> Dictionary:
	var d := _zeroes()
	for g in games_in(expansion):
		var pl := placements(g)
		for p in pl:
			if pl[p] == place:
				d[p] += 1
	return d


## Each player's lowest VP score in a game: {vp, leader, game} (first time).
func lowest_game_of(player: String, expansion := "") -> Dictionary:
	var out := {}
	for g in games_in(expansion):
		for r in g["results"]:
			if r["player"] == player and (out.is_empty() or r["vp"] < out["vp"]):
				out = {"vp": r["vp"], "leader": r["leader"], "game": g["number"]}
	return out


## Games played and won with one leader: player -> {plays, wins}.
func leader_record(leader: String, expansion := "") -> Dictionary:
	var d := {}
	for p in players:
		d[p] = {"plays": 0, "wins": 0}
	for g in games_in(expansion):
		for r in g["results"]:
			if r["leader"] == leader:
				d[r["player"]]["plays"] += 1
				if r["winner"]:
					d[r["player"]]["wins"] += 1
	return d


func next_game_number() -> int:
	return games[-1]["number"] + 1 if not games.is_empty() else 1


## Every leader played, A to Z.
func leaders() -> Array[String]:
	var out: Array[String] = []
	for g in games:
		for r in g["results"]:
			if r["leader"] != "" and r["leader"] not in out:
				out.append(r["leader"])
	out.sort()
	return out


## Wins with each leader, most first: [{leader, wins, plays, winners}]
## where `winners` lists the player tag of each win, in game order.
## Level leaders are ordered by fewer plays (the better rate), then A–Z.
func leader_table(expansion := "") -> Array:
	var by := {}
	for g in games_in(expansion):
		for r in g["results"]:
			var l: String = r["leader"]
			if not by.has(l):
				by[l] = {"leader": l, "wins": 0, "plays": 0, "winners": []}
			by[l]["plays"] += 1
			if r["winner"]:
				by[l]["wins"] += 1
				by[l]["winners"].append(r["player"])
	var rows := by.values()
	rows.sort_custom(func(a, b):
		if a["wins"] != b["wins"]:
			return a["wins"] > b["wins"]
		if a["plays"] != b["plays"]:
			return a["plays"] < b["plays"]
		return a["leader"] < b["leader"])
	return rows


## The highest VPs anyone scored in one game: {vp, player, leader, game}.
## The first time it happened wins a tie.
func biggest_finish(expansion := "") -> Dictionary:
	var out := {}
	for g in games_in(expansion):
		for r in g["results"]:
			if out.is_empty() or r["vp"] > out["vp"]:
				out = {"vp": r["vp"], "player": r["player"], "leader": r["leader"], "game": g["number"]}
	return out


## Highest VPs in a single game.
func best_single_game(expansion := "") -> Dictionary:
	var d := _zeroes()
	for g in games_in(expansion):
		for r in g["results"]:
			d[r["player"]] = maxi(d[r["player"]], r["vp"])
	return d


## Number of games where a player chose a given leader.
func leader_plays(leader: String, expansion := "") -> Dictionary:
	var d := _zeroes()
	for g in games_in(expansion):
		for r in g["results"]:
			if r["leader"] == leader:
				d[r["player"]] += 1
	return d


## Number of games a player won with a given leader.
func leader_wins(leader: String, expansion := "") -> Dictionary:
	var d := _zeroes()
	for g in games_in(expansion):
		for r in g["results"]:
			if r["leader"] == leader and r["winner"]:
				d[r["player"]] += 1
	return d


## The leader a player won with most often (ties go to the earlier win).
func favourite_winning_leader(player: String, expansion := "") -> String:
	var counts := {}
	var best := ""
	for g in games_in(expansion):
		var w: Dictionary = g["winner"]
		if w["player"] != player:
			continue
		counts[w["leader"]] = counts.get(w["leader"], 0) + 1
		if best == "" or counts[w["leader"]] > counts[best]:
			best = w["leader"]
	return best


## The game a player scored their best single-game VPs in (first time).
func best_game_of(player: String, expansion := "") -> Dictionary:
	var out := {}
	for g in games_in(expansion):
		for r in g["results"]:
			if r["player"] == player and (out.is_empty() or r["vp"] > out["vp"]):
				out = {"vp": r["vp"], "leader": r["leader"], "game": g["number"]}
	return out


# ════════════════════════════════════════════════════════════════════
#  RANKING
# ════════════════════════════════════════════════════════════════════

## Sorts players by value (highest first), then by an optional
## tie-break Dictionary. Players level on both share a rank.
## Returns [{player, value, tiebreak, rank}].
func rank(values: Dictionary, tiebreak := {}) -> Array:
	var rows := []
	for p in players:
		rows.append({"player": p, "value": values.get(p, 0), "tiebreak": tiebreak.get(p, 0)})
	rows.sort_custom(func(a, b):
		if a["value"] != b["value"]:
			return a["value"] > b["value"]
		return a["tiebreak"] > b["tiebreak"])
	for i in rows.size():
		var same: bool = i > 0 and rows[i]["value"] == rows[i - 1]["value"] \
				and rows[i]["tiebreak"] == rows[i - 1]["tiebreak"]
		rows[i]["rank"] = rows[i - 1]["rank"] if same else i + 1
	return rows


## Everyone sharing the top spot of a ranking, joined as "A & B".
func winners_text(ranking: Array) -> String:
	var names := []
	for r in ranking:
		if r["rank"] == 1:
			names.append(name_of(r["player"]))
	return " & ".join(names)


func name_of(player: String) -> String:
	return display_names.get(player, player)


func colour_of(player: String) -> Color:
	return colours.get(player, Config.SAND)


func expansion_name(code: String) -> String:
	return Config.EXPANSIONS.get(code, code)


## Expansions in play order, with the game span each one covers.
## Returns [{code, name, first, last}] using positions in `games` (1-based).
func expansion_spans() -> Array:
	var spans := []
	for i in games.size():
		var code: String = games[i]["expansion"]
		if spans.is_empty() or spans[-1]["code"] != code:
			spans.append({"code": code, "name": expansion_name(code), "first": i + 1, "last": i + 1})
		else:
			spans[-1]["last"] = i + 1
	return spans
