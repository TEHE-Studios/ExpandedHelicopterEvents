local presetCore = require("EHE_presetCore.lua")

local config = {}


function config.checkValue(ID)
	local options = PZAPI and PZAPI.ModOptions and PZAPI.ModOptions:getOptions("EHE Streamer Integration")
	local option = options and options:getOption(ID)
	local value = option and option:getValue()
	return value
end


function config.integrationOnly()
	return SandboxVars.ExpandedHeli.StreamerIntegrationOnly == true
end


function config.setIntegrationOnly(option, value)
	local sandboxOptions = getSandboxOptions()
	sandboxOptions:set("ExpandedHeli.StreamerIntegrationOnly", value)
	sandboxOptions:toLua()
	if isClient() then sandboxOptions:sendToServer() end
end


config.allowedPresets = nil
function config.fetchAllowedPresets()
	if config.allowedPresets then return config.allowedPresets end
	config.allowedPresets = {}
	for presetID,presetVariables in pairs(presetCore.PRESETS) do
		if presetVariables.doNotListForStreamerIntegration~=true then
			table.insert(config.allowedPresets, presetID)
		end
	end
	return config.allowedPresets
end


config.comboOptions = nil
function config.generateOptions()
	config.fetchAllowedPresets()
	if config.comboOptions then return end
	config.comboOptions = {"NONE"}
	for _,presetID in pairs(config.allowedPresets) do
		table.insert(config.comboOptions, presetID)
	end
	table.insert(config.comboOptions, "RANDOM")
end


function config.showGuide()
	local width, height = 600, 500
	local modal = ISModalRichText:new((getCore():getScreenWidth()-width)/2, (getCore():getScreenHeight()-height)/2, width, height, getText("UI_EHE_SI_GuideText"), false)
	modal:initialise()
	modal:addToUIManager()
	modal:setAlwaysOnTop(true)
end


function config.syncIntegrationOnly()
	local option = config.integrationOnlyOption
	if not option then return end
	option:setValue(config.integrationOnly())
	option:setEnabled((not isClient()) or isAdmin() or isCoopHost())
end


function config.disableIntegrationOnly()
	if config.integrationOnlyOption then config.integrationOnlyOption:setEnabled(false) end
end


function config.apply()

	---@type
	local options = PZAPI.ModOptions:create("EHE Streamer Integration", getText("UI_Config_EHE_SI"))

	options:addTitle(getText("UI_Config_EHE_SI_IntegrationToolTip1"))
	options:addTitle(getText("UI_Config_EHE_SI_IntegrationToolTip2"))

	options:addButton("EHE_SI_Guide", getText("UI_Config_EHE_SI_Guide"), getText("UI_Config_EHE_SI_GuideTooltip"), config.showGuide)

	config.integrationOnlyOption = options:addTickBox("EHE_SI_IntegrationOnly", getText("UI_Config_EHE_SI_IntegrationOnly"), false, getText("UI_Config_EHE_SI_IntegrationOnlyTooltip"))
	config.integrationOnlyOption.onChangeApply = config.setIntegrationOnly
	config.integrationOnlyOption:setEnabled(false)

	options:addTickBox("EHE_SI_KeysEnabled", getText("UI_Config_EHE_SI_KeysEnabled"), true, getText("UI_Config_EHE_SI_KeysEnabledTooltip"))

	options:addTickBox("EHE_SI_FileBridge", getText("UI_Config_EHE_SI_FileBridge"), false, getText("UI_Config_EHE_SI_FileBridgeTooltip"))

	options:addTickBox("EHE_SI_HaloNote", getText("UI_Config_EHE_SI_HaloNote"), true, getText("UI_Config_EHE_SI_HaloNoteTooltip"))

	options:addTickBox("EHE_SI_KeyPresserTargeted", getText("UI_Config_EHE_SI_KeyPresserTargeted"), true, getText("UI_Config_EHE_SI_KeyPresserTargetedTooltip"))

	options:addTextEntry("EHE_SI_HoursBeforeEvents",
			getText("UI_Config_EHE_SI_HoursBeforeEvents"), "0",
			getText("UI_Config_EHE_SI_HoursBeforeEventsTooltip"))

	options:addTextEntry("EHE_SI_HoursBetweenEvents",
			getText("UI_Config_EHE_SI_HoursBetweenEvents"), "0",
			getText("UI_Config_EHE_SI_HoursBetweenEventsTooltip"))

	for i=1, 9 do
		local combo = options:addComboBox("EHE_SI_Numpad"..i, "Numpad"..i, getText("UI_Config_EHE_SI_NumpadTooltip", tostring(i)))
		config.generateOptions()
		for _,preset in pairs(config.comboOptions) do
			combo:addItem(preset)
		end
	end
end

return config