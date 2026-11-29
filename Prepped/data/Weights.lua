-- Stat weight presets, in attack power units (1 AP = 1), by SimGear's stat names, each named for the
-- sim site it comes from. Chosen per spec in the options window; SimGear's own simmed weights stay
-- the default.
--
-- Converted from each site's "Agility = 1" table: every value over the site's attack power value;
-- per-1% crit and hit are the rating weight times the rating per 1% (14 crit, 10 hit). Expertise
-- and haste have no SimGear stat (expertise reaches the one item with it through data/Overrides.lua).
-- A stat the site leaves out, or measures at zero or below, is left out.
--
-- MythicSim, fetched 27 Nov 2026 (engine a667dce84, 10,000 iterations, one level-63 boss, 2 min):
--   cat  https://mythicsim.com/wow-forever/stat-priority/feral-druid (damage; AP 0.36)
--   bear https://mythicsim.com/wow-forever/stat-priority/feral-bear-druid (threat table; AP 0.70).
--        Threat only: the site measures Stamina, Armor and Defense at zero.
-- Sixtysim (WoWSims Forever), cat fetched 28 Nov 2026 (engine 86b6cf0, beta, one boss, 1 min), bear
-- fetched 27 Nov (engine 5a8f45e; re-read 28 Nov at 86b6cf0, same values within the page's rounding):
--   cat  https://sixtysim.com/guides/druid/feral/stats/ (damage; AP 0.40). Leaves out weapon damage.
--   bear https://sixtysim.com/guides/druid/feral-tank/stats/ (threat; AP 0.79). Threat only, and
--        weapon damage is priced on its Gear page, not here.
local _, ns = ...
local MYTHICSIM, SIXTYSIM = "MythicSim", "Sixtysim"
ns.WeightPresets = {
  FERAL_CAT = {
    { id = "mythicsim", name = MYTHICSIM, weights = {
      AttackPower = 1, Agility = 2.78, Strength = 2.47, MeleeCrit = 30.33, MeleeHit = 19.17,
      MainHandDps = 9.19, TwoHandDps = 9.19 } },
    { id = "sixtysim", name = SIXTYSIM, weights = {
      AttackPower = 1, Agility = 2.5, Strength = 2.45, MeleeCrit = 25.9, MeleeHit = 22.5 } },
  },
  FERAL_BEAR = {
    { id = "mythicsim", name = MYTHICSIM, weights = {
      AttackPower = 1, Agility = 1.43, Strength = 2.2, MeleeCrit = 25.6, MeleeHit = 37.57,
      MainHandDps = 8, TwoHandDps = 8 } },
    { id = "sixtysim", name = SIXTYSIM, weights = {
      AttackPower = 1, Agility = 1.27, Strength = 2.19, MeleeCrit = 25.06, MeleeHit = 0.67 } },
  },
}
