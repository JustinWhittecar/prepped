"""Prepped's item data from wowsims/forever's item database (db.json), #271: writes each class's level-60 items
(PreppedData_<Class>/Data.lua, a load-on-demand addon) and Prepped's enchant table (Prepped/data/EnchantData.lua), and
reports what they gain and lose against SimGear's snapshot (PreppedBackup_<Class>).

  python3 -I tools/build_items.py --write <db.json> --tag <tag> [--out <dir, the repo root by default>] [--allow-count]
  python3 -I tools/build_items.py --report <db.json> [--leftover <leftover_db.json>] [--first-seen <item_first_seen.json>]
                                  [--class Druid] [--phase 1] [--lua-out <dir outside the repo>]

--write takes db.json at the wowsims/forever tag prepped-sim pins (its UPSTREAM_TAG file), and stamps that tag into every
file it writes:
  git -C <wowsims/forever> show <tag>:assets/database/db.json > db.json
It refuses a db.json that is missing, unreadable, without items or enchants, or that leaves a class with fewer than
MIN_ITEMS items, or with over 5% fewer or 15% more items (or enchants) than the repo's files have now, and writes nothing
until every class has passed. --allow-count skips the comparison, once you've looked at what upstream changed (--report);
test/item_data_test.lua's counts then move with it. prepped-sim runs --write on every new tag it takes, so this is what
stops a tag that lost items. It exits 1 on any refusal.

Which items: what the class can equip (Classes.lua's rules and db.json's class list) with required level 60 or less, in
phase 1 (PHASE: db.json's phase 2 is content Forever hasn't opened, the classic rank gear among it), at item level 25 or
more, or a trinket or relic of any level (POOL_FLOOR: low-level items with an effect or a school of magic still win, such as
Gloves of the Greatfather, item level 38, in a Balance raid set).

Each item is in the shape Prepped reads (SimGear's, as data/RaidLoot.lua's: name, slot, quality, ilvl, req, stats, speed,
dagger, sources), plus:
  bind        1 binds on pickup, 2 on equip, 3 on use (db.json's bindType, the client's ItemSparse.Bonding); absent: never
  phase       db.json's phase
  set         db.json's item set ID
  side        "Alliance" or "Horde" for an item only that side gets: db.json's factionRestriction, else, for PvP gear,
              its PvP source's faction (the Premier line), else the side whose rank its name carries (RANK_SIDE),
              else its set's
  pvp         true for gear only PvP gives: every db.json source is "pvp". Not for gear that binds on equip: db.json marks
              world drops named like rank gear ("Champion's Wall Shield") pvp too.
  sources     { type, ... } per db.json source, most useful first, all origin "wowsims":
                reputation  repFaction (its ID), standing (the client's: 4 Friendly .. 7 Exalted), faction
                vendor      id, name, zone, faction   quest  id, name, zone, faction
                crafted     name (the profession), spell
                drop        id, name (the npc, a chest, or nil for trash), zone, difficulty (1 dungeon, 2 raid),
                            instance = "raid" at difficulty 2
                world       a world drop            pvp    PvP vendors
              faction is the source's side, "Alliance" or "Horde", when only that side has it.
              db.json has no drop chances, quest levels, reagents, PvP ranks or Warsong Gulch standings (data/ItemFacts.lua has those).
Stats are build_raid_loot.py's: the item's unconditional ones. A random-suffix item has its base stats only, as SimGear's
records do: Prepped reads the suffix of an item you own from the game.

--report writes no addon data. Run it from the repo root (it reads PreppedBackup_<Class>/Data.lua through luajit,
Prepped/vendor/SimGear/Classes.lua and Prepped/data/ForeverItems.lua). It prints markdown to stdout: per class, the level-60
candidates in both, only in the backup and only in db.json (by slot and quality), the sources each side has, the rare
and epic items db.json gives no source, and the harvested Forever items (data/ForeverItems.lua) upstream dropped.

  --leftover, --first-seen  upstream's other two item lists, to say where an item only the backup has went:
                            leftover_db.json (items upstream calls non-simmable) or item_first_seen.json (every ID it
                            has ever seen). Without them those items are counted, not classified.
  --lua-out DIR             also writes DIR/<Class>.lua: the class's db.json items in SimGear's item shape
                            (PreppedDbItems = { [id] = record }). Refused inside the repo.

The inputs, at the wowsims/forever tag prepped-sim pins (v1.0.111 on 2026-12-21; prepped-sim's UPSTREAM_TAG):
  git -C <wowsims/forever> show v1.0.111:assets/database/db.json > db.json
  git -C <wowsims/forever> show v1.0.111:assets/database/leftover_db.json > leftover_db.json
  git -C <wowsims/forever> show v1.0.111:assets/database/item_first_seen.json > item_first_seen.json
Every input is printed with its row count, and a missing or empty one stops the run (exit 1).

The item shape and stat mapping are tools/build_raid_loot.py's (loaded from beside this file). A candidate in the report is
what the backup's floor keeps (tools/backup_lib.lua): gear the class can equip (Classes.barredType's rules and
db.json's classAllowlist), required level 60 or less, item level 50 or more, phase at most --phase (default 1: phase 2
is Blackwing Lair, Ahn'Qiraj and Naxxramas).
"""
import argparse, collections, importlib.util, json, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
CLASSES = ["Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior"]
QUALITY = {0: "poor", 1: "common", 2: "uncommon", 3: "rare", 4: "epic", 5: "legendary"}
ILVL_FLOOR, LEVEL = 50, 60
FACTION_SIDE = {1: "Alliance", 2: "Horde"}
# --write: the phase that is open, the item level floor, and the fewest items a class can have (each has 2,000 or more).
PHASE, POOL_FLOOR, MIN_ITEMS = 1, 25, 1500
DROP, GROW = 0.05, 0.15  # how far a class's count may move from the files --write replaces
ANY_LEVEL_SLOTS = {"INVTYPE_TRINKET", "INVTYPE_RELIC"}
# PvP ranks by side, as item names carry them ("Premier Knight-Captain's Chain Legguards"). Checked against the side
# SimGear 0.24.0 gives each of these items: they agree on all 440 both have.
RANK_SIDE = (("Alliance", re.compile(r"\b(?:Grand Marshal|Field Marshal|Marshal|Lieutenant Commander|Knight-Champion|"
                                     r"Knight-Captain|Knight-Lieutenant|Knight|Sergeant Major)'s |Insignia of the Alliance$|"
                                     r"\bSergeant's Cape$|\bMaster Sergeant's Insignia$")),
             ("Horde", re.compile(r"\b(?:High Warlord|Warlord|General|Champion|Centurion|Legionnaire|Blood Guard|"
                                  r"Stone Guard|First Sergeant)'s |Insignia of the Horde$|\bSergeant's Cloak$|"
                                  r"\bSenior Sergeant's Insignia$")))
# wowsims proto Profession -> its name.
PROFESSIONS = {1: "Alchemy", 2: "Blacksmithing", 3: "Enchanting", 4: "Engineering", 5: "Herbalism", 6: "Inscription",
               7: "Jewelcrafting", 8: "Leatherworking", 9: "Mining", 10: "Skinning", 11: "Tailoring"}
# Classes.lua's names for weapon and armor subclasses (WEAPON_TYPE, ARMOR_TYPE): only these can bar an item.
WEAPON_NAMED = {0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18, 19}
ARMOR_NAMED = {2, 3, 4, 6, 7, 8, 9}


def fail(msg):
    sys.stderr.write("build_items.py: " + msg + "\n")
    sys.exit(1)


def load_json(path, what, key=None):
    """A JSON input, or exit 1 when it is missing, unreadable or has no rows."""
    if not os.path.isfile(path):
        fail("%s not found: %s" % (what, path))
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    except (OSError, ValueError) as e:
        fail("%s unreadable: %s (%s)" % (what, path, e))
    rows = data.get(key) if key and isinstance(data, dict) else data
    if not isinstance(rows, list) or not rows:
        fail("%s has no %s rows: %s" % (what, key or "top-level", path))
    print("- %s: `%s` (%d %s rows)" % (what, path, len(rows), key or "top-level"))
    return rows


def raid_loot_lib():
    spec = importlib.util.spec_from_file_location("build_raid_loot", os.path.join(HERE, "build_raid_loot.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def class_equip():
    """{ TOKEN: (weapon subclasses, armor subclasses, noHoldable) } from Classes.lua's equip lines."""
    path = os.path.join(REPO, "Prepped/vendor/SimGear/Classes.lua")
    with open(path, encoding="utf-8") as f:
        text = f.read()
    out = {}
    for m in re.finditer(r"^Classes\.(\w+) = \{(.*?)^\}", text, re.S | re.M):
        e = re.search(r"equip = \{ weapons = \{([\d, ]+)\}, armor = \{([\d, ]+)\}(, noHoldable = true)?", m.group(2))
        if e:
            ints = lambda s: {int(x) for x in s.split(",") if x.strip()}
            out[m.group(1)] = (ints(e.group(1)), ints(e.group(2)), bool(e.group(3)))
    if len(out) != len(CLASSES):
        fail("read %d classes' equip rules from %s, want %d" % (len(out), path, len(CLASSES)))
    return out


# The backup, through luajit: one line per item. Sources as SimGear has them (type, origin); pvpRank; the item's
# faction in the class's reps (extras.reps).
BACKUP_DUMP = r"""
local path, token = arg[1], arg[2]
local chunk = assert(loadfile(path))
chunk("PreppedBackup", {})
local c = assert(PreppedBackupData and PreppedBackupData[token], path .. " has no " .. token)
local reps = c.extras and c.extras.reps or {}
local n = 0
for id, it in pairs(c.items.items) do
  n = n + 1
  local ts, os_ = {}, {}
  for _, s in ipairs(it.sources or {}) do ts[#ts + 1] = tostring(s.type); os_[#os_ + 1] = tostring(s.origin) end
  local rep = type(reps[id]) == "table" and reps[id][1] or ""
  io.write(id, "\t", tostring(it.slot), "\t", tostring(it.req or 0), "\t", tostring(it.quality or 0), "\t",
    tostring(it.ilvl or 0), "\t", table.concat(ts, ","), "\t", table.concat(os_, ","), "\t", tostring(it.pvpRank or ""),
    "\t", tostring(rep), "\t", (tostring(it.name):gsub("[\t\n]", " ")), "\n")
end
io.write("#count\t", n, "\n")
"""


def load_backup(cls):
    path = os.path.join(REPO, "PreppedBackup_%s/Data.lua" % cls)
    if not os.path.isfile(path):
        fail("backup not found: " + path)
    r = subprocess.run(["luajit", "-", path, cls.upper()], input=BACKUP_DUMP, capture_output=True, text=True)
    if r.returncode != 0:
        fail("couldn't read %s: %s" % (path, r.stderr.strip()))
    items, count = {}, None
    for line in r.stdout.splitlines():
        f = line.split("\t")
        if f[0] == "#count":
            count = int(f[1])
            continue
        items[int(f[0])] = dict(slot=f[1], req=int(float(f[2])), q=int(f[3]), ilvl=int(float(f[4])),
                                kinds=sorted(set(x for x in f[5].split(",") if x)), origins=f[6], pvpRank=f[7],
                                rep=f[8], name=f[9])
    if not items or count != len(items):
        fail("%s has no items (read %s of %s)" % (path, len(items), count))
    return path, items


def load_forever_items():
    """data/ForeverItems.lua's harvest: { id: (name, slot, {classes}) }."""
    path = os.path.join(REPO, "Prepped/data/ForeverItems.lua")
    if not os.path.isfile(path):
        fail("not found: " + path)
    out = {}
    with open(path, encoding="utf-8") as f:
        for line in f:
            m = re.match(r'\s*\[(\d+)\] = \{ name = "((?:[^"\\]|\\.)*)", slot = "(\w*)".*?classes = \{([^}]*)\}', line)
            if m:
                out[int(m.group(1))] = (m.group(2), m.group(3), set(re.findall(r"(\w+) = true", m.group(4))))
    if not out:
        fail("no items read from " + path)
    print("- Forever harvest: `%s` (%d items)" % (path, len(out)))
    return out


def load_raid_loot():
    """Prepped/data/RaidLoot.lua's item IDs: raid drops Prepped already adds from db.json."""
    path = os.path.join(REPO, "Prepped/data/RaidLoot.lua")
    if not os.path.isfile(path):
        fail("not found: " + path)
    with open(path, encoding="utf-8") as f:
        ids = {int(m) for m in re.findall(r"^  \[(\d+)\] = ", f.read(), re.M)}
    if not ids:
        fail("no items read from " + path)
    print("- raid loot: `%s` (%d items)" % (path, len(ids)))
    return ids


class Db:
    def __init__(self, items, lib, equip):
        self.by_id = {i["id"]: i for i in items}
        self.lib, self.equip = lib, equip
        self.by_name = collections.defaultdict(list)
        for i in items:
            self.by_name[i["name"]].append(i["id"])

    def kinds(self, iid):
        return sorted({k for s in self.by_id[iid].get("sources", []) for k in s})

    def usable(self, item, token, cls_id):
        k = self.lib.kind(item)
        if not k:
            return None
        slot, cid, sub = k
        allow = item.get("classAllowlist")
        if allow and cls_id not in allow:
            return None
        weapons, armor, no_holdable = self.equip[token]
        if no_holdable and slot == "INVTYPE_HOLDABLE":
            return None
        if cid == 2 and sub in WEAPON_NAMED and sub not in weapons:
            return None
        if cid == 4 and sub in ARMOR_NAMED and sub not in armor:
            return None
        return k

    def ilvl(self, item):
        return item.get("scalingOptions", {}).get("0", {}).get("ilvl", 0)


def table(rows, header):
    out = ["| " + " | ".join(header) + " |", "|" + "|".join(" --- " if i == 0 else " ---: " for i in range(len(header))) + "|"]
    for r in rows:
        out.append("| " + " | ".join(str(x) for x in r) + " |")
    return "\n".join(out)


def pct(a, b):
    return "%.1f%%" % (100.0 * a / b) if b else "n/a"


def short_slot(s):
    return s.replace("INVTYPE_", "").lower()


def report_class(cls, db, args, leftover, first_seen, forever, totals):
    token = cls.upper()
    cls_id = {v: k for k, v in db.lib.CLASSES.items()}[token]
    print("\n## %s\n" % cls)
    bpath, bk = load_backup(cls)
    print("- backup: `%s` (%d items)" % (bpath, len(bk)))
    usable, cand, phase_out = {}, set(), set()
    for iid, item in db.by_id.items():
        k = db.usable(item, token, cls_id)
        if not k or (item.get("reqLvl") or 0) > LEVEL:
            continue
        usable[iid] = k
        if db.ilvl(item) >= ILVL_FLOOR:
            if (item.get("phase") or 1) <= args.phase:
                cand.add(iid)
            else:
                phase_out.add(iid)
    print("- db.json candidates (usable, req <= %d, ilvl >= %d, phase <= %d): %d; phase > %d left out: %d"
          % (LEVEL, ILVL_FLOOR, args.phase, len(cand), args.phase, len(phase_out)))

    both = sorted(i for i in bk if i in db.by_id)
    only_bk = sorted(i for i in bk if i not in db.by_id)
    only_db = sorted(i for i in cand if i not in bk)
    # Backup items db.json has but outside the candidate rule (below the floor but kept by the backup's ranking, or
    # db.json says another class or a later phase).
    outside = [i for i in both if i not in cand]

    def where(i):
        if i in leftover:
            return "leftover_db"
        if i in first_seen:
            return "first_seen only"
        if leftover or first_seen:
            return "nowhere upstream"
        return "not classified"
    where_c = collections.Counter(where(i) for i in only_bk)
    print("\n**Coverage:** %d backup items, %d in db.json (%s), %d only in the backup (%s), %d only in db.json. "
          "%d backup items db.json has fall outside the candidate rule (backup's below-floor ranking picks, another "
          "class or phase)." % (len(bk), len(both), pct(len(both), len(bk)), len(only_bk),
                                ", ".join("%s %d" % kv for kv in sorted(where_c.items())) or "none", len(only_db),
                                len(outside)))

    slots = collections.defaultdict(lambda: [0, 0, 0])
    quals = collections.defaultdict(lambda: [0, 0, 0])
    for i in both:
        slots[short_slot(bk[i]["slot"])][0] += 1
        quals[bk[i]["q"]][0] += 1
    for i in only_bk:
        slots[short_slot(bk[i]["slot"])][1] += 1
        quals[bk[i]["q"]][1] += 1
    for i in only_db:
        slots[short_slot(usable[i][0])][2] += 1
        quals[db.by_id[i].get("quality", 0)][2] += 1
    head = ["", "both", "only backup", "only db"]
    print("\nBy slot:\n\n" + table([[s] + v for s, v in sorted(slots.items())], head))
    print("\nBy quality:\n\n" + table([[QUALITY.get(q, q)] + v for q, v in sorted(quals.items())], head))

    print("\nOnly in the backup (%d):\n" % len(only_bk))
    for i in only_bk:
        b = bk[i]
        print("- %d %s (%s, req %d, %s; SimGear %s) [%s]" % (i, b["name"], short_slot(b["slot"]), b["req"],
              QUALITY.get(b["q"]), ",".join(b["kinds"]) or "no source", where(i)))
    raid = [i for i in only_db if i in db.raid_loot]
    src = collections.Counter(",".join(db.kinds(i)) or "no source" for i in only_db if i not in db.raid_loot)
    hi = [i for i in only_db if db.by_id[i].get("quality", 0) >= 3 and (db.by_id[i].get("reqLvl") or 0) >= 55]
    hi_new = [i for i in hi if i not in db.raid_loot]
    print("\nOnly in db.json (%d): %d are in Prepped/data/RaidLoot.lua (Prepped adds them already, behind the raid "
          "filters); the other %d by db source kinds: %s. SimGear's own class data leaves out gear it judges useless "
          "to the class (cloth with only caster stats for a Rogue, say), so part of this column is that pool rule, not "
          "missing data. Rare or better with req >= 55 and not raid loot: %d."
          % (len(only_db), len(raid), len(only_db) - len(raid), ", ".join("%s %d" % kv for kv in src.most_common(8)),
             len(hi_new)))
    for i in hi_new:
        it = db.by_id[i]
        print("- %d %s (%s, %s; db %s)" % (i, it["name"], short_slot(usable[i][0]), QUALITY.get(it.get("quality")),
                                          ",".join(db.kinds(i)) or "no source"))

    # Sources, for the items both have.
    pairs = collections.Counter()
    lost, gained = collections.Counter(), collections.Counter()
    nosrc_hi = []
    for i in both:
        sg = tuple(bk[i]["kinds"])
        d = tuple(db.kinds(i))
        pairs[(sg, d)] += 1
        if sg and not d:
            for k in sg:
                lost[k] += 1
        if d and not sg:
            for k in d:
                gained[k] += 1
        if not d and 3 <= bk[i]["q"] <= 4:
            nosrc_hi.append(i)
    nosrc = sum(1 for i in both if not db.kinds(i))
    print("\n**Sources** (the %d items both have): %d have no db.json source." % (len(both), nosrc))
    print("\nSimGear kinds -> db.json kinds (top 15):\n\n" + table(
        [[",".join(a) or "none", ",".join(b) or "none", v] for (a, b), v in pairs.most_common(15)],
        ["SimGear", "db.json", "items"]))
    print("\nLost (a SimGear source, no db.json one), by SimGear kind: %s" %
          (", ".join("%s %d" % kv for kv in lost.most_common()) or "none"))
    print("\nGained (no SimGear source, a db.json one), by db.json kind: %s" %
          (", ".join("%s %d" % kv for kv in gained.most_common()) or "none"))
    pvp = [i for i in both if bk[i]["pvpRank"]]
    reps = [i for i in both if bk[i]["rep"]]
    rep_no = [i for i in reps if "rep" not in db.kinds(i)]
    rep_f = collections.Counter(bk[i]["rep"] for i in rep_no)
    print("\nPvP rank (gap 3): %d items carry SimGear's pvpRank; db.json's pvp source has no rank." % len(pvp))
    print("\nReputation (gap 6): %d items in SimGear's reps, %d with no db.json rep source (by faction: %s)."
          % (len(reps), len(rep_no), ", ".join("%s %d" % kv for kv in rep_f.most_common()) or "none"))
    print("\nRare or epic with no db.json source (%d):\n" % len(nosrc_hi))
    for i in nosrc_hi:
        b = bk[i]
        print("- %d %s (%s, %s, req %d; SimGear %s)" % (i, b["name"], short_slot(b["slot"]), QUALITY.get(b["q"]),
              b["req"], ",".join(b["kinds"]) or "no source"))

    # The harvest's items for this class that upstream dropped.
    mine = {i: v for i, v in forever.items() if token in v[2]}
    dropped = sorted(i for i in mine if i not in db.by_id)
    print("\n**Forever harvest** (data/ForeverItems.lua, %d for %s): %d in db.json, %d not (%s)."
          % (len(mine), token, len(mine) - len(dropped), len(dropped),
             ", ".join("%s %d" % kv for kv in collections.Counter(where(i) for i in dropped).items()) or "none"))
    for i in dropped:
        name, slot, _ = mine[i]
        twins = [t for t in db.by_name.get(name, []) if t != i]
        tw = ", ".join("%d (%s; %s)" % (t, short_slot((db.lib.kind(db.by_id[t]) or ("?",))[0]),
                                       ",".join(db.kinds(t)) or "no source") for t in twins) or "no db.json twin by name"
        print("- %d %s (%s) [%s] db.json twin: %s" % (i, name, short_slot(slot), where(i), tw))

    totals.append(dict(cls=cls, bk=len(bk), both=len(both), only_bk=len(only_bk), only_db=len(only_db),
                       raid_only_db=len(raid), hi_only_db=len(hi_new), nosrc=nosrc, nosrc_hi=len(nosrc_hi), where=where_c, pvp=len(pvp),
                       rep_no=len(rep_no), harvest=len(mine), dropped=len(dropped), phase_out=len(phase_out)))
    if args.lua_out:
        write_lua(cls, token, db, usable, args)


SOURCE_ORDER = ("reputation", "vendor", "quest", "crafted", "drop", "world", "pvp")


def sources(db, item):
    """db.json's sources in Prepped's shape (the header's), most useful first, each once."""
    out = []
    for s in item.get("sources") or []:
        if len(s) != 1:
            fail("item %d: a source of %d kinds: %s" % (item["id"], len(s), s))
        kind, v = next(iter(s.items()))
        zone = db.zones.get(v.get("zoneId"))
        if kind == "drop":
            other = v.get("otherName")
            if other == "World Drop":
                rec = {"type": "world"}
            else:
                name = db.npcs.get(v.get("npcId")) or (other if other != "Trash" else None)
                rec = {"type": "drop", "id": v.get("npcId"), "name": name, "zone": zone, "difficulty": v.get("difficulty")}
                if v.get("difficulty") == 2:
                    rec["instance"] = "raid"
        elif kind == "soldBy":
            rec = {"type": "vendor", "id": v["npcId"], "name": v["npcName"], "zone": zone, "faction": FACTION_SIDE.get(v.get("faction"))}
        elif kind == "quest":
            rec = {"type": "quest", "id": v["id"], "name": v["name"], "zone": zone, "faction": FACTION_SIDE.get(v.get("faction"))}
        elif kind == "crafted":
            if v["profession"] not in PROFESSIONS:
                fail("item %d: no name for db.json's profession %d" % (item["id"], v["profession"]))
            rec = {"type": "crafted", "name": PROFESSIONS[v["profession"]], "spell": v["spellId"]}
        elif kind == "rep":
            # db.json counts standings from 1 (Hated), the client from 0.
            rec = {"type": "reputation", "repFaction": v["repFactionId"], "standing": v["repLevel"] - 1,
                   "faction": FACTION_SIDE.get(v.get("factionId"))}
        elif kind == "pvp":
            if item.get("bindType") == 2:
                # A world drop named like rank gear ("Champion's Wall Shield"), unless db.json also says where it drops.
                if len(item["sources"]) > 1:
                    continue
                rec = {"type": "world"}
            else:
                rec = {"type": "pvp"}
        else:
            fail("item %d: unknown source kind in db.json: %s" % (item["id"], kind))
        rec = {k: x for k, x in rec.items() if x is not None}
        rec["origin"] = "wowsims"
        if rec not in out:
            out.append(rec)
    # An enchanter's trash drop says less than a named one: named drops first within their kind.
    return sorted(out, key=lambda r: (SOURCE_ORDER.index(r["type"]), "name" not in r))


def pvp_side(item):
    """The side of the item's PvP source, or None (none given, or both)."""
    sides = {FACTION_SIDE.get(s["pvp"].get("faction")) for s in item.get("sources") or [] if "pvp" in s}
    return sides.pop() if len(sides) == 1 else None


def set_side(db, item):
    """The one side every sided PvP piece of the item's set has: Premier Chain Headguard (272491) is the only piece of
    its set db.json gives no faction."""
    if not item.get("setId"):
        return None
    sides = {pvp_side(i) for i in db.by_id.values() if i.get("setId") == item["setId"]} - {None}
    return sides.pop() if len(sides) == 1 else None


def side(db, item, srcs):
    """The only side that can get the item, or None."""
    own = FACTION_SIDE.get(item.get("factionRestriction"))
    if own:
        return own
    if any(r["type"] == "pvp" for r in srcs):
        # db.json gives the Premier line its side: half those names carry no rank, and two capes the other side's.
        given = pvp_side(item)
        if given:
            return given
        for name, ranks in RANK_SIDE:
            if ranks.search(item["name"]):
                return name
        return set_side(db, item)
    return None


def lua_table(rec, lib):
    return "{ " + ", ".join("%s = %s" % (k, lua_value(v, lib)) for k, v in rec.items()) + " }"


def item_line(db, item):
    """The item as one line of Lua: build_raid_loot.py's record without its raid fields, and the header's extras."""
    lib = db.lib
    rec = lib.record(item, "-", []).replace(' raid = "-",', "").replace(", sources = {  }", "")
    # The class files hold only what the class can equip: record()'s client class and class list say nothing more here.
    rec = re.sub(r" classID = \d+, subclassID = \d+,", "", rec)
    rec = re.sub(r" classes = \{[^}]*\},", "", rec)
    srcs = sources(db, item)
    extra = []
    if item.get("bindType"):
        extra.append("bind = %d" % item["bindType"])
    extra.append("phase = %d" % item["phase"])
    if item.get("setId"):
        extra.append("set = %d" % item["setId"])
    s = side(db, item, srcs)
    if s:
        extra.append('side = "%s"' % s)
    if srcs and all(r["type"] == "pvp" for r in srcs):
        extra.append("pvp = true")
    extra.append("sources = { " + ", ".join(lua_table(r, lib) for r in srcs) + " }" if srcs else "sources = {}")
    return rec[:-3] + ", " + ", ".join(extra) + " },"


def lua_value(v, lib):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return lib.num(v)
    return lib.lua_str(str(v))


def write_lua(cls, token, db, usable, args):
    lines = ["-- GENERATED by tools/build_items.py --lua-out from %s (scratch, not addon data): %s's db.json items"
             % (os.path.basename(args.report), cls),
             "-- in Prepped's item shape, every item the class can equip with req <= %d and phase <= %d." % (LEVEL, args.phase),
             "PreppedDbItems = {"]
    n, later = 0, []
    for iid in sorted(usable):
        item = db.by_id[iid]
        if (item.get("phase") or 1) > args.phase:
            later.append(iid)
            continue
        lines.append(item_line(db, item))
        n += 1
    lines.append("}")
    # The class's items db.json puts in a later phase: why an item is missing from the pool above.
    lines.append("PreppedDbLeftOut = {")
    lines.extend("  [%d] = %s," % (i, db.lib.lua_str("phase %d" % db.by_id[i]["phase"])) for i in later)
    lines.append("}")
    path = os.path.join(args.lua_out, cls + ".lua")
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("\n(wrote %s: %d items)" % (path, n))


# --write ---------------------------------------------------------------------------------------------------------------
TOC = """## Interface: 16001
## Title: Prepped Data - %s
## Notes: Prepped's %s items, from wowsims/forever's item database. Loaded when Prepped needs it; leave it enabled.
## Author: Justin Dielmann
## Version: %s
## LoadOnDemand: 1

Data.lua
Weights.lua
"""


def pool(db, token):
    """The class's items (the header's rule): a list, by ID."""
    cls_id = {v: k for k, v in db.lib.CLASSES.items()}[token]
    out = []
    for iid in sorted(db.by_id):
        item = db.by_id[iid]
        k = db.usable(item, token, cls_id)
        if not k or (item.get("reqLvl") or 0) > LEVEL or not 1 <= item["phase"] <= PHASE:
            continue
        if db.ilvl(item) >= POOL_FLOOR or k[0] in ANY_LEVEL_SLOTS:
            out.append(item)
    return out


# wowsims ItemType and EnchantType -> the slot key Prepped's enchant rows use (vendor/SimGear/Enchants.lua's SLOTS).
ENCHANT_SLOT = {(2, 0): "neck", (4, 0): "back", (5, 0): "chest", (6, 0): "wrist", (7, 0): "hands", (10, 0): "feet",
                (13, 0): "weapon", (13, 1): "twohand", (13, 2): "shield", (13, 5): "offhand"}


# db.json's phase 2 enchants Prepped lists all the same, by effect ID: its own lists decide on them (data/Nexus.lua's filter,
# data/Excluded.lua), and what you wear is read by them. The phase 2 ones not named here are Season of Discovery's.
LATER_ENCHANTS = {
    910, 2621, 2622,  # Cloak - Stealth, Subtlety, Dodge
    2443,  # Weapon - Winter's Might
    2564, 2613, 2614, 2615, 2616, 2617,  # Gloves - Superior Agility, Threat, Shadow, Frost, Fire, Healing Power
    7655, 7656,  # Bracer - Spell Power, Agility
    7940, 7941, 7942, 7943,  # Weapon - Grand Crusader, Arcanist, Sorcerer, Inquisitor
}


def enchant_rows(raw, lib):
    """Prepped's enchant rows: the Enchanting recipes among db.json's enchants (armor kits, scopes and the arcanums have
    their own data files), but for db.json's phase 2 ones that LATER_ENCHANTS doesn't name."""
    rows = []
    for e in raw:
        if e.get("itemId") or not re.match(r"Enchant (2H )?[\w-]+ - ", e["name"]) or \
                ((e.get("phase") or 1) > PHASE and e["effectId"] not in LATER_ENCHANTS):
            continue
        slot = ENCHANT_SLOT.get((e["type"], e.get("enchantType", 0)))
        if slot == "weapon" and e["name"].startswith("Enchant 2H "):
            slot = "twohand"  # Grand Inquisitor, which db.json has as any weapon's
        if not slot:
            fail("enchant %d %s: no slot for type %s, %s" % (e["effectId"], e["name"], e["type"], e.get("enchantType")))
        # The item stat mapping, on the enchant's flat stats: it reads an item's scaling options.
        flat = {str(i): v for i, v in enumerate(e["unitStats"].get("stats") or []) if v}
        st = lib.stats({"scalingOptions": {"0": {"stats": flat}}, "pseudoStats": e["unitStats"].get("pseudoStats")}, None)
        if flat.get("10"):
            st["NaturePower"] = flat["10"]  # no item weight reads it: Enchants.forSlot lists it as a school enchant
        row = ["spell = %d" % (e.get("applySpellIds") or [e["spellId"]])[0], "enchant = %d" % e["effectId"],
               "name = " + lib.lua_str(e["name"]), 'slot = "%s"' % slot]
        if st:
            row.append("stats = { " + ", ".join("%s = %s" % (k, lib.num(st[k])) for k in sorted(st)) + " }")
        if e.get("weaponDamage"):
            row.append("damage = " + lib.num(e["weaponDamage"]))
        if e.get("procKind"):
            row.append("proc = true")
        if e.get("recipeItemIds"):
            row.append("formula = { item = %d }" % e["recipeItemIds"][0])
        rows.append((slot, e["effectId"], "\t{ " + ", ".join(row) + " },"))
    gone = LATER_ENCHANTS - {r[1] for r in rows}
    if gone:
        fail("db.json has no enchants %s: check LATER_ENCHANTS" % sorted(gone))
    order = list(dict.fromkeys(ENCHANT_SLOT.values()))
    return [r[2] for r in sorted(rows, key=lambda r: (order.index(r[0]), r[1]))]


def current(path, row):
    """The repo's generated file as it is now: (its upstream tag, how many rows match row)."""
    try:
        with open(os.path.join(REPO, path), encoding="utf-8") as f:
            text = f.read()
    except OSError as e:
        fail("can't compare with the current %s: %s (--allow-count skips this)" % (path, e))
    tag = re.search(r'upstream = "(v[\d.]+)"', text)
    return tag.group(1) if tag else "?", len(re.findall(row, text, re.M))


def check_count(what, now, tag, path, row):
    """Refuses a file whose rows moved too far from the one it replaces: a tag that lost items must not pass unnoticed."""
    was_tag, was = current(path, row)
    for bad, text in ((now < was * (1 - DROP), "%d%% fewer" % round(DROP * 100)), (now > was * (1 + GROW), "%d%% more" % round(GROW * 100))):
        if bad:
            fail("%s at %s, %d in the files it replaces: more than %s (they are from %s). Look at what upstream changed (--report), "
                 "then pass --allow-count: not writing" % (what % now, tag, was, text, was_tag))
    return was_tag, was


def write_all(db, raw, tag, root, allow_count=False):
    """Everything is built before anything is written, so a db.json that fails a check changes no file."""
    files, counts, before = {}, [], None
    for cls in CLASSES:
        items = pool(db, cls.upper())
        if len(items) < MIN_ITEMS:
            fail("%s has %d items in db.json, want %d or more: not writing" % (cls, len(items), MIN_ITEMS))
        d = "PreppedData_%s" % cls
        was = ""
        if not allow_count:
            before, n = check_count(cls + " has %d items", len(items), tag, d + "/Data.lua", r"^  \[\d+\] = \{ name = ")
            was = " (was %d)" % n if n != len(items) else ""
        files["%s/%s.toc" % (d, d)] = TOC % (cls, cls, tag)
        files[d + "/Data.lua"] = "\n".join([
            "-- GENERATED by tools/build_items.py from wowsims/forever %s's assets/database/db.json. Do not edit; regenerate." % tag,
            "-- %s's level-60 items: what each field is, and which items are in, is in the tool's header." % cls,
            "PreppedItemData = PreppedItemData or {}",
            "PreppedItemData.%s = PreppedItemData.%s or {}" % (cls.upper(), cls.upper()),
            'PreppedItemData.%s.upstream = "%s"' % (cls.upper(), tag),
            "PreppedItemData.%s.items = { items = {" % cls.upper()] + [item_line(db, i) for i in items] + ["} }", ""])
        counts.append("%s %d%s" % (cls, len(items), was))
    rows = enchant_rows(raw["enchants"], db.lib)
    if len(rows) < 150:
        fail("%d enchant rows from db.json, want 150 or more: not writing" % len(rows))
    if not allow_count:
        check_count("db.json gives %d enchant recipes", len(rows), tag, "Prepped/data/EnchantData.lua", r"^\t\{ spell = ")
    files["Prepped/data/EnchantData.lua"] = "\n".join([
        "-- GENERATED by tools/build_items.py from wowsims/forever %s's assets/database/db.json. Do not edit; regenerate." % tag,
        "-- The Enchanting recipes: spell (the enchant spell), enchant (SpellItemEnchantment, the number in an item link), slot",
        "-- (vendor/SimGear/Enchants.lua's row keys), stats (Prepped's stat names), damage (weapon damage per hit), proc (its",
        "-- effect is a proc: valued by sims, not stats), formula (the item that teaches it).",
        "local _, ns = ...",
        'ns.EnchantData = { upstream = "%s", rows = {' % tag] + rows + ["} }", ""])
    for path, text in files.items():
        full = os.path.join(root, path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, "w", encoding="utf-8") as f:
            f.write(text)
    print("wrote PreppedData_<Class> from db.json %s%s: %s" % (tag, " (was %s)" % before if before else "", ", ".join(counts)))
    print("wrote Prepped/data/EnchantData.lua: %d recipes" % len(rows))


def make_db(items, raw):
    db = Db(items, raid_loot_lib(), class_equip())
    db.zones = {z["id"]: z["name"] for z in raw.get("zones", [])}
    db.npcs = {n["id"]: n["name"].strip() for n in raw.get("npcs", [])}
    return db


def main():
    ap = argparse.ArgumentParser(usage=__doc__)
    mode = ap.add_mutually_exclusive_group(required=True)
    mode.add_argument("--report", metavar="DB_JSON")
    mode.add_argument("--write", metavar="DB_JSON")
    ap.add_argument("--tag")
    ap.add_argument("--out", default=REPO)
    ap.add_argument("--allow-count", action="store_true")
    ap.add_argument("--leftover")
    ap.add_argument("--first-seen")
    ap.add_argument("--class", dest="cls", choices=CLASSES)
    ap.add_argument("--phase", type=int, default=1)
    ap.add_argument("--lua-out")
    args = ap.parse_args()
    if args.write:
        if not re.fullmatch(r"v\d+\.\d+\.\d+", args.tag or ""):
            fail("--write needs --tag, the wowsims/forever tag db.json is from (v1.0.111), got %s" % args.tag)
        items = load_json(args.write, "db.json", "items")
        load_json(args.write, "db.json", "enchants")
        with open(args.write, encoding="utf-8") as f:
            raw = json.load(f)
        write_all(make_db(items, raw), raw, args.tag, args.out, args.allow_count)
        return
    if args.lua_out:
        out = os.path.realpath(args.lua_out)
        if out == REPO or out.startswith(REPO + os.sep):
            fail("--lua-out must be outside the repo (this tool writes no addon data): " + out)
        if not os.path.isdir(out):
            fail("--lua-out dir not found: " + out)
    print("# wowsims/forever item coverage against PreppedBackup (Phase 0, #271)\n")
    print("Inputs:\n")
    items = load_json(args.report, "db.json", "items")
    with open(args.report, encoding="utf-8") as f:
        raw = json.load(f)
    leftover = {i["id"] for i in load_json(args.leftover, "leftover_db.json", "items")} if args.leftover else set()
    # item_first_seen.json lists enchants too ({effect, spell}): only the rows with an item id count.
    first_seen = {i["id"] for i in load_json(args.first_seen, "item_first_seen.json") if "id" in i} if args.first_seen else set()
    forever = load_forever_items()
    db = make_db(items, raw)
    db.raid_loot = load_raid_loot()
    totals = []
    for cls in [args.cls] if args.cls else CLASSES:
        report_class(cls, db, args, leftover, first_seen, forever, totals)
    print("\n## Summary\n")
    print(table([[t["cls"], t["bk"], "%d (%s)" % (t["both"], pct(t["both"], t["bk"])), t["only_bk"],
                  ", ".join("%s %d" % kv for kv in sorted(t["where"].items())) or "-", "%d (%d raid loot)" % (t["only_db"], t["raid_only_db"]), t["hi_only_db"],
                  t["phase_out"], t["nosrc"], t["nosrc_hi"], t["pvp"], t["rep_no"], "%d/%d" % (t["dropped"], t["harvest"])]
                 for t in totals],
                ["class", "backup", "in db.json", "only backup", "where they went", "only db", "only db, not raid loot, rare+ req>=55",
                 "db phase 2 left out", "both, no db source", "of those rare/epic", "pvpRank items",
                 "reps with no db rep", "harvest dropped"]))


if __name__ == "__main__":
    main()
