local T = dofile("test/lib.lua")
local A = dofile("tools/audit_lib.lua")

local function has(list, pat)
  for _, f in ipairs(list) do if f:find(pat, 1, true) then return true end end
  return false
end

-- A dungeon boss drop at a normal rate: nothing to look at.
local f = A.flags({ sources = { { type = "boss", origin = "cmangos", name = "Baron Rivendare", zone = "Stratholme", instance = "dungeon", chance = 0.11 } } })
T.eq("ordinary boss drop", #f, 0)

-- Rare: every source with a known chance is under 2%.
f = A.flags({ sources = { { type = "chest", origin = "cmangos", name = "Secret Safe", zone = "Blackrock Depths", chance = 0.002 },
  { type = "drop", origin = "cmangos", name = "Warbringer Construct", chance = 0.0002 } } })
T.eq("rare drop flagged", has(f, "rare: best chance 0.2%"), true)
-- One good source is enough.
f = A.flags({ sources = { { type = "drop", chance = 0.001 }, { type = "quest", origin = "client", name = "In Dreams" } } })
T.eq("a quest as well: not rare", has(f, "rare"), false)

-- Kinds that deserve a look when they're the only way to get it.
T.eq("world drop only", has(A.flags({ sources = { { type = "world", origin = "cmangos" } } }), "world drop only"), true)
T.eq("open-world mob only", has(A.flags({ sources = { { type = "drop", origin = "cmangos", name = "Emeriss", chance = 0.1 } } }), "open-world mob only"), true)
T.eq("a wowsims drop may be in a dungeon", has(A.flags({ sources = { { type = "drop", origin = "wowsims", name = "King Gordok", zone = "Dire Maul" } } }), "open-world"), false)
T.eq("dungeon mob is not open-world", has(A.flags({ sources = { { type = "drop", instance = "dungeon", chance = 0.1 } } }), "open-world"), false)
T.eq("quest only in cMaNGOS", has(A.flags({ sources = { { type = "quest", origin = "cmangos", name = "Cenarion Battlegear" } } }), "quest only in cMaNGOS"), true)
T.eq("community reports only", has(A.flags({ sources = { { type = "boss", origin = "seen" }, { type = "drop", origin = "lead" } } }), "community reports only"), true)
T.eq("Prepped's own sources were found in game: not flagged", #A.flags({ sources = { { kind = "vendor", text = "Pix Xizzix" } } }), 0)
T.eq("no source", has(A.flags({ sources = {} }), "no source"), true)

-- A source in a line: kind, name, where, chance.
T.eq("source text", A.sourceText({ type = "boss", origin = "cmangos", name = "Baron Rivendare", zone = "Stratholme", chance = 0.1105 }),
  "boss Baron Rivendare (Stratholme) 11.1% [cmangos]")
T.eq("Prepped source text", A.sourceText({ kind = "reputation", text = "Timbermaw Hold, Exalted" }), "reputation: Timbermaw Hold, Exalted")

-- The runs (#100): every class on both sides, knowing Dual Wield where the class trains it; Enhancement once more with it.
local seen = {}
for _, p in ipairs(A.passes()) do seen[p.class .. " " .. p.faction .. (p.only and (" " .. p.only .. " " .. p.label) or "")] = p.known end
for _, side in ipairs({ "Alliance", "Horde" }) do
  for _, class in ipairs({ "Hunter", "Rogue", "Warrior" }) do
    T.eq(class .. ", " .. side .. ": knows Dual Wield", (seen[class .. " " .. side] or ""):match("^674") ~= nil, true)
  end
  T.eq("Shaman, " .. side .. ": two-handed", seen["Shaman " .. side], "")
  T.eq("Enhancement, " .. side .. ": dual wield too", seen["Shaman " .. side .. " ENHANCEMENT ENHANCEMENT dual wield"], "674")
  T.eq("Druid, " .. side, seen["Druid " .. side], "")
end
local horde = A.passes("Horde")
T.eq("one side only", #horde > 0 and #horde * 2 == #A.passes(), true)
for _, p in ipairs(horde) do T.eq("one side only: " .. p.class, p.faction, "Horde") end

-- Who picks an item: class and spec, so same-named specs stay apart; the side only when it's one of the two run.
local who = {}
A.addPick(who, "WARRIOR", "PROTECTION", "Alliance")
A.addPick(who, "WARRIOR", "PROTECTION", "Horde")
A.addPick(who, "PALADIN", "PROTECTION", "Horde")
T.eq("specs by class", A.pickText(who, 2), "PALADIN PROTECTION (Horde), WARRIOR PROTECTION")
T.eq("one side run: not named", A.pickText({ ["PALADIN PROTECTION"] = { Horde = true } }, 1), "PALADIN PROTECTION")

-- The tool itself, on one side: each spec's hands as the game gives them.
local function audit(args)
  local p = assert(io.popen("luajit tools/bis_audit.lua " .. args .. " 2>&1; echo exit $?"))
  local out = p:read("*a")
  p:close()
  return out
end
local function hands(class, known)
  local out = {}
  local p = assert(io.popen("PREPPED_KNOWN=" .. known .. " luajit tools/bis_audit.lua --class " .. class .. " 2>/dev/null"))
  for line in p:lines() do
    local spec, slot, loc = line:match("^%d+\t[^\t]*\t([^\t]*)\t([^\t]*)\t([^\t]*)")
    if spec then out[spec .. " " .. slot] = loc end
  end
  p:close()
  return out
end
local function weapon(loc) return loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONOFFHAND" end
T.eq("Fury: a weapon in the off hand", weapon(hands("Warrior", "674")["FURY Off hand"]), true)
local rogue = hands("Rogue", "674,1329")
for _, spec in ipairs({ "ASSASSINATION", "COMBAT", "SUBTLETY" }) do
  T.eq(spec .. ": a weapon in the off hand", weapon(rogue[spec .. " Off hand"]), true)
end
local all = audit("--all --faction Horde")
T.eq("the audit runs", all:find("exit 0%s*$") ~= nil, true)
T.eq("Protection named by class", all:find("WARRIOR PROTECTION", 1, true) ~= nil and all:find("PALADIN PROTECTION", 1, true) ~= nil, true)
T.eq("Enhancement dual wield audited", all:find("SHAMAN ENHANCEMENT dual wield", 1, true) ~= nil, true)
T.eq("an unknown side fails", audit("--faction Hrode"):find("exit 0%s*$"), nil)
T.eq("an unknown option fails", audit("--al"):find("exit 0%s*$"), nil)
local broken = io.popen("PREPPED_DATA=none luajit tools/bis_audit.lua 2>&1; echo exit $?")
T.eq("a class that doesn't load fails the audit", broken:read("*a"):find("exit 0%s*$"), nil)
broken:close()

T.done()
