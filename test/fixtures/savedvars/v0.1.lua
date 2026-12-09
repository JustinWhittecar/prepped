
PreppedDB = {
	["showTracker"] = true,
	["scale"] = 1,
	["buffsRaid"] = false,
	["buffsDungeon"] = false,
	["tooltip"] = true,
	["trackerPos"] = {
		"RIGHT", -- [1]
		"RIGHT", -- [2]
		-240.5, -- [3]
		96, -- [4]
	},
}
PreppedCharDB = {
	["collapsed"] = false,
	["raidHours"] = 4,
	["groupSpec"] = {
		"FERAL_CAT", -- [1]
		"FERAL_BEAR", -- [2]
	},
	["filters"] = {
		["unconfirmed"] = true,
		["pvp"] = true,
	},
	["consumables"] = {
		["FERAL_CAT"] = {
			["Agility"] = 13452,
			["Strength"] = "none",
		},
	},
	["weights"] = {
		["FERAL_CAT"] = "raidready",
	},
	["customWeights"] = {
	},
	["importedRaidReady"] = true,
}
