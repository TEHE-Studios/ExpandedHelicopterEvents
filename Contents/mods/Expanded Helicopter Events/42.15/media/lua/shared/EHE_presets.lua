local presetCore = require("EHE_presetCore.lua")
local subEvents = require("EHE_presetSubEvents.lua")

-- The military will warn the public, drop flyers, perform some evacuations, engage zombies, and later falter and disintegrate
presetCore.registerPreset("military_nonhostile",{
	searchlight = true,
	hearing = true,
	orbitRadius = 12,
	announcerVoice = true,
	forScheduling = true,
	crew = {
		{ outfit="EHE_HelicopterPilot" },
		{ outfit="EHE_Soldier", spawn=75 },
		{ outfit="EHE_Soldier", spawn=50 },
	},
	crashType = {"SC_UH1HVariant1", "SC_UH1HVariant2", "SC_UH1HVariant3"},
	scrapItems = {"EHE.UH1HCabinDoorArmy", 1, "EHE.UH1HCrewDoorArmy", 1, "EHE.UH1HSnappedBlade", 1, "Base.ScrapMetal", 5},
	eventSpawnWeight = {80, 1, 5, 9},
	schedulingFactor = {6, 1, 2, 3},
	weaponArray = {"EHE_M60"},
	markerColor = {r=0.37, g=1.00, b=0.27},
	radioChatter = "AEBS_Military",
	callsigns = {"Warlord", "Havoc", "Guardian", "Eagle", "Falcon", "Thunder", "Overlord", "Vanguard", "Sentinel"},
	presetProgression = {
		["military_UH1H_patrol"] = 0,
		["military_UH1H_patrol_emergency"] = 0.0161,
		["military_OH58A_recon_hover"] = 0.0323,
		["military_UH1H_patrol_quarantine"] = 0.0484,
		["military_UH1H_attack_cows"] = 0.0968,
		["military_UH1H_attack_undead_evac"] = 0.1290,
		["military_UH1H_attack_undead"] = 0.1613,
		["military_CH47_evac"] = 0.1935,
		["military_UH1H_command_evac"] = 0.2903,
		["military_UH1H_deserters"] = 0.3871,
	}
})

-- Basic fly over
presetCore.registerPreset("military_UH1H_patrol", {
	inherit = {"military_nonhostile"},
	callsigns = {"Eagle", "Falcon", "Hawk", "Raven", "Condor", "Vulture"},
})

-- EmergencyFlyer QuarantineFlyer EvacuationFlyer NoticeFlyer PreventionFlyer
presetCore.registerPreset("military_UH1H_patrol_emergency", {
	inherit = {"military_nonhostile"},
	dropItems = {["EHE.EmergencyFlyer"]=250},
	callsigns = {"Herald", "Beacon", "Courier", "Signal", "Relay"},
	announcerVoice = "FlyerChoppers",
	formationIDs = {"military_UH1H_patrol_emergency", 25, {20,25}, "military_UH1H_patrol_emergency", 10, {20,25}},
})

presetCore.registerPreset("fema", {
	inherit = {"military_nonhostile"},
	forScheduling = true,
	dropPackages = {"FEMASupplyDrop"},
	radioChatter = "AEBS_SupplyDrop",
	callsigns = {"Lifeline", "Guardian", "Samaritan", "Mercy", "Angel"},
	eventSpawnWeight = {10, 0.5, 5},
	schedulingFactor = 1.5,
	eventStartDayFactor = 0.022,
	eventCutOffDayFactor = 0.34,
	markerColor = {r=0.35, g=0.60, b=1.00},
})

-- Basically the earlier version of the news helicopter
presetCore.registerPreset("military_OH58A_recon_hover", {
	inherit = {"military_nonhostile"},
	announcerVoice = false,
	speed = 1.5,
	crashType = false,
	hoverOnTargetDuration = {200,400},
	callsigns = {"Eye", "Shadow", "Watchdog", "Scout", "Lookout", "Overwatch"},
})

-- Later stage announcement and flyer helicopter
presetCore.registerPreset("military_UH1H_patrol_quarantine", {
	inherit = {"military_nonhostile"},
	dropItems = {["EHE.QuarantineFlyer"]=250},
	announcerVoice = "FlyerChoppers",
	formationIDs = {"military_UH1H_patrol_quarantine", 25, {20,25}, "military_UH1H_patrol_quarantine", 10, {20,25}},
	callsigns = {"Quarantine", "Lockdown", "Containment", "Barrier", "Sentry"},
})

-- Kiowa attacking zombies
presetCore.registerPreset("military_UH1H_attack_cows", {
	inherit = {"military_nonhostile"},
	announcerVoice = false,
	crashType = false,
	speed = 0.3,
	-- Attack helicopters stop operating around the time the military falls apart completely
	eventCutOffDayFactor = 0.2360,
	eventSoundEffects = {
		["flightSound"] = { "eMiliHeli"},
	},
	-- Taking their time to shoot cattle
	hoverOnTargetDuration = {1150,2500},
	hostilePreference = "IsoAnimal",
	hostilePredicate = subEvents.hostilePredicateCow,
	radioChatter = "AEBS_PurgeMilitary",
	callsigns = {"Reaper", "Viper", "Talon", "Sabre", "Cobra", "Wasp"},
	formationIDs = {"military_UH1H_attack_cows", 25, {12,17}, "military_UH1H_attack_cows", 10, {12,17}},
})

-- Making passes to strafe and throwing out flyers
presetCore.registerPreset("military_UH1H_attack_undead_evac", {
	crashType = {"SC_UH1HVariant1_Medevac", "SC_UH1HVariant2_Medevac", "SC_UH1HVariant3_Medevac"},
	scrapItems = {"EHE.UH1HCabinDoorMedevac", 1, "EHE.UH1HCrewDoorMedevac", 1, "EHE.UH1HSnappedBlade", 1, "Base.ScrapMetal", 5},
	scrapVehicles = false,
	announcerVoice = false,
	inherit = {"military_nonhostile"},
	hostilePreference = "IsoZombie",
	radioChatter = "AEBS_PurgeMilitary",
	callsigns = {"Dustoff", "Lifeline", "Rescue", "Angel", "Mercy"},
	dropItems = {["EHE.EvacuationFlyer"]=250},
	formationIDs = {"military_UH1H_attack_undead_evac", 25, {20,25}, "military_UH1H_attack_undead_evac", 10, {20,25}},
})

-- Making passes to strafe zombies
presetCore.registerPreset("military_UH1H_attack_undead", {
	inherit = {"military_nonhostile"},
	announcerVoice = false,
	hostilePreference = "IsoZombie",
	weaponArray = {"EHE_M60", 6, "EHE_Hydra70", 1},
	radioChatter = "AEBS_PurgeMilitary",
	callsigns = {"Thunder", "Lightning", "Storm", "Hammer", "Anvil", "Steel"},
	formationIDs = {"military_UH1H_attack_undead", 25, {12,17}, "military_UH1H_attack_undead", 10, {12,17}},
})

-- Last evacuations passing through (waiting for assets)
presetCore.registerPreset("military_CH47_evac", {
	inherit = {"military_nonhostile"},
	crew = {
		{ outfit="EHE_HelicopterPilot", spawn=100, female=0 },
		{ outfit="EHE_HelicopterPilot", spawn=100, female=0 },
		{ outfit="EHE_Soldier", spawn=100, female=0 },
		{ outfit="EHE_Soldier", spawn=100, female=0 },
		{ outfit="Evacuee", spawn=100, female=50 }, { outfit="Evacuee", spawn=100, female=50 },
		{ outfit="Evacuee", spawn=100, female=50 }, { outfit="Evacuee", spawn=100, female=50 },
		{ outfit="Evacuee", spawn=100, female=50 },
		{ outfit="Evacuee", spawn=90, female=50 }, { outfit="Evacuee", spawn=90, female=50 },
		{ outfit="Evacuee", spawn=90, female=50 }, { outfit="Evacuee", spawn=90, female=50 },
		{ outfit="Evacuee", spawn=90, female=50 },
		{ outfit="Evacuee", spawn=80, female=50 }, { outfit="Evacuee", spawn=80, female=50 },
		{ outfit="Evacuee", spawn=80, female=50 }, { outfit="Evacuee", spawn=80, female=50 },
		{ outfit="Evacuee", spawn=80, female=50 },
		{ outfit="Evacuee", spawn=70, female=50 }, { outfit="Evacuee", spawn=70, female=50 },
		{ outfit="Evacuee", spawn=70, female=50 }, { outfit="Evacuee", spawn=70, female=50 },
		{ outfit="Evacuee", spawn=70, female=50 },
	},
	crashType = false,
	announcerVoice = false,
	scrapItems = {"Base.ScrapMetal", 10},
	eventSoundEffects = {
		["flightSound"] = {"eMiliHeliCargo"}
	},
	callsigns = {"Dustoff", "Lifeline", "Exodus", "Haven", "Salvation"},
})

-- Commanders are leaving, could fall out of the sky leaving something.
presetCore.registerPreset("military_UH1H_command_evac", {
	inherit = {"military_nonhostile"},
	radioChatter = "AEBS_MilitaryLeaving",
	announcerVoice = false,
	callsigns = {"Stronghold", "Command", "Fortress", "Citadel", "Bastion"},
})

-- Soldiers are now deserting, not specifically interested in the player. Setting up the late apocalypse faction and events.
presetCore.registerPreset("military_UH1H_deserters", {
	inherit = {"military_nonhostile"},
	crashType = false,
	announcerVoice = false,
	radioChatter = "AEBS_DesertersStarting",
	callsigns = {"Saber", "Blackbeard", "Rogue", "Ghost", "Shadow"},
})

-- The military will now begin shooting anyone they see
presetCore.registerPreset("military_hostile", {
	searchlight = true,
	hearing = true,
	orbitRadius = 12,
	announcerVoice = true,
	forScheduling = true,
	crew = {
		{ outfit="EHE_HelicopterPilot" },
		{ outfit="EHE_Soldier", spawn=75 },
		{ outfit="EHE_Soldier", spawn=50 },
	},
	crashType = {"UH60GreenFuselage"},
	scrapItems = {"EHE.UH60Elevator", 1, "EHE.UH60WindowGreen", 1, "EHE.UH60DoorGreen", 1, "Base.ScrapMetal", 5},
	scrapVehicles = {"UH60GreenTail"},
	eventSpawnWeight = {10, 0.85, 5},
	schedulingFactor = {2, 0.7, 1.5},
	weaponArray = {"EHE_M60"},
	-- Starts after the air raid siren
	eventStartDayFactor = 0.067,
	addedFunctionsToEvents = {["OnAttack"] = subEvents.militaryChangeColor},
	markerColor = {r=0.37, g=1.00, b=0.27},
	radioChatter = "AEBS_Military",
	callsigns = {"Warlord", "Purge", "Cleanser", "Exterminator", "Reaper", "Executioner"},
	presetProgression = {
		["military_UH1H_attack_all"] = 0.1935,
		["military_kiowa_attack_all"] = 0.2581,
	}
})

-- UH-1H strafing everything it sees
presetCore.registerPreset("military_UH1H_attack_all", {
	inherit = {"military_hostile"},
	announcerVoice = false,
	markerColor = {r=1.00, g=0.28, b=0.28},
	hostilePreference = "IsoGameCharacter",
	hostilePredicate = subEvents.hostilePredicateCivilian,
	weaponArray = {"EHE_M60", 3, "EHE_Hydra70", 1},
	eventStartDayFactor = 0.067,
	crashType = {"SC_UH1HVariant1", "SC_UH1HVariant2", "SC_UH1HVariant3"},
	scrapItems = {"EHE.UH1HCabinDoorArmy", 1, "EHE.UH1HCrewDoorArmy", 1, "EHE.UH1HSnappedBlade", 1, "EHE.UH1HHalfSkirt2", 2, "Base.ScrapMetal", 10},
	radioChatter = "AEBS_HostileMilitary",
	callsigns = {"Warlord", "Executioner", "Purge", "Reaper", "Cleanser", "Terminator"},
})

-- Kiowa attacking everything
presetCore.registerPreset("military_kiowa_attack_all", {
	inherit = {"military_hostile"},
	announcerVoice = false,
	crashType = false,
	speed = 0.3,
	eventStartDayFactor = 0.067,
	-- Attack helicopters stop operating around the time the military falls apart completely
	eventCutOffDayFactor = 0.2360,
	eventSoundEffects = {
		["flightSound"] = { "eMiliHeli"},
	},
	hostilePreference = "IsoGameCharacter",
	weaponArray = {"EHE_M60", 3, "EHE_Hydra70", 2},
	radioChatter = "AEBS_HostileMilitary",
	callsigns = {"Reaper", "Executioner", "Hunter", "Predator", "Viper", "Scorpion"},
	formationIDs = {"military_UH1H_attack_undead", 25, {12,17}, "military_UH1H_attack_undead", 10, {12,17}},
})

-- Keep tabs on people without helicopters, each successive spotting of the player will add heat to the system
presetCore.registerPreset("drones", {
	announcerVoice = false,
	forScheduling = true,
	crashType = false,
	eventSpawnWeight = {80, 1, 5, 9},
	schedulingFactor = {6, 1, 1.5, 3},
	markerColor = {r=0.37, g=1.00, b=0.27},
	radioChatter = "AEBS_Drone",
	callsigns = {"Eye", "Shadow", "Watchdog", "Sentinel", "Ghost", "Phantom", "Specter"},
	presetProgression = {
		["drone_RQ2Pioneer_flyover"] = 0,
		["drone_RQ2Pioneer_loiter"] = 0.0070,
	},
	addedFunctionsToEvents = {["OnApproach"] = subEvents.spottedPlayerOnApproach},
})

presetCore.registerPreset("drone_RQ2Pioneer_flyover", {
	inherit = {"drones"},
	speed = 1.0,
	shadow = false,
	flightVolume = 10,
	eventSoundEffects = {
		["flightSound"] = "ePioneerDrone"
	},
	eventMarkerIcon = "media/ui/plane.png",
	eventSpawnWeight = 1,
	crashType = false,
	callsigns = {"Eye", "Overwatch", "Scout", "Watchdog"},
})

presetCore.registerPreset("drone_RQ2Pioneer_loiter", {
	inherit = {"drones"},
	speed = 0.5,
	shadow = false,
	flightVolume = 25,
	eventSoundEffects = {
		["flightSound"] = "ePioneerDrone"
	},
	eventMarkerIcon = "media/ui/plane.png",
	hoverOnTargetDuration = {1000,1500},
	eventSpawnWeight = 1,
	crashType = false,
	callsigns = {"Shadow", "Sentinel", "Stalker", "Watcher"},
})

-- Shift over to hostile events, player should flee and hide
presetCore.registerPreset("air_raid", {
	doNotListForStreamerIntegration = true,
	crashType = false,
	shadow = false,
	speed = 0.65,
	targetIntensityThreshold = false,
	topSpeedFactor = 3,
	flightVolume = 0,
	looperEventIDs = {
		["soundAtEventOrigin"]=true
	},
	eventSoundEffects = {
		["flightSound"]="IGNORE",
		["soundAtEventOrigin"] = "eAirRaid",
	},
	eventMarkerIcon = false,
	forScheduling = true,
	flightHours = {11, 11},
	eventSpawnWeight = 50,
	schedulingFactor = 99999,
	eventStartDayFactor = 0.067,
	eventCutOffDayFactor = 0.067,
	ignoreContinueScheduling = true,
	radioChatter = "AEBS_AirRaid",
	callsigns = {"Warlord", "Command", "Central", "Control"},
})

-- Jets get progressively more aggressive as the military falters
presetCore.registerPreset("jets", {
	announcerVoice = false,
	forScheduling = true,
	crashType = false,
	shadow = false,
	speed = 15,
	topSpeedFactor = 2,
	flightVolume = 25,
	eventMarkerIcon = "media/ui/jet.png",
	eventSpawnWeight = {80, 1, 20, 9},
	schedulingFactor = {6, 1, 1.5, 3},
	markerColor = {r=0.37, g=1.00, b=0.27},
	radioChatter = "AEBS_Drone",
	presetProgression = {
		["jet_pass"] = 0,
		["jet_pass_louder"] = 0.071,
		["jet_bombing_cluster"] = 0.2,
		["jet_bombing_napalm"] = 0.4,
	},
	addedFunctionsToEvents = {["OnApproach"] = subEvents.spottedPlayerOnApproach},
	callsigns = {"Raptor", "Viper", "Eagle", "Hornet", "Talon", "Bandit", "Striker"},
})

-- Passing jet, mostly stirs up activity
presetCore.registerPreset("jet_pass", {
	inherit = {"jets"},
	targetIntensityThreshold = false,
	eventSoundEffects = {
		["flightSound"] = "eJetFlight"
	},
	crashType = false,
	shadow = false,
	eventMarkerIcon = "media/ui/jet.png",
	schedulingFactor = 4,
	eventSpawnWeight = 5,
	radioChatter = "AEBS_JetPass",
	addedFunctionsToEvents = {["OnApproach"] = subEvents.spottedPlayerOnApproach},
	callsigns = {"Raptor", "Eagle", "Falcon", "Hawk", "Talon"},
})

-- Passing jet, but louder to kick up activity along with the bombing
presetCore.registerPreset("jet_pass_louder", {
	inherit = {"jets"},
	flightVolume = 100,
	targetIntensityThreshold = false,
	eventSoundEffects = {
		["flightSound"] = "eJetFlight"
	},
	crashType = false,
	shadow = false,
	eventMarkerIcon = "media/ui/jet.png",
	schedulingFactor = 4,
	eventSpawnWeight = 30,
	radioChatter = "AEBS_JetPass",
	addedFunctionsToEvents = {["OnApproach"] = subEvents.spottedPlayerOnApproach},
	callsigns = {"Raptor", "Eagle", "Falcon", "Hawk", "Talon"},
})

-- The player has been warned to flee, up to them now
presetCore.registerPreset("jet_bombing_cluster", {
	inherit = {"jets"},
	doNotListForStreamerIntegration = true,
	addedFunctionsToEvents = {["OnLaunch"] = subEvents.jetBombing},

	eventSoundEffects = {
		["flightSound"] = "eJetFlight",
		["soundAtEventOrigin"] = "eCarpetBomb",
	},

	flightHours = {12, 12},
	eventSpawnWeight = 50,
	schedulingFactor = 99999,
	eventStartDayFactor = 0.067,
	eventCutOffDayFactor = 0.067,
	ignoreContinueScheduling = true,
	radioChatter = "AEBS_JetBombing",
	callsigns = {"Raptor", "Viper", "Striker", "Bomber", "Thunder"},
})

presetCore.registerPreset("jet_bombing_napalm", {
	inherit = {"jets"},
	doNotListForStreamerIntegration = true,
	addedFunctionsToEvents = {["OnLaunch"] = subEvents.jetBombing},

	eventSoundEffects = {
		["flightSound"] = "eJetFlight",
		["soundAtEventOrigin"] = "eCarpetBomb",
	},

	flightHours = {12, 12},
	eventSpawnWeight = 50,
	schedulingFactor = 99999,
	eventStartDayFactor = 0.067,
	eventCutOffDayFactor = 0.067,
	ignoreContinueScheduling = true,
	radioChatter = "AEBS_JetBombing",
	callsigns = {"Raptor", "Firestorm", "Inferno", "Phoenix", "Scorcher"},
})

-- News here to emulate the vanilla helicopter
presetCore.registerPreset("news_Bell206", {
	searchlight = true,
	hearing = true,
	orbitRadius = 12,
	--presetRandomSelection = {"news_Bell206_hover", 1},
	hoverOnTargetDuration = {750,1200},
	eventSoundEffects = {
		["flightSound"] = { "eHelicopter", "eHeli_newscaster" },
	},
	speed = 1,
	crew = {
		{ outfit="EHE_CivilianPilot", },
		{ outfit="EHE_NewsReporter", },
		{ outfit="EHE_NewsReporter", spawn = 40 },
	},
	crashType = {"Bell206Fuselage_N177TV"},
	scrapVehicles = {"Bell206Tail_N177TV"},
	scrapItems = {"EHE.Bell206FrontDoorN177TV", 1, "EHE.Bell206RearDoorN177TV", 1, "EHE.Bell206SnappedBlade", 1, "Base.ScrapMetal", 10},
	forScheduling = true,
	markerColor = {r=1.00, g=0.85, b=0.20},
	eventStartDayFactor = 0.067,
	eventCutOffDayFactor = 0.22,
	radioChatter = "AEBS_UnauthorizedEntryNews",
	callsigns = {"Sky News", "News Bird", "Eye in the Sky", "Channel 5", "Sky Eye", "News Hawk"},
	addedFunctionsToEvents = {["OnApproach"] = subEvents.spottedPlayerOnApproach},---Because they're LIVE.
})


-- KY State Police mostly, other cops fleeing their states thrown in for variety later in the apocalypse
presetCore.registerPreset("police", {
	searchlight = true,
	hearing = true,
	orbitRadius = 12,
	presetRandomSelection = {"police_Bell206_emergency",3, "police_Bell206_hovering",2, "police_Bell206_firing",2, "police_Bell206_fleeing",2,"police_Bell206_fleeing",2},
	crew = {
		{ outfit="EHEPolicePilot" },
		{ outfit="EHEPoliceOfficer" },
		{ outfit="EHEPoliceOfficer", spawn=75 },
	},
	scrapItems = {"EHE.Bell206FrontDoorN3KY", 1, "EHE.Bell206RearDoorN3KY", 1, "EHE.Bell206SnappedBlade", 1, "Base.ScrapMetal", 10},
	crashType = {"Bell206Fuselage_N3KY"},
	scrapVehicles = {"Bell206Tail_N3KY"},
	announcerVoice = "Police",
	eventSoundEffects = {
		["foundTarget"] = "eHeli_PoliceSpotted",
	},
	forScheduling = true,
	markerColor = {r=0.28, g=0.28, b=1.00},
	eventStartDayFactor = 0.067,
	eventCutOffDayFactor = 0.22,
	eventSpawnWeight = 6,
	schedulingFactor = {3, 0.6, 1.0},
	radioChatter = "AEBS_UnauthorizedEntryPolice",
	callsigns = {"Air-1", "Air-2", "Metro", "Guardian", "Sky Patrol", "Police Bird"},
})

presetCore.registerPreset("police_Bell206_emergency", {
	inherit = {"police"},
	speed = 1.5,
	eventSoundEffects = {
		["flightSound"] = { "eHelicopter", "eHeliPoliceSiren" },
	},
})

presetCore.registerPreset("police_Bell206_firing", {
	inherit = {"police"},
	weaponArray = {"EHE_PoliceRifles"},
	speed = 0.7,
	hostilePreference = "IsoZombie",
	eventSoundEffects = {
		["flightSound"] = { "eHelicopter", "eHeliPoliceWarning" },
	},
	hoverOnTargetDuration = {375,575},
})

presetCore.registerPreset("police_Bell206_hovering", {
	inherit = {"police"},
	speed = 1.5,
	eventSoundEffects = {
		["flightSound"] = "eHelicopter",
	},
	hoverOnTargetDuration = {800,1000},
})

presetCore.registerPreset("police_Bell206_fleeing", {
	inherit = {"police"},
	speed = 1.5,
	eventSoundEffects = {
		["flightSound"] = "eHelicopter",
	},
})


-- Early apocalypse survivors after civilization collapses
presetCore.registerPreset("survivors", {
	searchlight = true,
	hearing = true,
	orbitRadius = 12,
	presetRandomSelection = {
		"survivors_Bell206_N720HP",1,
		"survivors_UH1H_N750HP",1,
		"survivors_Bell206_N177TV",2,
		"survivors_Bell206_N95SP",2,
		"survivors_Cessna172",2,
		"survivors_soldiers_UH1H",2,
		"survivors_Bell206_N120LH",2,
		"survivors_Bell206_N5740A",2,
	},
	---survivors_Bell206_N3KY is not a preset

	crew = {
		{ outfit = "EHE_StrangerPilot", female = 0 },
		{ outfit = "EHE_Stranger", spawn = 50, female = 0 },
	},
	eventSoundEffects = {
		["flightSound"] = "eHelicopter",
	},
	forScheduling = true,
	speed = 2.0,
    markerColor = {r=0.813, g=0.813, b=0.813},
	eventSpawnWeight = 7,
	dropPackages = {"SurvivorSupplyDrop"},
	radioChatter = "AEBS_SurvivorCivilian",
	callsigns = {"Refugee", "Survivor", "Wanderer", "Nomad"},
	eventCutOffDayFactor = 1,
	eventStartDayFactor = 0.48,
	scrapItems = {"Base.ScrapMetal", 10},
})

-- Cops from Tennessee
presetCore.registerPreset("survivors_Bell206_N720HP", {
	inherit = {"survivors"},
	crashType = {"Bell206Fuselage_N720HP"},
	scrapVehicles = {"Bell206Tail_N720HP"},
	scrapItems = {"EHE.Bell206FrontDoorN720HP", 1, "EHE.Bell206RearDoorN720HP", 1, "EHE.Bell206SnappedBlade", 1, "Base.ScrapMetal", 10},
	crew = {
		{ outfit="EHE_SurvivorPilot", female = 0 },
		{ outfit="EHE_Survivor", female = 0 },
		{ outfit="EHE_Survivor", spawn = 75, female = 0 },
	},
	radioChatter = "AEBS_SurvivorCops",
	callsigns = {"November-Seven-Two-Zero-Hotel-Papa", "Seven-Two-Zero", "Tennessee Bird"},
})

presetCore.registerPreset("survivors_UH1H_N750HP", {
	inherit = {"survivors"},
	crashType = {"SC_UH1HVariant1_TennesseePolice", "SC_UH1HVariant2_TennesseePolice", "SC_UH1HVariant3_TennesseePolice"},
	scrapItems = {"EHE.UH1HCabinDoorPolice", 1, "EHE.UH1HCrewDoorPolice", 1, "EHE.UH1HSnappedBlade", 1, "Base.ScrapMetal", 5},
	crew = {
		{ outfit="EHE_SurvivorPilot", female = 0 },
		{ outfit="EHE_Survivor", female = 0 },
		{ outfit="EHE_Survivor", spawn = 75, female = 0 },
	},
	eventSoundEffects = { ["flightSound"] = "eMiliHeli" },
	radioChatter = "AEBS_SurvivorCops",
	callsigns = {"November-Seven-Five-Zero-Hotel-Papa", "Seven-Five-Zero", "Tennessee Bird"},
})

-- Cops from Indiana
presetCore.registerPreset("survivors_Bell206_N95SP", {
	inherit = {"survivors"},
	crashType = {"Bell206Fuselage_N95SP"},
	scrapVehicles = {"Bell206Tail_N95SP"},
	scrapItems = {"EHE.Bell206FrontDoorN95SP", 1, "EHE.Bell206RearDoorN95SP", 1, "EHE.Bell206SnappedBlade", 1, "Base.ScrapMetal", 10},
	crew = {
		{ outfit="EHE_SurvivorPilot", female = 0 },
		{ outfit="EHE_Survivor", female = 0 },
		{ outfit="EHE_Survivor", spawn = 75, female = 0 },
	},
	radioChatter = "AEBS_SurvivorCops",
	callsigns = {"November-Nine-Five-Sierra-Papa", "Niner-Five", "Indiana Bird"},
})

-- Fleeing reporters
presetCore.registerPreset("survivors_Bell206_N177TV", {
	inherit = {"survivors"},
	crashType = {"Bell206Fuselage_N177TV"},
	scrapVehicles = {"Bell206Tail_N177TV"},
	scrapItems = {"EHE.Bell206FrontDoorN177TV", 1, "EHE.Bell206RearDoorN177TV", 1, "EHE.Bell206SnappedBlade", 1, "Base.ScrapMetal", 10},
	crew = {
		{ outfit="EHE_SurvivorPilot", female = 0 },
		{ outfit="EHE_Survivor", female = 0 },
		{ outfit="EHE_Survivor", spawn = 75, female = 0 },
	},
	radioChatter = "AEBS_SurvivorNews",
	callsigns = {"November-One-Seven-Seven-Tango-Victor", "One-Seven-Seven", "News Bird"},
})

-- Fleeing reporters
presetCore.registerPreset("survivors_Bell206_N5740A", {
	inherit = {"survivors"},
	crashType = {"Bell206Fuselage_N574OA"},
	scrapVehicles = {"Bell206Tail_N574OA"},
	scrapItems = {"EHE.Bell206FrontDoorN574OA", 1, "EHE.Bell206RearDoorN574OA", 1, "EHE.Bell206SnappedBlade", 1, "Base.ScrapMetal", 10},
	crew = {
		{ outfit="EHE_SurvivorPilot", female = 0 },
		{ outfit="EHE_Survivor", female = 0 },
		{ outfit="EHE_Survivor", spawn = 75, female = 0 },
	},
	radioChatter = "AEBS_SurvivorNews",
	callsigns = {"November-Five-Seven-Four-Zero-Alpha", "Five-Seven-Four-Zero", "News Hawk"},
})

-- Richlords fleeing
presetCore.registerPreset("survivors_Bell206_N120LH", {
	inherit = {"survivors"},
	crashType = {"Bell206Fuselage_N120LH"},
	scrapVehicles = {"Bell206Tail_N120LH"},
	crew = {
		{ outfit="EHE_SurvivorPilot", female = 0 },
		{ outfit="EHE_Survivor", female = 0 },
		{ outfit="EHE_Survivor", spawn = 75, female = 0 },
	},
	scrapItems = {"EHE.Bell206FrontDoorN120LH", 1, "EHE.Bell206RearDoorN120LH", 1, "EHE.Bell206SnappedBlade", 1, "Base.ScrapMetal", 10, "Base.MoneyBundle", 50, "Base.Money", 10, "Base.Briefcase_Money", 5, "Base.Briefcase", 3},
	dropPackages = false,
	radioChatter = "AEBS_SurvivorRich",
	callsigns = {"November-One-Two-Zero-Lima-Hotel", "One-Two-Zero", "Executive Flight"},
})

-- Friendly now ex-soldiers trying to find safety, contrast to the deserters
presetCore.registerPreset("survivors_soldiers_UH1H", {
	inherit = {"survivors"},
	crashType = {"SC_UH1HVariant1", "SC_UH1HVariant2", "SC_UH1HVariant3"},
	scrapItems = {"EHE.UH1HCabinDoorArmy", 1, "EHE.UH1HCrewDoorArmy", 1, "EHE.UH1HSnappedBlade", 1, "Base.ScrapMetal", 10},
	crew = {
		{ outfit="EHE_SurvivorPilot", female = 0 },
		{ outfit="EHE_Survivor", female = 0 },
		{ outfit="EHE_Survivor", spawn = 75, female = 0 },
	},
	eventSoundEffects = {
		["flightSound"] = "eMiliHeli",
	},
	dropPackages = false,
	radioChatter = "AEBS_SurvivorSoldiers",
	callsigns = {"Echo-Three", "Delta-Seven", "Bravo-Two", "Alpha-Nine"},
})

-- Taking off from nearby small airfields to ditch traffic
presetCore.registerPreset("survivors_Cessna172", {
	inherit = {"survivors"},
	searchlight = false,
	hearing = false,
	orbitRadius = false,
	crashType = false,
	scrapVehicles = false,
	crew = {
		{ outfit="EHE_SurvivorPilot", female = 0 },
	},
	speed = 0.7,
	eventMarkerIcon = "media/ui/plane.png",
	eventSoundEffects = {
		["flightSound"] = "eSmallPropPlane",
	},
	callsigns = {"November-Four-Seven-Two-Charlie", "Cessna-One-Seven-Two", "Four-Seven-Two", "Small Bird"},
})

-- What remains of the government keeping holdouts alive with cargo drops late into the apocalypse
presetCore.registerPreset("resupply", {
	forScheduling = true,
	announcerVoice = false,
	crashType = false,
	scrapItems = false,
	scrapVehicles = false,
	crew = false,
	shadow = false,
	targetIntensityThreshold = false,
	flightHours = {8, 18},
	eventSpawnWeight = 4,
	schedulingFactor = 1,
	eventStartDayFactor = 0.5,
	eventCutOffDayFactor = 1,
	markerColor = {r=0.85, g=0.75, b=0.35},
	eventMarkerIcon = "media/ui/plane.png",
	speed = 1.5,
	flightVolume = 50,
	eventSoundEffects = {
		["flightSound"] = "eLargePropPlane",
	},
	dropPackages = {"AirliftSupplyDrop"},
	radioChatter = "AEBS_Airlift",
	callsigns = {"Lifeline", "Providence", "Atlas", "Pelican", "Shepherd"},
})

-- Former soldiers turned profiteers. Logically should only be using a single helicopter.
presetCore.registerPreset("deserters", {
	searchlight = true,
	hearing = true,
	orbitRadius = 12,
	presetRandomSelection = {
		"deserters_UH1H_friendly",3,
		"deserters_UH1H_raidingparty",4,
		"deserters_UH1H_scoutingparty",3,
		"deserters_UH1H_diversion",4,
	},
	crashType = {"SC_UH1HVariant1", "SC_UH1HVariant2", "SC_UH1HVariant3"},
	scrapItems = {"EHE.UH1HCabinDoorArmy", 1, "EHE.UH1HCrewDoorArmy", 1, "EHE.UH1HSnappedBlade", 1, "EHE.UH1HHalfSkirt2", 2, "Base.ScrapMetal", 10},
	addedFunctionsToEvents = {["OnFlyaway"] = subEvents.dropTrash},
	crew = {
		{ outfit = "EHE_DeserterPilot", female = 0 },
		{ outfit = "EHE_Deserter", female = 0 },
		{ outfit = "EHE_Deserter", female = 0 },
		{ outfit = "EHE_Deserter", female = 0 },
		{ outfit = "EHE_Deserter", spawn = 75, female = 0 },
	},
	forScheduling = true,
	markerColor = {r=1.00, g=0.48, b=0.27},
	eventStartDayFactor = 0.55,
	eventCutOffDayFactor = 1.00,
	radioChatter = "AEBS_Deserters",
	callsigns = {"Blackbeard", "Cutlass", "Marauder", "Rogue", "Raider", "Vulture", "Jackal", "Joker", "Abuser"},
})

-- Looking around and dropping off people, not strictly hostile
presetCore.registerPreset("deserters_UH1H_scoutingparty", {
	inherit = {"deserters"},
	speed = 1.5,
	flightVolume = 666,
	crashType = false,
	eventSoundEffects = {
		["flightSound"] = { "eMiliHeli" },
	},

	addedFunctionsToEvents = {["OnApproach"] = subEvents.spawnNPCs},
})

-- Basic flyover pulling zombies around
presetCore.registerPreset("deserters_UH1H_friendly", {
	inherit = {"deserters"},
	speed = 1.5,
	flightVolume = 666,
	eventSoundEffects = {
		["flightSound"] = { "eMiliHeli", "eHeliMusicPassive"},
	},
})

-- Specifically targeting the player and dropping off a landing party
presetCore.registerPreset("deserters_UH1H_raidingparty", {
	inherit = {"deserters"},
	hoverOnTargetDuration = {650,1500},
	speed = 1.5,
	weaponArray = {"EHE_DeserterRifles"},
	flightVolume = 700,
	crashType = false,
	hostilePreference = "IsoPlayer",

	addedFunctionsToEvents = {["OnApproach"] = subEvents.spawnNPCs},

	eventSoundEffects = {
		["flightSound"] = { "eMiliHeli", "eHeliMusicAggressive"},
	},
})

-- pulling around zombies around far more dramatically and taking potshots
presetCore.registerPreset("deserters_UH1H_diversion", {
	inherit = {"deserters"},
	hoverOnTargetDuration = {650,1500},
	speed = 1.5,
	flightVolume = 1500,
	crashType = false,
	eventSoundEffects = {
		["flightSound"] = { "eMiliHeli", "eHeliMusicHostile", "eHeliCrewLaughingAndDrinking"},
	},
})
