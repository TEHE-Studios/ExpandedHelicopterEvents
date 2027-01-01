local config = require("EHE_SI_config.lua")
Events.OnGameBoot.Add(config.apply)
Events.OnGameStart.Add(config.syncIntegrationOnly)
Events.OnMainMenuEnter.Add(config.disableIntegrationOnly)

local keyPress = require("EHE_SI_keyPress.lua")
Events.OnKeyPressed.Add(keyPress.OnKeyPressed)

local bridge = require("EHE_SI_bridge.lua")
local function pollBridge() bridge.poll(keyPress.sendRequest) end
Events.OnTick.Add(pollBridge)
Events.OnServerCommand.Add(bridge.onServerCommand)