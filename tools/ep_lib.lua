-- Shared by tools/ep_report.lua: EP inputs, and one spec's BiS, menus and calibration as the addon has them.
local L = {}
local FIELDS = { "ep", "epStdev", "epGear", "epMetric", "epReference", "epUpstream", "epDrift", "epThreat", "epThreatStdev",
  "epThreatReference" }

-- Every Pre-raid run with EP fields in rankings ({ [key][tier][encounter] = run }): { [key] = { [encounter] = fields } }.
function L.fields(rankings)
  local out = {}
  for key, d in pairs(rankings or {}) do
    for enc, run in pairs(type(d) == "table" and d.preraid or {}) do
      if run.ep then
        out[key] = out[key] or {}
        out[key][enc] = {}
        for _, f in ipairs(FIELDS) do out[key][enc][f] = run[f] end
      end
    end
  end
  return out
end

-- EP from a data/sim-shaped file, by the same shape. An unreadable file or one without EP is an error.
function L.read(path)
  local ns = {}
  assert(loadfile(path), "can't read " .. path)("Prepped", ns)
  local out = L.fields(ns.SimRankings)
  assert(next(out), path .. " has no EP")
  return out
end

-- Puts EP fields on the runs (nil: takes every run's away). Fails for a run the data doesn't have.
function L.apply(rankings, fields)
  for _, d in pairs(rankings) do
    for _, run in pairs(d.preraid or {}) do for _, f in ipairs(FIELDS) do run[f] = nil end end
  end
  for key, encs in pairs(fields or {}) do
    for enc, e in pairs(encs) do
      local run = rankings[key] and rankings[key].preraid and rankings[key].preraid[enc]
      assert(run, "EP for a run Prepped doesn't have: " .. key .. " " .. enc)
      for k, v in pairs(e) do run[k] = v end
    end
  end
end

-- How well a weight set's points agree with the sim's own ranking, over the rows it raced in the armor and jewelry slots:
-- of the pairs of rows in one slot (a tie counts as the best set's figure), the share the points put the same way
-- round. pointsOf(id): weight points; only(id): whether a row counts. Returns the share and the pairs (nil for none).
function L.agree(run, pointsOf, only)
  local right, n = 0, 0
  for inv, list in pairs(run.slots or {}) do
    if inv ~= 13 and inv < 16 then
      local rows = {}
      for _, r in ipairs(list) do
        local p = only(r[1]) and pointsOf(r[1])
        if p then rows[#rows + 1] = { p = p, d = r[3] and 0 or r[2] } end
      end
      for i = 1, #rows do
        for j = i + 1, #rows do
          local x, y = rows[i], rows[j]
          if x.d ~= y.d then
            n = n + 1
            if x.p == y.p then right = right + 0.5 elseif (x.p > y.p) == (x.d > y.d) then right = right + 1 end
          end
        end
      end
    end
  end
  return n > 0 and right / n or nil, n
end

return L
