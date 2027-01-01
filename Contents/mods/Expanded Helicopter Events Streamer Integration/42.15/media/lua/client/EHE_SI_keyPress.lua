local util = require("EHE_util.lua")
local config = require("EHE_SI_config.lua")

local keyPress = {}

local EHE_SI_Keys = {
	["KP_1"]="Numpad1",["KP_2"]="Numpad2",["KP_3"]="Numpad3",
	["KP_4"]="Numpad4",["KP_5"]="Numpad5",["KP_6"]="Numpad6",
	["KP_7"]="Numpad7",["KP_8"]="Numpad8",["KP_9"]="Numpad9",}

function keyPress.sendRequest(request, viewer)

	if isClient() then if (not isAdmin() and not isCoopHost() and not getDebug()) then return end end

	local players = util.getActualPlayers()
	---@type IsoGameCharacter|IsoPlayer|IsoMovingObject|IsoObject
	local playerChar = players[ZombRand(#players)+1]

	if (config and config.checkValue("EHE_SI_KeyPresserTargeted")) == true then
		playerChar = getPlayer()
	end

	if playerChar then
		local presetID = request
		if string.match(request, "^Numpad%d$") then presetID = config.checkValue("EHE_SI_"..request) end
		if not presetID or presetID == "NONE" then return end
		sendClientCommand("EHE_SI_Integration", "scheduleEvent",
				{EHE_SI_Key=request, presetID=presetID, EHE_SI_Target=playerChar:getUsername(), viewer=viewer,
				 hoursBefore=config.checkValue("EHE_SI_HoursBeforeEvents"), hoursBetween=config.checkValue("EHE_SI_HoursBetweenEvents")})
	end
end


function keyPress.OnKeyPressed(key)
	if config.checkValue("EHE_SI_KeysEnabled") == false then return end
	local EHE_SI_Key = EHE_SI_Keys[getKeyName(key)]
	if EHE_SI_Key then keyPress.sendRequest(EHE_SI_Key) end
end

return keyPress