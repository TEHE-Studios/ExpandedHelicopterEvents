if isClient() and not getDebug() then return end
if isServer() then return end

local util = require("EHE_util.lua")
local isoRangeScan = require("EHE_IsoRangeScan.lua")
local clientCommands = require("EHE_onServerToClientCommands.lua")
local presetCore = require("EHE_presetCore.lua")

require("DebugUIs/DebugMenu/ISDebugMenu.lua")
local ISDebugMenu_setupButtons = ISDebugMenu.setupButtons
function ISDebugMenu:setupButtons()
	self:addButtonInfo("EHE Debug Tests", function() EHE_DebugTestWindow.OnOpenPanel() end, "MAIN")
	ISDebugMenu_setupButtons(self)
end


EHE_DebugTestWindow = ISPanel:derive("EHE_DebugTestWindow")

EHE_DebugTestWindow.Tests = {}
EHE_DebugTestWindow.TOGGLE_ALL_CRASH = false
EHE_DebugTestWindow.MOVE_HELI_TEST_CLOSER = false
EHE_DebugTestWindow.TOGGLE_SHOW_DONE = false

EHE_DebugTestWindow.colors = {
	DEFAULT = {r=0, g=0, b=0, a=1.0},
	DEFAULT_HIGHLIGHT = {r=0.3, g=0.3, b=0.3, a=1.0},
	RED = {r=0.5, g=0.0, b=0.0, a=0.9},
	GREEN = {r=0.0, g=0.5, b=0.0, a=0.9},
	RED_HIGHLIGHT = {r=0.75, g=0.0, b=0.0, a=0.9},
	GREEN_HIGHLIGHT = {r=0.0, g=0.75, b=0.0, a=0.9},
}


function EHE_DebugTestWindow.populateTests()
	EHE_DebugTestWindow.Tests["Toggle All Crash"] = EHE_DebugTestWindow.ToggleAllCrash
	EHE_DebugTestWindow.Tests["Test All Voice Lines"] = EHE_DebugTestWindow.testAllLines
	EHE_DebugTestWindow.Tests["Toggle Move HeliCloser"] = EHE_DebugTestWindow.ToggleMoveHeliCloser
	EHE_DebugTestWindow.Tests["Scheduler Unit Test [LAG]"] = EHE_DebugTestWindow.eHeliEvents_SchedulerUnitTest
	EHE_DebugTestWindow.Tests["ClearGlobalModData"] = EHE_DebugTestWindow.ClearGlobalModData
	EHE_DebugTestWindow.Tests["Copy Schedule to Clipboard"] = EHE_DebugTestWindow.CopySchedule
	EHE_DebugTestWindow.Tests.SandboxVarsDUMP = EHE_DebugTestWindow.SandboxVarsDUMP
	EHE_DebugTestWindow.Tests.TemporaryTest = EHE_DebugTestWindow.TemporaryTest
	EHE_DebugTestWindow.Tests.checkSquare = EHE_DebugTestWindow.checkSquare
	EHE_DebugTestWindow.Tests.printEHEIsoPlayers = EHE_DebugTestWindow.printEHEIsoPlayers
	EHE_DebugTestWindow.Tests["Show Done Events"] = EHE_DebugTestWindow.ToggleShowDone
	EHE_DebugTestWindow.Tests["Demo Tour"] = EHE_DemoTourWindow.OnOpenPanel

	EHE_DebugTestWindow.Tests["Launch"] = {}
	for presetID, _ in pairs(presetCore.PRESETS) do
		EHE_DebugTestWindow.Tests["Launch"][presetID] = function() EHE_DebugTestWindow.launchHeliTest(presetID, getPlayer()) end
	end

	EHE_DebugTestWindow.Tests["World Story"] = {}
	for _, story in pairs({"crash", "drop", "flyers", "landed"}) do
		EHE_DebugTestWindow.Tests["World Story"][story] = function() sendClientCommand("CustomDebugPanel", "storyTest", {story=story}) end
	end
end
Events.OnGameBoot.Add(EHE_DebugTestWindow.populateTests)


function EHE_DebugTestWindow:ToggleShowDone()
	if EHE_DebugTestWindow.TOGGLE_SHOW_DONE == true then
		EHE_DebugTestWindow.TOGGLE_SHOW_DONE = false
		self.backgroundColor = EHE_DebugTestWindow.colors.DEFAULT
		self.backgroundColorMouseOver = EHE_DebugTestWindow.colors.DEFAULT_HIGHLIGHT
	else
		EHE_DebugTestWindow.TOGGLE_SHOW_DONE = true
		self.backgroundColor = EHE_DebugTestWindow.colors.GREEN
		self.backgroundColorMouseOver = EHE_DebugTestWindow.colors.GREEN_HIGHLIGHT
	end
	self.parent._dirty = true
end

function EHE_DebugTestWindow:ToggleAllCrash()
	if EHE_DebugTestWindow.TOGGLE_ALL_CRASH == true then
		EHE_DebugTestWindow.TOGGLE_ALL_CRASH = false
		self.backgroundColor = EHE_DebugTestWindow.colors.DEFAULT
		self.backgroundColorMouseOver = EHE_DebugTestWindow.colors.DEFAULT_HIGHLIGHT
	else
		EHE_DebugTestWindow.TOGGLE_ALL_CRASH = true
		self.backgroundColor = EHE_DebugTestWindow.colors.GREEN
		self.backgroundColorMouseOver = EHE_DebugTestWindow.colors.GREEN_HIGHLIGHT
	end
end

function EHE_DebugTestWindow:ToggleMoveHeliCloser()
	if EHE_DebugTestWindow.MOVE_HELI_TEST_CLOSER == true then
		EHE_DebugTestWindow.MOVE_HELI_TEST_CLOSER = false
		self.backgroundColor = EHE_DebugTestWindow.colors.DEFAULT
		self.backgroundColorMouseOver = EHE_DebugTestWindow.colors.DEFAULT_HIGHLIGHT
	else
		EHE_DebugTestWindow.MOVE_HELI_TEST_CLOSER = true
		self.backgroundColor = EHE_DebugTestWindow.colors.GREEN
		self.backgroundColorMouseOver = EHE_DebugTestWindow.colors.GREEN_HIGHLIGHT
	end
end


EHE_DebugTestWindow.demoScenes = {
	{name="Spiffo's, Louisville", x=12311, y=1942, z=2, presetID="news_Bell206", hour=21, spawnZombies=true},
	{name="Suburb, Louisville", x=12337, y=3115, z=0, presetID="police_Bell206_fleeing", hour=15, crashIntoBuilding=true},
	{name="West Point", x=11982, y=6949, z=4, presetID="military_UH1H_patrol_quarantine", hour=10},
	{name="School", x=11362, y=6797, z=2, presetID="military_CH47_evac", hour=8, spawnZombies=true},
	{name="Camp", x=10214, y=6801, z=0, presetID="survivors_soldiers_UH1H", hour=19, crashIntoBuilding=true},
	{name="Factory", x=10603, y=9408, z=2, presetID="jet_bombing_napalm", hour=13, spawnZombies=true},
	{name="Firehouse", x=8124, y=11745, z=2, presetID="resupply", hour=17},
	{name="Prison", x=7463, y=11810, z=2, presetID="military_UH1H_attack_undead", hour=23, spawnZombies=true},
}
EHE_DebugTestWindow.demoWaitMS = 3000
EHE_DebugTestWindow.demoDurationMS = 60000
EHE_DebugTestWindow.demoLoadTimeoutMS = 10000
EHE_DebugTestWindow.demo = false


function EHE_DebugTestWindow.demoTeleport(player, x, y, z)
	if isClient() then
		SendCommandToServer("/teleportto "..x..","..y..","..z)
	else
		player:teleportTo(x, y, z)
	end
end


function EHE_DebugTestWindow.demoStop()
	if not EHE_DebugTestWindow.demo then return end
	EHE_DebugTestWindow.demo = false
	eventShadowHandler.hideDebug = false
	Events.OnTick.Remove(EHE_DebugTestWindow.demoLoop)
	sendClientCommand("CustomDebugPanel", "demoCancel", {})
	print("EHE: DEBUG: Demo Tour stopped")
end


function EHE_DebugTestWindow.demoLoop()
	local demo = EHE_DebugTestWindow.demo
	local player = getPlayer()
	if not demo or not player then return end

	local currentTime = getTimeInMillis()
	local scene = EHE_DebugTestWindow.demoScenes[demo.scene]

	if demo.stage == "teleport" then
		if EHE_DemoTourWindow.instance then EHE_DemoTourWindow.instance:applyEntries() end
		scene = EHE_DebugTestWindow.demoScenes[demo.scene]
		if not scene then
			EHE_DebugTestWindow.demoStop()
			return
		end
		print("EHE: DEBUG: Demo Tour "..demo.scene.."/"..#EHE_DebugTestWindow.demoScenes..": "..scene.name.." ("..scene.presetID..")")
		EHE_DebugTestWindow.demoTeleport(player, scene.x+0.5, scene.y+0.5, 0)
		demo.stage, demo.time = "loading", currentTime

	elseif demo.stage == "loading" then
		local loaded = getSquare(scene.x, scene.y, 0)
		if loaded or (demo.time+EHE_DebugTestWindow.demoLoadTimeoutMS <= currentTime) then
			if scene.z and scene.z > 0 then EHE_DebugTestWindow.demoTeleport(player, scene.x+0.5, scene.y+0.5, scene.z) end
			if scene.hour then sendClientCommand("CustomDebugPanel", "demoTime", {hour=scene.hour}) end
			demo.stage, demo.time = "waiting", currentTime
		end

	elseif demo.stage == "waiting" then
		demo.spinAngle = demo.spinAngle or player:getDirectionAngle()
		local spin = math.min(1, (currentTime-demo.time)/EHE_DebugTestWindow.demoWaitMS)
		player:setDirectionAngle(demo.spinAngle+(spin*360))
		if demo.time+EHE_DebugTestWindow.demoWaitMS <= currentTime then
			demo.spinAngle = false
			sendClientCommand("CustomDebugPanel", "demoLaunch", {presetID=scene.presetID, crashIntoBuilding=scene.crashIntoBuilding, spawnZombies=scene.spawnZombies})
			demo.stage, demo.time = "running", currentTime
		end

	elseif demo.stage == "running" then
		if demo.time+EHE_DebugTestWindow.demoDurationMS <= currentTime then
			sendClientCommand("CustomDebugPanel", "demoCancel", {})
			demo.scene = demo.scene+1
			demo.stage = "teleport"
		end
	end
end


function EHE_DebugTestWindow:ToggleDemo()
	if EHE_DebugTestWindow.demo then
		EHE_DebugTestWindow.demoStop()
	else
		EHE_DebugTestWindow.demo = {scene=1, stage="teleport", time=0}
		eventShadowHandler.hideDebug = true
		Events.OnTick.Add(EHE_DebugTestWindow.demoLoop)
	end
end


EHE_DemoTourWindow = ISPanel:derive("EHE_DemoTourWindow")
EHE_DemoTourWindow.rowHeight = 24
EHE_DemoTourWindow.saveFile = "EHE_demoTour.txt"


function EHE_DemoTourWindow.loadScenes()
	local reader = getModStorage():reader(EHE_DemoTourWindow.saveFile)
	if not reader then return end
	local scenes = {}
	while true do
		local line = reader:readLine()
		if not line then break end
		local fields = luautils.split(line, "|")
		local x, y = tonumber(fields[2]), tonumber(fields[3])
		if x and y and fields[5] then
			table.insert(scenes, {name=fields[1], x=x, y=y, z=tonumber(fields[4]) or 0, presetID=fields[5], hour=tonumber(fields[6]) or false, crashIntoBuilding=(fields[7] == "true"), spawnZombies=(fields[8] == "true")})
		end
	end
	reader:close()
	if #scenes > 0 then EHE_DebugTestWindow.demoScenes = scenes end
end


function EHE_DemoTourWindow.saveScenes()
	local writer = getModStorage():writer(EHE_DemoTourWindow.saveFile)
	for _,scene in ipairs(EHE_DebugTestWindow.demoScenes) do
		local name = string.gsub(scene.name or "", "|", "")
		if name == "" then name = "Scene" end
		writer:write(name.."|"..scene.x.."|"..scene.y.."|"..(scene.z or 0).."|"..scene.presetID.."|"..(scene.hour or "-").."|"..tostring(scene.crashIntoBuilding == true).."|"..tostring(scene.spawnZombies == true).."\r\n")
	end
	writer:close()
end


function EHE_DemoTourWindow.OnOpenPanel()
	if EHE_DemoTourWindow.instance then
		EHE_DemoTourWindow.instance:setVisible(not EHE_DemoTourWindow.instance:getIsVisible())
		return
	end
	EHE_DemoTourWindow.loadScenes()
	local x = getCore():getScreenWidth()/2 - 410
	local y = getCore():getScreenHeight()/2 - 160
	EHE_DemoTourWindow.instance = EHE_DemoTourWindow:new(x, y, 820, 0)
	EHE_DemoTourWindow.instance:initialise()
	EHE_DemoTourWindow.instance:addToUIManager()
	EHE_DemoTourWindow.instance:setVisible(true)
end


function EHE_DemoTourWindow:onPresetChange(combo, scene)
	scene.presetID = combo:getOptionData(combo:getSelected())
end


function EHE_DemoTourWindow:onHourChange(combo, scene)
	scene.hour = combo:getOptionData(combo:getSelected())
end


function EHE_DemoTourWindow:onTickChange(index, selected, scene, key)
	scene[key] = selected
end


function EHE_DemoTourWindow:rebuild()
	self:applyEntries()
	self:clearChildren()
	self:createChildren()
end


function EHE_DemoTourWindow:onAddRow()
	local player = getPlayer()
	local x, y, z = 0, 0, 0
	if player then x, y, z = math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ()) end
	table.insert(EHE_DebugTestWindow.demoScenes, {name="Scene "..(#EHE_DebugTestWindow.demoScenes+1), x=x, y=y, z=z, presetID=EHE_DebugTestWindow.demoScenes[1] and EHE_DebugTestWindow.demoScenes[1].presetID or "news_Bell206", hour=false})
	self:rebuild()
end


function EHE_DemoTourWindow:onRemoveRow(button)
	self:applyEntries()
	for i,scene in ipairs(EHE_DebugTestWindow.demoScenes) do
		if scene == button.scene then
			table.remove(EHE_DebugTestWindow.demoScenes, i)
			break
		end
	end
	self:rebuild()
end


function EHE_DemoTourWindow:onSave()
	self:applyEntries()
	EHE_DemoTourWindow.saveScenes()
end


function EHE_DemoTourWindow:applyEntries()
	for _,row in ipairs(self.rows) do
		local scene = row.scene
		scene.name = row.name:getText()
		scene.x = tonumber(row.x:getText()) or scene.x
		scene.y = tonumber(row.y:getText()) or scene.y
		scene.z = tonumber(row.z:getText()) or scene.z
	end
end


function EHE_DemoTourWindow:addEntry(x, y, width, text, onlyNumbers)
	local entry = ISTextEntryBox:new(tostring(text or ""), x, y, width, EHE_DemoTourWindow.rowHeight-2)
	entry:initialise()
	entry:instantiate()
	if onlyNumbers then entry:setOnlyNumbers(true) end
	self:addChild(entry)
	return entry
end


function EHE_DemoTourWindow:onStart()
	self:applyEntries()
	EHE_DebugTestWindow.ToggleDemo()
	self.startButton:setTitle(EHE_DebugTestWindow.demo and "Stop Tour" or "Start Tour")
end


function EHE_DemoTourWindow:createChildren()
	ISPanel.createChildren(self)

	local presetIDs = {}
	for presetID, _ in pairs(presetCore.PRESETS) do table.insert(presetIDs, presetID) end
	table.sort(presetIDs)

	local rowHeight = EHE_DemoTourWindow.rowHeight
	local y = 10
	self:addChild(ISLabel:new(10, y, rowHeight, "Name", 1, 1, 1, 1, UIFont.Small, true))
	self:addChild(ISLabel:new(170, y, rowHeight, "X, Y, Z", 1, 1, 1, 1, UIFont.Small, true))
	self:addChild(ISLabel:new(340, y, rowHeight, "Event", 1, 1, 1, 1, UIFont.Small, true))
	self:addChild(ISLabel:new(590, y, rowHeight, "Hour", 1, 1, 1, 1, UIFont.Small, true))
	self:addChild(ISLabel:new(670, y, rowHeight, "Crash", 1, 1, 1, 1, UIFont.Small, true))
	self:addChild(ISLabel:new(720, y, rowHeight, "Zombies", 1, 1, 1, 1, UIFont.Small, true))
	y = y+rowHeight

	self.rows = {}
	for _,scene in ipairs(EHE_DebugTestWindow.demoScenes) do
		local row = {scene=scene}
		row.name = self:addEntry(10, y, 150, scene.name)
		row.x = self:addEntry(170, y, 60, scene.x, true)
		row.y = self:addEntry(234, y, 60, scene.y, true)
		row.z = self:addEntry(298, y, 30, scene.z or 0, true)
		table.insert(self.rows, row)

		local presetCombo = ISComboBox:new(340, y, 240, rowHeight-2, self, EHE_DemoTourWindow.onPresetChange, scene)
		presetCombo:initialise()
		self:addChild(presetCombo)
		for _,presetID in ipairs(presetIDs) do presetCombo:addOptionWithData(presetID, presetID) end
		presetCombo:selectData(scene.presetID)

		local hourCombo = ISComboBox:new(590, y, 70, rowHeight-2, self, EHE_DemoTourWindow.onHourChange, scene)
		hourCombo:initialise()
		self:addChild(hourCombo)
		hourCombo:addOptionWithData("-", false)
		for hour=0, 23 do hourCombo:addOptionWithData(tostring(hour)..":00", hour) end
		hourCombo:selectData(scene.hour or false)

		local crashTick = ISTickBox:new(680, y+3, 20, 18, "", self, EHE_DemoTourWindow.onTickChange, scene, "crashIntoBuilding")
		crashTick:initialise()
		self:addChild(crashTick)
		crashTick:addOption("")
		crashTick:setSelected(1, scene.crashIntoBuilding == true)

		local zombieTick = ISTickBox:new(735, y+3, 20, 18, "", self, EHE_DemoTourWindow.onTickChange, scene, "spawnZombies")
		zombieTick:initialise()
		self:addChild(zombieTick)
		zombieTick:addOption("")
		zombieTick:setSelected(1, scene.spawnZombies == true)

		local removeButton = ISButton:new(780, y, 24, rowHeight-2, "X", self, EHE_DemoTourWindow.onRemoveRow)
		removeButton:initialise()
		removeButton.scene = scene
		self:addChild(removeButton)

		y = y+rowHeight
	end

	y = y+10
	self.startButton = ISButton:new(10, y, 120, rowHeight, EHE_DebugTestWindow.demo and "Stop Tour" or "Start Tour", self, EHE_DemoTourWindow.onStart)
	self.startButton:initialise()
	self:addChild(self.startButton)

	local addButton = ISButton:new(140, y, 120, rowHeight, "Add Row", self, EHE_DemoTourWindow.onAddRow)
	addButton:initialise()
	self:addChild(addButton)

	local saveButton = ISButton:new(270, y, 120, rowHeight, "Save", self, EHE_DemoTourWindow.onSave)
	saveButton:initialise()
	self:addChild(saveButton)

	local closeButton = ISButton:new(self.width-130, y, 120, rowHeight, "Close", self, function(window) window:setVisible(false) end)
	closeButton:initialise()
	self:addChild(closeButton)

	self:setHeight(y+rowHeight+10)
end


function EHE_DemoTourWindow:update()
	ISPanel.update(self)
	if self.startButton then self.startButton:setTitle(EHE_DebugTestWindow.demo and "Stop Tour" or "Start Tour") end
end


function EHE_DemoTourWindow:new(x, y, width, height)
	local o = ISPanel:new(x, y, width, height)
	setmetatable(o, self)
	self.__index = self
	o.background = true
	o.backgroundColor = {r=0, g=0, b=0, a=0.8}
	o.borderColor = {r=0.4, g=0.4, b=0.4, a=1}
	o.moveWithMouse = true
	return o
end


function EHE_DebugTestWindow.TemporaryTest()
end

function EHE_DebugTestWindow.printEHEIsoPlayers()
	print("util.getActualLivingPlayers(): ")
	local livingPlayers = util.getActualLivingPlayers()
	for i=1, #livingPlayers do
		local playerObj = livingPlayers[i]
		print(" - "..playerObj:getFullName().." - "..playerObj:getUsername())
	end
end

function EHE_DebugTestWindow.SandboxVarsDUMP()
	print(" - SandboxVars:")
	local optionsSize = getSandboxOptions():getNumOptions()
	for i = 1, optionsSize do
		local option = getSandboxOptions():getOptionByIndex(i-1)
		print(" --- "..tostring(option:getShortName()).." ("..tostring(option:getTableName())..")")
	end
end

function EHE_DebugTestWindow.RTP_indent(n)
	local text = ""
	for i = 0, n do text = text.."   " end
	return text
end

function EHE_DebugTestWindow.RecursiveTablePrint(object, nesting, every_other)
	nesting = nesting or 0
	local text = ""..EHE_DebugTestWindow.RTP_indent(nesting)
	if type(object) == "table" then
		local s = "{ \n"
		for k, v in pairs(object) do
			local items_print = k == "items"
			if type(k) ~= "number" then k = '"'..k..'"' end
			if (not every_other) or (every_other and (not (k % 2 == 0))) then
				s = s..EHE_DebugTestWindow.RTP_indent(nesting+1)
			end
			s = s.."["..k.."] = "..EHE_DebugTestWindow.RecursiveTablePrint(v, nesting+1, items_print)..", "
			if (not every_other) or (every_other and (k % 2 == 0)) then s = s.."\n" end
		end
		text = s.."\n"..EHE_DebugTestWindow.RTP_indent(nesting).."}"
	else
		text = tostring(object)
	end
	return text
end

function EHE_DebugTestWindow.checkSquare()
	local player = getSpecificPlayer(0)
	local square = player:getSquare()
	if not square then print("square is null") return end
	print("square:isOutside() : ", square:isOutside())
	print("square:isSolidFloor() : ", square:isSolidFloor())
	print("square:getRoomID()==-1 : ", square:getRoomID()==-1)
	print("square:isSolid() : ", square:isSolid())
	print("square:isSolidTrans() : ", square:isSolidTrans())
	print("square:getZoneType() : ", square:getZoneType())

	local zonePrint = ""
	local zones = getWorld():getMetaGrid():getZonesAt(square:getX(), square:getY(), 0)
	if zones then
		for i = zones:size(), 1, -1 do
			local zone = zones:get(i-1)
			if zone then
				zonePrint = zonePrint..zone:getType().."("..zone:getOriginalName()..")"..", ".."(d:"..zone:getZombieDensity()..")"
			end
		end
	end
	print("ZONE SCAN: ", zonePrint)
end

function EHE_DebugTestWindow.ZombRandTest(imax)
	local results = {}
	for i = 1, imax do
		local testRand = (ZombRand(13)+1)/10
		results[tostring(testRand)] = (results[tostring(testRand)] or 0) + 1
	end
	print("ZombRand:")
	local output = ""
	for k, v in pairs(results) do output = output..k.." ("..v.." times)\n" end
	print(output)
end

function EHE_DebugTestWindow:CopySchedule()
	local finalText = "SCHEDULE:\n"
	local globalModData = clientCommands.get()
	if globalModData and globalModData.EventsOnSchedule and #globalModData.EventsOnSchedule > 0 then
		for i = 1, #globalModData.EventsOnSchedule do
			local event = globalModData.EventsOnSchedule[i]
			finalText = finalText.."["..i.."]"
			for k, v in pairs(event) do finalText = finalText.."  "..k..":"..tostring(v) end
			finalText = finalText.."\n"
		end
	end
	print(finalText)
	Clipboard.setClipboard(finalText)
end

function EHE_DebugTestWindow.launchHeliTest(presetID, player, moveCloser, crashIt)
	moveCloser = moveCloser or EHE_DebugTestWindow.MOVE_HELI_TEST_CLOSER
	crashIt = crashIt or EHE_DebugTestWindow.TOGGLE_ALL_CRASH
	sendClientCommand("CustomDebugPanel", "launchHeliTest", {presetID=presetID, moveCloser=moveCloser, crashIt=crashIt})
end

function EHE_DebugTestWindow.CheckWeather()
	local CM = getClimateManager()
	print("--- CM:getWindIntensity: "..CM:getWindIntensity())
	print("--- CM:getFogIntensity: "..CM:getFogIntensity())
	print("--- CM:getRainIntensity: "..CM:getRainIntensity())
	print("--- CM:getSnowIntensity: "..CM:getSnowIntensity())
	print("--- CM:getIsThunderStorming:(b) "..tostring(CM:getIsThunderStorming()))
	local willFly, impactOnFlightSafety = util.weatherImpact()
	print("--- willFly: "..tostring(willFly).."   % to crash: "..impactOnFlightSafety*100)
end

function EHE_DebugTestWindow.ClearGlobalModData()
	sendClientCommand("CustomDebugPanel", "clearGlobalModData", {})
end

function EHE_DebugTestWindow.eHeliEvents_SchedulerUnitTest()
	sendClientCommand("CustomDebugPanel", "schedulerUnitTest", {})
end

function EHE_DebugTestWindow.getHumanoidsInFractalRange()
	local player = getSpecificPlayer(0)
	local fractalObjectsFound = isoRangeScan.getHumanoidsInFractalRange(player, 1, 2, "IsoZombie")
	print("-----[ getHumanoidsInFractalRange ]-----")
	for fractalIndex = 1, #fractalObjectsFound do
		print(" "..fractalIndex..":  hostile count:"..#fractalObjectsFound[fractalIndex])
	end
end

function EHE_DebugTestWindow.getHumanoidsInRange()
	local player = getSpecificPlayer(0)
	local objectsFound = isoRangeScan.getHumanoidsInRange(player, 1, "IsoZombie")
	print("-----[ getHumanoidsInRange ]-----")
	print(" objectsFound: ".." count: "..#objectsFound)
	for i = 1, #objectsFound do
		print(" "..i..":  "..tostring(objectsFound[i]:getClass()))
	end
end


local testAllLines = {ALL_LINES={}, DELAYS={}, lastDemoTime=0}

function EHE_DebugTestWindow.testAllLines()
	if #testAllLines.ALL_LINES > 0 then
		testAllLines.ALL_LINES = {}
		testAllLines.DELAYS = {}
		testAllLines.lastDemoTime = 0
		getPlayer():Say("Cancelling testAllLines")
		return
	end
	sendClientCommand("CustomDebugPanel", "getAnnouncerLines", {})
end

function EHE_DebugTestWindow.testAllLinesLOOP()
	if #testAllLines.ALL_LINES > 0 and testAllLines.lastDemoTime < getTimeInMillis() then
		local line = testAllLines.ALL_LINES[1]
		local delay = testAllLines.DELAYS[1]
		testAllLines.lastDemoTime = getTimeInMillis() + delay
		getWorld():getFreeEmitter():playSound(line)
		getPlayer():Say(line)
		table.remove(testAllLines.ALL_LINES, 1)
		table.remove(testAllLines.DELAYS, 1)
	end
end
Events.OnTick.Add(EHE_DebugTestWindow.testAllLinesLOOP)

local function onServerCommand(_module, _command, _data)
	if _module ~= "CustomDebugPanel" then return end
	if _command == "announcerLines" then
		testAllLines.ALL_LINES = _data.lines or {}
		testAllLines.DELAYS = _data.delays or {}
		testAllLines.lastDemoTime = 0

	elseif _command == "teleport" then
		SendCommandToServer("/teleportto ".._data.x..",".._data.y..",".._data.z)
	end
end
Events.OnServerCommand.Add(onServerCommand)


local COLOR_NORMAL = {r=0.90, g=0.90, b=0.90, a=0.90}
local COLOR_TRIGGERED = {r=0.62, g=0.15, b=0.15, a=0.88}

local function buildSortedEntries(events, showTriggered)
	local sorted = {}
	for i = 1, #events do
		local ev = events[i]
		if ev and (showTriggered or not ev.triggered) then
			table.insert(sorted, {idx = i, ev = ev})
		end
	end
	table.sort(sorted, function(a, b)
		local ea, eb = a.ev, b.ev
		if ea.startDay ~= eb.startDay then return ea.startDay < eb.startDay end
		return (ea.startTime or 0) < (eb.startTime or 0)
	end)
	return sorted
end

local function countTriggered(events)
	local n = 0
	for i = 1, #events do if events[i] and events[i].triggered then n = n + 1 end end
	return n
end


function EHE_DebugTestWindow:render()
	ISPanel.render(self)

	local GT = getGameTime()
	local timeStr = string.format("Day: %.2f   Hour: %d", util.getWorldAgeDays(), GT:getHour())
	self:drawText(timeStr, self.listbox.x+15, self.listbox.y-(self.listbox.fontHgt*1.33), 1,1,1,1, self.listbox.font)

	local globalModData = clientCommands.get()
	local events = globalModData and globalModData.EventsOnSchedule
	if not events or #events == 0 then return end

	local totalCount = #events
	local triggeredCount = countTriggered(events)

	if self._lastTotal == totalCount
	and self._lastTriggered == triggeredCount
	and not self._dirty then return end

	self._lastTotal = totalCount
	self._lastTriggered = triggeredCount
	self._dirty = false

	self.listbox.items = {}
	self.listbox.selected = 1

	local sorted = buildSortedEntries(events, EHE_DebugTestWindow.TOGGLE_SHOW_DONE == true)
	for _, entry in ipairs(sorted) do
		self.listbox:addItem("[" .. entry.idx .. "]", entry.ev)
	end

	local rowH = self.listbox.fontHgt
	local listH = math.max(rowH, math.min(10, #sorted) * rowH)
	self.listbox:setHeight(listH)

	local closeY = self.listbox.y + self.listbox.height + 20
	self.Close:setY(closeY)
	self:setHeight(closeY + 28)
end


function EHE_DebugTestWindow.OnOpenPanel()
	local x = ISDebugMenu.instance:getX() + ISDebugMenu.instance:getWidth() + 5
	local y = ISDebugMenu.instance:getY()

	if not EHE_DebugTestWindow.instance then
		EHE_DebugTestWindow.instance = EHE_DebugTestWindow:new(x, y, 600, 200)
		EHE_DebugTestWindow.instance:initialise()
		EHE_DebugTestWindow.instance:addToUIManager()
		EHE_DebugTestWindow.instance:setVisible(true)
		return
	end

	if EHE_DebugTestWindow.instance:getIsVisible() then
		EHE_DebugTestWindow.instance:setVisible(false)
	else
		EHE_DebugTestWindow.instance:setVisible(true)
		EHE_DebugTestWindow.instance:setX(x)
		EHE_DebugTestWindow.instance:setY(y)
	end
end


function EHE_DebugTestWindow:drawScrollingListLine(y, item, alt)
	local ev = item.item
	local col = COLOR_NORMAL
	local text

	if ev and type(ev) == "table" then
		if ev.triggered then col = COLOR_TRIGGERED end
		text = string.format("%s  preset:%-24s  Day:%-6s  Hr:%-3s  done:%s",
			item.text,
			tostring(ev.preset or "?"),
			ev.startDay ~= nil and string.format("%.1f", ev.startDay) or "?",
			tostring(ev.startTime or "?"),
			tostring(ev.triggered or false))
	else
		text = item.text .. "  ERROR (NIL or NOT A TABLE)"
	end

	self:drawText(text, 24, y+(item.height-self.fontHgt)/2, col.r, col.g, col.b, col.a, self.font)
	return y + item.height
end


function EHE_DebugTestWindow:initialise()
	ISPanel.initialise(self)

	local padding = 10
	local yOffset = 8
	local y = padding + 5
	local w = self.width/2 - (padding*1.5)
	local h = 18

	local numeration = 0
	for title, func in pairs(EHE_DebugTestWindow.Tests) do
		numeration = numeration + 1
		local evenNumber = (numeration % 2 == 0)
		local newX, newY
		if evenNumber then
			newX = self.width - w - padding
			newY = y - h - yOffset
		else
			newX = padding
			newY = y
		end

		if type(func) == "table" then
			EHE_DebugTestWindow.addComboList(self, func, title, newX, newY, w, h)
		else
			EHE_DebugTestWindow.addButton(self, func, title, newX, newY, w, h)
		end
		y = newY + h + yOffset
	end

	local font = UIFont.AutoNormSmall
	local fontHeight = getTextManager():getFontHeight(font)

	self.listbox = ISScrollingListBox:new(padding, y+yOffset+(fontHeight*1.33), self.width-(padding*2), fontHeight)
	self.listbox:initialise()
	self.listbox.backgroundColor.a = 0.0
	self.listbox.font = font
	self.listbox.fontHgt = fontHeight
	self.listbox.itemheight = fontHeight
	self.listbox.doDrawItem = EHE_DebugTestWindow.drawScrollingListLine
	self:addChild(self.listbox)

	local closeY = self.listbox.y + self.listbox.height + (padding*2)

	EHE_DebugTestWindow.addButton(self, function() self:close() end, "Close", padding, closeY, w, h)

	self._lastTotal = nil
	self._lastTriggered = nil
	self._dirty = false

	self:setHeight(closeY + 28)
end


function EHE_DebugTestWindow.addButton(UIElement, setFunction, title, x, y, width, height)
	local btn = ISButton:new(x, y, width, height, title, nil, setFunction)
	btn.target = btn
	UIElement[title] = btn
	UIElement:addChild(btn)
end

function EHE_DebugTestWindow:comboSelected()
	local selection = self:getSelected()
	local optionData = self:getOptionData(selection)
	optionData()
end

function EHE_DebugTestWindow.addComboList(UIElement, tableOfFunc, title, x, y, width, height)
	local btnWidth = (width/2) - 2
	local combo = ISComboBox:new(x+btnWidth+4, y, btnWidth, height)
	UIElement:addChild(combo)
	for key, func in pairs(tableOfFunc) do combo:addOptionWithData(key, func) end
	local btn = ISButton:new(x, y, btnWidth, height, title, combo, EHE_DebugTestWindow.comboSelected)
	UIElement:addChild(btn)
end

function EHE_DebugTestWindow:new(x, y, width, height)
	local o = ISPanel:new(x, y, width, height)
	setmetatable(o, self)
	self.__index = self
	o.x = x
	o.y = y
	o.background = true
	o.backgroundColor = {r=0, g=0, b=0, a=0.5}
	o.borderColor = {r=0.4, g=0.4, b=0.4, a=1}
	o.width = width
	o.height = height
	o.anchorLeft = true
	o.anchorRight = false
	o.anchorTop = true
	o.anchorBottom = false
	o.moveWithMouse = true
	return o
end
