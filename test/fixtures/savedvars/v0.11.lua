
PreppedDB = {
	["showTracker"] = true,
	["scale"] = 1,
	["buffBar"] = "instances",
	["tooltip"] = true,
	["tooltipShift"] = true,
	["lootAlert"] = false,
	["buffPos"] = {
		"CENTER", -- [1]
		"CENTER", -- [2]
		0, -- [3]
		-180, -- [4]
	},
	["slotPanelOffset"] = {
		4, -- [1]
		-12, -- [2]
	},
	["vendors"] = {
		["Pix Xizzix"] = {
			["name"] = "Pix Xizzix",
			["zone"] = "Booty Bay",
			["items"] = {
				[272408] = "75 Tarnished Undermine Real",
			},
		},
	},
	["harvest"] = {
		["build"] = "1.60.1",
		["ranges"] = {
			"226700-226900", -- [1]
			"226700-226900", -- [2]
		},
		["records"] = {
			[226801] = {
				["name"] = "Feralheart Faceguard",
			},
		},
	},
}
PreppedCharDB = {
	["collapsed"] = true,
	["raidHours"] = 3,
	["trackConsumables"] = true,
	["groupSpec"] = {
		"FERAL_CAT", -- [1]
	},
	["filters"] = {
		["juju"] = false,
		["nexus"] = true,
	},
	["consumables"] = {
		["setup:2"] = {
			["Stamina"] = "class:21564",
		},
	},
	["weights"] = {
		["FERAL_BEAR"] = "mythicsim",
	},
	["customWeights"] = {
	},
	["picks"] = {
		["setup:1"] = {
			[13] = 13965,
		},
	},
	["setups"] = {
		{
			["id"] = 1,
			["name"] = "MEOW",
			["spec"] = "FERAL_CAT",
			["weights"] = "simgear",
		}, -- [1]
		{
			["id"] = 2,
			["name"] = "RAWRBEAR",
			["spec"] = "FERAL_BEAR",
			["weights"] = "mythicsim",
			["aoe"] = true,
		}, -- [2]
		["lastId"] = 3,
	},
	["lastSetup"] = "MEOW",
	["lootGains"] = {
		["FERAL_CAT"] = {
			[13965] = 1.5,
		},
	},
}
