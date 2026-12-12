"""Builds Prepped/data/TradeIns.lua: what each class hands in for its tier 0.5 pieces.

Forever's tier 0.5 pieces (Deliana in Ironforge, Mokvar in Orgrimmar) are new item IDs, given by Forever's
own quests (REISSUED below, 841xx) with classic's names and hand-ins (checked against Wowhead's Forever
quest tooltips, 2026-11-25). So the hand-ins come from cMaNGOS classic-db (GPL), the same pinned dump
build_lists.py reads: for the four upgrade quests, each class's and side's quest ID, who it is turned in to, the
items and gold it takes, and the equip slots of what it gives. Prepped matches a Forever piece to its
quest by class and slot, since every variant of a slot comes from the same quest.

cMaNGOS has paladins on the Alliance only and shamans on the Horde only; Forever has both on both
sides, with their own quest IDs (FOREVER below). Those are built from the class's quests on the
other side and the other classes' quests on this side: same title, slots and set pieces, this
side's samples, turn-in NPC and prerequisite (the prerequisites are side-wide in cMaNGOS, class 0).
Each is checked against what Wowhead's Forever quest tooltip lists (2026-12-09).

The rest are Forever's reissues of the cMaNGOS quests: same class, side, title and hand-ins, new IDs. Each is
written as Forever's ID, with the cMaNGOS one as `classic` (Prepped counts either as done, and leaves out the
classic quests' own rewards, 21994-22113, which Forever doesn't give).

Usage (repo root): python3 -I tools/build_tradeins.py <ClassicDB .sql.gz>
"""
import gzip, importlib.util, os, sys

spec = importlib.util.spec_from_file_location("build_lists", os.path.join(os.path.dirname(os.path.abspath(__file__)), "build_lists.py"))
bl = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bl)

QUESTS = ["An Earnest Proposition", "Just Compensation", "Anthion's Parting Words", "Saving the Best for Last"]
CLASSES = {1: "WARRIOR", 2: "PALADIN", 4: "HUNTER", 8: "ROGUE", 16: "PRIEST", 64: "SHAMAN", 128: "MAGE", 256: "WARLOCK", 1024: "DRUID"}
SIDES = {77: "Alliance", 178: "Horde"}
SLOTS = {1: "INVTYPE_HEAD", 3: "INVTYPE_SHOULDER", 5: "INVTYPE_CHEST", 6: "INVTYPE_WAIST", 7: "INVTYPE_LEGS",
         8: "INVTYPE_FEET", 9: "INVTYPE_WRIST", 10: "INVTYPE_HAND", 20: "INVTYPE_CHEST"}
OUT = "Prepped/data/TradeIns.lua"

# Forever-only class/side pairs: quest IDs in QUESTS order, and each quest's requirements as
# nether.wowhead.com/forever/tooltip/quest/<id> lists them (item names, gold), read 2026-12-09.
FOREVER = {
    ("PALADIN", "Horde"): [
        (97411, ["Silithus Venom Sample x 15", "Lightforge Bracers"], 20),
        (97412, ["Lightforge Belt", "Lightforge Gauntlets"], 0),
        (97413, ["Lightforge Boots", "Lightforge Legplates", "Lightforge Spaulders"], 0),
        (97414, ["Lightforge Helm", "Lightforge Breastplate"], 0),
    ],
    ("SHAMAN", "Alliance"): [
        (97447, ["Winterspring Blood Sample x 15", "Bindings of Elements"], 20),
        (97448, ["Cord of Elements", "Gauntlets of Elements"], 0),
        (97449, ["Boots of Elements", "Kilt of Elements", "Pauldrons of Elements"], 0),
        (97450, ["Coif of Elements", "Vest of Elements"], 0),
    ],
}

# Forever's reissued quests, in QUESTS order, from SimGear's quest sources on the Forever pieces (origin "client",
# SimGear 0.19.3, 2026-12-11): 84147 + 8 per side + 16 per quest, the classes in token order. The owner's Alliance
# druid did 84147, 84163, 84179 and 84195 at Forever's Deliana (NPC 230319); Wowhead Forever has 84170 and 84192.
REISSUED = {
    ("DRUID", "Alliance"): [84147, 84163, 84179, 84195], ("DRUID", "Horde"): [84155, 84171, 84187, 84203],
    ("HUNTER", "Alliance"): [84148, 84164, 84180, 84196], ("HUNTER", "Horde"): [84156, 84172, 84188, 84204],
    ("MAGE", "Alliance"): [84149, 84165, 84181, 84197], ("MAGE", "Horde"): [84157, 84173, 84189, 84205],
    ("PALADIN", "Alliance"): [84150, 84166, 84182, 84198],
    ("PRIEST", "Alliance"): [84151, 84167, 84183, 84199], ("PRIEST", "Horde"): [84158, 84174, 84190, 84206],
    ("ROGUE", "Alliance"): [84152, 84168, 84184, 84200], ("ROGUE", "Horde"): [84159, 84175, 84191, 84207],
    ("SHAMAN", "Horde"): [84160, 84176, 84192, 84208],
    ("WARLOCK", "Alliance"): [84153, 84169, 84185, 84201], ("WARLOCK", "Horde"): [84161, 84177, 84193, 84209],
    ("WARRIOR", "Alliance"): [84154, 84170, 84186, 84202], ("WARRIOR", "Horde"): [84162, 84178, 84194, 84210],
}

def forever_quests(out, names, token, side, quests):
    """The Forever-only quests for token on side, from the class's other side and this side's others."""
    other = "Horde" if side == "Alliance" else "Alliance"
    made = []
    for k, (qid, wants, gold) in enumerate(quests):
        mine = [q for q in out[token] if q[0] == k and q[1] == other]
        peers = [q for t, qs in out.items() if t != token for q in qs if q[0] == k and q[1] == side]
        assert len(mine) == 1 and peers, (token, side, k)
        _, _, _, title, _, slots, money, needs, _, _ = mine[0]
        peer = peers[0]  # this side's turn-in NPC, sample and prerequisite (the same for every class)
        assert all(p[4] == peer[4] and p[8] == peer[8] for p in peers), (side, k)
        sample = [n for n in peer[7] if n[1] > 1]
        needs = sample + [n for n in needs if n[1] == 1]
        made.append((k, side, qid, title, peer[4], slots, money, needs, peer[8], None))
        # What Wowhead lists for the Forever quest (Mokvar in Orgrimmar, Deliana in Ironforge).
        assert peer[4] == {"Horde": "Mokvar", "Alliance": "Deliana"}[side], (qid, peer[4])
        assert gold * 10000 == money, (qid, money)
        assert sorted(wants) == sorted(names[i] + (" x %d" % n if n > 1 else "") for i, n in needs), (qid, wants, needs)
    return made

def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

def main(dump):
    with gzip.open(dump, "rt", encoding="utf-8", errors="replace") as f:
        lines = f.read().split("\n")
    ic, items = bl.rows(lines, "item_template")
    names = {int(r[ic["entry"]]): r[ic["name"]] for r in items}
    slot = {int(r[ic["entry"]]): int(r[ic["InventoryType"]]) for r in items}
    cc, creatures = bl.rows(lines, "creature_template")
    npc = {int(r[cc["Entry"]]): r[cc["Name"]] for r in creatures}
    rc, rels = bl.rows(lines, "creature_involvedrelation")
    turn_in = {}
    for r in rels: turn_in.setdefault(int(r[rc["quest"]]), npc.get(int(r[rc["id"]])))
    qc, quests = bl.rows(lines, "quest_template")
    titles = {int(r[qc["entry"]]): r[qc["Title"]] for r in quests}
    out = {}
    for r in quests:
        title = r[qc["Title"]]
        token, side = CLASSES.get(int(r[qc["RequiredClasses"]])), SIDES.get(int(r[qc["RequiredRaces"]]))
        if title not in QUESTS or not token or not side: continue
        qid = int(r[qc["entry"]])
        needs = [(int(r[qc["ReqItemId%d" % k]]), int(r[qc["ReqItemCount%d" % k]])) for k in range(1, 5)]
        needs = [(i, n) for i, n in needs if i > 0]
        gives = [int(r[qc[c]]) for c in ["RewChoiceItemId%d" % k for k in range(1, 7)] + ["RewItemId%d" % k for k in range(1, 5)]]
        slots = sorted({SLOTS[slot[i]] for i in gives if i > 0 and slot.get(i) in SLOTS})
        assert needs and slots, (qid, title)
        money = max(0, -int(r[qc["RewOrReqMoney"]]))
        prev = abs(int(r[qc["PrevQuestId"]]))  # negative: must be in the log, positive: done; either way it comes first
        k = QUESTS.index(title)
        out.setdefault(token, []).append((k, side, REISSUED[(token, side)][k], title, turn_in.get(qid) or "?", slots, money, needs, prev, qid))
    assert len(REISSUED) + len(FOREVER) == 2 * len(CLASSES), "REISSUED and FOREVER cover every class and side"
    for (token, side), ids in REISSUED.items():  # the pattern SimGear's IDs follow; a typo breaks it
        base = {"Alliance": 84147, "Horde": 84155}[side] + sorted(t for t, s in REISSUED if s == side).index(token)
        assert ids == [base + 16 * k for k in range(4)], (token, side, ids)
    for (token, side), quests in FOREVER.items():
        assert not any(q[1] == side for q in out[token]), (token, side)  # cMaNGOS has them after all
        out[token] += forever_quests(out, names, token, side, quests)
    # Every class has all four on both sides: a missing one means the dump or the titles changed.
    for token in CLASSES.values():
        got = {(q[0], q[1]) for q in out.get(token, [])}
        assert all((k, s) in got for k in range(4) for s in SIDES.values()), (token, sorted(got))
    w = ["-- GENERATED by tools/build_tradeins.py from cMaNGOS classic-db %s. Do not edit; regenerate." % bl.COMMIT,
         "-- Tier 0.5 hand-ins: per class, each upgrade quest on each side, who takes it in, the gold and items it",
         "-- takes, the equip slots of the pieces it gives and the quest it follows (after). id is Forever's quest",
         "-- (841xx, REISSUED in the generator), classic the cMaNGOS quest it reissues. Horde paladins and Alliance",
         "-- shamans have only Forever's own quests (974xx), which cMaNGOS lacks: see FOREVER in the generator.",
         "local _, ns = ...", "ns.TradeInData = {"]
    for token in sorted(out):
        w.append("  %s = {" % token)
        for _, side, qid, title, who, slots, money, needs, prev, classic in sorted(out[token]):
            n = ", ".join("{ id = %d, n = %d, name = %s }" % (i, c, lua_str(names.get(i, "item %d" % i))) for i, c in needs)
            after = (", after = { id = %d, quest = %s }" % (prev, lua_str(titles[prev]))) if prev else ""
            old = (", classic = %d" % classic) if classic else ""
            w.append("    { quest = %s, id = %d%s, faction = %s, turnIn = %s, money = %d, slots = { %s }, needs = { %s }%s }," % (
                lua_str(title), qid, old, lua_str(side), lua_str(who), money, ", ".join(lua_str(s) for s in slots), n, after))
        w.append("  },")
    w.append("}")
    with open(OUT, "w") as f: f.write("\n".join(w) + "\n")
    print("%s: %d classes, %d quests" % (OUT, len(out), sum(len(v) for v in out.values())))

if __name__ == "__main__":
    main(sys.argv[1])
