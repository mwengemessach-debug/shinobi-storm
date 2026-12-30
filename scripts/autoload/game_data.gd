extends Node
## Global constants, data tables and input setup. Autoloaded as `G`.

const GAME_VERSION := "4.0"

## True on phones and tablets: menus and the HUD switch to touch wording and
## the on-screen controls are used. `--touch` forces it on desktop for testing.
var touch_mode := false
const ARENA_W := 3200.0
const GRAVITY := 2800.0
## How much of the world sits below the ground line (world y = 0). It leaves
## room for the ability bar along the bottom of the screen.
const GROUND_MARGIN := 115.0

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_ENEMY := 4
const LAYER_PLATFORM := 8

## One-way platforms: x = left edge, y = top surface, w = width.
const PLATFORMS: Array = [
	{"x": 480.0, "y": -190.0, "w": 280.0},
	{"x": 1010.0, "y": -330.0, "w": 240.0},
	{"x": 1450.0, "y": -190.0, "w": 320.0},
	{"x": 1960.0, "y": -330.0, "w": 240.0},
	{"x": 2440.0, "y": -190.0, "w": 280.0},
]

# --- shared palette -------------------------------------------------------
const C_GOLD := Color("ffd23a")
const C_ORANGE := Color("ff7b1c")
const C_RED := Color("ff4a4a")
const C_CYAN := Color("6fe3ff")
const C_BLUE := Color("3d8bff")
const C_HP := Color("6ee36a")
const C_STORM := Color("ffb02e")
const C_INK := Color("120b18")
const C_PAPER := Color("f4ead8")
const C_MUTED := Color("bfb0d0")

# --- biomes ---------------------------------------------------------------
const BIOMES: Array = [
	{
		"id": "dusk", "name": "EMBERFALL VILLAGE", "kanji": "夕",
		"sky": "res://assets/art/sky_dusk.png",
		"world_tint": Color(1.0, 0.95, 0.91),
		"far": Color("5b3170"), "mid": Color("3c1e52"), "near": Color("23102f"),
		"grass_hi": Color("8fae4a"), "grass": Color("5d8a3a"), "soil": Color("4c3222"), "soil_deep": Color("170d0a"),
		"wood": Color("8a5630"), "wood_hi": Color("b47a44"), "wood_dark": Color("4a2a18"),
		"light": Color("ffc46b"), "accent": Color("ff8a3c"),
		"weather": "leaves", "leaf_cols": [Color("ffb347"), Color("ff7a3c"), Color("e2473a"), Color("ffd76a")],
	},
	{
		"id": "night", "name": "MOONLIT BAMBOO GROVE", "kanji": "月",
		"sky": "res://assets/art/sky_night.png",
		"world_tint": Color(0.80, 0.88, 1.0),
		"far": Color("1f4160"), "mid": Color("14304a"), "near": Color("0b1b2b"),
		"grass_hi": Color("4fae8c"), "grass": Color("2f7a66"), "soil": Color("1c3036"), "soil_deep": Color("070e14"),
		"wood": Color("3d6b66"), "wood_hi": Color("5f9a8c"), "wood_dark": Color("1c3a3c"),
		"light": Color("bfe8ff"), "accent": Color("6fe3ff"),
		"weather": "fireflies", "leaf_cols": [Color("d6ffb0"), Color("9fffd0"), Color("fff7a8")],
	},
	{
		"id": "storm", "name": "STORMKEEP ROOFTOPS", "kanji": "雨",
		"sky": "res://assets/art/sky_storm.png",
		"world_tint": Color(0.87, 0.85, 0.97),
		"far": Color("34305a"), "mid": Color("252244"), "near": Color("16142a"),
		"grass_hi": Color("6a6c92"), "grass": Color("4a4b6a"), "soil": Color("2e2c40"), "soil_deep": Color("0c0b15"),
		"wood": Color("5a3f4a"), "wood_hi": Color("84606a"), "wood_dark": Color("2c1e2a"),
		"light": Color("ff9a5c"), "accent": Color("b79bff"),
		"weather": "rain", "leaf_cols": [Color("c8c8ff"), Color("a8b0ff")],
	},
]

# --- enemies --------------------------------------------------------------
const ENEMIES := {
	"rogue": {"name": "Rogue", "w": 40.0, "h": 110.0, "hp": 34.0, "spd": 215.0, "dmg": 9.0, "score": 100, "cost": 1.0, "sc": 1.0, "range": 84.0},
	"slinger": {"name": "Slinger", "w": 40.0, "h": 110.0, "hp": 26.0, "spd": 190.0, "dmg": 7.0, "score": 130, "cost": 1.5, "sc": 1.0, "range": 380.0},
	"crusher": {"name": "Crusher", "w": 58.0, "h": 142.0, "hp": 95.0, "spd": 130.0, "dmg": 16.0, "score": 260, "cost": 3.0, "sc": 1.3, "range": 112.0},
	"bomber": {"name": "Bomber", "w": 38.0, "h": 100.0, "hp": 22.0, "spd": 300.0, "dmg": 20.0, "score": 150, "cost": 2.0, "sc": 0.92, "range": 96.0},
	"wraith": {"name": "Wraith", "w": 38.0, "h": 110.0, "hp": 40.0, "spd": 270.0, "dmg": 12.0, "score": 220, "cost": 2.5, "sc": 1.0, "range": 90.0},
	"bulwark": {"name": "Bulwark", "w": 48.0, "h": 118.0, "hp": 80.0, "spd": 125.0, "dmg": 14.0, "score": 240, "cost": 2.5, "sc": 1.1, "range": 100.0},
}

const BOSSES := {
	"crow": {"name": "KUROBA", "title": "The Iron Crow", "kanji": "鴉", "w": 46.0, "h": 122.0, "hp": 560.0, "spd": 235.0, "dmg": 14.0, "score": 3000, "sc": 1.12},
	"witch": {"name": "SHIRANUI", "title": "The Paper Witch", "kanji": "紙", "w": 42.0, "h": 118.0, "hp": 620.0, "spd": 210.0, "dmg": 13.0, "score": 4000, "sc": 1.08},
	"demon": {"name": "ONIBI", "title": "The Lantern Demon", "kanji": "鬼", "w": 72.0, "h": 170.0, "hp": 820.0, "spd": 150.0, "dmg": 17.0, "score": 5000, "sc": 1.55},
}
const BOSS_ORDER: Array = ["crow", "witch", "demon"]

const WAVE_QUOTES: Array = [
	"Protect the village!", "Stand firm, storm runner!", "Never break a promise.",
	"Rogue ninja incoming!", "Show them the way of the gale!", "Hold the line!",
	"The wind rises!", "No retreat!", "Strike true!", "They come in numbers!",
]

# --- boons (run upgrades) --------------------------------------------------
## `stat` is a key of Player.stats; `add` is added per stack; `max` = stack cap.
const BOONS: Array = [
	{"id": "keen", "name": "Keen Edge", "desc": "+15% strike damage", "stat": "dmg", "add": 0.15, "max": 5, "color": Color("ff6b4a"), "glyph": "刃"},
	{"id": "vital", "name": "Iron Will", "desc": "+25 max health, heal 25", "stat": "max_hp", "add": 25.0, "max": 4, "color": Color("6ee36a"), "glyph": "命"},
	{"id": "well", "name": "Deep Well", "desc": "+30 max chakra", "stat": "max_chakra", "add": 30.0, "max": 3, "color": Color("6fe3ff"), "glyph": "気"},
	{"id": "swift", "name": "Swift Feet", "desc": "+10% movement speed", "stat": "speed", "add": 0.10, "max": 3, "color": Color("9fffd0"), "glyph": "疾"},
	{"id": "fan", "name": "Triple Threat", "desc": "Kunai fly in a three-blade fan", "stat": "kunai_fan", "add": 2.0, "max": 1, "color": Color("d8dee6"), "glyph": "扇"},
	{"id": "pierce", "name": "Piercing Steel", "desc": "Kunai pierce one more target", "stat": "kunai_pierce", "add": 1.0, "max": 3, "color": Color("c9d6ff"), "glyph": "貫"},
	{"id": "feeder", "name": "Storm Feeder", "desc": "+35% Storm gauge gain", "stat": "storm_gain", "add": 0.35, "max": 3, "color": Color("ffb02e"), "glyph": "嵐"},
	{"id": "siphon", "name": "Vital Siphon", "desc": "Heal 2 health on every kill", "stat": "lifesteal", "add": 2.0, "max": 3, "color": Color("ff8fb0"), "glyph": "吸"},
	{"id": "quick", "name": "Quick Hands", "desc": "-15% cooldowns", "stat": "cdr", "add": -0.15, "max": 3, "color": Color("ffe08a"), "glyph": "速"},
	{"id": "reach", "name": "Gale Reach", "desc": "+18% strike range", "stat": "reach", "add": 0.18, "max": 3, "color": Color("b0f0ff"), "glyph": "遠"},
	{"id": "chain", "name": "Chain Lightning", "desc": "Combo finishers arc lightning to 2 foes", "stat": "chain", "add": 2.0, "max": 2, "color": Color("b79bff"), "glyph": "雷"},
	{"id": "blink", "name": "Flash Step", "desc": "Dash recharges 35% faster", "stat": "dash_cd", "add": -0.35, "max": 2, "color": Color("8fd8ff"), "glyph": "瞬"},
	{"id": "orb", "name": "Efficient Sphere", "desc": "Gale Sphere costs 25% less", "stat": "orb_cost", "add": -0.25, "max": 2, "color": Color("59b8ff"), "glyph": "球"},
	{"id": "army", "name": "Clone Army", "desc": "+2 Echo Clones, they last longer", "stat": "clone_count", "add": 2.0, "max": 2, "color": Color("ffd23a"), "glyph": "影"},
	{"id": "return", "name": "Counter Flow", "desc": "Deflected weapons hit 3x harder", "stat": "deflect", "add": 2.0, "max": 2, "color": Color("9fe8ff"), "glyph": "返"},
	{"id": "revive", "name": "Second Wind", "desc": "Revive once per wave with 40% health", "stat": "revive", "add": 1.0, "max": 1, "color": Color("ff5a5a"), "glyph": "蘇"},
	{"id": "spring", "name": "Chakra Spring", "desc": "Chakra restores twice as fast", "stat": "chakra_regen", "add": 1.0, "max": 2, "color": Color("7fb8ff"), "glyph": "泉"},
	{"id": "execute", "name": "Executioner", "desc": "+60% damage to wounded foes", "stat": "execute", "add": 0.6, "max": 2, "color": Color("ff4a4a"), "glyph": "斬"},
	{"id": "ward", "name": "Static Field", "desc": "Focusing zaps nearby enemies", "stat": "focus_zap", "add": 1.0, "max": 1, "color": Color("d0b0ff"), "glyph": "陣"},
]

const DEFAULT_STATS := {
	"dmg": 1.0, "reach": 1.0, "speed": 1.0, "max_hp": 100.0, "max_chakra": 100.0,
	"chakra_regen": 1.0, "storm_gain": 1.0, "kunai_fan": 0.0, "kunai_pierce": 0.0,
	"cdr": 1.0, "dash_cd": 0.6, "orb_cost": 1.0, "clone_count": 2.0, "lifesteal": 0.0,
	"chain": 0.0, "revive": 0.0, "execute": 0.0, "deflect": 1.0, "focus_zap": 0.0, "guard": 30.0,
}


## Playable fighters. `weapon` sets the moveset feel (see WEAPONS), `orb` the
## signature art and `unlock` the story chapter that must be cleared first.
const FIGHTERS: Array = [
	{
		"id": "shigure", "name": "SHIGURE", "title": "The Gale Blade", "weapon": "katana", "element": "wind",
		"desc": "Balanced and quick.\nCrescent Gale rushes through every foe in its path.",
		"style": "Iaido: fast draw cuts that carry the fight into the air.",
		"quote": "The wind cuts before the blade is seen.",
		"avatar": "res://assets/avatars/shigure.png", "unlock": 0,
		"hp": 100.0, "chakra": 100.0, "speed": 1.05, "dmg": 1.0, "regen": 1.0,
		"skill": "GALE", "skill_name": "Crescent Gale", "orb": "gale", "ult": "THOUSAND GALE", "color": Color("6fe3ff"),
	},
	{
		"id": "homura", "name": "HOMURA", "title": "The Ember Axe", "weapon": "axe", "element": "fire",
		"desc": "Slow swings, huge damage.\nEmber Cleave explodes and sets foes ablaze.",
		"style": "Great axe: wide burning arcs and ground-splitting slams.",
		"quote": "Ashes are the only thing I leave behind.",
		"avatar": "res://assets/avatars/homura.png", "unlock": 0,
		"hp": 115.0, "chakra": 100.0, "speed": 0.96, "dmg": 1.0, "regen": 1.0,
		"skill": "EMBER", "skill_name": "Ember Cleave", "orb": "ember", "ult": "CRIMSON SUN", "color": Color("ff9b3d"),
	},
	{
		"id": "raiden", "name": "RAIDEN", "title": "The Storm Monk", "weapon": "greatsword", "element": "storm",
		"desc": "Long reach, steady.\nThunder Step blinks through foes and chains lightning.",
		"style": "Great sword: long lightning cuts and a dash that never misses.",
		"quote": "A storm does not hurry. It arrives.",
		"avatar": "res://assets/avatars/raiden.png", "unlock": 1,
		"hp": 120.0, "chakra": 90.0, "speed": 0.94, "dmg": 1.0, "regen": 0.95,
		"skill": "THUNDER", "skill_name": "Thunder Step", "orb": "thunder", "ult": "HEAVEN'S THUNDER", "color": Color("b79bff"),
	},
	{
		"id": "yuki", "name": "YUKI", "title": "The Frost Blade", "weapon": "greatsword", "element": "ice",
		"desc": "Patient and precise.\nFrost Wave freezes every foe it touches.",
		"style": "Ice great sword: freeze first, shatter after.",
		"quote": "Hold still. It will be over soon.",
		"avatar": "res://assets/avatars/yuki.png", "unlock": 2,
		"hp": 95.0, "chakra": 110.0, "speed": 1.0, "dmg": 1.0, "regen": 1.1,
		"skill": "FROST", "skill_name": "Frost Wave", "orb": "frost", "ult": "WHITEOUT", "color": Color("9fe8ff"),
	},
	{
		"id": "tetsu", "name": "TETSU", "title": "The Iron Titan", "weapon": "axe", "element": "earth",
		"desc": "A wall of iron.\nQuake cracks the ground and launches everything near.",
		"style": "Double-headed axe: guards break and the earth shakes.",
		"quote": "Stand behind me. Or stand aside.",
		"avatar": "res://assets/avatars/tetsu.png", "unlock": 3,
		"hp": 150.0, "chakra": 85.0, "speed": 0.9, "dmg": 1.05, "regen": 0.9,
		"skill": "QUAKE", "skill_name": "Quake", "orb": "quake", "ult": "MOUNTAIN BREAKER", "color": Color("e8a85a"),
	},
	{
		"id": "akari", "name": "AKARI", "title": "The Shadow Fang", "weapon": "twin", "element": "shadow",
		"desc": "The fastest hands in the clan.\nShadow Fang dashes through foes and leaves echoes that strike.",
		"style": "Twin blades: double hits, dash-ins, never where you look.",
		"quote": "You already lost. You just have not noticed.",
		"avatar": "res://assets/avatars/akari.png", "unlock": 4,
		"hp": 85.0, "chakra": 110.0, "speed": 1.12, "dmg": 0.95, "regen": 1.15,
		"skill": "SHADOW", "skill_name": "Shadow Fang", "orb": "shadow", "ult": "ECLIPSE DANCE", "color": Color("e05cff"),
	},
]

## Weapon feel: reach and damage multipliers, swing speed (lower is slower),
## hits per swing and the radius of the ground slam on heavy attacks.
const WEAPONS := {
	"katana": {"name": "Katana", "reach": 1.1, "speed": 1.1, "dmg": 1.0, "hits": 1, "slam": 0.0},
	"greatsword": {"name": "Greatsword", "reach": 1.3, "speed": 0.86, "dmg": 1.3, "hits": 1, "slam": 0.0},
	"axe": {"name": "Great Axe", "reach": 1.2, "speed": 0.78, "dmg": 1.5, "hits": 1, "slam": 150.0},
	"twin": {"name": "Twin Blades", "reach": 0.92, "speed": 1.35, "dmg": 0.8, "hits": 2, "slam": 0.0},
}

## Story chapters. `waves` are the wave numbers to play, `reward` the fighter
## who joins after the chapter. Dialogue lines are [speaker, text].
const CHAPTERS: Array = [
	{
		"name": "EMBERFALL BURNS", "sub": "The Iron Crow descends on the village.", "waves": [1, 2, 3, 5], "reward": "raiden",
		"intro": [["narrator", "The Ashen Hand came at dusk. By morning Emberfall was a line of smoke."], ["shigure", "Then we fight them at dusk."], ["kuroba", "A village is only kindling. I am the spark."]],
		"outro": [["kuroba", "Impossible... a crow does not fall..."], ["shigure", "Tell your master the wind is coming."], ["narrator", "A monk who watched from the ridge steps out of the rain. RAIDEN joins you."]],
	},
	{
		"name": "PAPER MOON", "sub": "Shiranui's talismans bind the bamboo grove.", "waves": [6, 7, 8, 10], "reward": "yuki",
		"intro": [["shiranui", "Every footstep in my grove is written on paper."], ["homura", "Then burn the paper."], ["shiranui", "Careful. Fire spreads both ways."]],
		"outro": [["shiranui", "You cut my threads... the others will not be so gentle."], ["narrator", "Out of the snowfields walks a swordsman who rarely speaks. YUKI joins you."]],
	},
	{
		"name": "STORMKEEP", "sub": "Onibi waits on the lightning-lit walls.", "waves": [11, 12, 13, 15], "reward": "tetsu",
		"intro": [["onibi", "The lantern is hungry. Bring me your storm, little sparks."], ["raiden", "It is not mine to give."], ["onibi", "Then I will take it from your bones."]],
		"outro": [["onibi", "The flame... goes out..."], ["narrator", "The keep's gates grind open. An old giant shoulders his axe. TETSU joins you."]],
	},
	{
		"name": "THE HOLLOW CROWN", "sub": "Kuroba rises again, sharper than before.", "waves": [16, 17, 18, 20], "reward": "akari",
		"intro": [["kuroba", "A crow that falls learns to fly higher."], ["tetsu", "Then I will knock you down again."], ["kuroba", "You are not the one I came for, iron man."]],
		"outro": [["kuroba", "The master... is waiting... at the lantern throne..."], ["narrator", "A shadow slips out of the smoke. AKARI joins you."]],
	},
	{
		"name": "ASH AND SILK", "sub": "Shiranui returns with the moon behind her.", "waves": [21, 22, 23, 25], "reward": "",
		"intro": [["shiranui", "I am the last wall before the throne."], ["akari", "Walls are for people who cannot go around."], ["shiranui", "Then try."]],
		"outro": [["shiranui", "Go... before the paper burns with me..."], ["narrator", "One gate remains."]],
	},
	{
		"name": "THE LANTERN THRONE", "sub": "Onibi, the first flame of the Ashen Hand.", "waves": [26, 27, 28, 30], "reward": "",
		"intro": [["onibi", "I was burning before your clan had a name."], ["shigure", "Then it is time to put you out."], ["onibi", "COME, STORM. LET US END THIS."]],
		"outro": [["onibi", "At last... the night... is quiet..."], ["shigure", "It is over. Emberfall can breathe again."], ["narrator", "The storm passes. The legends remain."]],
	},
]

## Run modifiers used by towers and the daily trial.
const MODIFIERS := {
	"glass": {"name": "GLASS CANNON", "desc": "You deal double damage and take double damage."},
	"titan": {"name": "TITAN LINE", "desc": "Enemies have 50% more health."},
	"haste": {"name": "HASTE", "desc": "Everyone moves 25% faster."},
	"drought": {"name": "CHAKRA DROUGHT", "desc": "Chakra never returns on its own. Hold FOCUS."},
	"swarm": {"name": "SWARM", "desc": "Twice the enemies."},
}

## Ten floors each, a boss on the fifth and the tenth.
const TOWERS: Array = [
	{"id": "ember", "name": "TOWER OF EMBERS", "mod": "glass", "color": Color("ff7b1c"), "base": 1},
	{"id": "frost", "name": "TOWER OF GLASS", "mod": "titan", "color": Color("9fe8ff"), "base": 6},
	{"id": "storm", "name": "TOWER OF STORMS", "mod": "haste", "color": Color("b79bff"), "base": 11},
]

## Loot. Each piece adds `add` times its rarity multiplier to one stat.
const RARITY: Array = [
	{"name": "Common", "mult": 1.0, "color": Color("cfd6de")},
	{"name": "Rare", "mult": 1.7, "color": Color("59b8ff")},
	{"name": "Epic", "mult": 2.6, "color": Color("b79bff")},
	{"name": "Legendary", "mult": 4.0, "color": Color("ffd23a")},
]
const GEAR: Array = [
	{"id": "edge", "slot": "weapon", "name": "Whetstone Edge", "stat": "dmg", "add": 0.05},
	{"id": "tang", "slot": "weapon", "name": "Long Tang", "stat": "reach", "add": 0.06},
	{"id": "grip", "slot": "weapon", "name": "Balanced Grip", "stat": "speed", "add": 0.04},
	{"id": "plate", "slot": "armor", "name": "Iron Plate", "stat": "max_hp", "add": 12.0},
	{"id": "weave", "slot": "armor", "name": "Chakra Weave", "stat": "max_chakra", "add": 10.0},
	{"id": "guard", "slot": "armor", "name": "Guard Plate", "stat": "guard", "add": 6.0},
	{"id": "calm", "slot": "charm", "name": "Calm Charm", "stat": "chakra_regen", "add": 0.07},
	{"id": "storm", "slot": "charm", "name": "Storm Charm", "stat": "storm_gain", "add": 0.1},
	{"id": "keen", "slot": "charm", "name": "Keen Charm", "stat": "dmg", "add": 0.04},
]
const GEAR_SLOTS: Array = ["weapon", "armor", "charm"]
const PERCENT_STATS: Array = ["dmg", "reach", "speed", "chakra_regen", "storm_gain"]

## Permanent upgrades bought with scrolls. `cost` is per rank.
const MASTERY: Array = [
	{"id": "vitality", "name": "IRON BODY", "desc": "+8 max health per rank", "max": 5, "cost": [3, 5, 8, 12, 17]},
	{"id": "chakra", "name": "DEEP RESERVES", "desc": "+8 max chakra per rank", "max": 5, "cost": [3, 5, 8, 12, 17]},
	{"id": "regen", "name": "CALM MIND", "desc": "+8% chakra recovery per rank", "max": 5, "cost": [3, 5, 8, 12, 17]},
	{"id": "focus", "name": "SHARP EDGE", "desc": "+5% damage per rank", "max": 5, "cost": [4, 6, 9, 13, 18]},
	{"id": "storm", "name": "STORM HEART", "desc": "+10% Storm gauge gain per rank", "max": 5, "cost": [3, 5, 8, 12, 17]},
	{"id": "wind", "name": "SECOND WIND", "desc": "Revive once per wave, with more health each rank", "max": 3, "cost": [10, 16, 24]},
]

## One-time achievements. Each pays scrolls the first time it is earned.
const FEATS: Array = [
	{"id": "first_blood", "name": "FIRST BLOOD", "desc": "Defeat your first enemy", "scrolls": 1},
	{"id": "combo_30", "name": "CHAIN REACTION", "desc": "Reach a 30-hit combo", "scrolls": 2},
	{"id": "combo_60", "name": "EYE OF THE STORM", "desc": "Reach a 60-hit combo", "scrolls": 3},
	{"id": "flawless", "name": "UNTOUCHABLE", "desc": "Clear a wave without taking damage", "scrolls": 2},
	{"id": "rank_s", "name": "PERFECT FORM", "desc": "Earn an S wave rank", "scrolls": 3},
	{"id": "counter", "name": "READ THE ROOM", "desc": "Land 5 counter hits in one run", "scrolls": 2},
	{"id": "perfect_dodge", "name": "FLASH STEP", "desc": "Perform 3 perfect dodges in one run", "scrolls": 2},
	{"id": "streak", "name": "RAMPAGE", "desc": "Get a 5-kill streak", "scrolls": 2},
	{"id": "mantle", "name": "STORM CALLER", "desc": "Unleash the Storm Mantle", "scrolls": 1},
	{"id": "ult", "name": "THOUSAND BLADES", "desc": "Unleash an ultimate", "scrolls": 1},
	{"id": "boss", "name": "BOSS BREAKER", "desc": "Defeat a boss", "scrolls": 3},
	{"id": "wave_10", "name": "STORM VETERAN", "desc": "Reach wave 10", "scrolls": 3},
	{"id": "wave_20", "name": "LEGEND OF THE GALE", "desc": "Reach wave 20", "scrolls": 5},
	{"id": "rush", "name": "RUSH HOUR", "desc": "Clear the Boss Rush", "scrolls": 5},
	{"id": "mastery", "name": "MASTER OF ONE", "desc": "Buy a Training rank", "scrolls": 1},
]

## Three of these are drawn for every run.
const MISSIONS: Array = [
	{"id": "kills", "text": "Defeat {n} enemies", "n": 40, "scrolls": 3},
	{"id": "combo", "text": "Reach a {n}-hit combo", "n": 30, "scrolls": 3},
	{"id": "deflect", "text": "Deflect {n} projectiles", "n": 6, "scrolls": 2},
	{"id": "boss", "text": "Defeat a boss", "n": 1, "scrolls": 4},
	{"id": "flawless", "text": "Clear {n} waves without taking damage", "n": 2, "scrolls": 4},
	{"id": "rank", "text": "Earn {n} S or A wave ranks", "n": 3, "scrolls": 3},
	{"id": "wave", "text": "Reach wave {n}", "n": 8, "scrolls": 3},
	{"id": "ult", "text": "Unleash {n} ultimates or mantles", "n": 4, "scrolls": 2},
]

## The hero of the current run.
var hero: Dictionary = FIGHTERS[0]


func _enter_tree() -> void:
	_setup_input()


func _ready() -> void:
	touch_mode = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	for a in OS.get_cmdline_user_args():
		if a == "--touch":
			touch_mode = true


# --- fighters, story, loot and missions ------------------------------------
func hero_def(id: String) -> Dictionary:
	for h in FIGHTERS:
		if h["id"] == id:
			return h
	return FIGHTERS[0]


func set_hero(id: String) -> void:
	hero = hero_def(id)


func hero_unlocked(id: String) -> bool:
	return Save.story >= int(hero_def(id)["unlock"])


func weapon_def(id: String) -> Dictionary:
	return WEAPONS.get(id, WEAPONS["katana"])


## Portrait file id of a boss.
func boss_avatar(kind: String) -> String:
	return {"crow": "kuroba", "witch": "shiranui", "demon": "onibi"}.get(kind, kind)


func boss_name(avatar_id: String) -> String:
	for kind in ["crow", "witch", "demon"]:
		if boss_avatar(kind) == avatar_id:
			return BOSSES[kind]["name"]
	return avatar_id.to_upper()


func chapter_def(i: int) -> Dictionary:
	return CHAPTERS[clampi(i, 0, CHAPTERS.size() - 1)]


func tower_def(i: int) -> Dictionary:
	return TOWERS[clampi(i, 0, TOWERS.size() - 1)]


func gear_def(id: String) -> Dictionary:
	for g in GEAR:
		if g["id"] == id:
			return g
	return GEAR[0]


## Rolls one piece of loot. `luck` (0 to 1) pushes the roll towards the top.
func roll_gear(luck := 0.0) -> Dictionary:
	var r := randf() - luck * 0.15
	var rar := 0
	if r < 0.05:
		rar = 3
	elif r < 0.2:
		rar = 2
	elif r < 0.55:
		rar = 1
	var base: Dictionary = GEAR[randi() % GEAR.size()]
	return {"base": base["id"], "rarity": rar}


func gear_value(item: Dictionary) -> float:
	return float(gear_def(item["base"])["add"]) * float(RARITY[int(item["rarity"])]["mult"])


func gear_text(item: Dictionary) -> String:
	var d := gear_def(item["base"])
	var v := gear_value(item)
	if d["stat"] in PERCENT_STATS:
		return "+%d%% %s" % [roundi(v * 100.0), String(d["stat"]).replace("_", " ")]
	return "+%d %s" % [roundi(v), String(d["stat"]).replace("_", " ")]


func gear_name(item: Dictionary) -> String:
	return "%s %s" % [RARITY[int(item["rarity"])]["name"], gear_def(item["base"])["name"]]


func mastery_def(id: String) -> Dictionary:
	for m in MASTERY:
		if m["id"] == id:
			return m
	return {}


func feat_def(id: String) -> Dictionary:
	for x in FEATS:
		if x["id"] == id:
			return x
	return {}


## The daily trial draws the same waves and modifier for everyone on a date.
func daily_seed() -> int:
	return hash("shinobi-storm-" + Time.get_date_string_from_system())


func daily_modifier() -> String:
	var keys: Array = MODIFIERS.keys()
	return keys[absi(daily_seed()) % keys.size()]


func roll_missions() -> Array:
	var pool: Array = MISSIONS.duplicate()
	pool.shuffle()
	var out: Array = []
	for i in mini(3, pool.size()):
		var m: Dictionary = pool[i].duplicate()
		m["text"] = String(m["text"]).replace("{n}", str(m["n"]))
		m["progress"] = 0
		m["done"] = false
		out.append(m)
	return out


# --- helpers ---------------------------------------------------------------
func hashf(i: float) -> float:
	var x := sin(i * 127.1 + 311.7) * 43758.5453
	return x - floor(x)


func shade(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0.0, 1.0), clampf(c.g * f, 0.0, 1.0), clampf(c.b * f, 0.0, 1.0), c.a)


func mix(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, clampf(t, 0.0, 1.0))


func biome_for_wave(wave: int) -> int:
	@warning_ignore("integer_division")
	return int((max(wave, 1) - 1) / 5) % BIOMES.size()


func boss_for_wave(wave: int) -> String:
	@warning_ignore("integer_division")
	return BOSS_ORDER[(int(wave / 5) - 1) % BOSS_ORDER.size()]


# --- input map -------------------------------------------------------------
func _setup_input() -> void:
	_act("move_left", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]], [JOY_BUTTON_DPAD_LEFT])
	_act("move_right", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]], [JOY_BUTTON_DPAD_RIGHT])
	_act("jump", [KEY_W, KEY_SPACE, KEY_UP], [JOY_BUTTON_A], [], [JOY_BUTTON_DPAD_UP])
	_act("down", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]], [JOY_BUTTON_DPAD_DOWN])
	_act("strike", [KEY_J, KEY_Z], [JOY_BUTTON_X])
	_act("heavy", [KEY_K, KEY_X], [JOY_BUTTON_Y])
	_act("kunai", [KEY_L, KEY_C], [JOY_BUTTON_RIGHT_SHOULDER])
	_act("orb", [KEY_I, KEY_V], [JOY_BUTTON_RIGHT_STICK])
	_act("clones", [KEY_O, KEY_N], [])
	_act("focus", [KEY_U, KEY_F], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]])
	_act("mantle", [KEY_Y, KEY_T], [JOY_BUTTON_LEFT_STICK])
	_act("swap", [KEY_H, KEY_Q], [JOY_BUTTON_BACK])
	_act("ultimate", [KEY_E, KEY_R], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_act("dash", [KEY_SHIFT], [JOY_BUTTON_B])
	_act("block", [KEY_B, KEY_CTRL], [JOY_BUTTON_LEFT_SHOULDER])
	_act("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])
	_act("mute", [KEY_M])
	# The Android back button may arrive without a physical keycode.
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	InputMap.action_add_event("pause", esc)


func _act(action: String, keys: Array, pad_buttons: Array = [], axes: Array = [], pad_dirs: Array = []) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, 0.35)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	for b in pad_buttons:
		var pb := InputEventJoypadButton.new()
		pb.button_index = b
		InputMap.action_add_event(action, pb)
	for b in pad_dirs:
		var pd := InputEventJoypadButton.new()
		pd.button_index = b
		InputMap.action_add_event(action, pd)
	for ax in axes:
		var am := InputEventJoypadMotion.new()
		am.axis = ax[0]
		am.axis_value = ax[1]
		InputMap.action_add_event(action, am)
