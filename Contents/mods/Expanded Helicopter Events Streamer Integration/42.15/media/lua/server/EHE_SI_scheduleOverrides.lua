local eHelicopter = require("EHE_heliCore.lua")
local util = require("EHE_util.lua")
local modData = require("EHE_globalModData.lua")

local config = require("EHE_SI_config.lua")

local eHeliScheduler = require("EHE_eventScheduler.lua")
local bridge = require("EHE_SI_bridge.lua")

local EHE_SI_eHeliEvent_ScheduleNew = eHeliScheduler.ScheduleNew
function eHeliScheduler.ScheduleNew(...)

	if not config.integrationOnly() then
		EHE_SI_eHeliEvent_ScheduleNew(...)
	end
end


local function integration_MoveHeliCloser(heli, playerChar)
	if not heli then return end
	print("EHE-TI: "..heli:heliToString().." moved closer to "..playerChar:getUsername()..".")
	local min, max = util.eheBounds.threshold/2, util.eheBounds.threshold-1
	local offsetX = ZombRand(min, max)
	if ZombRand(101) <= 50 then offsetX = 0-offsetX end
	local offsetY = ZombRand(min, max)
	if ZombRand(101) <= 50 then offsetY = 0-offsetY end
	heli.currentPosition:set(playerChar:getX()+offsetX, playerChar:getY()+offsetY, heli.height)
end


--Engages specific eHeliEvent based on ID
---@param ID number position in "EventsOnSchedule"
function eHeliScheduler.engage(ID)

	local globalModData = modData.get()
	local eHeliEvent = globalModData.EventsOnSchedule[ID]

	--check if the event will occur
	local willFly,_ = util.weatherImpact()
	local foundTarget
	local requester

	if eHeliEvent.streamerTarget then
		willFly = true

		local players = util.getActualPlayers()
		for _,player in pairs(players) do
			if player:getUsername() == eHeliEvent.streamerTarget then
				foundTarget = player
			end
			if player:getUsername() == eHeliEvent.streamerRequester then
				requester = player
			end
		end
		if not foundTarget then
			eHeliEvent.triggered = true
			willFly = false
		end
	else
		if config.integrationOnly() then eHeliEvent.triggered = true return end

		foundTarget = eHelicopter:findTarget(nil, "eHeliEvent_engage")
		if SandboxVars.ExpandedHeli["Frequency_"..eHeliEvent.preset]==1 then
			eHeliEvent.triggered = true
			willFly = false
		end
	end

	if willFly and foundTarget then
		---@type eHelicopter
		local heli = eHelicopter.getFreeHelicopter(eHeliEvent.preset)
		if heli then
			eHeliEvent.triggered = true
			heli:launch(foundTarget, (not not eHeliEvent.streamerTarget) )
			if eHeliEvent.streamerTarget then
				integration_MoveHeliCloser(heli, foundTarget)
				local launched = {status="LAUNCHED", presetID=eHeliEvent.preset, viewer=eHeliEvent.streamerViewer}
				bridge.send(foundTarget, "launched", launched)
				if requester and requester ~= foundTarget then bridge.send(requester, "status", launched) end
			end
		end
	end

	triggerEvent("EHE_ServerModDataReady", false)
end


function eHeliScheduler.new(startDay, startTime, preset, SI_Target, SI_Viewer, SI_Requester)
	if (not startDay) or (not startTime) then return end

	local newEvent = {["startDay"] = startDay, ["startTime"] = startTime, ["preset"] = preset, ["triggered"] = false}

	if SI_Target then
		newEvent["streamerTarget"] = SI_Target
		newEvent["streamerViewer"] = SI_Viewer
		newEvent["streamerRequester"] = SI_Requester
		print(" ---- EHE-SI: Scheduled: "..tostring(preset).." d:"..tostring(startDay).." t: "..tostring(startTime).." tT:"..tostring(SI_Target))
	end

	local globalModData = modData.get()
	table.insert(globalModData.EventsOnSchedule, newEvent)
	if not eHeliScheduler.prefilling then triggerEvent("EHE_ServerModDataReady", false) end
	if SI_Target then eHeliScheduler.Loop() end
end