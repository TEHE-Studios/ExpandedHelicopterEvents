require("EHE_SI_scheduleOverrides.lua")
local modData = require("EHE_globalModData.lua")
local config = require("EHE_SI_config.lua")
local util = require("EHE_util.lua")
local presetCore = require("EHE_presetCore.lua")
local eHeliScheduler = require("EHE_eventScheduler.lua")
local bridge = require("EHE_SI_bridge.lua")

local function onCommand(_module, _command, _player, _event)

    if _module == "EHE_SI_Integration" then
        if getDebug() then print("Received command from " .. _player:getUsername() .." [".._module..".".._command.."]") end
        if _command == "scheduleEvent" then

            local appliedDayDelay, appliedHourDelay = 0, 0
            local configDelayBetween = tonumber(_event.hoursBetween or (config and config.checkValue("EHE_SI_HoursBetweenEvents"))) or 0

            local tHoursDelayBetweenEvents = math.max(0, configDelayBetween)
            if tHoursDelayBetweenEvents>0 then
                local latestEventDay = 0
                local latestEventHour = 0

                local globalModData = modData.get()
                for _,event in pairs(globalModData.EventsOnSchedule) do
                    if (presetCore.PRESETS[event.preset]) and event.streamerTarget and event.streamerTarget==_event.EHE_SI_Target then
                        if (event.startDay > latestEventDay) then
                            latestEventDay = event.startDay
                            latestEventHour = event.startTime
                        elseif (event.startDay == latestEventDay) then
                            if (event.startTime > latestEventHour) then
                                latestEventHour = event.startTime
                            end
                        end
                    end
                end

                local DaysDelayBetweenEvents = math.floor(tHoursDelayBetweenEvents/24)
                local HoursDelayBetweenEvents = math.floor(tHoursDelayBetweenEvents-(DaysDelayBetweenEvents*24))

                appliedDayDelay = latestEventDay+DaysDelayBetweenEvents
                appliedHourDelay = latestEventHour+HoursDelayBetweenEvents
            end

            local configTimeBefore = tonumber(_event.hoursBefore or (config and config.checkValue("EHE_SI_HoursBeforeEvents"))) or 0
            local tHoursBeforeEvents = math.max(0, configTimeBefore)
            local DaysBeforeAllowed = math.floor(tHoursBeforeEvents/24)
            local HoursBeforeAllowed = math.floor(tHoursBeforeEvents-(DaysBeforeAllowed*24))

            local GT = getGameTime()
            local currentDay = util.getWorldAgeDays()
            local currentHour = GT:getHour()

            local startDay, startTime = 0, 0
            local dayHoursSelection = {
                ["beforeAllowed"]={ d = DaysBeforeAllowed, h = HoursBeforeAllowed },
                ["current"]={ d = currentDay, h = currentHour },
                ["appliedDelay"]={ d = appliedDayDelay, h = appliedHourDelay }
            }

            for ID,dayHours in pairs(dayHoursSelection) do

                if dayHours.h >= 24 then
                    local dAdded = math.floor(dayHours.h/24)
                    dayHours.h = dayHours.h-(dAdded*24)
                    dayHours.d = dayHours.d+dAdded
                end

                if (dayHours.d > startDay) then
                    startDay = dayHours.d
                    startTime = dayHours.h
                elseif (dayHours.d == startDay) then
                    if (dayHours.h > startTime) then
                        startTime = dayHours.h
                    end
                end
            end

            local allowedPresets = config.fetchAllowedPresets()
            if _event.presetID=="RANDOM" then _event.presetID = allowedPresets[ZombRand(#allowedPresets)+1] end

            print("-- scheduleEvent: KP:".._event.EHE_SI_Key.."  presetConfig:"..tostring(_event.presetID).."  presetID:"..tostring(_event.presetID).. " cD:"..currentDay.." cH:"..currentHour)

            if not _event.presetID or _event.presetID=="NONE" then return end

            local preset = presetCore.PRESETS[_event.presetID]
            if (not preset) or preset.doNotListForStreamerIntegration==true then
                bridge.send(_player, "status", {status="REJECTED", reason=_event.EHE_SI_Key, viewer=_event.viewer})
                return
            end

            eHeliScheduler.new(startDay, startTime, _event.presetID, _event.EHE_SI_Target, _event.viewer, _player:getUsername())
            bridge.send(_player, "status", {status="SCHEDULED", presetID=_event.presetID, viewer=_event.viewer, day=startDay, hour=startTime})
        end
    end
end
Events.OnClientCommand.Add(onCommand)--/client/ to server