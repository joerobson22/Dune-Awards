class_name Config
extends RefCounted
## ════════════════════════════════════════════════════════════════════
##  SETTINGS — data files, award points, timings, colours and fonts.
##  Change a value here and every slide picks it up.
##  (The running order of the awards lives in scripts/awards.gd.)
## ════════════════════════════════════════════════════════════════════


# ── Data files ───────────────────────────────────────────────────────
## The show reads and saves its CSVs in the data folder in your user
## files, so an exported copy can save too. Godot works out where that is
## ("Dune Awards" is set in project.godot):
##   Windows  %APPDATA%\Dune Awards\data
##   macOS    ~/Library/Application Support/Dune Awards/data
##   Linux    ~/.local/share/Dune Awards/data
## The stats overview has a button that opens it.
const DATA_DIR := "user://data/"
## The first time the show runs, any CSV missing from DATA_DIR is copied
## from here (the project's own data/ folder). After that, DATA_DIR wins.
const SEED_DIR := "res://data/"
## Display name and line colour for each player tag. Shared by every year.
const PLAYERS_CSV := DATA_DIR + "players.csv"

## ★ YEARS ★
## Each year of awards has its own folder in DATA_DIR, named after the
## year (e.g. "Dune Awards/data/2027/"), holding that year's files:
##   games.csv        one row per player per game (README.md has the columns)
##   core_stats.csv   that year's per-person stats from the app (Muad'Dib,
##                    favourite alliances)
##   app_totals.csv   the app's lifetime numbers as typed into "Change core
##                    stats", kept so next year's figures can be worked out
## years.txt lists the folders, oldest first. "Start a new year" on the
## opening screen adds one, and new games go to the newest by default.
const YEARS_LIST := DATA_DIR + "years.txt"
const GAMES_FILE := "games.csv"
const CORE_STATS_FILE := "core_stats.csv"
const APP_TOTALS_FILE := "app_totals.csv"
## The first year's name. The data folder's original games.csv and
## core_stats.csv (or the ones in data/) move into a folder of this name.
const FIRST_YEAR := "2026"

## Core stats averaged over only some games, and the "% of games" stat
## that says how many. Used to work out a year's figure from the app's
## lifetime averages: e.g. the Swordmaster round only counts the games
## where you got the Swordmaster.
const CORE_STAT_SHARE_OF_GAMES := {
	"Avg. Swordmaster": "% Games w/ SM",
	"Avg. High Council": "% Games w/ HC",
}

## Expansion codes used in games.csv, in the order they were played,
## mapped to the name shown on screen. Add a new line for a new box.
const EXPANSIONS := {
	"Base": "Dune: Imperium",
	"IX": "Rise of Ix",
	"Immortality": "Immortality",
	"Uprising": "Uprising",
}

## Tie-break order used when a game in games.csv has no winner marked.
## (Chaumurky always wins a tie on VPs if the tied player holds it.)
const TIEBREAK_ORDER := ["spice", "solari", "water"]

## Games a player needs with a leader before that leader counts towards
## the best single-leader win rate (LeaderAwardsSlide's second award).
## Stops one lucky game at 100% from taking it. A slide can override it.
const SINGLE_LEADER_MIN_GAMES := 3


# ── Award points ─────────────────────────────────────────────────────
## ★ WHAT EACH AWARD IS WORTH ★
## Every award gives its winner points. Most points at the close of the
## ceremony takes the Kwisatz Haderach. To change a weighting, change the
## number next to the award's name. The opening "honours at stake" screen
## and the closing tally group awards by these numbers, so a new value
## (say 2) gets its own row on both screens.
##
## Names must match the award title shown on screen. A slide's award
## that is missing here is worth DEFAULT_AWARD_POINTS (and Godot prints
## a warning saying which one).
## A shared award gives every winner the full points.
const AWARD_POINTS := {
	# The special one: best win rate as Rhombur
	"Rhombur-Vernius Special Recognition Award": 10,
	# The long war: the two big honours
	"Lisan Al-Gaib": 5,       # most wins
	"Shai Hulud": 5,          # most victory points
	# Feats and the four boxes
	"Points the Way": 3,      # longest win streak
	"Treachery": 3,           # most VP in one game
	"Muad'Dib": 3,            # most core stats led
	"Base Leader Award": 3,
	"IX Leader Award": 3,
	"Uprising Leader Award": 3,
	"Master of One": 3,       # optional single-leader award (README section 4)
	"Duke of Arrakis": 3,     # most wins in Dune: Imperium
	"Leader of IX": 3,        # most wins in Rise of Ix
	"Tleilax Master": 3,      # most wins in Immortality
	"Imperium Lord": 3,       # most wins in Uprising
	# Small honours
	"Chaumurky": 1,           # most tie-breaker wins
	"Most 4th places": 1,
	"Most 2nd places": 1,
	"Most 3rd places": 1,
	"Lowest VP finish": 1,
}
## Points for an award not listed above.
const DEFAULT_AWARD_POINTS := 1
## Awards whose name stays hidden as "???" on the opening screen and the
## tally (their points still show), until a reveal of their own after
## every other award is counted.
const MYSTERY_AWARDS := ["Rhombur-Vernius Special Recognition Award"]


# ── Presentation ─────────────────────────────────────────────────────
## Seconds each game takes in the live "race" graphs.
const SECONDS_PER_GAME := 0.45
## Cross-fade between slides, in seconds.
const SLIDE_FADE := 0.55
## Start the show full screen (F11 toggles it at any time).
const START_FULLSCREEN := false


# ── Colours ──────────────────────────────────────────────────────────
const NIGHT := Color("0a0705")          # page background
const INK := Color("140d08")            # panels
const GOLD := Color("c9a14a")           # rules, borders, accents
const GOLD_BRIGHT := Color("f2d98d")    # highlights, streak flash
const GOLD_DEEP := Color("8a6526")
const SAND := Color("eadbb8")           # primary text
const SAND_DIM := Color("a8977a")       # secondary text
const SAND_FAINT := Color("6b5d49")     # tertiary text, gridlines

## Flash colours for how a game was won. Mirrors the spreadsheet fills.
const METHOD_COLOURS := {
	"VP": Color("f2d98d"),
	"Spice": Color("ff9a2e"),
	"Solari": Color("d4dbe2"),
	"Water": Color("3fc8f2"),
	"Chaumurky": Color("b86ce6"),
}
## The four alliances, in reveal order. "key" names the optional icon
## file: put res://assets/alliances/<key>.png in place to use your own
## artwork instead of the drawn emblem. "colour" tints that column.
const ALLIANCES := [
	{"name": "Emperor", "key": "emperor", "colour": Color("b8423a")},
	{"name": "Spacing Guild", "key": "spacing_guild", "colour": Color("d9822b")},
	{"name": "Bene Gesserit", "key": "bene_gesserit", "colour": Color("9b5fc0")},
	{"name": "Fremen", "key": "fremen", "colour": Color("3f8fc9")},
]
const STREAK_COLOUR := Color("f2d98d")
const RECORD_COLOUR := Color("e5483a")  # Treachery: a new single-game record


# ── Fonts ────────────────────────────────────────────────────────────
## Display face: wide, geometric capitals in the style of the films.
## Want the film's own lettering? Drop a font such as "Dune Rise" into
## /fonts and point FONT_DISPLAY at it.
const FONT_DISPLAY := "res://fonts/Michroma-Regular.ttf"
## Serif for names, numbers and prose: the luxury half of the look.
const FONT_SERIF := "res://fonts/CormorantGaramond-Variable.ttf"
const FONT_SERIF_ITALIC := "res://fonts/CormorantGaramond-Italic-Variable.ttf"
## Roman capitals for scores and numerals, like the cards in the box.
const FONT_NUMBERS := "res://fonts/Cinzel-Variable.ttf"
