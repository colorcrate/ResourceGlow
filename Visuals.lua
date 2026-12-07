local _, addon = ...

local directions = {
	UP = { orientation = "VERTICAL", reverse = false },
	DOWN = { orientation = "VERTICAL", reverse = true },
	LEFT = { orientation = "HORIZONTAL", reverse = true },
	RIGHT = { orientation = "HORIZONTAL", reverse = false },
}

local resourceStyles = {
	[0] = { speed = 0.72, pulse = 0.08, sparkSize = 1.0, sparkAlpha = 0.38 }, -- mana: steady, drifting light
	[1] = { speed = 0.58, pulse = 0.30, sparkSize = 1.28, sparkAlpha = 0.52 }, -- rage: heavy ember surges
	[3] = { speed = 1.75, pulse = 0.22, sparkSize = 0.78, sparkAlpha = 0.68 }, -- energy: quick, bright flares
}
local defaultStyle = { speed = 1.0, pulse = 0.14, sparkSize = 0.95, sparkAlpha = 0.48 }

local function setGradient(texture, direction, color, alpha)
	local settings = directions[direction] or directions.UP
	local transparent = CreateColor(color[1], color[2], color[3], 0)
	local bright = CreateColor(color[1], color[2], color[3], alpha)
	if settings.reverse then
		texture:SetGradient(settings.orientation, bright, transparent)
	else
		texture:SetGradient(settings.orientation, transparent, bright)
	end
end

function addon:CreateGlow()
	local frame = CreateFrame("Frame", "ResourceGlowOverlay", UIParent)
	frame:SetFrameStrata("BACKGROUND")
	frame:SetClampedToScreen(true)
	frame:SetMovable(false)
	frame:SetResizable(true)
	frame:SetResizeBounds(160, 100, 1400, 900)
	frame:EnableMouse(false)
	frame:SetScript("OnSizeChanged", function(self)
		if addon.db then
			addon.db.width = math.floor(self:GetWidth() + 0.5)
			addon.db.height = math.floor(self:GetHeight() + 0.5)
		end
	end)

	local base = frame:CreateTexture(nil, "BACKGROUND")
	base:SetAllPoints()
	base:SetGradient("VERTICAL", CreateColor(0.02, 0.04, 0.12, 0.02), CreateColor(0.02, 0.04, 0.12, 0.02))
	frame.base = base

	local field = frame:CreateTexture(nil, "ARTWORK")
	field:SetAllPoints()
	field:SetBlendMode("ADD")
	frame.field = field

	local core = frame:CreateTexture(nil, "ARTWORK")
	core:SetPoint("CENTER")
	core:SetBlendMode("ADD")
	core:SetTexture("Interface\\Buttons\\WHITE8X8")
	frame.core = core

	frame.sparks = {}
	for index = 1, 10 do
		local spark = frame:CreateTexture(nil, "OVERLAY")
		spark:SetTexture("Interface\\Cooldown\\star4")
		spark:SetBlendMode("ADD")
		spark:SetSize(15 + (index % 3) * 7, 15 + (index % 3) * 7)
		spark:SetAlpha(0)
		frame.sparks[index] = spark
	end

	local grip = CreateFrame("Button", nil, frame)
	grip:SetSize(24, 24)
	grip:SetPoint("BOTTOMRIGHT", 0, 0)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:Hide()
	grip:SetScript("OnMouseDown", function()
		if addon.isEditable then frame:StartSizing("BOTTOMRIGHT") end
	end)
	grip:SetScript("OnMouseUp", function()
		frame:StopMovingOrSizing()
		addon:SavePosition()
	end)
	frame.resizeGrip = grip
	frame:SetScript("OnUpdate", function(self, elapsed)
		self.glowTime = (self.glowTime or 0) + elapsed
		local time = self.glowTime
		local intensity = self.currentIntensity or 0.1
		local style = resourceStyles[self.resourcePowerType] or defaultStyle
		local speed = style.speed
		local pulse = 1 - style.pulse * 0.5 + style.pulse * math.sin(time * speed * 2.2)
		self.field:SetAlpha(intensity * pulse)
		self.core:SetAlpha(intensity * 0.48 * pulse)
		for index, spark in ipairs(self.sparks) do
			local phase = (time * speed * (0.06 + intensity * 0.12) + index / #self.sparks) % 1
			local x, y
			local direction = addon.db and addon.db.direction or "UP"
			if direction == "UP" then
				x, y = (phase - 0.5) * self:GetWidth(), -self:GetHeight() * 0.5 + phase * self:GetHeight()
			elseif direction == "DOWN" then
				x, y = (phase - 0.5) * self:GetWidth(), self:GetHeight() * 0.5 - phase * self:GetHeight()
			elseif direction == "LEFT" then
				x, y = self:GetWidth() * 0.5 - phase * self:GetWidth(), (0.5 - phase) * self:GetHeight()
			else
				x, y = -self:GetWidth() * 0.5 + phase * self:GetWidth(), (phase - 0.5) * self:GetHeight()
			end
			spark:ClearAllPoints()
			spark:SetPoint("CENTER", self, "CENTER", x, y)
			local flicker = 0.45 + 0.55 * math.sin(time * (2.4 + index * 0.19) + index)
			spark:SetAlpha(intensity * style.sparkAlpha * flicker)
			local size = (15 + (index % 3) * 7) * style.sparkSize
			spark:SetSize(size, size)
		end
	end)
	self.glow = frame
	self:SetVisualDirection("UP")
	self:SetIntensity(0.1)
end

function addon:SetVisualDirection(direction)
	if not self.glow then return end
	local r, g, b = self:GetResourceColor()
	local color = { r, g, b }
	setGradient(self.glow.field, direction, color, 1)
	setGradient(self.glow.core, direction, color, 0.8)
	local width, height = self.glow:GetSize()
	if width == 0 or height == 0 then width, height = self.db.width, self.db.height end
	if direction == "UP" or direction == "DOWN" then
		self.glow.core:SetSize(width * 0.3, height * 1.35)
	else
		self.glow.core:SetSize(width * 1.35, height * 0.3)
	end
	self.db.direction = direction
end

function addon:SetResourceColor(r, g, b)
	if not self.glow then return end
	local direction = self.db.direction
	self.glow.resourcePowerType = UnitPowerType("player")
	setGradient(self.glow.field, direction, { r, g, b }, 1)
	setGradient(self.glow.core, direction, { r, g, b }, 0.8)
	for _, spark in ipairs(self.glow.sparks) do spark:SetVertexColor(r, g, b) end
end

function addon:SetIntensity(intensity)
	if not self.glow then return end
	self.glow.currentIntensity = intensity
	self.glow.field:SetAlpha(intensity)
	self.glow.core:SetAlpha(intensity * 0.48)
end
