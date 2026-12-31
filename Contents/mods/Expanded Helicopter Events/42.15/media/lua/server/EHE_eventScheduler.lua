local eHelicopter = require("EHE_heliCore.lua")
local modData = require("EHE_globalModData.lua")
local util = require("EHE_util.lua")
local presetCore = require("EHE_presetCore.lua")

local eHeliScheduler = {}


--- Could look into utilizing the fact that days are tracked in float
eHeliScheduler.lastTickHour = -1
function eHeliScheduler.OnHour()
	local gameTime = getGameTime()
	local currentHour = gameTime:getHour()
	if currentHour ~= eHeliScheduler.lastTickHour then
		eHeliScheduler.lastTickHour = currentHour
		eHeliScheduler.ScheduleNew()
		eHeliScheduler.Loop()
	end
end


-- parses through scheduled events and engages them
function eHeliScheduler.Loop()
	local gameTime = getGameTime()
	local globalModData = modData.get()
	local worldDay = math.floor(util.getWorldAgeDays())
	local currentHour = gameTime:getHour()
	local events = globalModData.EventsOnSchedule
	local expired = false

	for eventID, event in pairs(events) do
		local eventDay = math.floor(event.startDay)
		if event.triggered or (not presetCore.PRESETS[event.preset]) then
		elseif (eventDay < worldDay) or ((eventDay == worldDay) and (event.startTime < currentHour-2)) then
			event.triggered = true
			expired = true
		elseif (eventDay == worldDay) and (event.startTime <= currentHour) then
			print(" [EHE]: SCHEDULED-LAUNCH INFO:  ["..eventID.."] - day:"..tostring(event.startDay).." time:"..tostring(event.startTime).." id:"..tostring(event.preset).." done:"..tostring(event.triggered))
			eHeliScheduler.engage(eventID)
		end
	end

	if expired then triggerEvent("EHE_ServerModDataReady", false) end
end


---@param startDay number Day scheduled for start of this event
---@param startTime number Hour scheduled for the start of this event
---@param preset string Name of preset found in PRESETS
function eHeliScheduler.new(startDay, startTime, preset)
	if (not startDay) or (not startTime) then return end

	local newEvent = {["startDay"] = startDay, ["startTime"] = startTime, ["preset"] = preset, ["triggered"] = false}

	local globalModData = modData.get()
	table.insert(globalModData.EventsOnSchedule, newEvent)
	if not eHeliScheduler.prefilling then triggerEvent("EHE_ServerModDataReady", false) end
end


---@param ID number position in "EventsOnSchedule"
function eHeliScheduler.engage(ID)

	local globalModData = modData.get()
	local eHeliEvent = globalModData.EventsOnSchedule[ID]

	if not eHeliEvent or not eHeliEvent.preset then
		print("ERROR: scheduler given invalid event (preset:"..tostring(eHeliEvent and eHeliEvent.preset)..") - CLEARING")
		globalModData.EventsOnSchedule[ID] = nil
		triggerEvent("EHE_ServerModDataReady", false)
		return
	end

	local willFly,_ = util.weatherImpact()
	local foundTarget = eHelicopter:findTarget(nil, "eHeliEvent_engage")

	local frequencyDisabled = SandboxVars.ExpandedHeli["Frequency_"..eHeliEvent.preset]==1
	if frequencyDisabled then
		willFly = false
		eHeliEvent.triggered = true
	end

	print("[EHE] engage: preset="..tostring(eHeliEvent.preset).." willFly="..tostring(willFly).." foundTarget="..tostring(foundTarget~=nil))

	if willFly and foundTarget then
		local heli = eHelicopter.getFreeHelicopter(eHeliEvent.preset)
		if heli then
			eHeliEvent.triggered = true
			heli:launch(foundTarget)
			triggerEvent("EHE_ServerModDataReady", false)
		else
			print("[EHE] engage: no free helicopter available")
		end
	elseif not frequencyDisabled then
		local selectedPreset = presetCore.PRESETS[eHeliEvent.preset]
		local flightHours = (selectedPreset and selectedPreset.flightHours) or eHelicopter.flightHours
		local rawNewTime = eHeliEvent.startTime + 3

		if rawNewTime <= flightHours[2] then
			local wrappedNewTime = rawNewTime
			if rawNewTime >= 24 then
				wrappedNewTime = rawNewTime - 24
				eHeliEvent.startDay = eHeliEvent.startDay + 1
			end
			print("[EHE] engage: blocked - pushing startTime "..eHeliEvent.startTime.." -> "..wrappedNewTime.." (raw "..rawNewTime.." within flightHours ceiling "..flightHours[2]..")")
			eHeliEvent.startTime = wrappedNewTime
		else
			print("[EHE] engage: blocked - raw push "..rawNewTime.." exceeds flightHours ceiling "..flightHours[2].."; event expired")
			eHeliEvent.triggered = true
		end
		triggerEvent("EHE_ServerModDataReady", false)
	end
end


eHeliScheduler.eventsForScheduling = nil

function eHeliScheduler.setEventsForScheduling()
	if not eHeliScheduler.eventsForScheduling then
		eHeliScheduler.eventsForScheduling = {}
		for presetID, presetVars in pairs(presetCore.PRESETS) do
			local forScheduling = presetVars.forScheduling

			if forScheduling then
				if SandboxVars.ExpandedHeli.AirRaidSirenEvent==false and presetID=="air_raid" then forScheduling = false end
				local presetFreq = SandboxVars.ExpandedHeli["Frequency_"..presetID]
				if presetFreq and presetFreq==1 then forScheduling = false end
			end

			if forScheduling then table.insert(eHeliScheduler.eventsForScheduling, presetID) end
		end
		print("[EHE] eventsForScheduling built: "..#eHeliScheduler.eventsForScheduling.." presets")
	end
end


function eHeliScheduler.getLastScheduledApocDay()
	local globalModData = modData.get()
	if globalModData.ScheduledThroughApocDay then return globalModData.ScheduledThroughApocDay end
	local daysBeforeApoc = globalModData.DaysBeforeApoc or 0
	local lastEventDay = nil
	for _, event in pairs(globalModData.EventsOnSchedule) do
		local apocDay = daysBeforeApoc + event.startDay
		if not lastEventDay or apocDay > lastEventDay then
			lastEventDay = apocDay
		end
	end
	return lastEventDay
end


---@param fromApocDay number start of range in apoc days (inclusive)
---@param toApocDay number end of range in apoc days (inclusive)
function eHeliScheduler.prefillSchedule(fromApocDay, toApocDay)
	local globalModData = modData.get()
	local daysBeforeApoc = globalModData.DaysBeforeApoc or 0
	local startApocDay = math.max(math.floor(fromApocDay), math.floor(daysBeforeApoc + util.getWorldAgeDays()))

	print("[EHE] prefillSchedule: filling apocDays "..startApocDay.." to "..toApocDay)

	eHeliScheduler.prefilling = true
	for apocDay = startApocDay, toApocDay do
		local simDay = apocDay - daysBeforeApoc
		for hr = 1, 24 do
			eHeliScheduler.ScheduleNew(simDay, hr, nil, true)
		end
	end
	eHeliScheduler.prefilling = false

	globalModData.ScheduledThroughApocDay = math.max(globalModData.ScheduledThroughApocDay or 0, toApocDay)
	triggerEvent("EHE_ServerModDataReady", false)
	print("[EHE] prefillSchedule: complete. toApocDay="..toApocDay)
end


function eHeliScheduler.OnGameStart()
	local globalModData = modData.get()
	eHeliScheduler.setEventsForScheduling()
	globalModData.DaysBeforeApoc = globalModData.DaysBeforeApoc or util.getDaysSinceApoc()
	globalModData.DayOfLastCrash = globalModData.DayOfLastCrash or util.getWorldAgeDays()
	if not globalModData.EventsOnSchedule then
		globalModData.EventsOnSchedule = {}
	end

	local lastScheduledApocDay = eHeliScheduler.getLastScheduledApocDay()
	globalModData.ScheduledThroughApocDay = lastScheduledApocDay

	local pendingEvents = {}
	for _, event in pairs(globalModData.EventsOnSchedule) do
		if not event.triggered then table.insert(pendingEvents, event) end
	end
	globalModData.EventsOnSchedule = pendingEvents

	local startDay = SandboxVars.ExpandedHeli.StartDay or 0
	local duration = SandboxVars.ExpandedHeli.SchedulerDuration or 90
	local daysBeforeApoc = math.floor(globalModData.DaysBeforeApoc or 0)
	local targetEnd = daysBeforeApoc + startDay + duration

	print("[EHE] OnGameStart: lastScheduledApocDay="..tostring(lastScheduledApocDay).." targetEnd="..targetEnd.." worldAge="..tostring(util.getWorldAgeDays()))

	if (not lastScheduledApocDay) or (lastScheduledApocDay < targetEnd) then
		print("[EHE] OnGameStart: schedule incomplete, prefilling")
		local fromApocDay = daysBeforeApoc + startDay
		if lastScheduledApocDay then fromApocDay = math.max(fromApocDay, lastScheduledApocDay + 1) end
		eHeliScheduler.prefillSchedule(fromApocDay, targetEnd)
	else
		print("[EHE] OnGameStart: schedule up to date")
	end

	triggerEvent("EHE_ServerModDataReady", false)
end



---@param targetDate table table of numbers: 1=month, 2=day
---@param expectedDates table table of dates (like above)
function eHeliScheduler.processSchedulerDates(targetDate, expectedDates)

	if (type(targetDate)~="table") or (type(expectedDates)~="table") or (#targetDate<=0) or (#expectedDates<=0) then
		return false
	end

	local targetMonth = targetDate[1]
	local targetDay = targetDate[2] or 1

	local expectedDateMIN = expectedDates[1]
	local MIN_month
	local MIN_day
	if expectedDateMIN and type(expectedDateMIN)=="table" then
		MIN_month = expectedDateMIN[1]
		MIN_day = expectedDateMIN[2]
	end

	local expectedDateMAX = expectedDates[2]
	local MAX_month
	local MAX_day
	if expectedDateMAX and type(expectedDateMAX)=="table" then
		MAX_month = expectedDateMAX[1]
		MAX_day = expectedDateMAX[2]
	end

	if not expectedDateMAX then
		if (MIN_month==targetMonth) and ((not MIN_day) or (MIN_day==targetDay)) then
			return true
		end
	else
		local target = (targetMonth*100)+targetDay
		local min = (MIN_month*100)+(MIN_day or 1)
		local max = (MAX_month*100)+(MAX_day or 31)
		if min <= max then
			return (target >= min) and (target <= max)
		end
		return (target >= min) or (target <= max)
	end
	return false
end


function eHeliScheduler.determineContinuation()
	local continueMode = SandboxVars.ExpandedHeli.ContinueSchedulingEvents
	-- 1=No, 2=All, 3=Late-Game

	local oldContinue = SandboxVars.ExpandedHeli.ContinueScheduling~=nil
	if oldContinue then
		continueMode = oldContinue==true and 2 or 1
		SandboxVars.ExpandedHeli.ContinueScheduling = nil
	end

	local oldContinueLG = SandboxVars.ExpandedHeli.ContinueSchedulingLateGameOnly~=nil
	if oldContinueLG then
		continueMode = oldContinueLG==true and 3 or 1
		SandboxVars.ExpandedHeli.ContinueSchedulingLateGameOnly = nil
	end

	if oldContinue or oldContinueLG then
		SandboxVars.ExpandedHeli.ContinueSchedulingEvents = continueMode
	end

	return continueMode>1, continueMode>=3
end


function eHeliScheduler.FreqDictionary(freqID)
	local freqIDtoActual = {
		[1] = 0, -- Never
		[2] = 1, -- Rare
		[3] = 2, -- Uncommon
		[4] = 3, -- Common
		[5] = 4, -- Frequent
		[6] = 50, -- Insane
	}
	return freqIDtoActual[freqID] or 2
end


function eHeliScheduler.isTapering(presetSettings, daysIntoApoc)
	local startDay = eHelicopter.fetchStartDayAndCutOffDay(presetSettings)
	for _,raw in pairs({presetSettings.schedulingFactor, presetSettings.eventSpawnWeight}) do
		if type(raw)=="table" and raw[4] and (daysIntoApoc-startDay < raw[4]) then return true end
	end
	return false
end


function eHeliScheduler.ScheduleNew(currentDay, currentHour, freqOverride, noPrint)
	local gameTime = getGameTime()
	local globalModData = modData.get()
	local continueScheduling, csLateGameOnly = eHeliScheduler.determineContinuation()

	if not currentDay then
		local lastScheduledApocDay = eHeliScheduler.getLastScheduledApocDay()
		if lastScheduledApocDay then
			local duration = SandboxVars.ExpandedHeli.SchedulerDuration or 90
			local daysBeforeApoc = globalModData.DaysBeforeApoc or 0
			local startDay = SandboxVars.ExpandedHeli.StartDay or 0
			local daysIntoApoc = daysBeforeApoc + util.getWorldAgeDays()
			local schedulerEndApocDay = daysBeforeApoc + startDay + duration
			local referenceDay = math.max(lastScheduledApocDay, schedulerEndApocDay)
			local extensionThreshold = referenceDay - duration * 0.5
			if continueScheduling and daysIntoApoc >= extensionThreshold then
				print("[EHE] ScheduleNew: extending schedule by "..duration.." days")
				eHeliScheduler.prefillSchedule(lastScheduledApocDay + 1, lastScheduledApocDay + duration)
			end
			return
		end
	end

	currentDay = math.floor(currentDay or util.getWorldAgeDays())
	currentHour = currentHour or gameTime:getHour()
	local daysIntoApoc = (globalModData.DaysBeforeApoc or 0) + currentDay

	local eventIDsScheduled = {}
	for _, event in pairs(globalModData.EventsOnSchedule) do
		if not event.triggered and event.startDay == currentDay then
			eventIDsScheduled[event.preset] = true
		end
	end

	local schedulerStartDay = SandboxVars.ExpandedHeli.StartDay or 0
	local schedulerDuration = SandboxVars.ExpandedHeli.SchedulerDuration or 90

	if not ((continueScheduling or (daysIntoApoc <= (schedulerStartDay+schedulerDuration))) and (daysIntoApoc >= schedulerStartDay)) then
		if not noPrint then print("[EHE] ScheduleNew: day "..currentDay.." outside scheduling window") end
		return
	end

	local options = {}

	eHeliScheduler.setEventsForScheduling()

	if #eHeliScheduler.eventsForScheduling <= 0 then print("[EHE] ScheduleNew: no schedulable events found") return end

	for _, presetID in pairs(eHeliScheduler.eventsForScheduling) do

		local presetSettings = presetCore.PRESETS[presetID]
		if presetSettings and eHelicopter and ((not eventIDsScheduled[presetID]) or eHeliScheduler.isTapering(presetSettings, daysIntoApoc)) then

			local sfRaw = presetSettings.schedulingFactor or eHelicopter.schedulingFactor
			local schedulingFactor = type(sfRaw)=="table" and (sfRaw[1] or 1) or (sfRaw or 1)
			local startDay, cutOffDay = eHelicopter.fetchStartDayAndCutOffDay(presetSettings)
			local specialDatesObserved = presetSettings.eventSpecialDates or eHelicopter.eventSpecialDates
			local specialDatesInRange = false
			if specialDatesObserved then
				if specialDatesObserved.inGameDates then
					local currentInGameDate = {gameTime:getMonth()+1, gameTime:getDayPlusOne()}
					if eHeliScheduler.processSchedulerDates(currentInGameDate, specialDatesObserved.inGameDates) == true then
						specialDatesInRange = true
					end
				end
				if specialDatesObserved.systemDates then
					local osDate = os.date("*t")
					local currentSystemDate = {osDate.month, osDate.day}
					if eHeliScheduler.processSchedulerDates(currentSystemDate, specialDatesObserved.systemDates) == true then
						specialDatesInRange = true
					end
				end
			end


			local presetFreqID = SandboxVars.ExpandedHeli["Frequency_"..presetID]
			local freq = eHeliScheduler.FreqDictionary(presetFreqID)

			freq = freqOverride or freq

			local probabilityDenominator = ((10-freq)*2500)
			probabilityDenominator = probabilityDenominator + (1000*(daysIntoApoc/SandboxVars.ExpandedHeli.SchedulerDuration))

			local eventAvailable = false
			local dayInRange = ((daysIntoApoc >= startDay) and (daysIntoApoc <= cutOffDay))
			local startDayValid = daysIntoApoc >= startDay
			local notIgnore = not presetSettings.ignoreContinueScheduling
			local contScheduleValid = (continueScheduling==true and ((not csLateGameOnly) or (csLateGameOnly and cutOffDay>=SandboxVars.ExpandedHeli.SchedulerDuration)))

			if dayInRange then
				eventAvailable = true
			elseif (startDayValid and notIgnore and contScheduleValid) then
				eventAvailable = true
			end

			if (specialDatesObserved and (not specialDatesInRange)) then eventAvailable = false end

			if eventAvailable then
				local wRaw = presetSettings.eventSpawnWeight or eHelicopter.eventSpawnWeight
				local baseWeight = type(wRaw)=="table" and (wRaw[1] or 10) or (wRaw or 10)
				local wDropOff = type(wRaw)=="table" and wRaw[2] or nil
				local wMin = type(wRaw)=="table" and (wRaw[3] or 1) or 1
				local sfDropOff = type(sfRaw)=="table" and sfRaw[2] or nil
				local sfMin = type(sfRaw)=="table" and (sfRaw[3] or 1) or 1

				local progress = (cutOffDay > startDay) and math.max(0, math.min(1, (daysIntoApoc-startDay)/(cutOffDay-startDay))) or 0
				local sfProgress = type(sfRaw)=="table" and sfRaw[4] and math.max(0, math.min(1, (daysIntoApoc-startDay)/sfRaw[4])) or progress
				local wProgress = type(wRaw)=="table" and wRaw[4] and math.max(0, math.min(1, (daysIntoApoc-startDay)/wRaw[4])) or progress

				if sfDropOff then
					schedulingFactor = math.max(schedulingFactor - schedulingFactor*sfDropOff*sfProgress, sfMin)
				end

				local probabilityNumerator = math.floor((freq*schedulingFactor) + 0.5)

				local weight = baseWeight
				if wDropOff then
					weight = math.max(baseWeight - baseWeight*wDropOff*wProgress, wMin)
				end
				weight = math.floor(weight * freq + 0.5)

				for i=1, weight do
					if (ZombRand(probabilityDenominator) <= probabilityNumerator) then
						table.insert(options, presetID)
					end
				end
			end
		end
	end

	--[[DEBUG]
	local options_tally = {}
	for kk,vv in pairs(options) do if options_tally[vv] then options_tally[vv] = options_tally[vv]+1 else options_tally[vv] = 1 end end
	local options_string
	for kk,vv in pairs(options_tally) do
		if not options_string then options_string = " --- EHE:Options: "
		end options_string = options_string..tostring(kk).." "..tostring(vv)..", "
	end if options_string then print(options_string) end
	--]]

	local selectedPresetID = options[ZombRand(#options)+1]
	if not noPrint then
		print("[EHE] ScheduleNew day="..currentDay.." options="..#options.." selected="..tostring(selectedPresetID))
	end

	if selectedPresetID and (selectedPresetID ~= false) then

		local selectedFreq = SandboxVars.ExpandedHeli["Frequency_"..selectedPresetID]
		local insane = (freqOverride or selectedFreq) == 6
		local selectedPreset = presetCore.PRESETS[selectedPresetID]
		local flightHours = selectedPreset.flightHours or eHelicopter.flightHours
		local startDay, cutOffDay = eHelicopter.fetchStartDayAndCutOffDay(selectedPreset)
		local iterations = insane and 10 or 1
		local latestStartDay

		for i=1, iterations do
			local dayOffsets = eHeliScheduler.isTapering(selectedPreset, daysIntoApoc) and {0} or {0,0,0,1,1,2,2}
			local dayOffset = dayOffsets[ZombRand(#dayOffsets)+1]

			local nextStartDay = math.min(currentDay+dayOffset, cutOffDay)
			local startTime = ZombRand(flightHours[1], flightHours[2]+1)
			if startTime >= 24 then startTime = startTime-24 end

			if not noPrint then print(" -Scheduled: "..selectedPresetID.." [Day:"..nextStartDay.." Time:"..startTime.."]") end

			latestStartDay = math.max(nextStartDay, (latestStartDay or 0))

			eHeliScheduler.new(math.floor(nextStartDay), startTime, selectedPresetID)
		end

		if latestStartDay then
			local pushVanillaDay = math.max(gameTime:getHelicopterDay1(), latestStartDay+30)
			gameTime:setHelicopterDay(pushVanillaDay)
		end
	end
end

return eHeliScheduler