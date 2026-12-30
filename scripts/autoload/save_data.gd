extends Node
## Persistent best scores and player settings. Autoloaded as `Save`.

const PATH := "user://shinobi_storm.cfg"

var best_score := 0
var best_wave := 0
var total_kills := 0
## Spendable currency for the Training screen.
var scrolls := 0
## Id of the last hero played.
var hero := "shigure"
## Mastery id -> rank.
var mastery := {}
## Ids of the feats already earned.
var feats := {}
## Best score of the current day's daily run.
var daily_date := ""
var daily_best := 0
## Story chapters cleared.
var story := 0
## Tower id -> floors cleared.
var towers := {}
## Loot: [{base, rarity}].
var inventory: Array = []
## Gear slot -> index into inventory, or -1 when empty.
var equipped := {"weapon": -1, "armor": -1, "charm": -1}
var settings := {
	"master": 0.9,
	"music": 0.65,
	"sfx": 0.9,
	"fullscreen": false,
	"shake": 1.0,
	"numbers": true,
	"vibration": true,
	"touch_size": 1.0,
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_data()
	apply_settings()


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	best_score = int(cfg.get_value("stats", "best_score", 0))
	best_wave = int(cfg.get_value("stats", "best_wave", 0))
	total_kills = int(cfg.get_value("stats", "total_kills", 0))
	scrolls = int(cfg.get_value("stats", "scrolls", 0))
	var saved_hero := String(cfg.get_value("stats", "hero", "shigure"))
	hero = String(G.hero_def(saved_hero)["id"])
	for m in G.MASTERY:
		mastery[m["id"]] = clampi(int(cfg.get_value("mastery", m["id"], 0)), 0, int(m["max"]))
	G.set_hero(hero)
	story = clampi(int(cfg.get_value("stats", "story", 0)), 0, G.CHAPTERS.size())
	for t in G.TOWERS:
		towers[t["id"]] = clampi(int(cfg.get_value("towers", t["id"], 0)), 0, 10)
	for raw in cfg.get_value("gear", "inventory", []):
		if raw is Dictionary and G.gear_def(String(raw.get("base", "")))["id"] == raw.get("base", "") and int(raw.get("rarity", -1)) >= 0 and int(raw.get("rarity", -1)) < G.RARITY.size():
			inventory.append({"base": raw["base"], "rarity": int(raw["rarity"])})
	for slot in G.GEAR_SLOTS:
		var idx := int(cfg.get_value("gear", slot, -1))
		equipped[slot] = idx if idx >= 0 and idx < inventory.size() and G.gear_def(inventory[idx]["base"])["slot"] == slot else -1
	daily_date = String(cfg.get_value("stats", "daily_date", ""))
	daily_best = int(cfg.get_value("stats", "daily_best", 0))
	for x in G.FEATS:
		if bool(cfg.get_value("feats", x["id"], false)):
			feats[x["id"]] = true
	for k in settings.keys():
		settings[k] = cfg.get_value("settings", k, settings[k])


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_score", best_score)
	cfg.set_value("stats", "best_wave", best_wave)
	cfg.set_value("stats", "total_kills", total_kills)
	cfg.set_value("stats", "scrolls", scrolls)
	cfg.set_value("stats", "hero", hero)
	for id in mastery.keys():
		cfg.set_value("mastery", id, mastery[id])
	cfg.set_value("stats", "daily_date", daily_date)
	cfg.set_value("stats", "daily_best", daily_best)
	for id in feats.keys():
		cfg.set_value("feats", id, true)
	cfg.set_value("stats", "story", story)
	for id in towers.keys():
		cfg.set_value("towers", id, towers[id])
	cfg.set_value("gear", "inventory", inventory)
	for slot in G.GEAR_SLOTS:
		cfg.set_value("gear", slot, equipped[slot])
	for k in settings.keys():
		cfg.set_value("settings", k, settings[k])
	cfg.save(PATH)


func apply_settings() -> void:
	Sfx.set_volumes(settings["master"], settings["music"], settings["sfx"])
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	if G.touch_mode or OS.has_feature("mobile"):
		# Phones and tablets always run edge to edge.
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	var want: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if settings["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)


## Unlocks a feat the first time. Returns true when it was new.
func award_feat(id: String) -> bool:
	if feats.has(id):
		return false
	feats[id] = true
	scrolls += int(G.feat_def(id)["scrolls"])
	save_data()
	return true


# --- gear -------------------------------------------------------------------
## Total bonus the equipped gear gives to one player stat.
func gear_bonus(stat: String) -> float:
	var total := 0.0
	for slot in G.GEAR_SLOTS:
		var idx := int(equipped[slot])
		if idx >= 0 and idx < inventory.size() and G.gear_def(inventory[idx]["base"])["stat"] == stat:
			total += G.gear_value(inventory[idx])
	return total


## Adds a piece of loot. When the pack is full it is sold for scrolls instead.
func add_gear(item: Dictionary) -> bool:
	if inventory.size() >= 24:
		scrolls += 1 + int(item["rarity"])
		return false
	inventory.append({"base": item["base"], "rarity": int(item["rarity"])})
	return true


func equip(slot: String, idx: int) -> void:
	for s in G.GEAR_SLOTS:
		if int(equipped[s]) == idx:
			equipped[s] = -1
	equipped[slot] = idx


## Sells a piece of loot for scrolls and returns the amount.
func salvage(idx: int) -> int:
	var gain := 1 << int(inventory[idx]["rarity"])
	inventory.remove_at(idx)
	for s in G.GEAR_SLOTS:
		var cur := int(equipped[s])
		if cur == idx:
			equipped[s] = -1
		elif cur > idx:
			equipped[s] = cur - 1
	scrolls += gain
	return gain


func tower_floor(id: String) -> int:
	return int(towers.get(id, 0))


## Records a daily run score. Returns true when it beats today's best.
func submit_daily(score: int) -> bool:
	var today := Time.get_date_string_from_system()
	if daily_date != today:
		daily_date = today
		daily_best = 0
	var is_best := score > daily_best
	daily_best = maxi(daily_best, score)
	save_data()
	return is_best


## Records the result of a run. Returns true when it is a new best score.
func submit_run(score: int, wave: int, kills: int, scrolls_earned := 0) -> bool:
	var is_best := score > best_score
	best_score = maxi(best_score, score)
	best_wave = maxi(best_wave, wave)
	total_kills += kills
	scrolls += scrolls_earned
	save_data()
	return is_best
