local eHelicopter = require("EHE_heliVariables.lua")
require("EHE_lightSystem.lua")
local pseudoSquare = require("EHE_pseudoSquare.lua")
local util = require("EHE_util.lua")
local targeting = require("EHE_targeting.lua")

local perception = {}

perception.nightStrength = 0.5
perception.denseFog = 0.5
perception.searchlightRadius = 5
perception.searchlightReach = 6
perception.minHeardRadius = 30
perception.maxHeardRadius = 2000
perception.hearingCooldown = 600


function perception.isNight()
	return getClimateManager():getNightStrength() > perception.nightStrength
end


function perception.isDark()
	return perception.isNight() or (getClimateManager():getFogIntensity() > perception.denseFog)
end


---@param player IsoPlayer
---@param square IsoGridSquare
function perception.showsLight(player, square)
	if player:getTorchStrength() > 0 then return true end

	local vehicle = player:getVehicle()
	if vehicle and vehicle:getHeadlightsOn() then return true end

	if square:haveFire() or square:hasAdjacentFireObject() then return true end

	local room = square:getRoom()
	if room then
		local lightSwitches = room:getLightSwitches()
		for i=0, lightSwitches:size()-1 do
			local lightSwitch = lightSwitches:get(i)
			if lightSwitch:isActivated() and lightSwitch:canSwitchLight() then return true end
		end
	end

	return false
end


---@param square IsoGridSquare
---@param curtainType IsoObjectType
function perception.curtainClosed(square, curtainType)
	local curtain = square and square:getCurtain(curtainType)
	return curtain and (not curtain:IsOpen())
end


---@param window IsoWindow
function perception.windowExposes(window)
	if (not window:isExterior()) or window:isBarricaded() then return false end
	local north = window:isNorth()
	if perception.curtainClosed(window:getSquare(), north and IsoObjectType.curtainN or IsoObjectType.curtainW) then return false end
	if perception.curtainClosed(window:getOppositeSquare(), north and IsoObjectType.curtainS or IsoObjectType.curtainE) then return false end
	return true
end


---@param square IsoGridSquare
function perception.exposedWindowNear(square)
	local room = square:getRoom()
	local x, y, z = square:getX(), square:getY(), square:getZ()
	for dx=-1, 2 do
		for dy=-1, 2 do
			local sq = getSquare(x+dx, y+dy, z)
			local window = sq and sq:getWindow()
			if window and perception.windowExposes(window) then
				local indoorSquare = window:getIndoorSquare()
				if (not room) or (indoorSquare and indoorSquare:getRoom() == room) then return true end
			end
		end
	end
	return false
end


---@param square IsoGridSquare
function perception.underTreeCover(square)
	local zoneType = square:getZoneType()
	if (zoneType == "Forest") or (zoneType == "DeepForest") then return true end

	local tree = square:getTree()
	if tree and tree:getSize() >= 3 then return true end

	local trees = 0
	local x, y = square:getX(), square:getY()
	for dx=-1, 1 do
		for dy=-1, 1 do
			local sq = getSquare(x+dx, y+dy, 0)
			if sq and sq:getTree() then trees = trees+1 end
		end
	end
	return trees >= 3
end


---@param player IsoPlayer
function perception.camouflage(player)
	local wornItems = player:getWornItems()
	local camo = 0
	for i=0, wornItems:size()-1 do
		local item = wornItems:getItemByIndex(i)
		local itemType = item and string.lower(item:getType())
		if itemType then
			if string.find(itemType, "ghillie", 1, true) then return 0.5 end
			if string.find(itemType, "camo", 1, true) then camo = camo+1 end
		end
	end
	if camo >= 2 then return 0.7 end
	return 1
end


---@param player IsoPlayer
function perception.stealth(player)
	local factor = 1
	if player:hasTrait(CharacterTrait.INCONSPICUOUS) then factor = factor*0.8 end
	if player:hasTrait(CharacterTrait.CONSPICUOUS) then factor = factor*1.25 end
	factor = factor*(1-(player:getPerkLevel(Perks.Sneak)*0.03))
	if player:isSneaking() then factor = factor*0.65 end
	if player:isRunning() or player:isSprinting() then
		factor = factor*1.25
	elseif not player:isPlayerMoving() then
		factor = factor*0.8
	end
	factor = factor*perception.camouflage(player)
	return math.max(0.2, factor)
end


---@param target IsoMovingObject
function eHelicopter:isInSearchlight(target)
	if not self.searchlightX or not self.searchlightY then return false end
	return IsoUtils.DistanceTo(self.searchlightX, self.searchlightY, target:getX(), target:getY()) <= perception.searchlightRadius
end


---@param target IsoObject|IsoGameCharacter|IsoGridSquare
---@param distance number
function eHelicopter:canSeeTarget(target, distance)
	if not target then return false end
	if not instanceof(target, "IsoPlayer") then return target:isOutside() end
	if target:isDead() or target:isInvisible() or target:isGhostMode() then return false end

	local square = target:getCurrentSquare()
	if not square or square:getZ() < 0 then return false end

	distance = distance or self:getDistanceToIsoObject(target)
	if not distance then return false end

	local sight = (self.attackDistance or 25)*2
	local inSearchlight = self:isInSearchlight(target)

	if not inSearchlight then
		if perception.isNight() then
			if perception.showsLight(target, square) then sight = sight*0.75 else sight = sight*0.25 end
		end
		sight = sight*(1-(getClimateManager():getFogIntensity()*0.6))
	end

	local vehicle = target:getVehicle()
	if vehicle and math.abs(vehicle:getCurrentSpeedKmHour()) > 5 then
		sight = sight*1.5
	else
		sight = sight*perception.stealth(target)
	end

	if not square:isOutside() then
		if vehicle or (not perception.exposedWindowNear(square)) then return false end
		sight = sight*0.5
	elseif (not vehicle) and perception.underTreeCover(square) then
		sight = sight*0.3
	end

	return distance <= sight
end


function eHelicopter:updateSearchlight(distToTarget)
	if (not self.searchlight) or self.crashing or (not perception.isDark()) then
		self.searchlightX, self.searchlightY = false, false
		return
	end

	local heliX, heliY = self:getXYZAsInt()
	if not heliX or not heliY then return end
	local x, y = heliX, heliY

	self.searchlightSweep = self.searchlightSweep+1
	local sweep = self.searchlightSweep

	if (not self.orbiting) and self.target and (self.target == self.trueTarget) and distToTarget and (distToTarget <= self.attackDistance*2) then
		x, y = self.target:getX(), self.target:getY()
	elseif self.orbiting then
		local centerX, centerY = self:getLastSeenXY()
		if self.lastSeenTarget == self.trueTarget and self:canSeeTarget(self.trueTarget) then
			x, y = centerX, centerY
		elseif centerX then
			local angle = sweep*0.04
			local reach = perception.searchlightReach*(1+math.sin(sweep*0.015))
			x, y = centerX+(math.cos(angle)*reach), centerY+(math.sin(angle)*reach)
		end
	else
		local headingX, headingY = 1, 0
		if self.lastMovement then headingX, headingY = util.Vector3GetX(self.lastMovement), util.Vector3GetY(self.lastMovement) end
		local angle = math.atan2(headingY, headingX)+(math.sin(sweep*0.05)*1.1)
		local reach = 8+(math.sin(sweep*0.11)*3)
		x, y = x+(math.cos(angle)*reach), y+(math.sin(angle)*reach)
	end
	local dx, dy = x-heliX, y-heliY
	local reach = math.sqrt((dx*dx)+(dy*dy))
	if reach > eventLightHandler.maxReach then
		x, y = heliX+(dx/reach*eventLightHandler.maxReach), heliY+(dy/reach*eventLightHandler.maxReach)
	end
	x, y = math.floor(x+0.5), math.floor(y+0.5)

	self.searchlightX, self.searchlightY = x, y
	eventLightHandler:setSearchlight(self.ID, x, y, heliX, heliY)
end


function eHelicopter:investigateSound(x, y, radius, timeStamp)
	if (not self.hearing) or self.crashing or (self.lastHeardTime > timeStamp) then return end
	if (self.state ~= "gotoTarget") and (self.state ~= "arrived") then return end
	if instanceof(self.trueTarget, "IsoGameCharacter") and (self.timeSinceLastSeenTarget+perception.hearingCooldown >= timeStamp) then return end

	local distance = self:getDistanceToXY(x, y)
	if (not distance) or (distance < 5) or (distance > radius*1.5) then return end
	if self.target and (IsoUtils.DistanceTo(self.target:getX(), self.target:getY(), x, y) <= self.attackDistance) then return end

	self.lastHeardTime = timeStamp+perception.hearingCooldown

	local square = getSquare(x, y, 0) or pseudoSquare:new(x, y, 0)
	self.trueTarget = square
	self.target = square
	if self.state == "arrived" then self.state = "gotoTarget" end
	self:setTargetPos()
	print(" -- EHE: "..self:heliToString().."  -heard sound: "..x..", "..y.." (radius:"..radius..")")
end


function perception.onWorldSound(x, y, z, radius, volume, source)
	if (radius < perception.minHeardRadius) or (radius >= perception.maxHeardRadius) then return end
	if source and instanceof(source, "IsoZombie") and (not targeting.npcStance(source)) then return end

	local timeStamp = getGametimeTimestamp()
	for _,heli in ipairs(eHelicopter.ALL_HELICOPTERS) do
		heli:investigateSound(x, y, radius, timeStamp)
	end
end


return perception
