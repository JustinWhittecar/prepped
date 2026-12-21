"""Builds Prepped/data/ItemFacts.lua: what Prepped shows or filters by that wowsims/forever's db.json doesn't have (#271).

Inputs, each printed with its row count; a missing or empty one stops the tool and nothing is written:
  client.db   the Forever client's tables, read by wowsims' db2tool from the installed game's files (read only), from a
              wowsims/forever checkout:
                go run ./tools/db2tool --settings <settings.json> --output client.db --dbcache <DBCache.bin>
              settings.json: {"Settings": {"BaseDir": "<World of Warcraft>", "Product": "wowf"}, "TargetDirectory":
              "dbfilesclient", "GameTablesOutDirectory": "../../assets/db_inputs/basestats", "GameTables": [],
              "Tables": ["ItemSparse", "Faction", "SpellReagents"]}
              DBCache.bin: Raidbots' for the same build (https://www.raidbots.com/api/dbcache/verified), as upstream uses.
  db.json     wowsims/forever's item database, at the tag the PreppedData files are from
  classicdb   cMaNGOS classic-db's Full_DB dump (.sql.gz), at build_lists.py's COMMIT

What it writes, for db.json's items (every phase):
  pvpRank     [item] = the PvP rank it needs. client: ItemSparse.RequiredPVPRank, whose 5 is rank 1.
  raidCrafts  [item] = the raid reagent every recipe for it takes (data/Excluded.lua's RaidReagents). client:
              SpellReagents of db.json's craft spells.
  warsong     [item] = { Alliance = standing, Horde = standing }: the Warsong Gulch standing its vendors ask for (4
              Friendly .. 7 Exalted), for the sides whose vendor sells it. cMaNGOS: the vendor listing's condition; which
              side's vendor sells it is db.json's. (db.json has the other factions' standings itself.)
  questLevel  [quest] = its level, for the quests that give an item with no level of its own (a quest reward has none).
              cMaNGOS: quest_template.QuestLevel. Forever's own quests aren't there (Sources.lua falls back on the item).
  factions    [faction] = name, for the factions db.json's sources name and Warsong Gulch's two. client: Faction.
It also writes tools/crafts-checked.txt, the craft spells raidCrafts was built from: test/item_facts_test.lua fails when a
new db.json has a craft that isn't there, so a new raid craft can't slip in as Pre-raid gear. Rerun this tool then.

Usage (repo root): python3 -I tools/build_item_facts.py <client.db> <db.json> <tag> <classicdb.sql.gz>
"""
import gzip, importlib.util, json, os, re, sqlite3, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = "Prepped/data/ItemFacts.lua"
CRAFTS = "tools/crafts-checked.txt"
WARSONG = {889: ("Horde", 2), 890: ("Alliance", 1)}  # faction -> its side, and db.json's number for that side
RANK_OFFSET = 4


def fail(msg):
    sys.exit("build_item_facts.py: " + msg)


def lists_lib():
    spec = importlib.util.spec_from_file_location("build_lists", os.path.join(HERE, "build_lists.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def raid_reagents():
    text = open("Prepped/data/Excluded.lua", encoding="utf-8").read()
    m = re.search(r"^ns\.RaidReagents = \{(.*?)^\}", text, re.S | re.M)
    ids = {int(x) for x in re.findall(r"^  \[(\d+)\]", m.group(1), re.M)} if m else set()
    if not ids:
        fail("no RaidReagents in Prepped/data/Excluded.lua")
    return ids


def client(path):
    if not os.path.isfile(path):
        fail("client.db not found: " + path)
    c = sqlite3.connect("file:%s?mode=ro" % path, uri=True)
    try:
        rank = dict(c.execute("select ID, RequiredPVPRank from ItemSparse"))
        names = dict(c.execute("select ID, Name_lang from Faction"))
        reagents = {}
        for spell, ids in c.execute("select SpellID, Reagent from SpellReagents"):
            reagents.setdefault(spell, set()).update(x for x in json.loads(ids) if x)
        build = c.execute("select * from BuildInfo").fetchall()
    except sqlite3.Error as e:
        fail("%s: %s" % (path, e))
    for what, t in (("ItemSparse", rank), ("Faction", names), ("SpellReagents", reagents)):
        if not t:
            fail("%s has no %s rows" % (path, what))
        print("- client %s: %d rows" % (what, len(t)))
    return rank, names, reagents, next((str(v) for row in build for v in row if re.fullmatch(r"\d+(\.\d+){3}", str(v))), None)


def cmangos(path):
    """cMaNGOS's { item: { faction: standing } } from vendor listings behind a Warsong Gulch reputation, its { quest: level }
    and its commit."""
    if not os.path.isfile(path):
        fail("classicdb not found: " + path)
    lib = lists_lib()
    with gzip.open(path, "rt", encoding="utf-8", errors="replace") as f:
        lines = f.read().split("\n")
    col, rows = lib.rows(lines, "conditions")
    conds = {int(r[col["condition_entry"]]): [int(r[col[k]]) for k in ("type", "value1", "value2", "value3", "value4")] for r in rows}

    def reps(cid, depth=0):
        c = conds.get(cid)
        if not c or depth > 8:
            return {}
        if c[0] == 5:  # minimum reputation rank: faction, standing
            return {c[1]: c[2]}
        out = {}
        if c[0] in (-1, -2):  # AND, OR of other conditions
            for sub in c[1:]:
                out.update(reps(sub, depth + 1))
        return out
    found = {}
    for table in ("npc_vendor", "npc_vendor_template"):
        col, rows = lib.rows(lines, table)
        for r in rows:
            for faction, standing in reps(int(r[col["condition_id"]])).items():
                if faction in WARSONG:
                    found.setdefault(int(r[col["item"]]), {})[faction] = standing
    if not found:
        fail(path + " has no Warsong Gulch vendor listings")
    print("- cMaNGOS %s: %d conditions, %d Warsong Gulch items" % (lib.COMMIT, len(conds), len(found)))
    col, rows = lib.rows(lines, "quest_template")
    levels = {int(r[col["entry"]]): int(r[col["QuestLevel"]]) for r in rows if int(r[col["QuestLevel"]]) > 0}
    if not levels:
        fail(path + " has no quest levels")
    print("- cMaNGOS quest_template: %d quests with a level" % len(levels))
    return found, levels, lib.COMMIT


def main(client_path, db_path, tag, classic_path):
    if not re.fullmatch(r"v\d+\.\d+\.\d+", tag):
        fail("not a wowsims/forever tag: " + tag)
    rank, names, reagents, build = client(client_path)
    if not build:
        fail(client_path + " has no build in BuildInfo")
    with open(db_path, encoding="utf-8") as f:
        items = {i["id"]: i for i in json.load(f).get("items") or []}
    if not items:
        fail("db.json has no items: " + db_path)
    print("- db.json %s: %d items" % (tag, len(items)))
    raid = raid_reagents()
    ws, levels, commit = cmangos(classic_path)
    quests = {}
    pvp = {i: rank[i] - RANK_OFFSET for i in items if rank.get(i, 0) > RANK_OFFSET}
    crafts, checked, standing, factions = {}, set(), {}, set(WARSONG)
    for i, item in items.items():
        srcs = item.get("sources") or []
        spells = [s["crafted"]["spellId"] for s in srcs if "crafted" in s]
        factions.update(s["rep"]["repFactionId"] for s in srcs if "rep" in s)
        if not item.get("reqLvl"):
            quests.update((q, levels[q]) for q in (s["quest"]["id"] for s in srcs if "quest" in s) if q in levels)
        for s in spells:
            if s not in reagents:
                fail("item %d: the client has no reagents for its craft, spell %d" % (i, s))
        checked.update(spells)
        takes = [reagents[s] & raid for s in spells]
        if takes and all(takes):
            crafts[i] = min(takes[0])
        if i in ws:
            sold = {s["soldBy"].get("faction") for s in srcs if "soldBy" in s}
            by = {WARSONG[f][0]: st for f, st in ws[i].items() if WARSONG[f][1] in sold}
            if by:
                standing[i] = by
    for what, t in (("PvP ranks", pvp), ("raid crafts", crafts), ("Warsong Gulch standings", standing), ("quest levels", quests)):
        if not t:
            fail("no %s: not writing" % what)
    missing = [f for f in factions if f not in names]
    if missing:
        fail("the client has no name for factions %s" % missing)

    def note(i):
        return " -- " + items[i]["name"]
    out = ["-- GENERATED by tools/build_item_facts.py. Do not edit; regenerate. What wowsims/forever's db.json doesn't have:",
           "-- pvpRank, raidCrafts and factions from the Forever client's own tables (build %s), warsong and questLevel from cMaNGOS" % build,
           "-- classic-db %s (GPL-3.0), for the items of db.json %s. Each table is described in the tool's header." % (commit, tag),
           "local _, ns = ...", "ns.ItemFacts = {", '  client = "%s",' % build, '  cmangos = "%s",' % commit,
           "  pvpRank = {"]
    out += ["    [%d] = %d,%s" % (i, pvp[i], note(i)) for i in sorted(pvp)]
    out += ["  },", "  raidCrafts = {"] + ["    [%d] = %d,%s" % (i, crafts[i], note(i)) for i in sorted(crafts)]
    out += ["  },", "  warsong = {"]
    out += ["    [%d] = { %s },%s" % (i, ", ".join("%s = %d" % kv for kv in sorted(standing[i].items())), note(i)) for i in sorted(standing)]
    out += ["  },", "  questLevel = {"] + ["    [%d] = %d," % (q, quests[q]) for q in sorted(quests)]
    out += ["  },", "  factions = {"] + ["    [%d] = %s," % (f, json.dumps(names[f])) for f in sorted(factions)] + ["  },", "}", ""]
    with open(OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(out))
    with open(CRAFTS, "w", encoding="utf-8") as f:
        f.write("# Craft spells of db.json %s's items, checked for raid reagents by tools/build_item_facts.py (client %s).\n" % (tag, build))
        f.write("\n".join(str(s) for s in sorted(checked)) + "\n")
    print("wrote %s: %d PvP ranks, %d raid crafts, %d Warsong Gulch items, %d quest levels, %d factions"
          % (OUT, len(pvp), len(crafts), len(standing), len(quests), len(factions)))
    print("wrote %s: %d craft spells" % (CRAFTS, len(checked)))


if __name__ == "__main__":
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    main(*sys.argv[1:])
