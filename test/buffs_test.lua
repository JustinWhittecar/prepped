local T = dofile("test/lib.lua")
local ns = T.load({}, "Buffs.lua")
local B = ns.Buffs

local FLASK = { id = 13510, name = "Flask of the Titans" }
local MONGOOSE = { id = 13452, name = "Elixir of the Mongoose" }
-- Slots as Consumables.plan gives them in raid mode: have 1 = buff up, 0 = missing.
local function slots()
  return {
    { slot = "flask", item = FLASK, have = 1, need = 1 },
    { slot = "agility", item = MONGOOSE, have = 0, need = 1 },
  }
end
local function names(list) local o = {} for i, r in ipairs(list) do o[i] = r.item.name end return table.concat(o, ", ") end

-- In a raid: the missing buff is reminded, the active one isn't.
T.eq("raid: missing only", names(B.missing({ instance = "raid", slots = slots(), stock = {} })), "Elixir of the Mongoose")

-- Not in an instance, or in combat: nothing (buffs are checked out of combat).
T.eq("open world: none", #B.missing({ instance = "none", slots = slots(), stock = {} }), 0)
T.eq("in combat: none", #B.missing({ instance = "raid", inCombat = true, slots = slots(), stock = {} }), 0)

-- 5-player dungeons count as instances, but a flask is for raids: never asked for in one.
local noFlask = { { slot = "flask", item = FLASK, have = 0, need = 1 }, { slot = "agility", item = MONGOOSE, have = 0, need = 1 } }
T.eq("dungeon: no flask", names(B.missing({ instance = "party", slots = noFlask, stock = {} })), "Elixir of the Mongoose")
T.eq("raid asks for the flask", names(B.missing({ instance = "raid", slots = noFlask, stock = {} })), "Flask of the Titans, Elixir of the Mongoose")

-- An unreadable buff is unknown and never nags; potions are stock only, never reminded.
local odd = {
  { slot = "agility", item = MONGOOSE, unknown = true, have = 0, need = 0 },
  { slot = "potion", item = { id = 13446, name = "Major Healing Potion" }, have = 0, need = 1 },
}
T.eq("unknown and potion: none", #B.missing({ instance = "raid", slots = odd, stock = {} }), 0)

-- Each reminder carries the bag count, so the button can say "(none)" instead of doing nothing.
local r = B.missing({ instance = "raid", slots = noFlask, stock = { [13452] = 4 } })
T.eq("flask none in bags", r[1].bags, 0)
T.eq("mongoose in bags", r[2].bags, 4)

-- The bar's setting: never, in instances only (the default), or always (anywhere out of combat).
T.eq("never: none in a raid", #B.missing({ mode = "never", instance = "raid", slots = noFlask, stock = {} }), 0)
T.eq("instances: none outside", #B.missing({ mode = "instances", instance = "none", slots = noFlask, stock = {} }), 0)
T.eq("instances: shown in a raid", #B.missing({ mode = "instances", instance = "raid", slots = noFlask, stock = {} }), 2)
T.eq("instances: shown in a dungeon", #B.missing({ mode = "instances", instance = "party", slots = noFlask, stock = {} }), 1)
T.eq("instances: not in a battleground", #B.missing({ mode = "instances", instance = "pvp", slots = noFlask, stock = {} }), 0)
T.eq("always: shown in the open world", #B.missing({ mode = "always", instance = "none", slots = noFlask, stock = {} }), 2)
T.eq("always: in a dungeon, still no flask", #B.missing({ mode = "always", instance = "party", slots = noFlask, stock = {} }), 1)
T.eq("always: never in combat", #B.missing({ mode = "always", instance = "none", inCombat = true, slots = noFlask, stock = {} }), 0)

-- A button's click (#98): an elixir or food uses the item; a stone, oil or poison runs a macro that uses it on the
-- weapon's hand (16 main, 17 off), so there's no targeting cursor. Nothing to use when none are in the bags.
local STONE = { id = 12404, name = "Dense Sharpening Stone" }
local function show(a)
  local keys, out = {}, {}
  for k in pairs(a) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do out[#out + 1] = k .. "=" .. tostring(a[k]) end
  return table.concat(out, " | ")
end
T.eq("elixir: use the item", show(B.action({ slot = "agility", item = MONGOOSE, bags = 3 })), show({ type = "item", item = "item:13452" }))
T.eq("main hand: macro on 16", show(B.action({ slot = "weapon", item = STONE, bags = 5 })),
  show({ type = "macro", macrotext = "/use item:12404\n/use 16", hint = "Click: apply to your main-hand weapon." }))
T.eq("off hand: macro on 17", show(B.action({ slot = "offweapon", item = STONE, bags = 5 })),
  show({ type = "macro", macrotext = "/use item:12404\n/use 17", hint = "Click: apply to your off-hand weapon." }))
T.eq("poison: same macro", B.action({ slot = "offweapon", item = { id = 8985, name = "Deadly Poison IV" }, bags = 2 }).macrotext,
  "/use item:8985\n/use 17")
T.eq("none in bags: nothing to click", show(B.action({ slot = "weapon", item = STONE, bags = 0 })), show({ type = "item" }))
T.eq("elixir none in bags", show(B.action({ slot = "agility", item = MONGOOSE, bags = 0 })), show({ type = "item" }))

T.done()
