LuaEventManager.AddEvent("EHE_ServerModDataReady")

local function onServerModDataReady(isNewGame) sendServerCommand("EHE_ServerModData", "severModData_received", {}) end
Events.EHE_ServerModDataReady.Add(onServerModDataReady)

require("EHE_spawner.lua")
require("EHE_shadowSystem.lua")
local eheFlareSystem   = require("EHE_flares.lua")
local heatMap          = require("EHE_heatMap.lua")
local mainCore         = require("EHE_heliCore.lua")

local demoHeli = false
local edgeDirections = {{1,0},{-1,0},{0,1},{0,-1}}

local function spawnZombieCluster(player)
	local angle = ZombRandFloat(0, math.pi*2)
	local distance = ZombRand(20, 30)
	local centerX = math.floor(player:getX()+(math.cos(angle)*distance))
	local centerY = math.floor(player:getY()+(math.sin(angle)*distance))
	for i=1, 5 do
		local sq = getSquare(centerX+ZombRand(-4, 5), centerY+ZombRand(-4, 5), 0)
		if sq and sq:isFree(false) and (not sq:isWaterSquare()) then addZombiesInOutfit(sq:getX(), sq:getY(), 0, ZombRand(3, 6), nil, 50) end
	end
end


local function findBuildingEdge(player, radius)
	local px, py = math.floor(player:getX()), math.floor(player:getY())
	local closest, closestDist, closestDir
	for x=px-radius, px+radius do
		for y=py-radius, py+radius do
			local sq = getSquare(x, y, 0)
			if sq and sq:isOutside() and (not sq:isWaterSquare()) then
				for _,dir in ipairs(edgeDirections) do
					local neighbor = getSquare(x+dir[1], y+dir[2], 0)
					local dist = IsoUtils.DistanceTo(px, py, x, y)
					if neighbor and neighbor:getBuilding() and (dist >= 10) and ((not closestDist) or (dist < closestDist)) then
						closest, closestDist, closestDir = sq, dist, dir
					end
				end
			end
		end
	end
	return closest, closestDir
end

--sendClientCommand(player, module, command, args) end -- to server
local function onClientCommand(_module, _command, _player, _data)
	--serverside

	if _module == "CustomDebugPanel" then
		if not checkPermissions(_player, Capability.UseDebugContextMenu) then return end
		if _command == "launchHeliTest" then
			---@type eHelicopter heli
			local heli = mainCore.getFreeHelicopter(_data.presetID)
			print("- EHE: DEBUG: launchHeliTest: "..tostring(_data.presetID))
			heli:launch(_player)
			if _data.moveCloser == true then
				if not heli or not heli.target then return end
				--move closer
				local tpX = heli.target:getX()
				local tpY = heli.target:getY()

				local offsetX = ZombRand(150, 300)
				if ZombRand(101) <= 50 then offsetX = 0-offsetX end

				local offsetY = ZombRand(150, 300)
				if ZombRand(101) <= 50 then offsetY = 0-offsetY end
				heli.currentPosition:set(tpX+offsetX, tpY+offsetY, heli.height)
			end

			if _data.crashIt == true then
				heli.crashing = true
				heli.crashNearby = true
				heli.crashDist = ZombRand(10,25)
			end

		elseif _command == "demoLaunch" then
			if demoHeli then demoHeli:unlaunch() end
			demoHeli = mainCore.getFreeHelicopter(_data.presetID)
			if not demoHeli then return end
			print("- EHE: DEBUG: demoLaunch: "..tostring(_data.presetID))

			if _data.spawnZombies then spawnZombieCluster(_player) end

			local edge, dir = false, false
			if _data.crashIntoBuilding then edge, dir = findBuildingEdge(_player, 30) end

			demoHeli:launch(edge or _player)
			if not demoHeli.target then return end

			local startX, startY
			if edge then
				demoHeli.trueTarget = edge
				demoHeli.target = edge
				demoHeli:setTargetPos()
				demoHeli.crashing = true
				demoHeli.crashNearby = true
				demoHeli.crashDist = 3
				demoHeli.hoverOnTargetDuration = false
				demoHeli.orbitRadius = false
				demoHeli.hearing = false
				startX, startY = edge:getX()-(dir[1]*70), edge:getY()-(dir[2]*70)
			else
				local angle = ZombRandFloat(0, math.pi*2)
				local distance = ZombRand(60, 80)
				startX, startY = demoHeli.target:getX()+(math.cos(angle)*distance), demoHeli.target:getY()+(math.sin(angle)*distance)
			end
			demoHeli.currentPosition:set(startX, startY, demoHeli.height)

		elseif _command == "demoTime" then
			if _data.hour then getGameTime():setTimeOfDay(_data.hour) end

		elseif _command == "demoCancel" then
			if demoHeli then demoHeli:unlaunch() end
			demoHeli = false
		end
	end

	if _module == "heatMapEHE" then
		heatMap.registerEventByObject(_player, _data.intensity, "EventSpottedPlayer")
	end
	
	if _module == "flare" then
		if _command == "activate" then
			eheFlareSystem.activateFlare(_data.flare, _data.duration, _data.loc)

		elseif _command == "validate" then
			eheFlareSystem.validateFlare(_data.flare, _data.timestamp, _data.loc)
		end
	end
end
Events.OnClientCommand.Add(onClientCommand)--/client/ to server
