local config = require("EHE_SI_config.lua")

local bridge = {}

bridge.inputFile = "EHE_SI_input.txt"
bridge.statusFile = "EHE_SI_status.txt"
bridge.pollMS = 1000
bridge.lastPoll = 0
bridge.linesRead = false


function bridge.writeStatus(data)
	if config.checkValue("EHE_SI_FileBridge") ~= true then return end
	local writer = getModStorage():writer(bridge.statusFile)
	writer:write(tostring(data.status).."|"..tostring(data.presetID or data.reason or "").."|"..tostring(data.viewer or "").."|"..tostring(data.day or "").."|"..tostring(data.hour or "").."\r\n")
	writer:close()
end


function bridge.showHaloNote(data)
	if config.checkValue("EHE_SI_HaloNote") == false or (not data.viewer) then return end
	local player = getPlayer()
	if player then player:setHaloNote(getText("UI_EHE_SI_ViewerSent", data.viewer), 145, 100, 255, 300) end
end


function bridge.receive(command, data)
	bridge.writeStatus(data)
	if command == "launched" then bridge.showHaloNote(data) end
end


function bridge.send(player, command, data)
	if isServer() then
		sendServerCommand(player, "EHE_SI_Integration", command, data)
		return
	end
	bridge.receive(command, data)
end


function bridge.onServerCommand(_module, _command, _data)
	if _module == "EHE_SI_Integration" then bridge.receive(_command, _data) end
end


function bridge.poll(request)
	if config.checkValue("EHE_SI_FileBridge") ~= true then return end
	local currentTime = getTimeInMillis()
	if bridge.lastPoll+bridge.pollMS > currentTime then return end
	bridge.lastPoll = currentTime

	local storage = getModStorage()
	if not bridge.linesRead then
		storage:writer(bridge.inputFile):close()
		bridge.linesRead = 0
		return
	end

	local reader = storage:reader(bridge.inputFile)
	if not reader then return end
	local lines = {}
	while true do
		local line = reader:readLine()
		if not line then break end
		table.insert(lines, line)
	end
	reader:close()
	if #lines < bridge.linesRead then bridge.linesRead = 0 end

	for i=bridge.linesRead+1, #lines do
		local line = lines[i]
		local fields = luautils.split(line, "|")
		local presetID = fields[1] and fields[1]:trim()
		local viewer = fields[2] and fields[2]:trim()
		if viewer == "" then viewer = nil end
		if presetID and presetID ~= "" then request(presetID, viewer) end
	end
	bridge.linesRead = #lines
end


return bridge
