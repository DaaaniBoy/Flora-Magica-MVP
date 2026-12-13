class_name FM
extends RefCounted
## Static game data for Flora Mágica. Every number here comes from GDD v3.0 unless noted.

enum E { FIRE, EARTH, WATER, AIR, LAVA, VAPOR, PLASMA, MUD, SAND, ICE }
enum Season { SUMMER, AUTUMN, WINTER, SPRING }

const BASIC := [E.FIRE, E.EARTH, E.WATER, E.AIR]
const FUSIONS := [E.LAVA, E.VAPOR, E.PLASMA, E.MUD, E.SAND, E.ICE]
const ALL := [E.FIRE, E.EARTH, E.WATER, E.AIR, E.LAVA, E.VAPOR, E.PLASMA, E.MUD, E.SAND, E.ICE]

# --- 7.4 Seed scaling table -------------------------------------------------------------
# cost = base seed cost (gold), value = sell value (Fire attribute), time = growing time in
# seconds (Water attribute), quality = harvest-quality chance % (Earth attribute),
# breath = has "Sopro Polinizado" (range-based ability).
const FLOWERS := {
	E.FIRE:   {"key": "fire",   "name": "Fire",   "cost": 100,  "value": 200,  "time": 120, "quality": 25, "breath": false, "parts": [E.FIRE],          "color": Color("#e2584a")},
	E.EARTH:  {"key": "earth",  "name": "Earth",  "cost": 100,  "value": 125,  "time": 150, "quality": 50, "breath": false, "parts": [E.EARTH],         "color": Color("#6aa84f")},
	E.WATER:  {"key": "water",  "name": "Water",  "cost": 100,  "value": 150,  "time": 90,  "quality": 25, "breath": false, "parts": [E.WATER],         "color": Color("#4a86e8")},
	E.AIR:    {"key": "air",    "name": "Air",    "cost": 100,  "value": 150,  "time": 120, "quality": 25, "breath": true,  "parts": [E.AIR],           "color": Color("#ff9900")},
	E.LAVA:   {"key": "lava",   "name": "Lava",   "cost": 1000, "value": 3000, "time": 270, "quality": 75, "breath": false, "parts": [E.FIRE, E.EARTH],  "color": Color("#ff3b1f")},
	E.VAPOR:  {"key": "vapor",  "name": "Vapor",  "cost": 1000, "value": 4000, "time": 210, "quality": 50, "breath": false, "parts": [E.FIRE, E.WATER],  "color": Color("#e58fb7")},
	E.PLASMA: {"key": "plasma", "name": "Plasma", "cost": 1000, "value": 4000, "time": 240, "quality": 50, "breath": true,  "parts": [E.FIRE, E.AIR],    "color": Color("#8e7cc3")},
	E.MUD:    {"key": "mud",    "name": "Mud",    "cost": 1000, "value": 2500, "time": 240, "quality": 75, "breath": false, "parts": [E.WATER, E.EARTH], "color": Color("#4f7a2a")},
	E.SAND:   {"key": "sand",   "name": "Sand",   "cost": 1000, "value": 4000, "time": 270, "quality": 75, "breath": true,  "parts": [E.AIR, E.EARTH],   "color": Color("#e0a96d")},
	E.ICE:    {"key": "ice",    "name": "Ice",    "cost": 1000, "value": 3000, "time": 210, "quality": 50, "breath": true,  "parts": [E.AIR, E.WATER],   "color": Color("#22c7e0")},
}

# Families used by the special rules ("qualquer Flor de Água (Água, Gelo e Vapor)").
const WATER_FAMILY := [E.WATER, E.ICE, E.VAPOR]
const EARTH_FAMILY := [E.EARTH, E.LAVA, E.MUD, E.SAND]

const AURA_TEXT := {
	E.FIRE:   "Cross (+). Water neighbours: -50% Sell Value. Air neighbours: +50% Sell Value.",
	E.EARTH:  "Cross (+). Water neighbours: +50% Harvest Quality. Air neighbours: -50% Harvest Quality.",
	E.WATER:  "Cross (+). Fire neighbours: -50% Growing Speed. Earth neighbours: +50% Growing Speed.",
	E.AIR:    "Pollinating Breath: +1 range to adjacent Fire, Water and Fusion flowers, -1 range to Earth (it stops buffing). Extra slots hitting Water flowers work at 50%.",
	E.LAVA:   "Volcanic Soil - Diagonals (X): +50% Sell Value and +50% Harvest Quality. Water flowers on the diagonals get -50% Growing Speed.",
	E.VAPOR:  "Greenhouse Effect - Diagonals (X): +75% Growing Speed. Earth flowers on the diagonals get -50% Harvest Quality.",
	E.PLASMA: "Value Beacon - 3x3 area: +50% Sell Value. Blocks every Pollinating Breath bonus aimed at it.",
	E.MUD:    "Dense Nutrition - Diagonals (X): +100% Harvest Quality, but -50% Growing Speed.",
	E.SAND:   "Sandstorm - skips the first ring and gives +75% Harvest Quality to the outer ring. Flowers touching it get -50% Growing Speed. With Air nearby it reaches the 2nd and 3rd rings.",
	E.ICE:    "Cold Front - whole row: +100% Growing Speed. Whole column: -50% Harvest Quality and -50% Sell Value.",
}

const FLAVOR := {
	E.FIRE: "Warm little petals that crackle like a fireplace.",
	E.EARTH: "Patient and sturdy. Its essences come out in bunches.",
	E.WATER: "Grows fast, always humming a bubbly tune.",
	E.AIR: "A dandelion that whispers to its neighbours.",
	E.LAVA: "Do not hug. Seriously.",
	E.VAPOR: "Smells like a cup of tea on a rainy day.",
	E.PLASMA: "So shiny the other flowers wear sunglasses.",
	E.MUD: "Loves splashing. Hates baths.",
	E.SAND: "Every grain is a tiny wish carried by the wind.",
	E.ICE: "It sneezes snowflakes when it is happy.",
}

# --- Seasons (6.4): abundant gets +50% speed / -25% value, rare gets -25% speed / +50% value.
const SEASONS := {
	Season.SUMMER: {"name": "Summer", "abundant": E.FIRE, "rare": E.WATER, "color": Color("#e2584a")},
	Season.AUTUMN: {"name": "Autumn", "abundant": E.EARTH, "rare": E.AIR, "color": Color("#c98a3a")},
	Season.WINTER: {"name": "Winter", "abundant": E.WATER, "rare": E.FIRE, "color": Color("#4a86e8")},
	Season.SPRING: {"name": "Spring", "abundant": E.AIR, "rare": E.EARTH, "color": Color("#ff9900")},
}

const KINGDOMS := ["Kingdom of Petalia", "Duchy of Mossbrook", "Empire of Dewmere", "Realm of Zephyrine",
	"Republic of Emberleaf", "Archipelago of Lilypads", "Grand Kingdom of Thornhaven", "Celestial Bloomlands"]

# --- 6.6 Cultivation upgrades (gold) --------------------------------------------------------
## Shop upgrades (reset on prestige). Cost = base * mult^level; effect grows by `step` per level.
const UPGRADES := {
	"speed": {"name": "Growing Speed", "base": 60, "mult": 1.22, "max": 100, "step": 0.06,
		"desc": "Every flower grows 6% faster per level."},
	"value": {"name": "Sell Value", "base": 75, "mult": 1.22, "max": 100, "step": 0.10,
		"desc": "Every Elemental Essence sells for 10% more per level."},
	"can":   {"name": "Watering Can", "base": 40, "mult": 1.25, "max": 60, "step": 0.25,
		"desc": "Each click waters 0.25s more (starts at 1s)."},
}
const VASE_BASE_COST := 1000
const VASE_MULT := 1.5
const SEED_MULT := 1.10
const START_GOLD := 100

# --- 7.3 Prestige -------------------------------------------------------------------------
const PRESTIGE_GOLD := 150000          # gold earned in one run to unlock the first prestige
const PRESTIGE_EXPONENT := 1.0 / 3.0   # scrolls = floor((run_gold / PRESTIGE_GOLD) ^ EXPONENT)
const PURE_EXTRACTION_CHANCE := 0.01  # scroll drop chance per level, per fusion harvest
const PRESTIGE_GLOBAL_BONUS := 0.08    # gold bonus = 8% x sqrt(prestiges done): 8%, 16% at 4, 80% at 100
const FUSION_SEED_SECONDS := 1800.0 # 30 minutes side by side in one run

# --- 6.3 Natural events -------------------------------------------------------------------
const EVENT_ROLL_SECONDS := 120.0
const PEST_BASE_CHANCE := 0.50
const PEST_DURATION := 300.0
const PEST_REACT_SECONDS := 10.0
const STORM_BASE_CHANCE := 0.10
const STORM_DURATION := 150.0
const LADYBUG_BASE_CHANCE := 0.10
const LADYBUG_DURATION := 150.0

const OFFLINE_CAP_SECONDS := 24 * 3600
const OFFLINE_MANUAL_EFFICIENCY := 0.5

# --- 6.5 Prestige skill tree (Magic Scrolls) ----------------------------------------------
# req: Array of [skill_id, min_level]. req_any: at least one of these skills owned.
const SKILLS := {
	# ---------------- ALCHEMY ----------------
	"seed_lava":   {"branch": "alchemy", "name": "Lava Seed", "max": 1, "costs": [5], "fusion": E.LAVA, "icon": "seed_lava",
		"desc": "Unlocks the Lava flower (Fire + Earth). Keep a Fire flower next to an Earth flower for 30 minutes in one run to obtain its seed."},
	"seed_vapor":  {"branch": "alchemy", "name": "Vapor Seed", "max": 1, "costs": [5], "fusion": E.VAPOR, "icon": "seed_vapor",
		"desc": "Unlocks the Vapor flower (Fire + Water). Keep a Fire flower next to a Water flower for 30 minutes in one run to obtain its seed."},
	"seed_plasma": {"branch": "alchemy", "name": "Plasma Seed", "max": 1, "costs": [8], "fusion": E.PLASMA, "icon": "seed_plasma",
		"desc": "Unlocks the Plasma flower (Fire + Air). Keep a Fire flower next to an Air flower for 30 minutes in one run to obtain its seed."},
	"seed_mud":    {"branch": "alchemy", "name": "Mud Seed", "max": 1, "costs": [8], "fusion": E.MUD, "icon": "seed_mud",
		"desc": "Unlocks the Mud flower (Water + Earth). Keep a Water flower next to an Earth flower for 30 minutes in one run to obtain its seed."},
	"seed_sand":   {"branch": "alchemy", "name": "Sand Seed", "max": 1, "costs": [12], "fusion": E.SAND, "icon": "seed_sand",
		"desc": "Unlocks the Sand flower (Air + Earth). Keep an Air flower next to an Earth flower for 30 minutes in one run to obtain its seed."},
	"seed_ice":    {"branch": "alchemy", "name": "Ice Seed", "max": 1, "costs": [12], "fusion": E.ICE, "icon": "seed_ice",
		"desc": "Unlocks the Ice flower (Air + Water). Keep an Air flower next to a Water flower for 30 minutes in one run to obtain its seed."},
	"prod_lava":   {"branch": "alchemy", "name": "Lava Producer", "max": 5, "costs": [3, 6, 10, 15, 25], "req": [["seed_lava", 1]], "producer": E.LAVA, "icon": "flower_lava_3",
		"desc": "+10% Growing Speed and Sell Value for Lava flowers per level."},
	"prod_vapor":  {"branch": "alchemy", "name": "Vapor Producer", "max": 5, "costs": [3, 6, 10, 15, 25], "req": [["seed_vapor", 1]], "producer": E.VAPOR, "icon": "flower_vapor_3",
		"desc": "+10% Growing Speed and Sell Value for Vapor flowers per level."},
	"prod_plasma": {"branch": "alchemy", "name": "Plasma Producer", "max": 5, "costs": [3, 6, 10, 15, 25], "req": [["seed_plasma", 1]], "producer": E.PLASMA, "icon": "flower_plasma_3",
		"desc": "+10% Growing Speed and Sell Value for Plasma flowers per level."},
	"prod_mud":    {"branch": "alchemy", "name": "Mud Producer", "max": 5, "costs": [3, 6, 10, 15, 25], "req": [["seed_mud", 1]], "producer": E.MUD, "icon": "flower_mud_3",
		"desc": "+10% Growing Speed and Sell Value for Mud flowers per level."},
	"prod_sand":   {"branch": "alchemy", "name": "Sand Producer", "max": 5, "costs": [3, 6, 10, 15, 25], "req": [["seed_sand", 1]], "producer": E.SAND, "icon": "flower_sand_3",
		"desc": "+10% Growing Speed and Sell Value for Sand flowers per level."},
	"prod_ice":    {"branch": "alchemy", "name": "Ice Producer", "max": 5, "costs": [3, 6, 10, 15, 25], "req": [["seed_ice", 1]], "producer": E.ICE, "icon": "flower_ice_3",
		"desc": "+10% Growing Speed and Sell Value for Ice flowers per level."},
	"pure_extraction": {"branch": "alchemy", "name": "Pure Extraction", "max": 5, "costs": [10, 20, 35, 55, 80],
		"req_any": ["seed_lava", "seed_vapor", "seed_plasma", "seed_mud", "seed_sand", "seed_ice"], "icon": "scroll",
		"desc": "Harvesting a Fusion flower has a 1% chance per level to drop 1 Magic Scroll right on the board."},
	# ---------------- ZOOLOGY ----------------
	"animal_fire":  {"branch": "zoology", "name": "Salamander", "max": 1, "costs": [2], "element": E.FIRE, "icon": "creature_salamander",
		"desc": "Tames the Salamander. Fire flowers get +50% Growing Speed and +50% Sell Value."},
	"animal_earth": {"branch": "zoology", "name": "Armadillo", "max": 1, "costs": [2], "element": E.EARTH, "icon": "creature_armadillo",
		"desc": "Tames the Armadillo. Earth flowers get +50% Growing Speed and +50% Sell Value."},
	"animal_water": {"branch": "zoology", "name": "Ray", "max": 1, "costs": [2], "element": E.WATER, "icon": "creature_ray",
		"desc": "Tames the Ray. Water flowers get +50% Growing Speed and +50% Sell Value."},
	"animal_air":   {"branch": "zoology", "name": "Parakeet", "max": 1, "costs": [2], "element": E.AIR, "icon": "creature_parakeet",
		"desc": "Tames the Parakeet. Air flowers get +50% Growing Speed and +50% Sell Value."},
	"collect_fire":  {"branch": "zoology", "name": "Fire Harvest", "max": 1, "costs": [4], "req": [["animal_fire", 1]], "element": E.FIRE, "icon": "seed_fire",
		"desc": "The Salamander automatically harvests basic Fire essences as soon as a flower matures."},
	"collect_earth": {"branch": "zoology", "name": "Earth Harvest", "max": 1, "costs": [4], "req": [["animal_earth", 1]], "element": E.EARTH, "icon": "seed_earth",
		"desc": "The Armadillo automatically harvests basic Earth essences as soon as a flower matures."},
	"collect_water": {"branch": "zoology", "name": "Water Harvest", "max": 1, "costs": [4], "req": [["animal_water", 1]], "element": E.WATER, "icon": "seed_water",
		"desc": "The Ray automatically harvests basic Water essences as soon as a flower matures."},
	"collect_air":   {"branch": "zoology", "name": "Air Harvest", "max": 1, "costs": [4], "req": [["animal_air", 1]], "element": E.AIR, "icon": "seed_air",
		"desc": "The Parakeet automatically harvests basic Air essences as soon as a flower matures."},
	"spec_fire":  {"branch": "zoology", "name": "Fire Specialist", "max": 1, "costs": [12], "req": [["collect_fire", 1]], "element": E.FIRE, "icon": "flower_lava_3",
		"desc": "Automatically harvests every Fusion essence that contains Fire (Lava, Vapor, Plasma)."},
	"spec_earth": {"branch": "zoology", "name": "Earth Specialist", "max": 1, "costs": [12], "req": [["collect_earth", 1]], "element": E.EARTH, "icon": "flower_mud_3",
		"desc": "Automatically harvests every Fusion essence that contains Earth (Lava, Mud, Sand)."},
	"spec_water": {"branch": "zoology", "name": "Water Specialist", "max": 1, "costs": [12], "req": [["collect_water", 1]], "element": E.WATER, "icon": "flower_ice_3",
		"desc": "Automatically harvests every Fusion essence that contains Water (Vapor, Mud, Ice)."},
	"spec_air":   {"branch": "zoology", "name": "Air Specialist", "max": 1, "costs": [12], "req": [["collect_air", 1]], "element": E.AIR, "icon": "flower_sand_3",
		"desc": "Automatically harvests every Fusion essence that contains Air (Plasma, Sand, Ice)."},
	# ---------------- NATURAL EVENTS ----------------
	"anti_pest":    {"branch": "events", "name": "Anti-Pest Magic", "max": 5, "costs": [1, 2, 4, 7, 10], "icon": "pest",
		"desc": "Pest Infestations last 30s less per level (300s base)."},
	"protection":   {"branch": "events", "name": "Protection Magic", "max": 5, "costs": [2, 4, 7, 10, 15], "req": [["anti_pest", 1]], "icon": "pest",
		"desc": "Lowers the chance of a Pest Infestation: 50% -> 42/34/26/18/10%."},
	"mana_storm":   {"branch": "events", "name": "Mana Storm", "max": 1, "costs": [1], "icon": "mana_cloud",
		"desc": "Charged blue clouds may appear. Click one to make mana rain: x2 Growing Speed for every flower (150s)."},
	"mana_flood":   {"branch": "events", "name": "Mana Flood", "max": 5, "costs": [2, 4, 7, 10, 15], "req": [["mana_storm", 1]], "icon": "drop",
		"desc": "Mana Storm lasts +30s per level."},
	"blue_clouds":  {"branch": "events", "name": "Blue Clouds", "max": 5, "costs": [3, 6, 10, 15, 25], "req": [["mana_flood", 1]], "icon": "mana_cloud",
		"desc": "Charged clouds appear more often: 10% -> 18/26/34/42/50%."},
	"ladybug":      {"branch": "events", "name": "Golden Ladybug", "max": 1, "costs": [1], "icon": "ladybug",
		"desc": "A Golden Ladybug may visit your garden. Click it for luck: x2 Sell Value for every flower (150s)."},
	"lasting_luck": {"branch": "events", "name": "Lasting Luck", "max": 5, "costs": [2, 4, 7, 10, 15], "req": [["ladybug", 1]], "icon": "ladybug",
		"desc": "The Golden Ladybug buff lasts +30s per level."},
	"ladybug_swarm": {"branch": "events", "name": "Ladybug Infestation", "max": 5, "costs": [3, 6, 10, 15, 25], "req": [["lasting_luck", 1]], "icon": "ladybug",
		"desc": "Golden Ladybugs appear more often: 10% -> 18/26/34/42/50%."},
}

# Layout of the tree (rows top -> bottom) per branch.
const SKILL_LAYOUT := {
	"alchemy": [["seed_lava", "seed_vapor", "seed_plasma", "seed_mud", "seed_sand", "seed_ice"],
		["prod_lava", "prod_vapor", "prod_plasma", "prod_mud", "prod_sand", "prod_ice"],
		["pure_extraction"]],
	"zoology": [["animal_fire", "animal_earth", "animal_water", "animal_air"],
		["collect_fire", "collect_earth", "collect_water", "collect_air"],
		["spec_fire", "spec_earth", "spec_water", "spec_air"]],
	"events": [["anti_pest", "mana_storm", "ladybug"],
		["protection", "mana_flood", "lasting_luck"],
		["", "blue_clouds", "ladybug_swarm"]],
}
const BRANCH_INFO := {
	"alchemy": {"name": "Branch of Alchemy", "color": Color("#c25b6a"), "desc": "Hybrid seeds and Elemental Fusions."},
	"zoology": {"name": "Branch of Zoology", "color": Color("#5c9e3f"), "desc": "Tame magical critters that boost and harvest."},
	"events":  {"name": "Branch of Natural Events", "color": Color("#4a86e8"), "desc": "Bend luck, rain and pests in your favour."},
}

const CREATURES := {
	E.FIRE: {"name": "Salamander", "sprite": "creature_salamander", "skill": "animal_fire"},
	E.EARTH: {"name": "Armadillo", "sprite": "creature_armadillo", "skill": "animal_earth"},
	E.WATER: {"name": "Ray", "sprite": "creature_ray", "skill": "animal_water"},
	E.AIR: {"name": "Parakeet", "sprite": "creature_parakeet", "skill": "animal_air"},
}

# --- NPC trade (6.3.3) ---------------------------------------------------------------------
const NPCS := [
	{"name": "Archmage Ignatius", "title": "Fire Wizard", "likes": E.FIRE, "line": "My hearth spell keeps fizzling. Got anything... spicy?"},
	{"name": "Sister Moss", "title": "Druid of the Glade", "likes": E.EARTH, "line": "The old oak asked me for a gift. Earthy, please!"},
	{"name": "Captain Ripple", "title": "Sea Sorceress", "likes": E.WATER, "line": "My ship's sails need a splash of magic, dear."},
	{"name": "Professor Gale", "title": "Wind Scholar", "likes": E.AIR, "line": "For science! And also for my kite."},
	{"name": "Old Bramblebeard", "title": "Hedge Wizard", "likes": -1, "line": "Bah, any essence will do. My tea is cold."},
	{"name": "Lady Lumina", "title": "Court Enchantress", "likes": -1, "line": "The Queen's ball is tonight. Something dazzling!"},
	{"name": "Pip", "title": "Apprentice Witch", "likes": -1, "line": "M-my teacher said I can't come back without essences!"},
	{"name": "Grandma Thistle", "title": "Potion Brewer", "likes": -1, "line": "One more ingredient for my famous soup, sweetie."},
]
const ORDER_SLOTS := 3
const ORDER_COOLDOWN := 25.0
const ORDER_REWARD_MULT := 1.5


static func info(t: int) -> Dictionary:
	return FLOWERS[t]


static func fname(t: int) -> String:
	return FLOWERS[t]["name"]


static func is_fusion(t: int) -> bool:
	return t in FUSIONS


static func contains(t: int, element: int) -> bool:
	return element in FLOWERS[t]["parts"]


static func sprite_path(t: int, stage: int) -> String:
	# Original hand-drawn sprites are used for Fire and Water.
	if t == E.FIRE:
		return "res://Sprites/finalfp%d.png" % stage
	if t == E.WATER:
		return "res://Sprites/finalwp%d.png" % stage
	return "res://assets/sprites/flower_%s_%d.png" % [FLOWERS[t]["key"], stage]


static func seed_path(t: int) -> String:
	if t == E.FIRE:
		return "res://Sprites/fireseed.png"
	if t == E.WATER:
		return "res://Sprites/waterseed.png"
	return "res://assets/sprites/seed_%s.png" % FLOWERS[t]["key"]


static func icon_path(key: String) -> String:
	if key == "seed_fire":
		return "res://Sprites/fireseed.png"
	if key == "seed_water":
		return "res://Sprites/waterseed.png"
	return "res://assets/sprites/%s.png" % key


const NUM_SUFFIXES := ["K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]

## Short number: 9999, 12.5K, 150K, 1.25M ... Dc, then scientific notation.
static func fmt(value: float) -> String:
	if is_nan(value):
		return "0"
	if is_inf(value):
		return "-inf" if value < 0 else "inf"
	var v := absf(value)
	var sign := "-" if value < 0 and v >= 0.5 else ""
	if v < 1e4:
		return sign + str(int(round(v)))
	var tier := int(floor(log(v) / log(1000.0) + 1e-9))
	var scaled := v / pow(1000.0, tier)
	var decimals := 2 if scaled < 10.0 else (1 if scaled < 100.0 else 0)
	var txt := String.num(scaled, decimals)
	if float(txt) >= 1000.0:   # 999.99K rounds to 1000K -> 1.00M
		tier += 1
		scaled = v / pow(1000.0, tier)
		txt = String.num(scaled, 2)
	if txt.contains("."):
		txt = txt.rstrip("0").rstrip(".")
	if tier - 1 >= NUM_SUFFIXES.size():
		return sign + String.num_scientific(v).replace("+", "")
	return sign + txt + NUM_SUFFIXES[tier - 1]


static func fmt_time(seconds: float) -> String:
	seconds = maxf(0.0, seconds)
	if seconds >= 3600.0:
		return "%dh %02dm" % [int(seconds / 3600.0), int(fmod(seconds, 3600.0) / 60.0)]
	if seconds >= 60.0:
		return "%dm %02ds" % [int(seconds / 60.0), int(fmod(seconds, 60.0))]
	return "%.1fs" % seconds


static func hexs(c: Color) -> String:
	return "#" + c.to_html(false)
