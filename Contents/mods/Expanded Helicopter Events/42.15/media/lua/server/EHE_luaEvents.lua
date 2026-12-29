local heatMap = require("EHE_heatMap.lua")
Events.OnInitGlobalModData.Add(heatMap.initModData)
Events.EveryHours.Add(heatMap.coolOff)
Events.EHE_OnActivateFlare.Add(heatMap.EHE_OnActivateFlare)
Events.OnHitZombie.Add(heatMap.OnHitZombie)
Events.OnZombieDead.Add(heatMap.OnZombieDead)
Events.OnPlayerMove.Add(heatMap.OnPlayerMove)
Events.OnPlayerDeath.Add(heatMap.OnPlayerDeath)
Events.OnWeaponSwing.Add(heatMap.OnWeaponSwing)

local eHeliScheduler = require("EHE_eventScheduler.lua")
if not isClient() then Events.OnTick.Add(eHeliScheduler.OnHour) end
if not isClient() then Events.OnGameStart.Add(eHeliScheduler.OnGameStart) end
if isServer() then Events.OnServerStarted.Add(eHeliScheduler.OnGameStart) end

local perception = require("EHE_perception.lua")
if not isClient() then Events.OnWorldSound.Add(perception.onWorldSound) end

local flightRecords = require("EHE_flightRecords.lua")
if not isClient() then
	Events.OnSave.Add(flightRecords.save)
	Events.EveryOneMinute.Add(flightRecords.resume)
	Events.EveryOneMinute.Add(flightRecords.save)
	Events.OnGameStart.Add(flightRecords.resume)
end
if isServer() then Events.OnServerStarted.Add(flightRecords.resume) end

require("EHE_smokeSystem.lua")
if not isClient() then
	Events.EveryTenMinutes.Add(eventSmokeHandler.sync)
	Events.OnGameStart.Add(eventSmokeHandler.sync)
end
