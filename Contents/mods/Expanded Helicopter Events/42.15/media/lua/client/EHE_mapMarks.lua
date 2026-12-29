require("ISUI/Maps/ISMap")
require("ISUI/Maps/ISWorldMap")
require("ISUI/Maps/ISMiniMap")
local eventMarkerHandler = require("EHE_eventMarkerHandler.lua")

local mapMarks = {}
mapMarks.symbols = { ["media/ui/crash.png"] = "extra:crashedHeli", ["media/ui/airdrop.png"] = "extra:airDrop" }
mapMarks.worldMapIconSize = 40
mapMarks.miniMapIconSize = 28


---@param player IsoPlayer
function mapMarks.getData(player)
	local playerModData = player:getModData()
	playerModData.EHE_mapMarks = playerModData.EHE_mapMarks or { pending = {}, placed = {} }
	return playerModData.EHE_mapMarks
end


function mapMarks.queue(eventID, icon, posX, posY, color)
	local symbol = mapMarks.symbols[icon]
	if not symbol or not eventID or not posX or not posY then return end
	color = color or {r=1, g=1, b=1}
	for p=1, getNumActivePlayers() do
		local player = getSpecificPlayer(p-1)
		if player then
			local data = mapMarks.getData(player)
			if not data.placed[eventID] then
				data.pending[eventID] = { symbol=symbol, x=posX, y=posY, r=color.r, g=color.g, b=color.b }
			end
		end
	end
end


---@param mapUI ISWorldMap
function mapMarks.flush(mapUI)
	local player = mapUI and mapUI.character
	local symbolsAPI = mapUI and mapUI.mapAPI and mapUI.mapAPI:getSymbolsAPIv2()
	if not player or not symbolsAPI then return end

	local data = mapMarks.getData(player)
	for eventID, mark in pairs(data.pending) do
		local textureSymbol = symbolsAPI:addTexture(mark.symbol, mark.x, mark.y)
		if textureSymbol then
			textureSymbol:setRGBA(mark.r, mark.g, mark.b, 1.0)
			textureSymbol:setAnchor(0.5, 0.5)
			textureSymbol:setScale(ISMap.SCALE)
		end
		data.placed[eventID] = true
		data.pending[eventID] = nil
	end
end


---@param mapUI ISUIElement
---@param player IsoPlayer
function mapMarks.renderMarkers(mapUI, player, iconSize)
	local personalMarkers = player and eventMarkerHandler.markers[player]
	if not personalMarkers or not mapUI.mapAPI then return end

	local persistent = eventMarkerHandler.persistent[player] or {}
	local half = iconSize/2
	for eventID,marker in pairs(personalMarkers) do
		if marker and (not persistent[eventID]) and marker:getEnabled() and marker:isVisible() and marker.textureIcon then
			local uiX = mapUI.mapAPI:worldToUIX(marker.posX, marker.posY)
			local uiY = mapUI.mapAPI:worldToUIY(marker.posX, marker.posY)
			if (uiX >= half) and (uiY >= half) and (uiX <= mapUI.width-half) and (uiY <= mapUI.height-half) then
				local color = marker.markerColor
				mapUI:drawTextureScaled(EHE_EventMarker.textureBG, uiX-half, uiY-half, iconSize, iconSize, 1, color.r, color.g, color.b)
				mapUI:drawTextureScaled(marker.textureIcon, uiX-half, uiY-half, iconSize, iconSize, 1, 1, 1, 1)
			end
		end
	end
end


local setOrUpdate = eventMarkerHandler.setOrUpdate
function eventMarkerHandler.setOrUpdate(eventID, icon, duration, posX, posY, color, persist)
	setOrUpdate(eventID, icon, duration, posX, posY, color, persist)
	if persist and (not isServer()) and (SandboxVars.ExpandedHeli.EventMarkers ~= false) then mapMarks.queue(eventID, icon, posX, posY, color) end
end


local showWorldMap = ISWorldMap.ShowWorldMap
function ISWorldMap.ShowWorldMap(playerNum, centerX, centerY, zoom)
	showWorldMap(playerNum, centerX, centerY, zoom)
	mapMarks.flush(ISWorldMap_instance)
end


local worldMapRender = ISWorldMap.render
function ISWorldMap:render()
	worldMapRender(self)
	mapMarks.renderMarkers(self, self.character, mapMarks.worldMapIconSize)
end


local miniMapRender = ISMiniMapInner.render
function ISMiniMapInner:render()
	miniMapRender(self)
	mapMarks.renderMarkers(self, getSpecificPlayer(self.playerNum), mapMarks.miniMapIconSize)
end


return mapMarks
