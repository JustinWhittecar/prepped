"""Phase 0 of #271 (wowsims/forever as Prepped's only upstream): measures what Prepped's item pool would gain and lose
if its class data came from wowsims/forever's item database (db.json) in place of SimGear's snapshot
(PreppedBackup_<Class>/Data.lua). Report only: it writes no addon data.

  python3 -I tools/build_items.py --report <db.json> [--leftover <leftover_db.json>] [--first-seen <item_first_seen.json>]
                                  [--class Druid] [--phase 1] [--lua-out <dir outside the repo>]

Run from the repo root (it reads PreppedBackup_<Class>/Data.lua, Prepped/vendor/SimGear/Classes.lua and
Prepped/data/ForeverItems.lua; the backup is read through luajit). Prints markdown to stdout: per class, the level-60
candidates in both, only in the backup and only in db.json (by slot and quality), the sources each side has, the rare
and epic items db.json gives no source, and the harvested Forever items (data/ForeverItems.lua) upstream dropped.

  --leftover, --first-seen  upstream's other two item lists, to say where an item only the backup has went:
                            leftover_db.json (items upstream calls non-simmable) or item_first_seen.json (every ID it
                            has ever seen). Without them those items are counted, not classified.
  --lua-out DIR             also writes DIR/<Class>.lua: the class's db.json items in SimGear's item shape
                            (PreppedDbItems = { [id] = record }), for tools/compare_bis.lua. Refused inside the repo.

The inputs, at the wowsims/forever tag prepped-sim pins (v1.0.111 on 2026-12-21; prepped-sim's UPSTREAM_TAG):
  git -C <wowsims/forever> show v1.0.111:assets/database/db.json > db.json
  git -C <wowsims/forever> show v1.0.111:assets/database/leftover_db.json > leftover_db.json
  git -C <wowsims/forever> show v1.0.111:assets/database/item_first_seen.json > item_first_seen.json
Every input is printed with its row count, and a missing or empty one stops the run (exit 1).

The item shape and stat mapping are tools/build_raid_loot.py's (loaded from beside this file). A db.json candidate is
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


def source_records(db, item, lib, zones, npcs):
    """db.json's sources in SimGear's source shape, so Prepped's SimGear helpers read them (raidOnly: instance "raid";
    otherSide: faction; dropsOnlyFrom: a drop's id)."""
    out = []
    side_all = FACTION_SIDE.get(item.get("factionRestriction"))
    for s in item.get("sources", []):
        kind, v = next(iter(s.items()))
        rec = {"origin": "wowsims"}
        zone = zones.get(v.get("zoneId")) if isinstance(v, dict) else None
        if kind == "drop":
            rec.update(type="drop", id=v.get("npcId", 0), name=npcs.get(v.get("npcId")))
            if v.get("difficulty") == 2:
                rec["instance"] = "raid"
        elif kind == "soldBy":
            rec.update(type="vendor", id=v.get("npcId", 0), name=v.get("npcName"), faction=FACTION_SIDE.get(v.get("faction")))
        elif kind == "quest":
            rec.update(type="quest", id=v.get("id", 0), name=v.get("name"), faction=FACTION_SIDE.get(v.get("faction")))
        elif kind == "crafted":
            rec.update(type="crafted", profession=v.get("profession"), spell=v.get("spellId"))
        elif kind == "rep":
            rec.update(type="reputation", repFaction=v.get("repFactionId"), standing=v.get("repLevel"),
                       faction=FACTION_SIDE.get(v.get("factionId")))
        else:
            rec.update(type=kind)
        if zone:
            rec["zone"] = zone
        if side_all and not rec.get("faction"):
            rec["faction"] = side_all
        out.append(rec)
    return out


def lua_value(v, lib):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return lib.num(v)
    return lib.lua_str(str(v))


def write_lua(cls, token, db, usable, args):
    lib = db.lib
    zones, npcs = db.zones, db.npcs
    lines = ["-- GENERATED by tools/build_items.py --lua-out from %s (scratch, not addon data): %s's db.json items"
             % (os.path.basename(args.report), cls),
             "-- in SimGear's item shape, every item the class can equip with req <= %d and phase <= %d." % (LEVEL, args.phase),
             "PreppedDbItems = {"]
    n, later = 0, []
    for iid in sorted(usable):
        item = db.by_id[iid]
        if (item.get("phase") or 1) > args.phase:
            later.append(iid)
            continue
        rec = lib.record(item, "-", [])
        # record() is raid loot's: drop its raid and empty sources, add phase and the db.json sources.
        rec = rec.replace(' raid = "-",', "").replace(", sources = {  }", "")
        srcs = ", ".join("{ " + ", ".join("%s = %s" % (k, lua_value(v, lib)) for k, v in sorted(r.items()) if v is not None)
                         + " }" for r in source_records(db, item, lib, zones, npcs))
        rec = rec[:-3] + ", phase = %d, sources = { %s } }," % (item.get("phase") or 1, srcs)
        lines.append(rec)
        n += 1
    lines.append("}")
    # The class's items db.json puts in a later phase: why an item is missing from the pool above.
    lines.append("PreppedDbLeftOut = {")
    lines.extend("  [%d] = %s," % (i, lib.lua_str("phase %d" % db.by_id[i]["phase"])) for i in later)
    lines.append("}")
    path = os.path.join(args.lua_out, cls + ".lua")
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("\n(wrote %s: %d items)" % (path, n))


def main():
    ap = argparse.ArgumentParser(usage=__doc__)
    ap.add_argument("--report", required=True, metavar="DB_JSON")
    ap.add_argument("--leftover")
    ap.add_argument("--first-seen")
    ap.add_argument("--class", dest="cls", choices=CLASSES)
    ap.add_argument("--phase", type=int, default=1)
    ap.add_argument("--lua-out")
    args = ap.parse_args()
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
    db = Db(items, raid_loot_lib(), class_equip())
    db.raid_loot = load_raid_loot()
    db.zones = {z["id"]: z["name"] for z in raw.get("zones", [])}
    db.npcs = {n["id"]: n["name"] for n in raw.get("npcs", [])}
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
