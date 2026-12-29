eventLightHandler = {}
eventLightHandler.searchlights = {}
eventLightHandler.searchlightRadius = 9
eventLightHandler.searchlightColor = {r=0.5, g=0.5, b=0.47}
eventLightHandler.flashColor = {r=0.5, g=0.4, b=0.2}
eventLightHandler.flashLife = 4
eventLightHandler.spotSize = 10
eventLightHandler.spotAlpha = 0.35
eventLightHandler.slideSpeed = 4
eventLightHandler.maxReach = 14


function eventLightHandler:setSearchlight(ID, x, y, heliX, heliY)
	if not ID or not x or not y then return end
	if isServer() then
		sendServerCommand("eventLightHandler", "setSearchlight", {ID=ID, x=x, y=y, heliX=heliX, heliY=heliY})
		return
	end

	local searchlight = eventLightHandler.searchlights[ID]
	if not searchlight then
		searchlight = {x=x, y=y}
		eventLightHandler.searchlights[ID] = searchlight
	end
	searchlight.targetX, searchlight.targetY = x, y
	searchlight.heliX, searchlight.heliY = heliX or x, heliY or y
	searchlight.updateTime = getTimeInMillis()
end


function eventLightHandler.placeSearchlight(searchlight)
	local x, y = math.floor(searchlight.x), math.floor(searchlight.y)
	if searchlight.light and (searchlight.lightX == x) and (searchlight.lightY == y) then return end
	if searchlight.light then getCell():removeLamppost(searchlight.light) end
	local color = eventLightHandler.searchlightColor
	searchlight.lightX, searchlight.lightY = x, y
	searchlight.light = IsoLightSource.new(x, y, 0, color.r, color.g, color.b, eventLightHandler.searchlightRadius)
	getCell():addLamppost(searchlight.light)
end


function eventLightHandler.slideSearchlight(searchlight, delta)
	local dx, dy = searchlight.targetX-searchlight.x, searchlight.targetY-searchlight.y
	local distance = math.sqrt((dx*dx)+(dy*dy))
	local step = eventLightHandler.slideSpeed*delta
	if distance <= step then
		searchlight.x, searchlight.y = searchlight.targetX, searchlight.targetY
	else
		searchlight.x, searchlight.y = searchlight.x+(dx/distance*step), searchlight.y+(dy/distance*step)
	end

	local hx, hy = searchlight.x-searchlight.heliX, searchlight.y-searchlight.heliY
	local reach = math.sqrt((hx*hx)+(hy*hy))
	if reach > eventLightHandler.maxReach then
		searchlight.x = searchlight.heliX+(hx/reach*eventLightHandler.maxReach)
		searchlight.y = searchlight.heliY+(hy/reach*eventLightHandler.maxReach)
	end
end


function eventLightHandler.renderSearchlights()
	local texture = eventLightHandler.spotTexture
	if not texture then
		texture = getTexture("media/textures/highlights/searchlight_spot.png")
		eventLightHandler.spotTexture = texture
	end
	if not texture then return end

	local zoom = getCore():getZoom(0)
	local half = eventLightHandler.spotSize/2
	local alpha = eventLightHandler.spotAlpha
	for _,searchlight in pairs(eventLightHandler.searchlights) do
		local x, y = searchlight.x, searchlight.y
		if getSquare(x, y, 0) then
			local sx1, sy1 = ISCoordConversion.ToScreen(x-half, y-half, 0)
			local sx2, sy2 = ISCoordConversion.ToScreen(x+half, y-half, 0)
			local sx3, sy3 = ISCoordConversion.ToScreen(x+half, y+half, 0)
			local sx4, sy4 = ISCoordConversion.ToScreen(x-half, y+half, 0)
			getRenderer():renderPoly(texture, sx1/zoom, sy1/zoom, sx2/zoom, sy2/zoom, sx3/zoom, sy3/zoom, sx4/zoom, sy4/zoom, 1, 1, 1, alpha)
		end
	end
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
	local delta = math.min(0.1, (currentTime-(eventLightHandler.lastUpdate or currentTime))/1000)
	eventLightHandler.lastUpdate = currentTime
	for ID,searchlight in pairs(eventLightHandler.searchlights) do
		if searchlight.updateTime+2000 <= currentTime then
			if searchlight.light then getCell():removeLamppost(searchlight.light) end
			eventLightHandler.searchlights[ID] = nil
		else
			eventLightHandler.slideSearchlight(searchlight, delta)
			eventLightHandler.placeSearchlight(searchlight)
		end
	end
end
