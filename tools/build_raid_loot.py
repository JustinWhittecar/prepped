"""Builds Prepped/data/RaidLoot.lua: the gear Forever's raids drop, for the raid filters (owner 2026-12-10: each raid
counts toward BiS only while its box under Raid loot is ticked).

When a new raid opens: add its loot here, add its filter, and rerun every spec's sim, then recheck which specs need a
sim: prepped-sim docs/SPEC.md §7.

Inputs:
  loot.json  { raid name: { boss name: [ {id, chaser} ] } } from Wowhead's Forever raid guides. Bosses whose loot
             Wowhead doesn't list yet have empty lists; "Trash Drops" is the raid's trash.
  db.json    wowsims/forever's item database at the engine prepped-sim pins (assets/database/db.json):
             git -C <wowsims/forever> show v1.0.37:assets/database/db.json > db.json
Items db.json lacks (tier tokens, recipes, books) aren't gear and are left out, as is anything with no equip slot.

Each record is in SimGear's item shape (name, slot, req, ilvl, quality, stats in SimGear's canonical names, weapon
speed, dagger), plus:
  classID, subclassID  the client's item class and subclass, for SimGear's Classes.barredType (who can equip it)
  classes              { TOKEN = true } for a class-restricted item (db.json's classAllowlist); nil for any class
  raid                 the raid's filter: "onyxia", "hyjal" or "barrow"
  sources              { type = "boss" (or "drop" for trash), origin = "wowhead", name, zone, instance = "raid" }
Stats are each item's unconditional ones: bonuses against one creature type (mobTypeStats) and in-zone stats
(areaStats) are left out, and item effects (procs, on-use) aren't scored from stats: the sim values them. db.json's
stats map to SimGear's as tools/simexport_lib.lua's TO_UPSTREAM maps them back (checked against every item both have).

Usage (repo root): python3 -I tools/build_raid_loot.py <loot.json> <db.json>
"""
import json, sys

OUT = "Prepped/data/RaidLoot.lua"
RAIDS = {"Onyxia's Lair": "onyxia", "Hyjal Summit": "hyjal", "The Barrow Deeps": "barrow"}
TRASH = "Trash Drops"

# wowsims proto Class -> the class token.
CLASSES = {1: "WARRIOR", 2: "PALADIN", 3: "HUNTER", 4: "ROGUE", 5: "PRIEST", 7: "SHAMAN", 8: "MAGE", 9: "WARLOCK",
           11: "DRUID"}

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
# penetration (12), feral attack power (16), haste (19), armor penetration (20), resistances (32-36), health per 5 (39).
STAT = {0: (("Strength",), 1), 1: (("Agility",), 1), 2: (("Stamina",), 1), 3: (("Intellect",), 1),
        6: (("ArcanePower",), 1), 7: (("FirePower",), 1), 8: (("FrostPower",), 1), 9: (("HolyPower",), 1),
        11: (("ShadowPower",), 1), 13: (("Spirit",), 1), 14: (("AttackPower",), 1),
        17: (("MeleeHit", "SpellHit"), 10), 18: (("MeleeCrit", "SpellCrit"), 14), 21: (("Expertise",), 1),
        22: (("Defense",), 1), 23: (("Block",), 5), 24: (("BlockValue",), 1), 25: (("Dodge",), 12),
        26: (("Parry",), 15), 27: (("Armor",), 1), 31: (("Mp5",), 1)}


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


def record(item, raid, sources):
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
    parts.append("stats = { " + ", ".join("%s = %s" % (k, num(st[k])) for k in sorted(st)) + " }")
    srcs = []
    for s in sources:
        # A trash drop reads "Trash, <raid>" (owner 2026-12-10), not "Drop: trash (<raid>)".
        text = (", text = " + lua_str("Trash, " + s[2].removeprefix("The "))) if s[1] == "trash" else ""
        srcs.append("{ type = %s, origin = \"wowhead\", name = %s, zone = %s, instance = \"raid\"%s }"
                    % (lua_str(s[0]), lua_str(s[1]), lua_str(s[2]), text))
    parts.append("sources = { " + ", ".join(srcs) + " }")
    return "  [%d] = { %s }," % (item["id"], ", ".join(parts))


def main(loot_path, db_path):
    with open(loot_path, encoding="utf-8") as f:
        loot = json.load(f)
    with open(db_path, encoding="utf-8") as f:
        by_id = {it["id"]: it for it in json.load(f)["items"]}
    found, skipped, effects, counts = {}, [], [], {}
    for raid_name, bosses in loot.items():
        raid = RAIDS[raid_name]
        counts.setdefault(raid_name, 0)
        for boss, items in bosses.items():
            src = ("drop", "trash", raid_name) if boss == TRASH else ("boss", boss, raid_name)
            for entry in items:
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
    lines = [
        "-- GENERATED by tools/build_raid_loot.py from Wowhead's Forever raid loot lists and wowsims/forever's item database.",
        "-- Do not edit; regenerate. The gear each raid drops, in SimGear's item shape, for the raid filters (Raid loot in the",
        "-- options: a raid's drops count toward BiS only while it is ticked). Stats are the unconditional ones; item effects",
        "-- (procs, on-use) are left to the sim.",
        "-- When a new raid opens: add its loot here, add its filter, and rerun every spec's sim, then recheck which specs",
        "-- need a sim: prepped-sim docs/SPEC.md §7.",
        "-- " + ", ".join("%s %d" % (r, counts[r]) for r in loot) + " items; not gear, left out: "
        + (", ".join(str(i) for i in sorted(set(skipped))) or "none") + ".",
        "local _, ns = ...",
        "ns.RaidLootData = {",
    ]
    for id in sorted(found):
        item, raid, sources = found[id]
        lines.append(record(item, raid, sources))
    lines.append("}")
    with open(OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote %s: %d items (%s)" % (OUT, len(found), ", ".join("%s %d" % (r, counts[r]) for r in loot)))
    print("with item effects (left to the sim): " + ", ".join("%d %s" % (i, by_id[i]["name"]) for i in sorted(effects)))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
