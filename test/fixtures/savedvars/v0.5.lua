
PreppedDB = {
	["showTracker"] = true,
	["scale"] = 1.1,
	["buffBar"] = "always",
	["tooltip"] = true,
	["lootAlert"] = true,
	["locked"] = true,
}
PreppedCharDB = {
	["collapsed"] = true,
	["raidHours"] = 3,
	["trackConsumables"] = false,
	["groupSpec"] = {
		"FERAL_CAT", -- [1]
	},
	["filters"] = {
		["unconfirmed"] = true,
		["reputation"] = true,
	},
	["consumables"] = {
	},
	["weights"] = {
		["FERAL_CAT"] = "mythicsim",
		["FERAL_BEAR"] = "custom",
	},
	["customWeights"] = {
		["FERAL_BEAR"] = {
			["Agility"] = 1.2,
			["Stamina"] = 2,
		},
	},
	["picks"] = {
		["FERAL_CAT"] = {
			[1] = 8345,
			[16] = 943,
		},
	},
}
