if not getDebug() then return end

local function onClientCommand(_module, _command, _player, _data)
	if _module ~= "CustomDebugPanel" then return end

	if _command == "clearGlobalModData" then
		local modData = require("EHE_globalModData.lua")
		print(" - ClearGlobalModData:")
		local globalModData = modData.get()
		for k in pairs(globalModData) do globalModData[k] = nil end
		triggerEvent("EHE_ServerModDataReady", false)

	elseif _command == "schedulerUnitTest" then
		local modData = require("EHE_globalModData.lua")
		local eHeliScheduler = require("EHE_eventScheduler.lua")
		local globalModData = modData.get()
		local savedEvents = globalModData.EventsOnSchedule
		local savedLastDay = globalModData.lastDayScheduled

		globalModData.EventsOnSchedule = {}
		globalModData.lastDayScheduled = nil

		for freq = 2, 6 do
			local testsRan = {}
			globalModData.EventsOnSchedule = {}
			for day = 0, 89 do
				for hour = 0, 23 do
					eHeliScheduler.ScheduleNew(day, hour, freq, true)
					for k, v in pairs(globalModData.EventsOnSchedule) do
						if v.triggered then
							globalModData.EventsOnSchedule[k] = nil
						elseif (v.startDay <= day) and (v.startTime == hour) then
							testsRan[v.preset] = (testsRan[v.preset] or 0) + 1
							globalModData.EventsOnSchedule[k].triggered = true
						end
					end
				end
			end
			print("======================================")
			print("HeliEvents_SchedulerUnitTest: FREQ: "..getText("Sandbox_ExpandedHeli_Frequency_option"..freq))
			print("--------------------------------------")
			local totalTimes = 0
			for preset, times in pairs(testsRan) do
				totalTimes = totalTimes + times
				print("-preset:"..preset.."  x"..times)
			end
			print("--- TOTAL EVENTS: "..totalTimes)
			print("======================================")
		end

		globalModData.EventsOnSchedule = savedEvents
		globalModData.lastDayScheduled = savedLastDay

	elseif _command == "storyTest" then
		local worldStories = require("EHE_worldStories.lua")
		local px, py = _player:getX(), _player:getY()
		local x, y = worldStories.offset(px, py, 30, 50)
		worldStories.atSquare(x, y, 0, { command="EHE_story", story=_data.story })
		local dist = math.sqrt(((px-x)*(px-x))+((py-y)*(py-y)))
		local tx, ty = x+((px-x)/dist*10), y+((py-y)/dist*10)
		print("EHE: DEBUG: storyTest: "..tostring(_data.story).." at "..x..", "..y)
		if isServer() then
			sendServerCommand(_player, "CustomDebugPanel", "teleport", {x=math.floor(tx)+0.5, y=math.floor(ty)+0.5, z=0})
		else
			_player:teleportTo(math.floor(tx)+0.5, math.floor(ty)+0.5, 0)
		end

	elseif _command == "getAnnouncerLines" then
		local announcerCore = require("EHE_announcersCore.lua")
		local lines = {}
		local delays = {}
		for _, voiceData in pairs(announcerCore.announcers) do
			for _, lineData in pairs(voiceData["Lines"]) do
				table.insert(lines, lineData[2])
				table.insert(delays, lineData[1])
			end
		end
		table.insert(lines, "eHeli_machine_gun_fire_single")
		table.insert(delays, 1)
		sendServerCommand(_player, "CustomDebugPanel", "announcerLines", {lines=lines, delays=delays})
	end
end
Events.OnClientCommand.Add(onClientCommand)
