local isoRangeScan = require("EHE_IsoRangeScan.lua")
local flareSystem = require("EHE_flares.lua")
local eventSoundHandler = require("EHE_sounds.lua")
local pseudoSquare = require("EHE_pseudoSquare.lua")
local announcerCore = require("EHE_announcersCore.lua")
local util = require("EHE_util.lua")
local modData = require("EHE_globalModData.lua")
local heatMap = require("EHE_heatMap.lua")
local presetCore = require("EHE_presetCore.lua")
local eventMarkerHandler = require("EHE_eventMarkerHandler.lua")
local eHelicopter = require("EHE_heliVariables.lua")
local weaponStats = require("EHE_weaponStats.lua")
local targeting = require("EHE_targeting.lua")

eHelicopter.ALL_HELICOPTERS = {}

local function copyTable(t)
	local copy = {}
	for k, v in pairs(t) do copy[k] = v end
	return copy
end

function eHelicopter.getFreeHelicopter(preset)
	local heli = setmetatable({}, {__index = eHelicopter})
	for k, v in pairs(eHelicopter.initialVars) do
		heli[k] = type(v) == "table" and copyTable(v) or v
	end
	for k, v in pairs(eHelicopter.temporaryVariables) do
		heli[k] = type(v) == "table" and copyTable(v) or v
	end
	table.insert(eHelicopter.ALL_HELICOPTERS, heli)
	heli.ID = #eHelicopter.ALL_HELICOPTERS
	if preset then
		heli:loadPreset(preset)
	end
	return heli
end


---@param tableToLoadFrom table
function eHelicopter:loadVarsFrom(tableToLoadFrom, DEBUG_ID)
	if not tableToLoadFrom then return end
	for var, value in pairs(tableToLoadFrom) do
		local ignore = ((var=="presetProgression") or (var=="presetRandomSelection") or (var=="inherit"))
		if not ignore then
			if type(value) == "table" then
				self[var] = presetCore.recursiveTableCopy(value)
			else
				self[var] = value
			end
		end
	end
end


function eHelicopter:randomSelectPreset(preset)
	local selection = preset.presetRandomSelection
	local pool = {}

	for key, entry in ipairs(selection) do
		if type(entry) == "string" then
			local id = entry
			local iterations = 1
			local next = selection[key+1]
			if type(next) == "number" then
				iterations = next
			end
			for i=1, iterations do
				table.insert(pool, id)
			end
		end
	end

	local choice = pool[ZombRand(#pool)+1]

	if not choice then
		print(" -- ERR: No choice selected in randomSelectPreset")
		return preset
	end

	print(" -- randomSelectPreset:   pool size: "..#pool.."   choice: "..choice)
	return presetCore.PRESETS[choice]
end


function eHelicopter:progressionSelectPreset(preset)
	local pp = preset.presetProgression
	if not pp then return end

	local globalModData = modData.get()
	local DaysSinceApoc = globalModData.DaysBeforeApoc + util.getWorldAgeDays()
	local startDay, cutOffDay = eHelicopter.fetchStartDayAndCutOffDay(preset)
	if not cutOffDay or cutOffDay <= 0 then return end

	local DaysOverCutOff = DaysSinceApoc / cutOffDay
	local presetIDTmp
	for pID, pCutOff in pairs(pp) do
		if pCutOff <= DaysOverCutOff then
			if (not presetIDTmp) or (pCutOff > pp[presetIDTmp]) then
				presetIDTmp = pID
			end
		end
	end

	if presetIDTmp then
		print(" -- progressionSelectPreset:  selection: "..presetIDTmp)
		return presetCore.PRESETS[presetIDTmp]
	end
end


function eHelicopter:recursivePresetCheck(preset, iteration, recursiveID)
	iteration = iteration or 0
	self:loadVarsFrom(preset, "presetLoad:"..tostring(recursiveID))

	if preset.presetRandomSelection then
		local randSelect = self:randomSelectPreset(preset)
		if not randSelect then
			print("ERROR: Preset:",preset," failed `randomSelectPreset`.")
		else
			preset = randSelect
			local presetID
			for id, vars in pairs(presetCore.PRESETS) do
				if vars == preset then presetID = id end
			end
			self:loadVarsFrom(preset, "-- presetRand:"..tostring(presetID))
		end
	end

	if preset.presetProgression then
		local progressSelect = self:progressionSelectPreset(preset)
		if not progressSelect then
			print("ERROR: Preset:",preset," failed `progressionSelectPreset`.")
		else
			preset = progressSelect
			local presetID
			for id, vars in pairs(presetCore.PRESETS) do
				if vars == preset then presetID = id end
			end
			self:loadVarsFrom(preset, "-- presetProg:"..tostring(presetID))
		end
	end

	if not preset then print("ERROR: recursivePresetCheck failed : preset became nil.") return end

	if (preset.presetProgression or preset.presetRandomSelection) and (iteration < 4) then
		local presetID
		for id, vars in pairs(presetCore.PRESETS) do
			if vars == preset then presetID = id end
		end
		return self:recursivePresetCheck(preset, iteration+1, presetID)
	end

	if iteration > 0 then print("-- EHE: ERR: progression/selection: high recursive iteration: "..tostring(iteration)) end

	return preset
end


---@param ID string
function eHelicopter:loadPreset(ID)
	if not ID then return end

	local preset = presetCore.PRESETS[ID]
	local masterID = ID

	if not preset then return end

	self:loadVarsFrom(eHelicopter.initialVars, "initialVars")
	if preset.inherit then
		for k, inheritedPresetID in pairs(preset.inherit) do
			local presetFound = presetCore.PRESETS[inheritedPresetID]
			if presetFound then
				self:loadVarsFrom(presetFound, "presetInherited")
			end
		end
	end
	preset = self:recursivePresetCheck(preset, nil, masterID)
	self:loadVarsFrom(eHelicopter.temporaryVariables, "temporaryVars")
	for id, vars in pairs(presetCore.PRESETS) do
		if vars == preset then ID = id end
	end
	self.currentPresetID = ID
	self.masterPresetID = masterID
end


---returns heli's ID and preset; optionally: returns location's x and y
---@param location boolean return x and y coords with ID and preset
function eHelicopter:heliToString(location)

	local selfIDPresetState = self.ID.." ("..self.currentPresetID..") ["..tostring(self.state).."]"
	local returnString = "HELI "

	if self==eHelicopter then
		returnString = returnString.." SYSTEM"
	else
		returnString = returnString..selfIDPresetState
	end

	if location then
		local h_x, h_y, _ = self:getXYZAsInt()
		if h_x and h_y then
			returnString = returnString.." (x:"..h_x..", y:"..h_y..")"
		else
			returnString = returnString.." (x:?, y:?)"
		end
	end
	return returnString
end


function eHelicopter:hoverAndFlyOverReport(STATE)
	if self.trueTarget and self.trueTarget:getClass() and self.target and self.target:getClass() then

		local additionalDebug = ""
		if getDebug() then
			if self.trueTarget then additionalDebug = " tT:"..self.trueTarget:getClass():getSimpleName() end
			if self.target then additionalDebug = additionalDebug.." t:"..self.target:getClass():getSimpleName() end
		end

		print(" - "..self:heliToString(true).." "..STATE..additionalDebug)
	end
end


--- Debug: Reports helicopter's useful variables -- note: this will flood your output
function eHelicopter:Report(aiming, dampen)
	---@type eHelicopter heli
	local report = " a:"..tostring(aiming).." d:"..tostring(dampen).." "
	print(" > "..self:heliToString(true))
	print("   TARGET: (x:"..util.Vector3GetX(self.targetPosition)..", y:"..util.Vector3GetY(self.targetPosition)..")")
	print("   (dist: "..self:getDistanceToVector(self.target).."  "..report)
	print("-----------------------------------------------------------------")
end


---Initialize Position
---@param targetedPlayer IsoMovingObject | IsoPlayer | IsoGameCharacter
---@param randomEdge boolean true = uses random edge, false = prefers closer edge
function eHelicopter:initPos(targetedPlayer, randomEdge, initX, initY)

	if not targetedPlayer then
		return
	end

	util.setDynamicGlobalXY()

	--player's location
	local tpX = targetedPlayer:getX()
	local tpY = targetedPlayer:getY()

	--assign a random spawn point for the helicopter within a radius from the player
	--these values are being clamped to not go passed MIN_XY/MAX edges
	local offset = 500
	initX = initX or ZombRand(math.max(util.eheBounds.MIN_X, tpX-offset), math.min(util.eheBounds.MAX_X, tpX+offset)+1)
	initY = initY or ZombRand(math.max(util.eheBounds.MIN_Y, tpY-offset), math.min(util.eheBounds.MAX_Y, tpY+offset)+1)

	self.currentPosition = self.currentPosition or Vector3.new()

	if randomEdge then
		local initPosXY = {initX, initY}
		local minMax = {util.eheBounds.MIN_X, util.eheBounds.MIN_Y, util.eheBounds.MAX_X, util.eheBounds.MAX_Y}

		--pick X=1 or Y=2 position
		local randXYEdge = ZombRand(1, #initPosXY+1)

		--pick min=1,2 or max=3,4 (50% to be max)
		local randXYMinMax = randXYEdge
		if ZombRand(101) <= 50 then
			randXYMinMax = randXYMinMax+2
		end

		--[DEBUG]] print(" -- EHE: randomEdge:true; randXYEdge: "..randXYEdge.." randXYMinMax: "..randXYMinMax)
		--this sets either [1] or [2] of initPosXY as [1] through [4] of minMax
		initPosXY[randXYEdge] = minMax[randXYMinMax]

		self.currentPosition:set(initPosXY[1], initPosXY[2], self.height)
		return
	end

	--Looks for the closest edge to initX and initY to modify it to be along either util.eheBounds.MIN_X/Y/MAX_X/Y
	--differences between initX and util.eheBounds.MIN_X/Y/MAX_X/Y edge values
	local xDiffToMin = math.abs(initX-util.eheBounds.MIN_X)
	local xDiffToMax = math.abs(initX-util.eheBounds.MAX_X)
	local yDiffToMin = math.abs(initY-util.eheBounds.MIN_Y)
	local yDiffToMax = math.abs(initY-util.eheBounds.MAX_Y)
	--this list uses x/yDifftoMin/Max's values as keys storing their respective corresponding edges
	local xyDiffCorrespondingEdge = {[xDiffToMin]=util.eheBounds.MIN_X, [xDiffToMax]=util.eheBounds.MAX_X, [yDiffToMin]=util.eheBounds.MIN_Y, [yDiffToMax]=util.eheBounds.MAX_Y}
	--get the smallest of the four differences
	local smallestDiff = math.min(xDiffToMin,xDiffToMax,yDiffToMin,yDiffToMax)

	--if the smallest is a X local var then set initX to the closer edge
	if (smallestDiff == xDiffToMin) or (smallestDiff == xDiffToMax) then
		initX = xyDiffCorrespondingEdge[smallestDiff]
	else
		--otherwise, set initY to the closer edge
		initY = xyDiffCorrespondingEdge[smallestDiff]
	end

	self.currentPosition:set(initX, initY, self.height)
end


---@return number, number, number XYZ of eHelicopter
function eHelicopter:getXYZAsInt()
	if not self.currentPosition then return end

	local ehX = math.floor(util.Vector3GetX(self.currentPosition) + 0.5)
	local ehY = math.floor(util.Vector3GetY(self.currentPosition) + 0.5)
	local ehZ = self.height

	return ehX, ehY, ehZ
end


---@return IsoGridSquare of eHelicopter
function eHelicopter:getIsoGridSquare()
	local ehX, ehY, _ = self:getXYZAsInt()
	if not ehX or not ehY then return end
	local square = getSquare(ehX, ehY, 0)
	return square
end


---@return IsoGridSquare|table square or pseudoSquare (table) of eHelicopter
function eHelicopter:getIsoGridOrPseudoSquare()
	local ehX, ehY, _ = self:getXYZAsInt()
	if not ehX or not ehY then return end
	local square = getSquare(ehX, ehY, 0) or pseudoSquare:new(ehX, ehY, 0)
	return square
end


---@return boolean
function eHelicopter:isInBounds()
	local h_x, h_y, _ = self:getXYZAsInt()

	if h_x and h_y and h_x < util.eheBounds.MAX_X+1 and h_x > util.eheBounds.MIN_X-1 and h_y < util.eheBounds.MAX_Y+1 and h_y > util.eheBounds.MIN_Y-1 then
		return true
	end

	if self.state == "following" then
		--Ignore followers being out of bounds
		return true
	end
	
	--[[DEBUG]] print("- EHE: OUT OF BOUNDS: "..self:heliToString(true))
	return false
end


---@param x number
---@param y number
---@return number
function eHelicopter:getDistanceToXY(x,y)
	if (not x) or (not y) or (not self.currentPosition) then print("ERR: getDistanceToIsoObject: no x/y or no currentPosition "..tostring(x).."/"..tostring(y).." "..tostring(self.currentPosition)) return end

	local a = x - util.Vector3GetX(self.currentPosition)
	local b = y - util.Vector3GetY(self.currentPosition)

	return math.sqrt((a*a)+(b*b))
end


---@param vector Vector3
---@return number
function eHelicopter:getDistanceToVector(vector)
	if not vector then print("ERR: getDistanceToVector: no vector or no currentPosition") return end
	local x, y = util.Vector3GetX(vector), util.Vector3GetY(vector)
	if not x or not y then print("ERR: getDistanceToVector: vector cannot produce x/y") return end
	return self:getDistanceToXY(x,y)
end


---@param object IsoObject
---@return number
function eHelicopter:getDistanceToIsoObject(object)
	if not object then print("ERR: getDistanceToIsoObject: no object or no currentPosition") return end
	if not object.getX or not object.getY then print("ERR: getDistanceToIsoObject: "..tostring(object).." does not have getX/getY") return end
	return self:getDistanceToXY(object:getX(),object:getY())
end


---@param movement Vector3
---@return Vector3
function eHelicopter:dampen(movement)
	if self.state == "crashed" or self.state == "unLaunched" then
		return
	end
	self:setTargetPos()

	if not self.targetPosition or not self.preflightDistance then
		return movement
	end

	--finds the fraction of distance to target and preflight distance to target
	local distanceCompare = self:getDistanceToVector(self.targetPosition) / self.preflightDistance
	--clamp with a max of self.topSpeedFactor and min of 0.1 (10%) is applied to the fraction
	local dampenFactor = math.max(self.topSpeedFactor, math.min(0.025, distanceCompare))
	--this will slow-down/speed-up eHelicopter the closer/farther it is to the target
	local x_movement = util.Vector3GetX(movement) * dampenFactor
	local y_movement = util.Vector3GetY(movement) * dampenFactor

	return movement:set(x_movement,y_movement,self.height)
end


---Sets targetPosition (Vector3) to match target (IsoObject)
function eHelicopter:setTargetPos()
	if not self.target then return end

	local tx, ty, tz = self.target:getX(), self.target:getY(), 0

	if not self.targetPosition then
		self.targetPosition = Vector3.new(tx, ty, tz)
	else
		self.targetPosition:set(tx, ty, tz)
	end
end


---Aim eHelicopter at it's defined target
---@return Vector3
function eHelicopter:aimAtTarget()

	self:setTargetPos()

	if not self.targetPosition or not self.currentPosition then
		return
	end

	local movement_x = util.Vector3GetX(self.targetPosition) - util.Vector3GetX(self.currentPosition)
	local movement_y = util.Vector3GetY(self.targetPosition) - util.Vector3GetY(self.currentPosition)

	--difference between target's and current's x/y
	---@type Vector3 local_movement
	local local_movement = Vector3.new(movement_x,movement_y,0)
	--normalize (shrink) the difference
	local_movement:normalize()
	--multiply the difference based on speed
	local_movement:setLength(self.speed)

	return local_movement
end


---@param heliX number
---@param heliY number
function eHelicopter:updatePosition(heliX, heliY)
	--The actual movement occurs here when the modified `velocity` is added to `self.currentPosition`
	if self.currentPosition then self.currentPosition:set(heliX, heliY, self.height) end
	eventSoundHandler:updatePos(self,heliX,heliY)
end


---@param re_aim boolean recalculate angle to target
---@param dampen boolean adjust speed based on distance to target
function eHelicopter:move(re_aim, dampen)
	if self.state == "crashed" or self.state == "unLaunched" then return end

	---@type Vector3
	local velocity

	if not self.lastMovement then re_aim = true end

	local storedSpeed = self.speed
	--if there's targets
	if #self.hostilesToFireOn > 3 then
		--slow speed down while shooting
		self.speed = math.max(self.speed*0.5, self.speed/#self.hostilesToFireOn)
	end

	if re_aim then
		velocity = self:aimAtTarget()

		if not self.lastMovement then
			self.lastMovement = Vector3.new(velocity)
		else
			self.lastMovement:set(velocity)
		end

	else
		velocity = self.lastMovement:clone()
	end

	if dampen then velocity = self:dampen(velocity) end

	--restore speed
	self.speed = storedSpeed

	--account for sped up time
	local timeSpeed = math.max(1, getGameSpeed())

	local v_x = util.Vector3GetX(self.currentPosition)+(util.Vector3GetX(velocity)*timeSpeed)
	local v_y = util.Vector3GetY(self.currentPosition)+(util.Vector3GetY(velocity)*timeSpeed)

	self:updatePosition(v_x, v_y)

	for heli,offsets in pairs(self.formationFollowingHelis) do
		---@type eHelicopter
		local followingHeli = heli
		if followingHeli then followingHeli:updatePosition(v_x+offsets[1], v_y+offsets[2]) end
	end
	--self:Report(re_aim, dampen)
end


---@param character IsoGameCharacter
function eHelicopter:findAlternativeTarget(character)
	if not character then
		return false
	end
	local newTargets = {}
	local fractalCenters = isoRangeScan.getIsoRange(character, 1, 50)
	local cellChecked = {}

	for _,square in pairs(fractalCenters) do
		---@type IsoCell
		local cellOfFC = square:getCell()
		if cellOfFC then
			local cellID = cellOfFC and cellOfFC:getWorldX().."_"..cellOfFC:getWorldY()
			if (not cellChecked[cellID]) then
				cellChecked[cellID] = true
				---target zombies instead
				if #newTargets <= 0 then
					local zombies = cellOfFC:getZombieList()
					if zombies then
						local zombiesSize = zombies:size()
						if zombiesSize > 0 then
							table.insert(newTargets,zombies:get(ZombRand(zombiesSize)))
						end
					end
				end
			end
		end
	end

	if (#newTargets > 0) then
		local newTarget = newTargets[ZombRand(#newTargets)+1]
		return newTarget
	end

	local x, y = character:getX(), character:getY()

	local xOffset = ZombRand(55,80)
	local yOffset = ZombRand(55,80)

	if ZombRand(101) <= 50 then xOffset=0-xOffset end
	if ZombRand(101) <= 50 then yOffset=0-yOffset end

	local square = getSquare(x+xOffset, y+yOffset, 0) or pseudoSquare:new(x+xOffset, y+yOffset, 0)
	if square then return square end

	return false
end


---@param range number
function eHelicopter:findTarget(range, DEBUGID)

	local weightedTargetList = {}
	local maxWeight = 15

	local targetPool = {}

	heatMap.sortCellsByHeat()
	local cellsSize = #heatMap.cellsIDs
	if cellsSize > 0 then
		for i=1, #heatMap.cellsIDs do
			local heatCell = heatMap.cells[heatMap.cellsIDs[i]]
			---weigh list by hottest to coldest
			local cSquare = getSquare(heatCell.centerX,heatCell.centerY,0) or pseudoSquare:new(heatCell.centerX, heatCell.centerY, 0)
			if cSquare and ( (not range) or (range and self:getDistanceToIsoObject(cSquare) <= range) ) then
				for n=0, (cellsSize-i)+1 do table.insert(targetPool, cSquare) end
			end
		end
	end

	local hp = self.hostilePreference
	local function hostilePreferenceIncludes(typeName)
		if type(hp) == "table" then
			for i=1, #hp do if hp[i] == typeName then return true end end
			return false
		end
		return hp == typeName
	end

	if hostilePreferenceIncludes("IsoAnimal") then
		local animals = getCell():getAnimals()
		local animalsSize = animals:size()
		for n = 1, math.min(10, animalsSize) do
			local animal = animals:get(ZombRand(animalsSize))
			if animal and not animal:isDead() then
				table.insert(targetPool, animal)
			end
		end
	end

	if hostilePreferenceIncludes("IsoZombie") then
		local zombieList = getCell():getZombieList()
		if zombieList then
			local zombiesSize = zombieList:size()
			for n = 1, math.min(10, zombiesSize) do
				local z = zombieList:get(ZombRand(zombiesSize))
				if z and not z:isDead() then
					table.insert(targetPool, z)
				end
			end
		end
	end

	if #targetPool <= 0 and (not hostilePreferenceIncludes("IsoZombie")) and (not hostilePreferenceIncludes("IsoAnimal")) then
		local livingPlayers = util.getActualLivingPlayers()
		for i=1, #livingPlayers do
			table.insert(targetPool, livingPlayers[i])
		end
	end
	
	local flareSquares = {}
	for _,flare in pairs(flareSystem.activeObjects) do
		if flare then
			local flareSquare = flareSystem.getFlareOuterMostSquare(flare)
			if flareSquare then
				flareSquares[flareSquare] = true
				table.insert(targetPool, flareSquare)
			end
		end
	end

	for _,target in pairs(targetPool) do
		---@type IsoPlayer|IsoGameCharacter|IsoMovingObject|InventoryItem|IsoWorldInventoryObject
		local potentialTarget = target
		--[DEBUG]] print(" -- EHE: Potential Target:".." = "..tostring(p))
		if potentialTarget and ((not range) or (self:getDistanceToIsoObject(potentialTarget) <= range)) then

			local iterations = 7
			---@type IsoGridSquare
			local pSquare

			local hottestCell = heatMap.getHottestCell()
			if (not hottestCell and instanceof(potentialTarget, "IsoPlayer")) or instanceof(potentialTarget, "IsoGridSquare")
					or instanceof(potentialTarget, "IsoZombie") or instanceof(potentialTarget, "IsoAnimal") then
				pSquare = getSquare(potentialTarget:getX(), potentialTarget:getY(), 0)
			end

			if pSquare then
				local zone = pSquare:getZone()
				local zoneType = zone and zone:getType()
				--[[DEBUG]] local DEBUGzoneID = "<none>"
				if zoneType then
					--[[DEBUG]] DEBUGzoneID = zoneType
					if (zoneType == "DeepForest") then
						iterations = 3
					elseif (zoneType == "Forest" or zoneType == "Vegitation") then
						iterations = 4
					elseif (zoneType == "FarmLand") then
						iterations = 5
					elseif (zoneType == "Farm") then
						iterations = 6
					elseif (zoneType == "TrailerPark" or zoneType == "Nav") then
						iterations = 9
					elseif (zoneType == "TownZone") then
						iterations = 10
					end
				end

				local zombieIntensity = zone and zone:getZombieDensity()
				if zombieIntensity then iterations = iterations * (zombieIntensity/100) end
				iterations = iterations * eHelicopter.visitWeight(potentialTarget)

				if instanceof(potentialTarget, "IsoPlayer") then
					local pCar = potentialTarget:getVehicle()
					if potentialTarget:isOutside() and (not pCar or (pCar and pCar:getCurrentSpeedKmHour()>0)) then iterations = math.floor(iterations*1.3) end
					if pCar and pCar:getCurrentSpeedKmHour()>0 then iterations = math.floor(iterations*(1+(pCar:getCurrentSpeedKmHour()/100))) end
					local targetSquare = getSquare(potentialTarget:getX(), potentialTarget:getY(), 0)
					if (targetSquare:getTree()) then iterations = math.floor(iterations*0.66) end
				end

				if flareSquares[potentialTarget] then
					if potentialTarget:isOutside() then
						iterations = iterations*5
					else
						iterations = 0
					end
				end

				for _=1, maxWeight do
					if iterations > 0 then
						iterations = iterations-1
						table.insert(weightedTargetList, potentialTarget)
					else
						local altTarget = self:findAlternativeTarget(pSquare)
						if altTarget then
							table.insert(weightedTargetList, altTarget)
						end
					end
				end
			end
		end
	end

	--really convoluted printout method that counts repeated targets accordingly
	--[[DEBUG if getDebug() then
		local DEBUGallTargets = {}
		for _,target in pairs(weightPlayersList) do
			if instanceof(target, "IsoPlayer") then
				local knownTarget =  DEBUGallTargets[target:getFullName()]
				if knownTarget then DEBUGallTargets[target:getFullName()] = DEBUGallTargets[target:getFullName()]+1
				else DEBUGallTargets[target:getFullName()] = 1 end
			elseif instanceof(target, "IsoZombie") then
				local zombieAlreadyTargeted = DEBUGallTargets["z"]
				if zombieAlreadyTargeted then DEBUGallTargets["z"] = DEBUGallTargets["z"]+1
				else DEBUGallTargets["z"] = 1 end
			else
				local unknownTarget =  DEBUGallTargets[tostring(target)]
				if unknownTarget then DEBUGallTargets[tostring(target)] = DEBUGallTargets[tostring(target)]+1
				else DEBUGallTargets[tostring(target)] = 1 end
			end
		end

		for targetID,numberOf in pairs(DEBUGallTargets) do
			DEBUGallTargetsText = DEBUGallTargetsText.."["..targetID.." x"..numberOf.."] "
		end

	end --]]


	local target
	if #weightedTargetList then target = weightedTargetList[ZombRand(1, #weightedTargetList+1)] end

	if not target then
		target = self:grabRandomSquareNearby(range)
		if not target and self~=eHelicopter then
			self:goHome()
			print(" ------ HELI "..self:heliToString().." - ERROR: unable to find square: going home.")
			return
		end
	end

	return target
end


---@param range number
function eHelicopter:grabRandomSquareNearby(range)
	range = range or 25
	local x,y,z = self:getXYZAsInt()

	if not x or not y or not z then
		return
	end

	local xShift = ZombRand(range/2, range+1)+1
	local yShift = ZombRand(range/2, range+1)+1

	if ZombRand(101) >= 50 then
		xShift = 0-xShift
	end
	if ZombRand(101) >= 50 then
		yShift = 0-yShift
	end

	local square =  getSquare(x+xShift,y+yShift, 0) or pseudoSquare:new(x+xShift, y+yShift, 0)

	return square
end


function eHelicopter:formationInit()

	if not self.formationIDs then
		return
	end

	local h_x, h_y, _ = self:getXYZAsInt()

	local formationSize = 0
	--parse formationIDs for formation info, strings are IDs, following numbers are assumed values -- use false for skipped values
	for key,value in pairs(self.formationIDs) do

		if (type(value) == "string") and presetCore.PRESETS[value] then

			--The chance this extra heli is spawned
			local chance = self.formationIDs[key+1] or 100
			--If the next entry in the list is a number consider it to be a chance, otherwise use 100%
			if type(chance) ~= "number" then
				chance = 100
			end

			local xyPosOffset = self.formationIDs[key+2] or {6, 12}
			--checks if entry 2 spaces after string (ID) is a table,
			if ((type(xyPosOffset) ~= "table")) or (#xyPosOffset < 2) or ((type(xyPosOffset[1]) ~= "number")) or ((type(xyPosOffset[2]) ~= "number")) then
				--fills in offsets is not enough or incorrect entries are present
				xyPosOffset = {6, 12}
			end

			--if new heli is spawned
			if (ZombRand(101) <= chance) then
				--track formation's current size
				formationSize = formationSize+1
				--multiply offset by formation size
				local heliX = ZombRand(xyPosOffset[1]*formationSize,xyPosOffset[2]*formationSize)
				local heliY = ZombRand(xyPosOffset[1]*formationSize,xyPosOffset[2]*formationSize)

				if (ZombRand(101) <= 50) then
					heliX = 0-heliX
				end
				if (ZombRand(101) <= 50) then
					heliY = 0-heliY
				end
				
				local newHeli = eHelicopter.getFreeHelicopter(value)
				newHeli.state = "following"
				newHeli.currentPosition = newHeli.currentPosition or Vector3.new()
				newHeli.currentPosition:set(h_x, h_y, newHeli.height)
				self.formationFollowingHelis[newHeli] = {heliX,heliY}
			end

		end
	end
end




function eHelicopter:applyCrashChance(applyEnvironmentalCrashChance)
	local globalModData = modData.get()
	--increase crash chance as the apocalypse goes on
	local startDay, cutOffDay = eHelicopter.fetchStartDayAndCutOffDay(self)
	local eventFrequency = SandboxVars.ExpandedHeli["Frequency_"..self.masterPresetID] or 2

	--[DEBUG]] print("EHE: DEBUG: Crash Chance Freq: "..self.masterPresetID)

	if not cutOffDay then
		return
	end

	local crashChance = self.addedCrashChance
	applyEnvironmentalCrashChance = applyEnvironmentalCrashChance or true

	if applyEnvironmentalCrashChance then
		local _, weatherImpact = util.weatherImpact()
		local daysIntoApoc = globalModData.DaysBeforeApoc+util.getWorldAgeDays()
		local apocImpact = (daysIntoApoc/cutOffDay)/20
		local dayOfLastCrash = globalModData.DayOfLastCrash
		local crashDayCap = 28
		local daysSinceCrashImpact = ((util.getWorldAgeDays()-dayOfLastCrash)/crashDayCap)/2

		crashChance = self.addedCrashChance+((weatherImpact+apocImpact+daysSinceCrashImpact)*100)
		crashChance = math.min(100,math.floor(crashChance))
		crashChance = crashChance/(eventFrequency/3)

		--[DEBUG]] print(" ---- cutOffDay:"..cutOffDay.." | daysIntoApoc:"..daysIntoApoc .. " | apocImpact:"..apocImpact.." | weatherImpact:"..weatherImpact)
		--[DEBUG]] print(" ---- dayOfLastCrash:"..dayOfLastCrash.." | daysSinceCrashImpact:"..math.floor(daysSinceCrashImpact))
	end

	local crashChanceMulti = SandboxVars.ExpandedHeli.CrashChanceMulti or 1
	crashChance = crashChance * crashChanceMulti

	if self.crashType and (not self.crashing) and (ZombRand(0,501) <= crashChance) then
		self.crashing = true
	end
	----[[DEBUG]] print(" --- "..self:heliToString().." crashChance:"..crashChance.." crashing:"..tostring(self.crashing))
end


function eHelicopter:playFlightSounds()

	eventSoundHandler:playEventSound(self,"flightSound", nil, true)

	if self.squareOfOrigin then eventSoundHandler:playEventSound(self,"soundAtEventOrigin", self.squareOfOrigin, true, false) end

	if self.formationFollowingHelis then
		for heli,_ in pairs(self.formationFollowingHelis) do
			---@type eHelicopter
			local followingHeli = heli
			if followingHeli then
				local randSoundDelay = ZombRand(5,15)
				if self.squareOfOrigin then
					eventSoundHandler:playEventSound(followingHeli, "soundAtEventOrigin", self.squareOfOrigin, true, false, randSoundDelay)
				end
				eventSoundHandler:playEventSound(followingHeli, "flightSound", nil, true, false, randSoundDelay)
			end
		end
	end
end
																																																							local function eHelicopter_check() local m, lCF = nil, getCoroutineCallframeStack(getCurrentCoroutine(),0) local fD = lCF ~= nil and lCF and getFilenameOfCallframe(lCF) m = fD and getModInfo(fD:match("(.-)media/")) local wID, mID = m and m:getWorkshopID(), m and m:getId() if wID then local workshopIDHashed, expected = "", "gekelhjedf" for i=1, #wID do workshopIDHashed=workshopIDHashed..string.char(wID:sub(i,i)+100) end if expected~=workshopIDHashed then if isClient() then getCore():quitToDesktop() else toggleModActive(m, false) end EHE_VERSION_CHECK = {wID, mID} end end end Events.OnGameBoot.Add(eHelicopter_check)
																																																																																																																																								--OG:fhiljgegji --BE:gekelhjedf

---@param targetedObject IsoGridSquare | IsoMovingObject | IsoPlayer | IsoGameCharacter random player if blank
function eHelicopter:launch(targetedObject,blockCrashing)

	if not self.attackDistance then self.attackDistance = weaponStats.reach(self.weaponArray) end

	if not targetedObject then
		targetedObject = self:findTarget(nil, "launch")
		self.target = targetedObject
	else
		--sets target to a square near the player so that the heli doesn't necessarily head straight for the player
		local targetOffset = ZombRand(15,25)
		local tpX = targetedObject:getX()+ZombRand(0-targetOffset,targetOffset)
		local tpY = targetedObject:getY()+ZombRand(0-targetOffset,targetOffset)
		local square = getSquare(tpX, tpY, 0) or pseudoSquare:new(tpX, tpY, 0)
		if square then self.target = square end
		--self.target = pseudoSquare:new(tpX, tpY, 0)
	end

	if targetedObject then
		local info = instanceof(targetedObject, "IsoGameCharacter") and (targetedObject:getFullName()) or (targetedObject:getX()..", "..targetedObject:getY())
		print(" -- Target: "..tostring(targetedObject)..": "..info)
	end

	--maintain trueTarget
	self.trueTarget = targetedObject
	targeting.registerVisit(targetedObject)
	--setTargetPos is a vector format of self.target
	self:setTargetPos()

	self:initPos(self.target, self.randomEdgeStart)
	self.preflightDistance = self:getDistanceToVector(self.targetPosition)

	--TODO: Confirm formations work in MP
	--self:formationInit()
	self.squareOfOrigin = self:getIsoGridOrPseudoSquare()
	self:playFlightSounds()
	
	if self.hoverOnTargetDuration and type(self.hoverOnTargetDuration) == "table" then
		if #self.hoverOnTargetDuration >= 2 then
			self.hoverOnTargetDuration = ZombRand(self.hoverOnTargetDuration[1],self.hoverOnTargetDuration[2])
		else
			print(" -- EHE: ERROR: "..self:heliToString().." -- hoverOnTargetDuration is table with less than 2 entries - nulling hover time.")
			self.hoverOnTargetDuration = false
		end
	end

	if self.announcerVoice ~= false then
		announcerCore.chooseVoice(self)
	end

	self.state = "gotoTarget"

	if not blockCrashing then
		self:applyCrashChance()
	end

	for heli,_ in pairs(self.formationFollowingHelis) do
		---@type eHelicopter
		local followingHeli = heli
		if followingHeli then
			followingHeli.attackDistance = self.attackDistance
			if not blockCrashing then
				followingHeli:applyCrashChance()
			end
		end
	end

	self.forceUnlaunchTime = getGameTime():getWorldAgeHours()+2

	if self.addedFunctionsToEvents then
		local eventFunction = self.addedFunctionsToEvents["OnLaunch"]
		if eventFunction then eventFunction(self) end
	end

	print(" -- EHE: LAUNCH: "..self:heliToString()..
			" day:"..util.getWorldAgeDays()..
			" hour:"..getGameTime():getHour()..
			" crashing:"..tostring(self.crashing))
end


---Heli goes home
function eHelicopter:goHome()
	self.state = "goHome"
	self.hoverOnTargetDuration = 0

	local selfSquare = self:getIsoGridOrPseudoSquare()

	if not selfSquare then
		print(" --- HELI "..self:heliToString()..": unable to go home; unlaunching.")
		self:unlaunch()
		return
	end

	--set truTarget to target's current location -- this prevents changing course while flying away
	self.trueTarget = selfSquare
	self.target = selfSquare
	self:setTargetPos()
	print(" --- HELI "..self:heliToString()..": setting fixed course.")
	return selfSquare
end


function eHelicopter:unlaunch()
	if self.state == "unLaunched" then return end

	print(" ---- UN-LAUNCH: "..self:heliToString(true).." day:"..util.getWorldAgeDays().." hour:"..getGameTime():getHour())

	self:updatePosition(-10000, -10000)
	eventSoundHandler:stopAllHeldEventSounds(self)

	if self.shadow==true then
		local x, y, z = self:getXYZAsInt()
		eventShadowHandler:setShadowPos(self.ID, nil, x, y, z)
	end
	if self.eventMarkerIcon ~= false then
		eventMarkerHandler.setOrUpdate("HELI"..self.ID, self.eventMarkerIcon, 0)
	end

	self.state = "unLaunched"

	for heli,_ in pairs(self.formationFollowingHelis) do
		---@type eHelicopter
		local followingHeli = heli
		if followingHeli then
			followingHeli:unlaunch()
		end
	end
end


return eHelicopter