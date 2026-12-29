local eHelicopter = require("EHE_heliVariables.lua")
local pseudoSquare = require("EHE_pseudoSquare.lua")
local weaponStats = require("EHE_weaponStats.lua")
local announcerCore = require("EHE_announcersCore.lua")
local presetCore = require("EHE_presetCore.lua")
local modData = require("EHE_globalModData.lua")
local util = require("EHE_util.lua")

local flightRecords = {}
flightRecords.resumed = false


local function recordTarget(target)
	if not target then return end
	local record = {x=math.floor(target:getX()), y=math.floor(target:getY())}
	if instanceof(target, "IsoPlayer") then record.username = target:getUsername() end
	return record
end


local function resolveTarget(record)
	if not record then return end
	if record.username then
		local livingPlayers = util.getActualLivingPlayers()
		for i=1, #livingPlayers do
			if livingPlayers[i]:getUsername() == record.username then return livingPlayers[i] end
		end
	end
	return getSquare(record.x, record.y, 0) or pseudoSquare:new(record.x, record.y, 0)
end


function flightRecords.save()
	if isClient() or (not flightRecords.resumed) then return end
	local globalModData = modData.get()
	if not globalModData then return end

	local records = {}
	for _,heli in ipairs(eHelicopter.ALL_HELICOPTERS) do
		local state = heli.state
		if state and (state ~= "unLaunched") and (state ~= "following") and (state ~= "crashed") then
			local x, y = heli:getXYZAsInt()
			if x and y then
				table.insert(records, {
					preset = heli.currentPresetID, x = x, y = y, state = state,
					hover = (type(heli.hoverOnTargetDuration) == "number") and heli.hoverOnTargetDuration or false,
					forceUnlaunchTime = heli.forceUnlaunchTime, crashing = heli.crashing, crashDist = heli.crashDist,
					dropPackages = (heli.dropPackages ~= false), dropItems = (heli.dropItems ~= false),
					target = recordTarget(heli.target), trueTarget = recordTarget(heli.trueTarget),
				})
			end
		end
	end
	globalModData.FlightRecords = records
end


function eHelicopter:resumeFlight(record)
	if not self.attackDistance then self.attackDistance = weaponStats.reach(self.weaponArray) end

	self.currentPosition = self.currentPosition or Vector3.new()
	self.currentPosition:set(record.x, record.y, self.height)

	self.trueTarget = resolveTarget(record.trueTarget) or self:findTarget(nil, "resume")
	self.target = resolveTarget(record.target) or self.trueTarget
	self:setTargetPos()
	self.preflightDistance = self:getDistanceToVector(self.targetPosition)

	self.state = record.state
	self.hoverOnTargetDuration = record.hover
	self.forceUnlaunchTime = record.forceUnlaunchTime
	self.crashing = record.crashing
	self.crashDist = record.crashDist
	if not record.dropPackages then self.dropPackages = false end
	if not record.dropItems then self.dropItems = false end

	if self.announcerVoice ~= false then announcerCore.chooseVoice(self) end
	self:playFlightSounds()

	print(" -- EHE: RESUMED: "..self:heliToString(true).." state:"..tostring(self.state))
end


function flightRecords.resume()
	if isClient() or flightRecords.resumed then return end
	local globalModData = modData.get()
	if not globalModData then return end
	local records = globalModData.FlightRecords
	if records and (#util.getActualLivingPlayers() <= 0) then return end
	flightRecords.resumed = true
	if not records then return end
	globalModData.FlightRecords = nil
	util.setDynamicGlobalXY()

	local worldAgeHours = getGameTime():getWorldAgeHours()
	for _,record in ipairs(records) do
		local expired = record.forceUnlaunchTime and (record.forceUnlaunchTime+4 <= worldAgeHours)
		if record.preset and presetCore.PRESETS[record.preset] and (not expired) then
			local heli = eHelicopter.getFreeHelicopter(record.preset)
			if heli then heli:resumeFlight(record) end
		end
	end
end


return flightRecords
