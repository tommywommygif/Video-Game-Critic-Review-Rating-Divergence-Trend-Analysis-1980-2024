"""Estimate a game's primary experience. These are judgments, not survey data."""
import re
from pathlib import Path

import pandas as pd

SOLO = "singleplayer"
MULTI = "multiplayer"
OTHER = "both/other"
DECISIONS = Path(__file__).with_name("mode_decisions.csv")

# Match the start of a title, with specific releases before broader series.
# Normalize apostrophes and case first. Explicit ID decisions take precedence.
RULES = [
    (MULTI,
     r"need for speed world|friday the 13th: the game|duck game|crash team racing|"
     r"tricky towers|kinect sports|lovers in a dangerous spacetime|arma 3"),
    (SOLO,
     r"need for speed:? (?:underground|most wanted|carbon|the run|payback|heat)|"
     r"super mario world|rage 2|torchlight$|plague inc|star wars jedi knight|"
     r"slime rancher|duke nukem forever|audiosurf|star wars: republic commando|"
     r"a hat in time|chrono trigger|shovel knight|return to castle wolfenstein|"
     r"bloodstained: ritual|state of decay$|race the sun|the flame in the flood|"
     r"europa universalis|hearts of iron|spiritfarer|code vein|mount & blade|"
     r"octodad|jurassic world evolution|returnal|ring fit adventure|alto's adventure|"
     r"knack|bound$|clive barker's jericho|stranglehold|shadows of the damned|"
     r"entwined|wheelman|black$|fruit ninja classic|the legend of zelda"),
    (OTHER,
     r"nba 2k\d+|wwe 2k\d+|need for speed|burnout|flatout|steep|homefront|"
     r"state of decay 2|astroneer|northgard|streets of rage|ultimate mortal kombat|"
     r"dragon ball fighterz|heroes of might|soul calibur|dead or alive|swat 4"),
    (SOLO,
     r"call of duty.*(?:final fronts|jackal assault|strike team)|minecraft: story mode|"
     r"portal 2"),
    (MULTI,
     r"grand theft auto online|gta online|red dead online|fallout 76|"
     r"the elder scrolls online|half-life.*deathmatch|the last of us factions|"
     r"metal gear online|resident evil (?:resistance|re:verse)|quake (?:iii|3 arena|live|"
     r"champions)|doom.*multiplayer|final fantasy (?:xi|xiv|11 online|14 online)|"
     r"the sims online|star wars: the old republic"),
    (OTHER,
     r"it takes two(?: friend's pass)?$|a way out(?: demo)?$|split fiction|we were here|"
     r"operation: tango|unravel two|keep talking and nobody explodes|the past within|"
     r"tick tock: a tale for two|biped|brothers: a tale of two sons remake|"
     r"resident evil [56]"),
    (MULTI,
     r"call of duty(?!.*(?:itch|fan made|therapy))|battlefield|counter-strike|"
     r"team fortress|dota 2|league of legends|valorant|overwatch|rocket league|"
     r"fortnite battle royale|fortnite$|playerunknown|pubg|apex legends|rainbow six siege|"
     r"tom clancy's (?:rainbow six siege|the division|xdefiant)|world of (?:warcraft|tanks|"
     r"warships|warplanes)|war thunder|destiny(?: 2|$|:)|warframe|sea of thieves|"
     r"left 4 dead|payday|dead by daylight|among us|fall guys|paladins|smite|"
     r"heroes of the storm|star wars: battlefront|titanfall$|for honor|planetside|"
     r"teamfight tactics|hearthstone|guild wars|runescape|eve online|black desert|roblox|"
     r"dota underlords|splatoon|mario (?:kart|party)|super smash bros|super mario party|"
     r"wii sports|jackbox|the jackbox|overcooked|gang beasts|phasmophobia|lethal company|"
     r"helldivers|deep rock galactic|killing floor|don't starve together|rust$|"
     r"ark: survival|dayz|chivalry|insurgency|warhammer: (?:end times|vermintide)|"
     r"back 4 blood|escape from tarkov"),
    (MULTI,
     r"star wars battlefront|gwent|golf with your friends|drawful|speedrunners|"
     r"unreal tournament|dirty bomb|red orchestra|rising storm|evolve stage|alien swarm|"
     r"knowledge is power|plants vs[.]? zombies:? (?:garden warfare|"
     r"battle for neighborville)|quake champions|worms|splatoon|fallout 76|pok?mon unite|"
     r"pok?mon go|pokemon go|tetris 99|mario party|team fortress|trackmania nations|"
     r"counter strike"),
    (OTHER,
     r"gears (?:of war|5)|human: fall flat|lego|the lego|torchlight ii|orcs must die! 2|"
     r"risk of rain|tom clancy's ghost recon|the dark pictures|elite dangerous|remnant|"
     r"army of two|rock band|guitar hero|perfect dark|medal of honor|killzone|"
     r"resistance [23]|warhammer 40,000: dawn of war|lara croft and the|"
     r"battleblock theater|starbound|serious sam|dirt|grid|f1 [0-9]+|ea sports fifa|"
     r"skullgirls|broforce|generation zero|warcraft iii|warcraft ii"),
    (SOLO,
     r"mad max|brutal legend|subnautica|don't starve|rayman|guacamelee|superhot|postal 2|"
     r"surviving mars|infamous|s[.]t[.]a[.]l[.]k[.]e[.]r|the long dark|"
     r"the binding of isaac|oddworld|ryse: son of rome|enter the gungeon|"
     r"lords of the fallen|sonic mania|spelunky|red faction|rage$|shadow of the colossus|"
     r"deathloop|shadow warrior|sunset overdrive|vvvvvv|surgeon simulator|steamworld|"
     r"crypt of the necrodancer|dead rising|overlord|tropico|the surge|scribblenauts|spore|"
     r"bulletstorm|hyper light drifter|ruiner|goat simulator|titan quest|grim dawn|"
     r"tom clancy's splinter cell|crysis|plants vs[.] zombies$|driver san francisco|"
     r"gravity rush|this war of mine|nioh|bayonetta|the chronicles of riddick|painkiller|"
     r"jak|until dawn|spider-man|castlevania|outlast|dishonored|f[.]e[.]a[.]r|ratchet|"
     r"no one lives forever|the suffering|luigi's mansion|the punisher|shadow complex|"
     r"x-men origins|ace combat|destroy all humans|the operative: no one lives forever"),
    (OTHER,
     r"grand theft auto v$|minecraft|terraria|borderlands|tiny tina's wonderlands|"
     r"halo(?:: .+| [12345]| infinite| wars| reach)|monster hunter(?! stories)|starcraft|"
     r"warcraft (?:ii|iii|2|3)|age of (?:empires|mythology)|diablo|path of exile|forza|"
     r"gran turismo|fifa|ea sports fc|nba 2k|madden nfl|pro evolution soccer|"
     r"street fighter|tekken|mortal kombat|injustice|soulcalibur|the king of fighters|"
     r"super street fighter|guilty gear|marvel vs|trine|magicka|castle crashers|"
     r"littlebigplanet|valheim|the forest$|sons of the forest|seven days to die|"
     r"7 days to die|garry's mod|company of heroes|star wars: squadrons"),
    (SOLO,
     r"elden ring|dark souls|demon's souls|bloodborne|sekiro|armored core|the witcher|"
     r"the last of us|uncharted|tomb raider|rise of the tomb raider|"
     r"shadow of the tomb raider|red dead redemption|grand theft auto|the elder scrolls|"
     r"fallout|assassin's creed|watch dogs|far cry|dying light|dead space|dead island|doom|"
     r"quake|half-life|bioshock|batman: arkham|mass effect|dragon age|baldur's gate|"
     r"divinity: original sin|the legend of zelda|god of war|the sims|resident evil|"
     r"silent hill|metal gear solid|hitman|deus ex|final fantasy|dragon quest|persona|"
     r"pokémon|pokemon|animal crossing|stardew valley|darkest dungeon|hollow knight|"
     r"super mario (?:galaxy|odyssey|64|sunshine)|sid meier's civilization|total war|xcom|"
     r"crusader kings|saints row|max payne|control$|metro 2033|metro: last light|"
     r"metro exodus|cyberpunk 2077|death stranding|sniper elite|fable|just cause|"
     r"the walking dead|batman: the|watch_dogs|wolfenstein|tales of|life is strange|nier|"
     r"fire emblem|yakuza|horizon zero dawn|horizon forbidden west|devil may cry|"
     r"mirror's edge"),
]
SERIES = [(mode, re.compile(r"(?:" + pattern + r")\b")) for mode, pattern in RULES]


def infer_mode(title, tags, genres):
    title = title.casefold().replace("’", "'").strip()
    for mode, pattern in SERIES:
        if pattern.match(title):
            return mode, "title or series"

    tags = set(tags.casefold().split("|"))
    genres = set(genres.casefold().split("|"))
    solo = bool(tags & {"singleplayer", "single-player", "single player", "single player only"})
    shared = bool(tags & {"multiplayer", "online multiplayer", "local multiplayer", "co-op",
                          "online co-op", "local co-op", "cooperative", "pvp", "online pvp"})
    if "massively multiplayer" in genres or tags & {"mmorpg", "mmo", "battle royale", "moba"}:
        return MULTI, "online genre"
    if tags & {"2 players", "two-player", "two players", "2-players"} and not solo:
        return OTHER, "possible pair play"
    if tags & {"online pvp", "competitive", "team-based"} and shared and not solo:
        return MULTI, "competitive play"
    if solo and shared:
        if tags & {"story rich", "single player only"} and not tags & {"competitive", "online pvp"}:
            return SOLO, "story with shared features"
        return OTHER, "mixed evidence"
    if shared:
        return MULTI, "shared features only"
    if solo:
        return SOLO, "solo features only"
    if genres & {"fighting", "sports", "racing", "board games", "card"}:
        return OTHER, "uncertain genre"
    if genres & {"adventure", "rpg", "platformer", "puzzle", "simulation", "strategy"} or tags & {
        "story rich", "visual novel", "point & click", "walking simulator", "metroidvania"
    }:
        return SOLO, "genre estimate"
    return OTHER, "insufficient evidence"


def classify_modes(frame):
    decisions = pd.read_csv(DECISIONS).set_index("id")
    if not decisions.index.is_unique:
        raise ValueError("Duplicate IDs in mode_decisions.csv")
    if not decisions.primary_mode.isin([SOLO, MULTI, OTHER]).all():
        raise ValueError("Invalid primary_mode in mode_decisions.csv")
    data = frame[["name", "tags", "genres"]].fillna("")
    inferred = [infer_mode(*row) for row in data.itertuples(index=False, name=None)]
    result = pd.DataFrame(inferred, columns=["primary_mode", "basis"], index=frame.index)
    manual = frame.id.isin(decisions.index)
    result.loc[manual, "primary_mode"] = frame.id[manual].map(decisions.primary_mode)
    result.loc[manual, "basis"] = "individual decision"
    result["reason"] = frame.id.map(decisions.reason)
    return result
