"""Builds Prepped/data/RaidLoot.lua: the gear Forever's raids drop, for the raid filters (owner 2026-12-10: each raid
counts toward BiS only while its box under Raid loot is ticked).

When a new raid opens: add its loot here, add its filter, and rerun every spec's sim, then recheck which specs need a
sim: prepped-sim docs/SPEC.md §7.

Inputs:
  loot.json  { raid name: { boss name: [ {id, chaser} ] } } from Wowhead's Forever raid guides. Bosses whose loot
             Wowhead doesn't list yet have empty lists; "Trash Drops" is the raid's trash. An entry from another list
             names it in "origin": "method" is Method's phase 1 raid loot page, for drops neither Wowhead's guides nor
             db.json place (2026-12-21: Del'lynar, and parts of Sonya, Umbrinoth, Nythus and the Council).
  db.json    wowsims/forever's item database (assets/database/db.json) at its newest release tag (owner 2026-12-13:
             always the latest release; prepped-sim's pin follows it). Last built from v1.0.115 (its Barrow Deeps drops: Darlissa, Umbrinoth, the Cache of the Warden):
             git -C <wowsims/forever> fetch origin --tags
             git -C <wowsims/forever> show v1.0.115:assets/database/db.json > db.json
Items db.json lacks (tier tokens, recipes, books) aren't gear and are left out, as is anything with no equip slot.

Tier 1 (#201): db.json's item sets 2098-2115 (Manaflare, Grimstitch, Demonheart, Wildstalker, Glory x2, Conviction x2,
Justice x3, Spiritcaller x3, Grovekeeper x4), ten pieces each, none in Wowhead's loot lists:
  raid pieces (ilvl 65): a token drops, and its quest gives a piece of the class's choice. Each piece's raid and
             source are its token's boss (TOKEN_BOSS), which must be the one db.json gives the piece, if any; its token
             is the piece's slot (TOKEN_SLOT) and class group (TOKEN_GROUP).
  crafted    (ilvl 60, db.json's crafted source): its profession, skill 300, from Malleable Essence of Nature (a raid
             reagent: data/Excluded.lua's RaidReagents), so raid loot too, under TIER_RAID. Their stats are db.json's
             (ownStats: SimGear lists them with armor alone).
Each carries setID (db.json's setId), for prepped-sim's set search: SimGear has no Tier 1 sets.

Each record is in SimGear's item shape (name, slot, req, ilvl, quality, stats in SimGear's canonical names, weapon
speed, dagger), plus:
  classID, subclassID  the client's item class and subclass, for SimGear's Classes.barredType (who can equip it)
  classes              { TOKEN = true } for a class-restricted item (db.json's classAllowlist); nil for any class
  raid                 the raid's filter: "onyxia", "hyjal" or "barrow"
  sources              { type = "boss" (or "drop" for trash), origin = "wowhead", name, zone, instance = "raid" }; a Tier 1
                       piece's names its token (text), a crafted one's is { type = "crafted", origin = "wowsims", name, skill }
  setID, ownStats      Tier 1 only (above), and ownStats on TURN_IN_OWN_STATS
  turnIn               the reward of a quest that needs a raid boss (TURN_INS): its source names the drop and boss, as a
                       Tier 1 piece's does, in place of SimGear's quest
Stats are each item's unconditional ones: bonuses against one creature type (mobTypeStats) and in-zone stats
(areaStats) are left out, and item effects (procs, on-use) aren't scored from stats: the sim values them. db.json's
stats map to SimGear's as tools/simexport_lib.lua's TO_UPSTREAM maps them back (checked against every item both have).

Usage (repo root): python3 -I tools/build_raid_loot.py <loot.json> <db.json>
"""
import json, sys

OUT = "Prepped/data/RaidLoot.lua"
RAIDS = {"Onyxia's Lair": "onyxia", "Hyjal Summit": "hyjal", "The Barrow Deeps": "barrow"}
# db.json's zone ids for the raids: gear db.json says drops there and Wowhead's lists lack is raid loot too.
RAID_ZONES = {2159: "Onyxia's Lair", 16597: "Hyjal Summit", 16871: "The Barrow Deeps"}
TRASH = "Trash Drops"

# wowsims proto Class -> the class token.
CLASSES = {1: "WARRIOR", 2: "PALADIN", 3: "HUNTER", 4: "ROGUE", 5: "PRIEST", 7: "SHAMAN", 8: "MAGE", 9: "WARLOCK",
           11: "DRUID"}

# Tier 1 (#201) ---------------------------------------------------------------------------------------------------------
TIER_SETS = range(2098, 2116)
# The raid filter for the crafted Tier 1 pieces (Malleable Essence of Nature is disenchanted from Hyjal Summit or Barrow
# Deeps loot). Hyjal Summit: three of the four known token bosses are there, and the reagent's tooltip names it first.
TIER_RAID = "Hyjal Summit"
# Token per slot and class group: the client's names (ItemSparse, build 71346), IDs 279024-279042 (279027 isn't one).
# The groups per Wowhead's Hyjal and Barrow guides: Warden = Hunter, Mage, Druid; Sentinel = Paladin, Rogue, Priest;
# Harbinger = Warrior, Shaman, Warlock.
TOKEN_GROUP = {3: "Warden", 8: "Warden", 11: "Warden", 2: "Sentinel", 4: "Sentinel", 5: "Sentinel",
               1: "Harbinger", 7: "Harbinger", 9: "Harbinger"}
GROUPS = ("Warden", "Sentinel", "Harbinger")
# wowsims ItemType -> (the token's word, its first ID: Warden, then Sentinel, then Harbinger).
TOKEN_SLOT = {5: ("Chestguard", 279024), 3: ("Pauldrons", 279028), 1: ("Helm", 279031), 7: ("Gloves", 279034),
              9: ("Leggings", 279037), 10: ("Boots", 279040)}
# Token boss per Wowhead's tier token table (Hyjal Summit and Barrow Deeps loot guides, 2026-12-13; SimGear's AtlasLoot
# data agrees: Onyxia 279031-279033, Kathris 279028-279030, Tracker Stillwind 279040-279042). Gloves and Leggings: Wowhead's
# item pages (Ravus), db.json (Ravus; the Cache of the Warden, Sonya's chest) and Method's page agree, 2026-12-21.
TOKEN_BOSS = {"Helm": ("Onyxia", "Onyxia's Lair"), "Pauldrons": ("Kathris the Haunted", "Hyjal Summit"),
              "Chestguard": ("The Wild King", "Hyjal Summit"), "Boots": ("Tracker Stillwind", "Hyjal Summit"),
              "Leggings": ("Sonya Darkhallow", "The Barrow Deeps"), "Gloves": ("Ravus and Darlissa", "The Barrow Deeps")}
# db.json's npc or chest -> the encounter's name, where one isn't a prefix of the other.
ENCOUNTER = {"Ravus": "Ravus and Darlissa", "Darlissa": "Ravus and Darlissa", "Cache of the Warden": "Sonya Darkhallow",
             "Valdrus Blackthorne": "The Wild King"}
# Rewards of a quest only a raid boss lets you finish: item -> (what's turned in, its boss, its raid). They read like a
# token's pieces. Quel'Serrar: its blade is fired in Onyxia's breath and tempered in her blood (the client's item texts).
TURN_INS = {i: ("Head of Onyxia", "Onyxia", "Onyxia's Lair") for i in (18403, 18404, 18406)}
TURN_INS[18348] = ("Treated Ancient Blade", "Onyxia", "Onyxia's Lair")
# Turn-ins whose SimGear record is older than db.json's: 0.24.0 has Quel'Serrar at item level 65, the game 70.
TURN_IN_OWN_STATS = {18348}
# wowsims proto Profession -> its name.
PROFESSIONS = {2: "Blacksmithing", 8: "Leatherworking", 11: "Tailoring"}
CRAFT_SKILL = 300


def token(item):
    """(token ID, token name) for a Tier 1 raid piece."""
    word, first = TOKEN_SLOT[item["type"]]
    group = TOKEN_GROUP[item["classAllowlist"][0]]
    return first + GROUPS.index(group), "Corrupted %s of the %s" % (word, group)


def drop_boss(drop, npc_name):
    """The boss (or chest, or council) a db.json drop names, or None for trash."""
    boss = npc_name.get(drop.get("npcId")) or drop.get("otherName")
    return None if boss == "Trash" else boss


def tier_sources(item):
    """(raid name, sources) for a Tier 1 piece: its token's boss, or its craft."""
    craft = [s["crafted"] for s in item.get("sources") or [] if "crafted" in s]
    if craft:
        return TIER_RAID, [("crafted", PROFESSIONS[craft[0]["profession"]])]
    tid, tname = token(item)
    boss = TOKEN_BOSS[tname.split()[1]]
    return boss[1], [("boss", boss[0], boss[1], tname + ", " + boss[0])]


# wowsims ItemType (armor and jewelry) -> equip location.
ARMOR_SLOT = {1: "INVTYPE_HEAD", 2: "INVTYPE_NECK", 3: "INVTYPE_SHOULDER", 4: "INVTYPE_CLOAK", 5: "INVTYPE_CHEST",
              6: "INVTYPE_WRIST", 7: "INVTYPE_HAND", 8: "INVTYPE_WAIST", 9: "INVTYPE_LEGS", 10: "INVTYPE_FEET",
              11: "INVTYPE_FINGER", 12: "INVTYPE_TRINKET"}
WEAPON, RANGED = 13, 14
# wowsims WeaponType -> the client's weapon subclass, one-handed and two-handed (Classes.lua's WEAPON_TYPE).
WEAPON_SUB = {1: (0, 1), 2: (15, 15), 3: (13, 13), 4: (4, 5), 6: (6, 6), 8: (10, 10), 9: (7, 8)}
# wowsims HandType -> equip location, for a weapon.
HAND_SLOT = {1: "INVTYPE_WEAPONMAINHAND", 2: "INVTYPE_WEAPON", 3: "INVTYPE_WEAPONOFFHAND", 4: "INVTYPE_2HWEAPON"}
# wowsims RangedWeaponType -> equip location, client class and subclass.
RANGED_KIND = {1: ("INVTYPE_RANGED", 2, 2), 2: ("INVTYPE_RANGEDRIGHT", 2, 18), 3: ("INVTYPE_RANGEDRIGHT", 2, 3),
               4: ("INVTYPE_THROWN", 2, 16), 5: ("INVTYPE_RANGEDRIGHT", 2, 19), 6: ("INVTYPE_RELIC", 4, 8),
               7: ("INVTYPE_RELIC", 4, 7), 8: ("INVTYPE_RELIC", 4, 9)}
# SimGear's weapon DPS stat by equip location (its Stats.addWeaponDps).
DPS_KEY = {"INVTYPE_2HWEAPON": "TwoHandDps", "INVTYPE_WEAPON": "MainHandDps", "INVTYPE_WEAPONMAINHAND": "MainHandDps",
           "INVTYPE_WEAPONOFFHAND": "OffHandDps", "INVTYPE_RANGED": "RangedDps", "INVTYPE_RANGEDRIGHT": "RangedDps",
           "INVTYPE_THROWN": "RangedDps"}

# wowsims proto Stat index -> SimGear stats, each with the client rating per point (SimGear's Stats.RATING_PER_POINT:
# one crit or hit rating line counts for melee and spells alike). Healing (4), spell damage (5), ranged attack power
# (15) and bonus armor (28) are handled in stats(). Not in SimGear's stats, so left out: nature damage (10), spell
# penetration (12), feral attack power (16), armor penetration (20), resistances (32-36), health per 5 (39).
STAT = {0: (("Strength",), 1), 1: (("Agility",), 1), 2: (("Stamina",), 1), 3: (("Intellect",), 1),
        6: (("ArcanePower",), 1), 7: (("FirePower",), 1), 8: (("FrostPower",), 1), 9: (("HolyPower",), 1),
        11: (("ShadowPower",), 1), 13: (("Spirit",), 1), 14: (("AttackPower",), 1),
        17: (("MeleeHit", "SpellHit"), 10), 18: (("MeleeCrit", "SpellCrit"), 14), 19: (("Haste",), 1), 21: (("Expertise",), 1),
        22: (("Defense",), 1), 23: (("Block",), 5), 24: (("BlockValue",), 1), 25: (("Dodge",), 12),
        26: (("Parry",), 15), 27: (("Armor",), 1), 31: (("Mp5",), 1)}


# wowsims proto PseudoStat index -> SimGear stats, percent as SimGear keeps them. db.json keeps some items' percent
# stats here, not in stats (Legguards of Bitter Cold's 1% crit). Not in SimGear's stats, so left out: ranged-only crit
# (25: MeleeCrit stands for physical attacks, and db.json names both), feral combat skill (37), weapon skill
# (38, 39) and the rest (speed multipliers, school hit, crit taken).
PSEUDO = {4: "Dodge", 5: "Parry", 12: "MeleeHit", 13: "SpellHit", 14: "MeleeCrit", 15: "SpellCrit", 16: "Block",
          24: "RangedHit"}  # ranged-only hit, which Score.lua counts for ranged sets


def kind(item):
    """(equip location, client class, client subclass), or None for an item that doesn't equip."""
    t = item.get("type")
    if t in ARMOR_SLOT:
        slot = ARMOR_SLOT[t]
        if slot == "INVTYPE_CLOAK":
            return slot, 4, 1
        if t >= 11 or t == 2:  # rings, trinkets, necks: miscellaneous
            return slot, 4, 0
        return slot, 4, item.get("armorType", 0)
    if t == WEAPON:
        w, hand = item.get("weaponType"), item.get("handType")
        if w == 7:
            return "INVTYPE_SHIELD", 4, 6
        if w == 5:
            return "INVTYPE_HOLDABLE", 4, 0
        if w not in WEAPON_SUB or hand not in HAND_SLOT:
            return None
        return HAND_SLOT[hand], 2, WEAPON_SUB[w][1 if hand == 4 else 0]
    if t == RANGED:
        return RANGED_KIND.get(item.get("rangedWeaponType"))
    return None


def stats(item, slot):
    """SimGear's stats for the item: its unconditional stats, and weapon DPS from its damage and speed."""
    opt = item.get("scalingOptions", {}).get("0", {})
    raw = {int(k): v for k, v in opt.get("stats", {}).items()}
    out = {}

    def add(key, v):
        if v:
            out[key] = out.get(key, 0) + v
    for k, v in raw.items():
        if k in STAT:
            names, per = STAT[k]
            for name in names:
                add(name, v / per)
    # Spell damage and healing alike is one SpellPower in SimGear; a healing item has its healing in HealingPower
    # beside the damage (db.json: healing 33 and damage 11, SimGear: HealingPower 33, SpellPower 11).
    for i, v in enumerate(item.get("pseudoStats") or []):
        if i in PSEUDO:
            add(PSEUDO[i], v)
    add("SpellPower", raw.get(5, 0))
    if raw.get(4, 0) != raw.get(5, 0):
        add("HealingPower", raw.get(4, 0))
    # Attack power is ranged attack power too: only ranged-only attack power is its own stat.
    add("RangedAttackPower", max(raw.get(15, 0) - raw.get(14, 0), 0))
    add("Armor", raw.get(28, 0))
    if slot in DPS_KEY and opt.get("weaponDamageMax"):
        add(DPS_KEY[slot], round((opt["weaponDamageMin"] + opt["weaponDamageMax"]) / 2 / item["weaponSpeed"], 6))
    return out


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def num(v):
    return str(int(v)) if v == int(v) else repr(round(v, 6))


def record(item, raid, sources, tier=False, turn_in=False):
    slot, cls, sub = kind(item)
    opt = item.get("scalingOptions", {}).get("0", {})
    st = stats(item, slot)
    parts = ["name = " + lua_str(item["name"]), "raid = " + lua_str(raid), "slot = " + lua_str(slot),
             "quality = %d" % item.get("quality", 0), "ilvl = %d" % opt.get("ilvl", 0), "req = %d" % item.get("reqLvl", 0),
             "classID = %d" % cls, "subclassID = %d" % sub]
    allow = [CLASSES[c] for c in item.get("classAllowlist", []) if c in CLASSES]
    if allow:
        parts.append("classes = { " + ", ".join("%s = true" % c for c in sorted(allow)) + " }")
    if item.get("weaponSpeed") and slot in DPS_KEY:
        parts.append("speed = " + num(item["weaponSpeed"]))
    if item.get("weaponType") == 2:
        parts.append("dagger = true")
    if tier:
        parts.append("setID = %d" % item["setId"])
        if any(s[0] == "crafted" for s in sources):
            parts.append("ownStats = true")
    if turn_in:
        parts.append("turnIn = true")
        if item["id"] in TURN_IN_OWN_STATS:
            parts.append("ownStats = true")
    parts.append("stats = { " + ", ".join("%s = %s" % (k, num(st[k])) for k in sorted(st)) + " }")
    srcs = []
    for s in sources:
        if s[0] == "crafted":
            srcs.append("{ type = \"crafted\", origin = \"wowsims\", name = %s, skill = %d }" % (lua_str(s[1]), CRAFT_SKILL))
            continue
        # A trash drop reads "Trash, <raid>" (owner 2026-12-10), not "Drop: trash (<raid>)"; a Tier 1 piece names its
        # token, then the boss when Wowhead lists one ("Corrupted Helm of the Warden, Onyxia").
        text = (", text = " + lua_str("Trash, " + s[2].removeprefix("The "))) if s[1] == "trash" else ""
        if len(s) > 3 and s[3]:
            text = ", text = " + lua_str(s[3])
        origin = s[4] if len(s) > 4 else "wowhead"
        srcs.append("{ type = %s, origin = %s, name = %s, zone = %s, instance = \"raid\"%s }"
                    % (lua_str(s[0]), lua_str(origin), lua_str(s[1]), lua_str(s[2]), text))
    parts.append("sources = { " + ", ".join(srcs) + " }")
    return "  [%d] = { %s }," % (item["id"], ", ".join(parts))


def main(loot_path, db_path):
    with open(loot_path, encoding="utf-8") as f:
        loot = json.load(f)
    with open(db_path, encoding="utf-8") as f:
        db = json.load(f)
    by_id = {it["id"]: it for it in db["items"]}
    npc_name = {n["id"]: n["name"] for n in db.get("npcs", [])}
    found, skipped, effects, counts = {}, [], [], {}
    for raid_name, bosses in loot.items():
        raid = RAIDS[raid_name]
        counts.setdefault(raid_name, 0)
        for boss, items in bosses.items():
            for entry in items:
                origin = entry.get("origin", "wowhead")
                src = (("drop", "trash") if boss == TRASH else ("boss", boss)) + (raid_name, None, origin)
                item = by_id.get(entry["id"])
                if not item or not kind(item):
                    skipped.append(entry["id"])
                    continue
                if entry["id"] not in found:
                    found[entry["id"]] = (item, raid, [])
                    counts[raid_name] += 1
                found[entry["id"]][2].append(src)
                if item.get("itemEffects") and entry["id"] not in effects:
                    effects.append(entry["id"])
    # Gear db.json drops in a raid that Wowhead's lists lack (upstream's raid_boss_drops: v1.0.75 added 24 Hyjal
    # Summit items). Its boss is db.json's npc, or its otherName (the Council of Thorns, a chest); with neither, or
    # "Trash", it is a trash drop. Tier 1 pieces have their own sources, below.
    added = []
    for item in sorted(by_id.values(), key=lambda it: it["id"]):
        if item["id"] in found or not kind(item) or item.get("setId") in TIER_SETS:
            continue
        for d in (s["drop"] for s in item.get("sources", []) if "drop" in s):
            raid_name = RAID_ZONES.get(d.get("zoneId"))
            if not raid_name or raid_name not in loot:
                continue
            boss = drop_boss(d, npc_name)
            # Wowhead's name where it is db.json's npc's longer form ("Kathris" is "Kathris the Haunted").
            boss = ENCOUNTER.get(boss) or next((b for b in loot[raid_name] if boss and b.startswith(boss + " ")), boss)
            src = ("boss", boss, raid_name, None, "wowsims") if boss else ("drop", "trash", raid_name, None, "wowsims")
            if item["id"] not in found:
                found[item["id"]] = (item, RAIDS[raid_name], [])
                counts[raid_name] += 1
                added.append(item["id"])
                if item.get("itemEffects"):
                    effects.append(item["id"])
            if src not in found[item["id"]][2]:
                found[item["id"]][2].append(src)
    for id, (drop, boss, raid_name) in TURN_INS.items():
        if id in found or not any("quest" in s for s in by_id[id].get("sources") or []):
            sys.exit("turn-in %d: a raid drop too, or no quest in db.json" % id)
        found[id] = (by_id[id], RAIDS[raid_name], [("boss", boss, raid_name, drop + ", " + boss, "wowsims")])
        counts[raid_name] += 1
    # Tier 1: where Wowhead lists a token under a boss, it must be the boss TOKEN_BOSS names.
    for raid_name, bosses in loot.items():
        for boss, items in bosses.items():
            for entry in items:
                if 279024 <= entry["id"] <= 279042:
                    word = {first + i: w for w, first in TOKEN_SLOT.values() for i in range(3)}[entry["id"]]
                    if TOKEN_BOSS[word] != (boss, raid_name):
                        sys.exit("token %d: Wowhead's list says %s (%s), TOKEN_BOSS %s" % (entry["id"], boss, raid_name, TOKEN_BOSS[word]))
    tier, tier_counts = {}, {}
    for item in by_id.values():
        if item.get("setId") in TIER_SETS and kind(item):
            raid_name, sources = tier_sources(item)
            for d in (s["drop"] for s in item.get("sources") or [] if "drop" in s):
                boss = drop_boss(d, npc_name)
                boss = ENCOUNTER.get(boss, boss)
                if RAID_ZONES.get(d.get("zoneId")) != raid_name or not boss or not sources[0][1].startswith(boss):
                    sys.exit("Tier 1 piece %d: db.json says %s, TOKEN_BOSS %s" % (item["id"], boss, sources[0][1]))
            if item["id"] in found:
                sys.exit("Tier 1 piece %d is in Wowhead's lists too" % item["id"])
            tier[item["id"]] = (item, RAIDS[raid_name], sources)
            tier_counts[raid_name] = tier_counts.get(raid_name, 0) + 1
    lines = [
        "-- GENERATED by tools/build_raid_loot.py from Wowhead's Forever raid loot lists and wowsims/forever's item database.",
        "-- Do not edit; regenerate. The gear each raid drops, in SimGear's item shape, for the raid filters (Raid loot in the",
        "-- options: a raid's drops count toward BiS only while it is ticked). Stats are the unconditional ones; item effects",
        "-- (procs, on-use) are left to the sim.",
        "-- When a new raid opens: add its loot here, add its filter, and rerun every spec's sim, then recheck which specs",
        "-- need a sim: prepped-sim docs/SPEC.md §7.",
        "-- " + ", ".join("%s %d" % (r, counts[r]) for r in loot) + " items; Tier 1 (#201): "
        + ", ".join("%s %d" % (r, tier_counts[r]) for r in loot if r in tier_counts) + " pieces; not gear, left out: "
        + (", ".join(str(i) for i in sorted(set(skipped))) or "none") + ".",
        "local _, ns = ...",
        "ns.RaidLootData = {",
    ]
    for id in sorted(list(found) + list(tier)):
        if id in tier:
            lines.append(record(*tier[id], tier=True))
            continue
        item, raid, sources = found[id]
        lines.append(record(item, raid, sources, turn_in=id in TURN_INS))
    lines.append("}")
    with open(OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote %s: %d items (%s), Tier 1 %d (%s)" % (OUT, len(found) + len(tier), ", ".join("%s %d" % (r, counts[r]) for r in loot),
                                                   len(tier), ", ".join("%s %d" % (r, n) for r, n in tier_counts.items())))
    print("from db.json's raid drops, not in Wowhead's lists: %d: %s" % (len(added), ", ".join("%d %s" % (i, by_id[i]["name"]) for i in added)))
    print("with item effects (left to the sim): " + ", ".join("%d %s" % (i, by_id[i]["name"]) for i in sorted(effects)))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
