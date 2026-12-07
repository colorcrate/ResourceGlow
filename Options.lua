local _, addon = ...

local function createLabel(parent, text, x, y)
	local label = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	label:SetPoint("TOPLEFT", x, y)
	label:SetText(text)
	return label
end

local function createButton(parent, text, width, x, y, callback)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width, 24)
	button:SetPoint("TOPLEFT", x, y)
	button:SetText(text)
	button:SetScript("OnClick", callback)
	return button
end

local function createInput(parent, width, x, y, value)
	local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	input:SetSize(width, 24)
	input:SetPoint("TOPLEFT", x, y)
	input:SetAutoFocus(false)
	input:SetText(value or "")
	input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	return input
end

function addon:CreateOptions()
	local panel = CreateFrame("Frame", "ResourceGlowOptions", UIParent, "BasicFrameTemplateWithInset")
	panel:SetSize(430, 390)
	panel:SetPoint("CENTER")
	panel:SetFrameStrata("DIALOG")
	panel:SetMovable(true)
	panel:EnableMouse(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", panel.StartMoving)
	panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
	panel:Hide()
	panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	panel.title:SetPoint("LEFT", panel.TitleBg, "LEFT", 8, 0)
	panel.title:SetText("ResourceGlow")

	createLabel(panel, "Breakpoint abilities (highest-impact first through third)", 22, -38)
	local spellInputs = {}
	for index = 1, 3 do
		createLabel(panel, "" .. index .. ".", 24, -66 - (index - 1) * 34)
		spellInputs[index] = createInput(panel, 330, 48, -60 - (index - 1) * 34, self.db.spells[index])
		spellInputs[index]:SetScript("OnEnterPressed", function(input) input:ClearFocus() end)
	end

	createLabel(panel, "Glow direction", 22, -178)
	local directions = { "UP", "DOWN", "LEFT", "RIGHT" }
	local directionIndex = 1
	for index, direction in ipairs(directions) do
		if direction == self.db.direction then directionIndex = index end
	end
	local directionButton = createButton(panel, "Direction: " .. directions[directionIndex], 170, 22, -202, function(button)
		directionIndex = directionIndex % #directions + 1
		button:SetText("Direction: " .. directions[directionIndex])
		addon:SetVisualDirection(directions[directionIndex])
	end)

	createLabel(panel, "Display", 218, -178)
	local displayModes = { "ALWAYS", "COMBAT" }
	local displayIndex = self.db.displayMode == "COMBAT" and 2 or 1
	local displayButton = createButton(panel, "Show: " .. (displayIndex == 1 and "Always" or "In combat"), 170, 218, -202, function(button)
		displayIndex = displayIndex % #displayModes + 1
		self.db.displayMode = displayModes[displayIndex]
		button:SetText("Show: " .. (displayIndex == 1 and "Always" or "In combat"))
		addon:UpdateState()
	end)

	createLabel(panel, "Width", 24, -246)
	local widthInput = createInput(panel, 75, 70, -240, tostring(self.db.width))
	createLabel(panel, "Height", 170, -246)
	local heightInput = createInput(panel, 75, 220, -240, tostring(self.db.height))

	createLabel(panel, "Use Move / Size, then drag the glow or its bottom-right handle.", 22, -276)
	local editButton = createButton(panel, "Move / Size: Off", 142, 22, -302, function(button)
		addon:SetEditable(not addon.isEditable)
		button:SetText("Move / Size: " .. (addon.isEditable and "On" or "Off"))
	end)
	createButton(panel, "Save settings", 120, 174, -302, function()
		for index = 1, 3 do
			addon.db.spells[index] = strtrim(spellInputs[index]:GetText())
		end
		local width = tonumber(widthInput:GetText())
		local height = tonumber(heightInput:GetText())
		if width then addon.db.width = math.max(160, math.min(1400, width)) end
		if height then addon.db.height = math.max(100, math.min(900, height)) end
		addon:ApplyPosition()
		addon:SetVisualDirection(directions[directionIndex])
		addon:UpdateState()
		panel:Hide()
	end)
	createButton(panel, "Reset position", 106, 302, -302, function()
		addon.db.point, addon.db.relativePoint = "CENTER", "CENTER"
		addon.db.x, addon.db.y = 0, 0
		addon:ApplyPosition()
	end)

	self.options = panel
	SLASH_RESOURCEGLOW1 = "/resourceglow"
	SLASH_RESOURCEGLOW2 = "/rg"
	SlashCmdList.RESOURCEGLOW = function()
		for index = 1, 3 do spellInputs[index]:SetText(addon.db.spells[index] or "") end
		widthInput:SetText(tostring(addon.db.width))
		heightInput:SetText(tostring(addon.db.height))
		panel:Show()
	end
end
