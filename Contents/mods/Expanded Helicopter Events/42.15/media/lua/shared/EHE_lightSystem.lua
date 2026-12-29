eventLightHandler = {}
eventLightHandler.searchlights = {}
eventLightHandler.searchlightRadius = 6
eventLightHandler.searchlightColor = {r=0.45, g=0.45, b=0.42}
eventLightHandler.flashColor = {r=0.5, g=0.4, b=0.2}
eventLightHandler.flashLife = 4


function eventLightHandler:setSearchlight(ID, x, y)
	if not ID or not x or not y then return end
	if isServer() then
		sendServerCommand("eventLightHandler", "setSearchlight", {ID=ID, x=x, y=y})
		return
	end

	local currentTime = getTimeInMillis()
	local searchlight = eventLightHandler.searchlights[ID]
	if not searchlight then
		searchlight = {}
		eventLightHandler.searchlights[ID] = searchlight
	end
	searchlight.updateTime = currentTime

	if searchlight.light and (searchlight.placedTime+5000 > currentTime) and (math.abs(searchlight.x-x) < 2) and (math.abs(searchlight.y-y) < 2) then return end

	if searchlight.light then getCell():removeLamppost(searchlight.light) end

	local color = eventLightHandler.searchlightColor
	searchlight.x, searchlight.y, searchlight.placedTime = x, y, currentTime
	searchlight.light = IsoLightSource.new(x, y, 0, color.r, color.g, color.b, eventLightHandler.searchlightRadius)
	getCell():addLamppost(searchlight.light)
end


function eventLightHandler:flash(x, y, radius)
	if not x or not y then return end
	if isServer() then
		sendServerCommand("eventLightHandler", "flash", {x=x, y=y, radius=radius})
		return
	end
	local color = eventLightHandler.flashColor
	getCell():addLamppost(IsoLightSource.new(math.floor(x), math.floor(y), 0, color.r, color.g, color.b, radius or 5, eventLightHandler.flashLife))
end


function eventLightHandler.update()
	local currentTime = getTimeInMillis()
	for ID,searchlight in pairs(eventLightHandler.searchlights) do
		if searchlight.updateTime+2000 <= currentTime then
			if searchlight.light then getCell():removeLamppost(searchlight.light) end
			eventLightHandler.searchlights[ID] = nil
		end
	end
end
