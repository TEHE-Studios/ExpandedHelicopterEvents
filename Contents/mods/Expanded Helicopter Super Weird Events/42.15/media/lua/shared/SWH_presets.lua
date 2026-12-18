require("EHE_presets.lua")
local subEvents = require("EHE_presetSubEvents.lua")
local SWH_subEvents = require("SWH_presetSubEvents.lua")
local presetCore = require("EHE_presetCore.lua")
local weaponStats = require("EHE_weaponStats.lua")

weaponStats.register("SWH_AlienShot", { fireSound = "alienShot", loopedSound = "alienShot" })

weaponStats.register("SWH_IRSRifle", { base = "Base.HuntingRifle", spread = 4 })

weaponStats.register("SWH_HelikopterM16", { base = "Base.AssaultRifle", spread = 5, splash = 2 })

weaponStats.register("SWH_SantaM16", { base = "Base.AssaultRifle", spread = 4 })

weaponStats.register("SWH_Buffcorrell", {
	minDamage = 0, maxDamage = 0, hitChance = 100, delay = 1,
	fireSound = "IGNORE", loopedSound = "IGNORE", impactSound = "IGNORE",
})


presetCore.registerPreset("superWeirdEvents", {
	presetRandomSelection = {"Spiffocopter",2,"UFO",3,"IRS",3,"TISCreamery",3,"AttackOfTheStrippers",1,"SandyClaws",1},
	forScheduling = true,
	eventSpawnWeight = 5,
	eventStartDayFactor = 0,
	eventCutOffDayFactor = 1,
	markerColor = {r=0.96,g=0.21,b=0.78},
})

presetCore.registerPreset("superWeirdEventsCopyrighted", {
	inherit = {"superWeirdEvents"},
	presetRandomSelection = {"BuffCorrell",1,"Helikopter",1},
	forScheduling = true,
	eventSpawnWeight = 5,
	eventStartDayFactor = 0,
	eventCutOffDayFactor = 1,
})



presetCore.registerPreset("Spiffocopter", {
	markerColor = {r=0.96,g=0.21,b=0.78},
	presetProgression = {
		["Spiffocopter_inviteOnly"] = 0,
		["Spiffocopter_partyTime"] = 0.1,
	},
	crashType = {"Bell206SpiffoFuselage"},
	hoverOnTargetDuration = {1000,1225},
	scrapItems = {"SWH.Bell206FrontDoorSpiffo", 1, "SWH.Bell206RearDoorSpiffo", 1, "EHE.Bell206HalfSkirt", "EHE.Bell206RotorBlade1", 2, "EHE.Bell206TailBlade", 2, "Base.ScrapMetal", 10},
	scrapVehicles = {"Bell206SpiffoTail"},
	eventSoundEffects = {
		["flightSound"] = "eHelicopter"
	},
	dropPackages = {"SpiffoBurger"},
	announcerVoice = "Spiffo",
	dropItems = {["SWH.SpiffoInvite"]=250},
	crew = {
		{ outfit="SpiffoBoss", female=0 },
		{ outfit="SpiffoBoss", spawn=10, female=0 },
		{ outfit="SpiffoBoss", spawn=1, female=0 },
	},
})

presetCore.registerPreset("Spiffocopter_inviteOnly", {
	inherit = {"Spiffocopter"},
})

presetCore.registerPreset("Spiffocopter_partyTime", {
	inherit = {"Spiffocopter"},
	addedFunctionsToEvents = {["OnFlyaway"] = subEvents.dropCrewOff,["OnSpawnCrew"] = subEvents.crewSeek,},
})



presetCore.registerPreset("UFO", {
	markerColor = {r=0.96,g=0.21,b=0.78},
	presetRandomSelection = {"UFOTourists",4,"UFORednecks",1,"UFOFratBoys",1,"UFO_stealCow",1},
	crashType = {"UFO"},
	hoverOnTargetDuration = {1000,1225},
	speed = 6,
	topSpeedFactor = 2,
	addedFunctionsToEvents = {["OnFlyaway"] = SWH_subEvents.dropAliensOff,["OnSpawnCrew"] = subEvents.crewSeek,},
	scrapItems = false,
	scrapVehicles = false,
	addedCrashChance = 33,
	flightHours = {20,27},
	announcerVoice = "Aliens",
	eventMarkerIcon = "media/ui/markerUFO.png",
	eventSoundEffects = {
		["flightSound"] = "AlienUFOFlight"
	},
})

presetCore.registerPreset("UFO_noHoverBackEnd_DoNotUse", {
	doNotListForStreamerIntegration = true,
	crew = {
		{ outfit="AlienTourist", female=0 },
		{ outfit="AlienTourist", spawn=10, female=0 },
		{ outfit="AlienTourist", spawn=5, female=0 },
	},
})

presetCore.registerPreset("UFO_noHover", {
	inherit = {"UFO", "UFO_noHoverBackEnd_DoNotUse"},
	presetRandomSelection = {"UFOTourists",4,"UFORednecks",1,"UFOFratBoys",1,},
	hoverOnTargetDuration = false,
})

presetCore.registerPreset("UFO_stealCow", {
	inherit = {"UFO"},
	hoverOnTargetDuration = true,
	hostilePreference = "IsoAnimal",
	hostilePredicate = subEvents.hostilePredicateCow,
	addedFunctionsToEvents = {["OnAttack"] = SWH_subEvents.abductCow},
	weaponArray = {"SWH_AlienShot"},

	eventSoundEffects = {
		["flightSound"] = { "AlienUFOFlight" },
	},
})


presetCore.registerPreset("UFOTourists", {
	inherit = {"UFO"},
	addedFunctionsToEvents = {["OnFlyaway"] = SWH_subEvents.dropAliensOff,["OnSpawnCrew"] = subEvents.crewSeek,["OnHover"] = SWH_subEvents.abductPlayer},
	crew = {
		{ outfit="AlienTourist", female=0 },
		{ outfit="AlienTourist", spawn=75, female=0 },
		{ outfit="AlienTourist", spawn=30, female=0 },
		{ outfit="AlienTourist", spawn=15, female=0 },
		{ outfit="AlienTourist", spawn=5, female=0 },
	},
})

presetCore.registerPreset("UFORednecks", {
	inherit = {"UFO"},
	addedFunctionsToEvents = {["OnFlyaway"] = SWH_subEvents.dropAliensOff,["OnSpawnCrew"] = subEvents.crewSeek,["OnHover"] = SWH_subEvents.abductPlayer},
	crashType = {"UFORedneck"},
	crew = {
		{ outfit="AlienTourist", female=0 },
		{ outfit="AlienTourist", spawn=75, female=0 },
		{ outfit="AlienTourist", spawn=30, female=0 },
		{ outfit="AlienTourist", spawn=15, female=0 },
		{ outfit="AlienTourist", spawn=5, female=0 },
	},

	eventSoundEffects = {
		["flightSound"] = "RedNeckAlienUFOFlight",
	},
})

presetCore.registerPreset("UFOFratBoys", {
	inherit = {"UFO"},
	addedFunctionsToEvents = {["OnFlyaway"] = SWH_subEvents.dropAliensOff,["OnSpawnCrew"] = subEvents.crewSeek,["OnHover"] = SWH_subEvents.abductPlayer},
	crew = {
		{ outfit="AlienTourist", female=0 },
		{ outfit="AlienTourist", spawn=75, female=0 },
		{ outfit="AlienTourist", spawn=30, female=0 },
		{ outfit="AlienTourist", spawn=15, female=0 },
		{ outfit="AlienTourist", spawn=5, female=0 },
	},
	eventSoundEffects = {
		["flightSound"] = { "AlienUFOFlight", "assBlastUSA" },
	},
	announcerVoice = "FratAliens",
})



presetCore.registerPreset("IRS", {
	markerColor = {r=0.96,g=0.21,b=0.78},
	presetProgression = {
		["IRS_Wave1"] = 0,
		["IRS_Wave2"] = 0.2,
		["IRS_Wave3"] = 0.5,
	},
	hoverOnTargetDuration = {1000,1225},
	crashType = {"Bell206IRSFuselage"},
	scrapItems = {"SWH.Bell206FrontDoorIRS", 1, "SWH.Bell206RearDoorIRS", 1, "EHE.Bell206HalfSkirt", "EHE.Bell206RotorBlade1", 2, "EHE.Bell206TailBlade", 2, "Base.ScrapMetal", 10},
	scrapVehicles = {"Bell206IRSTail"},
	weaponArray = {"SWH_IRSRifle"},
	speed = 0.9,
	hostilePreference = "IsoPlayer",
	dropItems = {["SWH.TenFortyForm"]=400},
	eventSoundEffects = {
		["flightSound"] = "eHelicopter",
	},
	addedFunctionsToEvents = {["OnFlyaway"] = subEvents.dropCrewOff,["OnSpawnCrew"] = subEvents.crewSeek,},
	announcerVoice = "IRS",
})

presetCore.registerPreset("IRS_noHover", {
	inherit = {"IRS"},
	hoverOnTargetDuration = false,
})

presetCore.registerPreset("IRS_Wave1", {
	inherit = {"IRS"},
	addedFunctionsToEvents = {["OnFlyaway"] = subEvents.dropCrewOff,["OnSpawnCrew"] = subEvents.crewSeek,},
	crew = {
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
	},
})

presetCore.registerPreset("IRS_Wave2", {
	inherit = {"IRS"},
	addedFunctionsToEvents = {["OnFlyaway"] = subEvents.dropCrewOff,["OnSpawnCrew"] = subEvents.crewSeek,},

	crew = {
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },

		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
	},
})

presetCore.registerPreset("IRS_Wave3", {
	inherit = {"IRS"},
	addedFunctionsToEvents = {["OnFlyaway"] = subEvents.dropCrewOff,["OnSpawnCrew"] = subEvents.crewSeek,},

	crew = {
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },
		{ outfit="TaxMan", female=0 }, { outfit="TaxMan", female=0 },

		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
		{ outfit="TaxMan", spawn=50, female=0 }, { outfit="TaxMan", spawn=50, female=0 },
	},
})


presetCore.registerPreset("TISCreamery", {
	markerColor = {r=0.96,g=0.21,b=0.78},
	presetRandomSelection = {"TISCreamery_Licks",2,"TISCreamery_Socks",1},
	crashType = {"TISIceCreamTruck"},
	hoverOnTargetDuration = {1000,1125},
	eventSoundEffects = {
		["flightSound"] = "IceCreamFlyBy",
	},
	addedFunctionsToEvents = {["OnFlyaway"] = subEvents.dropCrewOff,["OnSpawnCrew"] = subEvents.crewSeek,},
	scrapAndParts = false,
})

presetCore.registerPreset("TISCreamery_Licks", {
	inherit = {"TISCreamery"},
	crew = {
		{ outfit="SWH_IceCream", spawn=100, female=0 },
		{ outfit="SWH_IceCream", spawn=100, female=0 },
		{ outfit="SWH_IceCream", spawn=75, female=0 },
		{ outfit="SWH_IceCream", spawn=50, female=0 },
		{ outfit="SWH_IceCream", spawn=25, female=0 },
		{ outfit="SWH_IceCream", spawn=25, female=0 },
	},
})

presetCore.registerPreset("TISCreamery_Socks", {
	inherit = {"TISCreamery"},
	crew = {
		{ outfit="SockConnoisseur", female=0 },
	},
})



presetCore.alterSpecificParameter("survivors","dropPackages",
		{"SurvivorSupplyDrop","SurvivorSupplyDrop","SurvivorSupplyDrop","MCSupplyDrop"})


presetCore.registerPreset("Helikopter", {
	markerColor = {r=0.96,g=0.21,b=0.78},
	inherit = {"military_UH1H_attack_all"},
	callsigns = {"Helikopter"},
	weaponArray = {"SWH_HelikopterM16", 3, "EHE_Hydra70", 1},
	eventSoundEffects = {
		["flightSound"] = { "eMiliHeli", "Helikopter" },
	}
})


presetCore.registerPreset("SandyClaws", {
	markerColor = {r=0.96,g=0.21,b=0.78},
	speed = 2,
	crashType = {"UH60SantaFuselage"},
	scrapItems = {"EHE.UH1HHalfSkirt2", "EHE.Bell206RotorBlade1", 2, "EHE.Bell206TailBlade", 2, "Base.ScrapMetal", 10,},
	scrapVehicles = {"UH60SantaTail"},
	crew = {
		{outfit="AlienSanta", female=0}
	},
	hoverOnTargetDuration = {1250,1500},
	weaponArray = {"SWH_SantaM16"},
	hostilePreference = "IsoPlayer",
	eventSoundEffects = {
		["flightSound"] = { "eMiliHeli", "JangleBalls" },
	},
	addedFunctionsToEvents = {["OnFlyaway"] = subEvents.dropCrewOff,["OnSpawnCrew"] = subEvents.crewSeek,},
	eventSpawnWeight = 5,
	eventSpecialDates = { systemDates = {{12}}, inGameDates = {{12,20}, {12,25}}}
})
presetCore.registerPreset("SandyClaws_noHover", {
	inherit = {"SandyClaws"},
	hoverOnTargetDuration = false,
})


presetCore.registerPreset("AttackOfTheStrippers", {
	markerColor = {r=0.96,g=0.21,b=0.78},
	speed = 2.5,
	crew = {
		{ outfit="CowboyStripper", female=0 },
		{ outfit="CowboyStripper", female=0 },
		{ outfit="CowboyStripper", female=0 },
		{ outfit="CowboyStripper", female=0 },
		{ outfit="CowboyStripper", female=0 },
		{ outfit="CowboyStripper", spawn=50, female=0 },
		{ outfit="CowboyStripper", spawn=50, female=0 },
		{ outfit="CowboyStripper", spawn=50, female=0 },
		{ outfit="FiremanStripper", female=0 },
		{ outfit="FiremanStripper", female=0 },
		{ outfit="FiremanStripper", female=0 },
		{ outfit="FiremanStripper", female=0 },
		{ outfit="FiremanStripper", female=0 },
		{ outfit="FiremanStripper", spawn=50, female=0 },
		{ outfit="FiremanStripper", spawn=50, female=0 },
		{ outfit="FiremanStripper", spawn=50, female=0 },
	},

	hoverOnTargetDuration = {1250,1500},
	eventSoundEffects = {
		["flightSound"] = { "eMiliHeli", "assBlastUSA" },
	},
	addedFunctionsToEvents = {["OnFlyaway"] = subEvents.dropCrewOff,["OnSpawnCrew"] = subEvents.crewSeek,},
	eventSpecialDates = { systemDates = {{12}}, inGameDates = {{12,20}, {12,31}}}
})
presetCore.registerPreset("AttackOfTheStrippers_noHover", {
	inherit = {"AttackOfTheStrippers"},
	hoverOnTargetDuration = false,
})


presetCore.registerPreset("BuffCorrell", {
	markerColor = {r=0.96,g=0.21,b=0.78},
	crashType = false,
	crew = {
		{ outfit="EHE_SurvivorPilot", female=0 }
	},
	speed = 0.8,
	eventMarkerIcon = "media/ui/plane.png",
	--addedFunctionsToEvents = {["OnAttack"] = forceDance},
	---true actions dancing isn't on B42

	weaponArray = {"SWH_Buffcorrell"},
	attackDistance = 700,
	hostilePreference = "IsoPlayer",
	--hostilePreference = "IsoGameCharacter",

	eventSoundEffects = {
		["flightSound"] = { "ePropPlane", "buffcorrell" },
	},

	radioChatter = "AEBS_buffcorrell"
})