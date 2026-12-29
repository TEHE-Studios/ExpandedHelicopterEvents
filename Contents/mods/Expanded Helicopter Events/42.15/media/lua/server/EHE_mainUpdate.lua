local eHelicopter = require("EHE_heliCore.lua")
require("EHE_shadowSystem.lua")
local eventMarkerHandler = require("EHE_eventMarkerHandler.lua")
local eventSoundHandler = require("EHE_sounds.lua")
local heatMap = require("EHE_heatMap.lua")
local pseudoSquare = require("EHE_pseudoSquare.lua")
local announcerCore = require("EHE_announcersCore.lua")
local util = require("EHE_util.lua")
require("EHE_perception.lua")
local targeting = require("EHE_targeting.lua")


function eHelicopter:updateEvent()
	if self.state == "following" or self.state == "unLaunched" then return end

	if (self.state == "arrived" or self.state == "gotoTarget") and (self.state ~= "goHome") then

		local relativeHeatMapCell = self.target and heatMap.getObjectRelativeHeatMapCell(self.target)
		local hottestCell = heatMap.getHottestCell()

		local hotterTargetAvailable = false
		if self.targetIntensityThreshold and hottestCell and relativeHeatMapCell then
			if (relativeHeatMapCell.heatLevel*self.targetIntensityThreshold < hottestCell.heatLevel) then
				hotterTargetAvailable = true
			end
		end

		if (not self.target) or (not self.trueTarget) or hotterTargetAvailable then


			self.trueTarget = self:findTarget(self.attackDistance*4, "update")
			self.target = self.trueTarget
			self:setTargetPos()
			return
		end
	end

	local timeStampMS = getGametimeTimestamp()
	local thatIsCloseEnough = ((self.topSpeedFactor*self.speed)*tonumber(math.max(1, getGameSpeed())))+4
	self:updatePlayerTargets(timeStampMS)
	local distanceToTrueTarget = self:getDistanceToIsoObject(self.trueTarget)

	--if trueTarget is within range
	if self.state ~= "goHome" and distanceToTrueTarget and (distanceToTrueTarget <= (self.attackDistance*4)) then
		--if trueTarget is outside then sync targets
		if self:canSeeTarget(self.trueTarget, distanceToTrueTarget) then
			if (distanceToTrueTarget <= self.attackDistance*2) then
				if (self.target ~= self.trueTarget) and (not self.orbiting) then
					self.target = self.trueTarget
					targeting.registerVisit(self.trueTarget)
					eventSoundHandler:playEventSound(self, "foundTarget")
					--[[DEBUG]] print(" -- EHE: "..self:heliToString().."  -found target outside: "..tostring(self.target))
				end
				self.lastSeenTarget, self.lastSeenX, self.lastSeenY = self.trueTarget, self.trueTarget:getX(), self.trueTarget:getY()
				self.timeSinceLastSeenTarget = timeStampMS
			end
		else
			--prevent constantly changing targets during roaming
			if (self.timeSinceLastRoamed < timeStampMS) then
				self.timeSinceLastRoamed = timeStampMS+1000 --10 seconds

				--random offset used for roaming
				local offset = 30
				if self.attackDistance then offset = (self.attackDistance*3) end
				
				if self.crashing then
					offset = math.floor(offset*(ZombRand(13,26)/10))
				end
				local randOffset = {-offset,offset}

				local lastX, lastY = self:getLastSeenXY()
				local tx = lastX
				--50% chance to offset x
				if ZombRand(1,101) <= 50 then
					--pick from randOffset, 50% negative or positive
					tx = tx+randOffset[ZombRand(1,#randOffset+1)]
				end
				local ty = lastY
				--50% chance to offset y
				if ZombRand(1,101) <= 50 then
					--pick from randOffset, 50% negative or positive
					ty = ty+randOffset[ZombRand(1,#randOffset+1)]
				end
				--set target to square from calculated offset
				local square = getSquare(tx,ty,0) or pseudoSquare:new(tx, ty, 0)
				if square then
					self.target = square
					--[[DEBUG]] print(" -- EHE: "..self:heliToString().."  -roaming + set target to random square")
				else
					--[[DEBUG]] print(" -- EHE: WARN: "..self:heliToString().."  -roaming + no square set!")
				end
			end
		end

	--[[
		--if trueTarget is not a gridSquare and timeSinceLastSeenTarget exceeds searchForTargetDuration set trueTarget to current target
		if self.state == "arrived" and (not instanceof(self.trueTarget, "IsoGridSquare")) and (self.timeSinceLastSeenTarget+self.searchForTargetDuration < timeStampMS) then
			self.trueTarget = self.target
			eventSoundHandler:playEventSound(self, "lostTarget")
			--[DEBUG] print("EHE: "..self:heliToString().."  -lost target")
		end
	--]]

		if self.state == "arrived" and self.hoverOnTargetDuration and (self.timeSinceLastSeenTarget+self.searchForTargetDuration < timeStampMS) then
			local newTarget = self:findTarget(self.attackDistance*4, "retrackTarget")

			if newTarget and (not instanceof(newTarget, "IsoGridSquare")) then
				--[[DEBUG]] print(" -- EHE: "..self:heliToString().."  -found new target: "..tostring(newTarget))
				self.trueTarget = newTarget
			end

			--look again later
			local timeInterval = self.searchForTargetDuration/5
			--Remove this time from hover-time
			if type(self.hoverOnTargetDuration)=="number" and self.hoverOnTargetDuration>0 then
				self.hoverOnTargetDuration = self.hoverOnTargetDuration-math.max(10,(timeInterval/100))
				if self.hoverOnTargetDuration <= 0 then
					self.hoverOnTargetDuration = false
				end
			end
			self.timeSinceLastSeenTarget = timeStampMS+timeInterval
		end
	end

	self:setTargetPos()
	local distToTarget = self:getDistanceToIsoObject(self.target)


	if self.crashing and distToTarget then
		self.crashDist = self.crashDist or ZombRand(100,200)

		if (distToTarget <= self.crashDist*1.75) then
			if not self.cutFlightSound then
				self.cutFlightSound = true
				eventSoundHandler:playEventSound(self,"flightSound", nil, false, true)
			end

			if (distToTarget <= self.crashDist) then
				if self:crash() then
					--[[DEBUG]] print(" - EHE: crash: dist:"..math.floor(distToTarget).." ("..self.crashDist..")")
					return
				end
			end
		end
	end


	if type(self.forceUnlaunchTime) == "number" then
		local worldAgeHours = getGameTime():getWorldAgeHours()

		if self.state ~= "goHome" then
			if self.forceUnlaunchTime <= worldAgeHours then
				--[[DEBUG]] print(" - EHE: "..self:heliToString().." Forced Go-Home Time: "..self.forceUnlaunchTime)
				self:goHome()
			end
		elseif self.state == "goHome" then
			if self.forceUnlaunchTime+4 <= worldAgeHours then
				--[[DEBUG]] print(" - EHE: "..self:heliToString().." ERR: Forcing Unlaunch: "..self.forceUnlaunchTime)
				self:unlaunch()
				return
			end
		end
	end

	local preventMovement = false

	if (self.state == "gotoTarget") then

		if self.orbitRadius and (type(self.hoverOnTargetDuration)=="number") and (self.hoverOnTargetDuration>0) and (distToTarget <= self.orbitRadius*3) then
			self.orbiting = true
		end

		if (distToTarget <= (thatIsCloseEnough)) or self.orbiting then
			self.state = "arrived"
			if self.addedFunctionsToEvents then
				local eventFunction = self.addedFunctionsToEvents["OnArrive"]
				if eventFunction then eventFunction(self, self.target) end
			end
		end

		if (distToTarget >= (thatIsCloseEnough*1.5) and distToTarget <= (thatIsCloseEnough*10)) then
			if self.addedFunctionsToEvents then
				local eventFunction = self.addedFunctionsToEvents["OnApproach"]
				if eventFunction then eventFunction(self, self.target) end
			end
		end

	end

	--if (self.state == "arrived" or self.state == "gotoTarget") and (distToTarget <= thatIsCloseEnough*1.5) then
	if self.state == "arrived" then
		if self.hoverOnTargetDuration~=false and type(self.hoverOnTargetDuration)=="number" and self.hoverOnTargetDuration>0 then
			if (distToTarget > math.max(1.6,thatIsCloseEnough/2)) and (not self.orbiting) then
				self.state = "gotoTarget"
			else
				eventSoundHandler:playEventSound(self, "hoverOverTarget", nil, true)
				if self.addedFunctionsToEvents then
					local eventFunction = self.addedFunctionsToEvents["OnHover"]
					if eventFunction then eventFunction(self, self.target) end
				end
				--[DEBUG]] if getDebug() then print("hovering near target: "..tostring(self.hoverOnTargetDuration).." "..self:heliToString()) end

				if (not self.orbiting) or self:isOnOrbit() then
					self.hoverOnTargetDuration = self.hoverOnTargetDuration-math.max(10,(10*math.max(1, getGameSpeed())))
					if self.hoverOnTargetDuration <= 0 then self.hoverOnTargetDuration = false end
				end
				if self.orbitRadius and self:orbitTarget() then self.orbiting = true else preventMovement=true end
			end
		else

			local debugTargetText = " "..tostring(self.trueTarget)
			if self.trueTarget then
				if instanceof(self.trueTarget, "IsoPlayer") then debugTargetText = " ("..self.trueTarget:getFullName()..")" end
				self:hoverAndFlyOverReport(" - FLEW-OVER: "..debugTargetText)
			end

			self.orbiting = false
			eventSoundHandler:playEventSound(self, "hoverOverTarget",nil, nil, true)
			eventSoundHandler:playEventSound(self, "flyOverTarget")

			if self.addedFunctionsToEvents then
				local eventFunction = self.addedFunctionsToEvents["OnFlyaway"]
				if eventFunction then eventFunction(self) end
			end
			self:goHome()
		end
	end

	local lockOn = true
	if (self.state ~= "gotoTarget") and (not self.orbiting) then lockOn = false end

	--if it's ok to move do so, and update the shadow's position
	if not preventMovement then self:move(lockOn, true) end

	if self.eventMarkerIcon ~= false then
		local hX, hY, _ = self:getXYZAsInt()
		eventMarkerHandler.setOrUpdate("HELI"..self.ID, self.eventMarkerIcon, 101, hX, hY, self.markerColor)
	end

	if self.announcerVoice and (not self.crashing) and distToTarget and (distToTarget <= thatIsCloseEnough*1000) then announcerCore.announce(self) end

	self:updateSubFunctions(thatIsCloseEnough, distToTarget, timeStampMS)
	for heli,offsets in pairs(self.formationFollowingHelis) do
		---@type eHelicopter
		local followingHeli = heli
		if followingHeli then followingHeli:updateSubFunctions(thatIsCloseEnough, distToTarget, timeStampMS) end
	end

	if not self:isInBounds() then self:unlaunch() end
end


function eHelicopter:addFlightNoise()
	if self.flightVolume <= 0 then return end
	self.flightNoiseDelay = self.flightNoiseDelay - 1
	if self.flightNoiseDelay > 0 then return end
	self.flightNoiseDelay = ZombRand(18, 91)

	local heliX, heliY = self:getXYZAsInt()
	if not heliX or not heliY then return end

	local volumeFactor = 1
	local soundSquare = getSquare(heliX, heliY, 0)
	local zoneType = soundSquare and soundSquare:getZoneType()
	if zoneType and ((zoneType == "Forest") or (zoneType == "DeepForest")) then volumeFactor = 0.75 end

	local radius, volume = math.min(500, (self.flightVolume*2)*volumeFactor), math.min(500, self.flightVolume*volumeFactor)
	getWorldSoundManager():addSound(nil, heliX, heliY, 0, radius, volume, true, 20, 5)

	if soundSquare then util.triggerCarAlarms(heliX, heliY, self.flightVolume*0.3, 20) end
end


function eHelicopter:updateSubFunctions(thatIsCloseEnough, distToTarget, timeStampMS)
	self:addFlightNoise()
	local currentSquare = self:getIsoGridSquare()
	if not currentSquare then return end
	--Wake up (Wake up) / Grab a brush and put a little make-up
	local livingPlayers = util.getActualLivingPlayers()
	for i=1, #livingPlayers do
		---@type IsoGameCharacter p
		local p = livingPlayers[i]
		if p:getSleepingTabletEffect() < 2000 then
			local distanceImpact = self.flightVolume*0.5
			if not p:isOutside() then
				distanceImpact = distanceImpact/2
			end

			if self:getDistanceToIsoObject(p) < distanceImpact then
				if isServer() then
					sendServerCommand(p, "flyOver", "wakeUp", {})
				else
					p:forceAwake()
				end
			end
		end

		if (not isServer()) and (not self.stoppedFastForward) and (not p:isAsleep()) and getGameSpeed() > 1 then
			local hearingDistance = self.flightVolume
			if not p:isOutside() then hearingDistance = hearingDistance/2 end
			if self:getDistanceToIsoObject(p) < hearingDistance then
				setGameSpeed(1)
				self.stoppedFastForward = true
			end
		end
	end

	eventSoundHandler:checkEventSounds(self)

	if thatIsCloseEnough and distToTarget then
		--drop carpackage
		local packageDropRange = ZombRand(75, 150)
		local packageDropRateChance = ZombRand(101) <= ((distToTarget/packageDropRange)*100)+10
		if self.dropPackages and packageDropRateChance and (distToTarget <= packageDropRange) then
			local drop = self:dropCarePackage()
			if drop then
				if self.hoverOnTargetDuration and self.hoverOnTargetDuration~=false and self.hoverOnTargetDuration>0 then
					self.trueTarget = currentSquare
					self:setTargetPos()
				end
			else
				if self.hoverOnTargetDuration ~= false then
					self.hoverOnTargetDuration = false
				end
			end
		end

		--drop items
		local itemDropRange = math.min(225,ZombRand(175,thatIsCloseEnough*225))
		if self.dropItems and (distToTarget <= itemDropRange) then
			local dropChance = ((itemDropRange-distToTarget)/itemDropRange)*10
			self:tryToDropItem(dropChance)
		end
	end

	--shadow
	if self.shadow==true then
		eventShadowHandler:setShadowPos(self.ID, self.shadowTexture, currentSquare:getX(),currentSquare:getY(),currentSquare:getZ())
	end

	self:updateSearchlight(distToTarget)

	if self.flightVolume>0 then
		local volumeFactor = 1

		local heliX, heliY = currentSquare:getX(), currentSquare:getY()

		if instanceof(currentSquare, "IsoGridSquare") then
			local soundSquare = getSquare(heliX, heliY, 0)
			local zoneType = soundSquare and soundSquare:getZoneType()
			if zoneType and ((zoneType == "Forest") or (zoneType == "DeepForest")) then volumeFactor = 0.75 end
		end

		local radius, volume = (self.flightVolume*2)*volumeFactor, self.flightVolume*volumeFactor
		local sound = getWorldSoundManager():addSound(getPlayer(), heliX, heliY, 0, radius, volume, true, 20, 5)
	end

	if self.hostilePreference and (not self.crashing) then
		self:lookForHostiles(self.hostilePreference)
	end
end


local lastUpdateAllHelicopters = 0
local function updateAllHelicopters()
	lastUpdateAllHelicopters = lastUpdateAllHelicopters + getGameTime():getMultiplier()
	if (lastUpdateAllHelicopters >= 5) then
		lastUpdateAllHelicopters = 0

		for i=1, #eHelicopter.ALL_HELICOPTERS do
			---@type eHelicopter heli
			local heli = eHelicopter.ALL_HELICOPTERS[i]

			if heli and heli.state and (not (heli.state == "unLaunched")) and (not (heli.state == "following")) then
				if not heli.updateEvent then print("ERR: updateAllHelicopters: heli.update not accessible. heli:"..tostring(heli)) return end
				heli:updateEvent()
			end
		end
	end
end

if not isClient() then
	Events.OnTick.Add(updateAllHelicopters)
end