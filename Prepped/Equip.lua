-- Equip best: puts on the best outfit from your bags for the spec Prepped is scoring (Core.bestOwned),
-- one item at a time. Out of combat only; bind-on-equip items are left in the bags.
local _, ns = ...
local Equip = {}
ns.Equip = Equip
local Core = ns.Core

local STEP = 0.3 -- seconds between moves, so each swap lands before the next (a two-hander frees the off hand)
local running

local function names(list) return table.concat(list, ", ") end

-- Retail 12.x clients, Forever's among them, dropped the global EquipItemByName for C_Item's.
local function equipFn() return (C_Item and C_Item.EquipItemByName) or _G.EquipItemByName end

function Equip.best()
  if running then return end
  -- Below 60 (#73): it scores with level-60 weights and could try gear you can't wear yet.
  if Core.level() < ns.Leveling.MAX then Core.print(ns.Leveling.EQUIP_BEST); return end
  if InCombatLockdown() then Core.print("equip best: not in combat"); return end
  local equip = equipFn()
  if not equip then Core.print("equip best: can't equip on this client (no EquipItemByName)"); return end
  local spec = Core.view and Core.view.spec
  local plan = spec and Core.bestOwned(spec)
  if not plan then Core.print("equip best: nothing to score this spec with yet"); return end
  local specName = ns.Spec.NAME[spec] or spec
  local skippedNote = #plan.skipped > 0
    and (" Left in your bags (equipping binds them): " .. names(plan.skipped) .. ".") or ""
  if #plan.moves == 0 then
    Core.print("equip best: you're already wearing your best gear for " .. specName .. "." .. skippedNote)
    return
  end
  running = true
  local done, i = {}, 0
  local function step()
    i = i + 1
    local m = plan.moves[i]
    if not m then
      running = false
      Core.print("equip best (" .. specName .. "): " .. names(done) .. "." .. skippedNote)
      return
    end
    if InCombatLockdown() then
      running = false
      Core.print("equip best: stopped by combat" .. (#done > 0 and (" after " .. names(done)) or "") .. ".")
      return
    end
    -- A move that errors ends the run and says so; left running, every later click would do nothing.
    local ok, err = pcall(equip, m.link, m.inv)
    if not ok then
      running = false
      Core.print("equip best: stopped at " .. (m.name or m.link) .. " (" .. tostring(err) .. ")"
        .. (#done > 0 and (" after " .. names(done)) or "") .. ".")
      return
    end
    done[#done + 1] = m.name or m.link
    C_Timer.After(STEP, step)
  end
  step()
end
