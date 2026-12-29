local eHelicopter = require("EHE_heliVariables.lua")
local pseudoSquare = require("EHE_pseudoSquare.lua")
local util = require("EHE_util.lua")

local targeting = {}

targeting.playerVisits = {}
targeting.visitMemoryHours = 12
targeting.visitRange = 75
targeting.spotCooldown = 600


---@param zombie IsoZombie
---@return string|nil "hostile" or "friendly" for NPCs, nil for regular zombies
function targeting.npcStance(zombie)
	if not BanditBrain or not BanditBrain.Get or not instanceof(zombie, "IsoZombie") then return end
	if not zombie:getVariableBoolean("Bandit") or zombie:getModData().isDeadBandit then return end
	local brain = BanditBrain.Get(zombie)
	if not brain then return end
	if brain.hostile or brain.hostileP then return "hostile" end
	return "friendly"
end


function eHelicopter:hostilePreferenceIncludes(typeName)
	local hostilePreference = self.hostilePreference
	if type(hostilePreference) == "table" then
		for i=1, #hostilePreference do if hostilePreference[i] == typeName then return true end end
		return false
	end
	return hostilePreference == typeName
end


function eHelicopter:tracksPlayers()
	if not self.hostilePreference then return true end
	return self:hostilePreferenceIncludes("IsoPlayer") or self:hostilePreferenceIncludes("IsoGameCharacter")
end


---@param player IsoPlayer
function targeting.registerVisit(player)
	if not instanceof(player, "IsoPlayer") then return end
	targeting.playerVisits[player:getUsername()] = getGameTime():getWorldAgeHours()
end


---@param target IsoObject|IsoGridSquare
---@return number weight multiplier for targets near players visited recently
function eHelicopter.visitWeight(target)
	local livingPlayers = util.getActualLivingPlayers()
	if #livingPlayers < 2 then return 1 end

	local worldAgeHours = getGameTime():getWorldAgeHours()
	for i=1, #livingPlayers do
		local player = livingPlayers[i]
		local visited = targeting.playerVisits[player:getUsername()]
		if visited and (worldAgeHours-visited <= targeting.visitMemoryHours) then
			if IsoUtils.DistanceTo(player:getX(), player:getY(), target:getX(), target:getY()) <= targeting.visitRange then return 0.5 end
		end
	end
	return 1
end


function eHelicopter:getLastSeenXY()
	if self.lastSeenX and (self.lastSeenTarget == self.trueTarget) then return self.lastSeenX, self.lastSeenY end
	if self.trueTarget then return self.trueTarget:getX(), self.trueTarget:getY() end
end


function eHelicopter:isOnOrbit()
	local centerX, centerY = self:getLastSeenXY()
	local heliX, heliY = self:getXYZAsInt()
	if not centerX or not heliX then return true end
	return IsoUtils.DistanceTo(heliX, heliY, centerX, centerY) <= self.orbitRadius*1.2
end


function eHelicopter:orbitTarget()
	local centerX, centerY = self:getLastSeenXY()
	local heliX, heliY = self:getXYZAsInt()
	if not centerX or not heliX then return false end

	local dx, dy = heliX-centerX, heliY-centerY
	local distance = math.sqrt((dx*dx)+(dy*dy))
	local angle = math.atan2(dy, dx)
	if distance > self.orbitRadius*1.2 then
		angle = angle+math.acos(self.orbitRadius/distance)
	else
		angle = angle+0.5
	end
	local x = math.floor(centerX+(math.cos(angle)*self.orbitRadius)+0.5)
	local y = math.floor(centerY+(math.sin(angle)*self.orbitRadius)+0.5)

	self.target = getSquare(x, y, 0) or pseudoSquare:new(x, y, 0)
	self:setTargetPos()
	return true
end


function eHelicopter:setNewTrueTarget(target)
	self.trueTarget = target
	self.target = target
	self:setTargetPos()
	targeting.registerVisit(target)
end


function eHelicopter:updatePlayerTargets(timeStamp)
	if (self.state ~= "gotoTarget") and (self.state ~= "arrived") then return end
	local livingPlayers = util.getActualLivingPlayers()

	if instanceof(self.trueTarget, "IsoPlayer") then
		local present = false
		for i=1, #livingPlayers do
			if livingPlayers[i] == self.trueTarget then present = true break end
		end

		if (not present) or self.trueTarget:isDead() then
			local closest, closestDistance = nil, self.attackDistance*4
			for i=1, #livingPlayers do
				local distance = self:getDistanceToIsoObject(livingPlayers[i])
				if distance and distance <= closestDistance then closest, closestDistance = livingPlayers[i], distance end
			end

			local lastX, lastY = self:getLastSeenXY()
			if not lastX then lastX, lastY = self:getXYZAsInt() end
			lastX, lastY = math.floor(lastX), math.floor(lastY)
			self:setNewTrueTarget(closest or getSquare(lastX, lastY, 0) or pseudoSquare:new(lastX, lastY, 0))
			print(" -- EHE: "..self:heliToString().."  -target left, switching to: "..tostring(self.trueTarget))
			return
		end
	end

	if (#livingPlayers < 2) or (not self:tracksPlayers()) then return end
	if instanceof(self.trueTarget, "IsoPlayer") and (self.timeSinceLastSeenTarget+targeting.spotCooldown >= timeStamp) then return end

	for i=1, #livingPlayers do
		local player = livingPlayers[i]
		if (player ~= self.trueTarget) and self:canSeeTarget(player) then
			self:setNewTrueTarget(player)
			print(" -- EHE: "..self:heliToString().."  -spotted another player: "..player:getUsername())
			return
		end
	end
end


return targeting
