eventSmokeHandler = {}
eventSmokeHandler.sources = {}
eventSmokeHandler.puffs = {}
eventSmokeHandler.texture = false
eventSmokeHandler.lastRender = false
eventSmokeHandler.colors = {
	burning = {r=0.12, g=0.11, b=0.1},
	crash = {r=0.22, g=0.21, b=0.2},
}
eventSmokeHandler.puffsPerSecond = 4
eventSmokeHandler.maxPuffs = 300
eventSmokeHandler.maxDistance = 75


---@param color table r, g, b
---@param hours number in-game hours the smoke lasts
function eventSmokeHandler.add(x, y, color, hours)
	if isClient() or not x or not y or not color then return end
	local data = ModData.getOrCreate("ExpandedHelicopterEvents")
	data.Smoke = data.Smoke or {}
	table.insert(data.Smoke, {x=math.floor(x), y=math.floor(y), r=color.r, g=color.g, b=color.b, endTime=getGameTime():getWorldAgeHours()+(hours or 1)})
	eventSmokeHandler.sync()
end


function eventSmokeHandler.sync()
	if isClient() then return end
	local data = ModData.getOrCreate("ExpandedHelicopterEvents")
	local worldAge = getGameTime():getWorldAgeHours()
	local active = {}
	for _,source in ipairs(data.Smoke or {}) do
		if source.endTime > worldAge then table.insert(active, source) end
	end
	data.Smoke = active

	if isServer() then
		sendServerCommand("eventSmokeHandler", "sync", {sources=active})
		return
	end
	eventSmokeHandler.sources = active
end


function eventSmokeHandler.setSources(sources)
	eventSmokeHandler.sources = sources or {}
end


function eventSmokeHandler.emit(source)
	if #eventSmokeHandler.puffs >= eventSmokeHandler.maxPuffs then return end
	table.insert(eventSmokeHandler.puffs, {
		x = source.x+0.5+ZombRandFloat(-0.3, 0.3), y = source.y+0.5+ZombRandFloat(-0.3, 0.3), h = 0.1,
		age = 0, life = ZombRandFloat(7, 11),
		startSize = ZombRandFloat(0.4, 0.7), endSize = ZombRandFloat(2.4, 3.6),
		rise = ZombRandFloat(0.45, 0.7),
		angle = ZombRandFloat(0, math.pi*2), spin = ZombRandFloat(-0.3, 0.3),
		r = source.r, g = source.g, b = source.b,
	})
end


function eventSmokeHandler.render()
	local player = getPlayer()
	if not player then return end

	eventSmokeHandler.texture = eventSmokeHandler.texture or getTexture("media/textures/highlights/smoke_puff.png")
	local texture = eventSmokeHandler.texture
	if not texture then return end

	local currentTime = getTimeInMillis()
	local delta = math.min(0.25, (currentTime-(eventSmokeHandler.lastRender or currentTime))/1000)
	eventSmokeHandler.lastRender = currentTime
	if isGamePaused() then delta = 0 end

	local climate = getClimateManager()
	local windAngle, windIntensity = climate:getWindAngleRadians(), climate:getWindIntensity()
	local windX, windY = math.cos(windAngle)*windIntensity*0.8, math.sin(windAngle)*windIntensity*0.8
	local brightness = 0.3+(climate:getDayLightStrength()*0.7)

	local pX, pY = player:getX(), player:getY()
	for _,source in ipairs(eventSmokeHandler.sources) do
		if (IsoUtils.DistanceTo(pX, pY, source.x, source.y) <= eventSmokeHandler.maxDistance) and getSquare(source.x, source.y, 0) then
			source.toEmit = (source.toEmit or 0)+(delta*eventSmokeHandler.puffsPerSecond)
			while source.toEmit >= 1 do
				source.toEmit = source.toEmit-1
				eventSmokeHandler.emit(source)
			end
		end
	end

	local zoom = getCore():getZoom(0)
	local keptPuffs = {}
	for _,puff in ipairs(eventSmokeHandler.puffs) do
		puff.age = puff.age+delta
		if puff.age < puff.life then
			local progress = puff.age/puff.life
			puff.h = puff.h+(puff.rise*(1-(progress*0.6))*delta)
			local drift = 0.3+(puff.h/3)
			puff.x = puff.x+(windX*drift*delta)
			puff.y = puff.y+(windY*drift*delta)
			puff.angle = puff.angle+(puff.spin*delta)

			local size = puff.startSize+((puff.endSize-puff.startSize)*progress)
			local alpha = 0.55*math.min(1, progress*8)*(1-progress)

			local sx, sy = ISCoordConversion.ToScreen(puff.x, puff.y, puff.h)
			local ex, _ = ISCoordConversion.ToScreen(puff.x+size, puff.y-size, puff.h)
			local half = math.abs(ex-sx)/2
			sx, sy = sx/zoom, sy/zoom
			half = half/zoom

			local cosA, sinA = math.cos(puff.angle)*half, math.sin(puff.angle)*half
			getRenderer():renderPoly(texture,
					sx-cosA+sinA, sy-sinA-cosA,
					sx+cosA+sinA, sy+sinA-cosA,
					sx+cosA-sinA, sy+sinA+cosA,
					sx-cosA-sinA, sy-sinA+cosA,
					puff.r*brightness, puff.g*brightness, puff.b*brightness, alpha)

			table.insert(keptPuffs, puff)
		end
	end
	eventSmokeHandler.puffs = keptPuffs
end
