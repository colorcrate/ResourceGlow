local _, addon = ...

local directions = {
	UP = { axis = "VERTICAL", sign = 1 },
	DOWN = { axis = "VERTICAL", sign = -1 },
	LEFT = { axis = "HORIZONTAL", sign = -1 },
	RIGHT = { axis = "HORIZONTAL", sign = 1 },
}

local styles = {
	[0] = { speed = 0.34, pulse = 0.13, length = 1.20, flicker = 0.9 }, -- Mana drifts.
	[1] = { speed = 0.48, pulse = 0.40, length = 1.00, flicker = 1.5 }, -- Rage surges.
	[3] = { speed = 0.90, pulse = 0.25, length = 0.75, flicker = 2.8 }, -- Energy flickers.
}
local defaultStyle = { speed = 0.45, pulse = 0.20, length = 1, flicker = 1.2 }

local function gradientTexture(frame, layer)
	local texture = frame:CreateTexture(nil, layer)
	texture:SetColorTexture(1, 1, 1, 1)
	texture:SetBlendMode("ADD")
	return texture
end

local function place(texture, frame, vertical, cross, along, acrossSize, alongSize)
	if vertical then
		texture:SetPoint("CENTER", frame, "CENTER", cross, along)
		texture:SetSize(acrossSize, alongSize)
	else
		texture:SetPoint("CENTER", frame, "CENTER", along, cross)
		texture:SetSize(alongSize, acrossSize)
	end
end

local function animate(frame, elapsed)
	frame.time = frame.time + elapsed
	local direction, style, intensity = frame.direction, frame.style, frame.intensity
	if not direction then return end
	local time = frame.time
	local vertical = direction.axis == "VERTICAL"
	local width, height = frame:GetSize()
	if width <= 0 or height <= 0 then return end
	local across, along = width, height
	if not vertical then across, along = height, width end

	local pulse = 1 - style.pulse * (0.5 - 0.5 * math.sin(time * style.speed * 8))
	frame.field:SetAlpha(intensity * (0.65 + 0.30 * pulse))
	local brightness = (0.22 + intensity * 0.78) * pulse
	for index, mote in ipairs(frame.motes) do
		local progress = (time * style.speed * mote.speed + mote.phase) % 1
		local cross = (mote.lane + 0.042 * math.sin(time * 1.7 + index)) * across
		local halfLength = along * mote.length * style.length * 0.5
		local position = direction.sign * (progress - 0.5) * (along - 2 * halfLength)
		local thickness = math.max(1, math.min(across * mote.width, 10))
		local fade = math.sin(progress * math.pi)
		local flicker = 0.72 + 0.28 * math.sin(time * style.flicker * 6 + index)
		local alpha = fade * flicker * brightness

		place(mote.first, frame, vertical, cross, position - halfLength * 0.5, thickness, halfLength)
		place(mote.second, frame, vertical, cross, position + halfLength * 0.5, thickness, halfLength)
		mote.first:SetAlpha(alpha * 0.55)
		mote.second:SetAlpha(alpha * 0.55)
		local sparkSize = math.min(across * 0.18, 2 * halfLength, math.max(6, thickness * 2.5))
		place(mote.spark, frame, vertical, cross, position, sparkSize, sparkSize)
		mote.spark:SetAlpha(alpha * 0.88)
	end
end

local function createVisual(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame.time = 0
	frame.field = gradientTexture(frame, "BACKGROUND")
	frame.field:SetAllPoints()
	frame.motes = {}
	for index = 1, 7 do
		local spark = frame:CreateTexture(nil, "OVERLAY")
		spark:SetTexture("Interface\\Cooldown\\star4")
		spark:SetBlendMode("ADD")
		frame.motes[index] = {
			first = gradientTexture(frame, "ARTWORK"),
			second = gradientTexture(frame, "ARTWORK"),
			spark = spark,
			lane = ((index * 5) % 7 - 3) * 0.118,
			phase = (index * 0.38) % 1,
			speed = 0.36 + (index % 3) * 0.11,
			length = 0.13 + (index % 4) * 0.058,
			width = 0.011 + (index % 3) * 0.009,
		}
	end
	frame:SetScript("OnUpdate", animate)
	frame:SetScript("OnSizeChanged", function(self) animate(self, 0) end)
	return frame
end

function addon:SetGlowState(frame, direction, powerType, color, intensity)
	local axis = directions[direction]
	frame.intensity = intensity
	if frame.direction == axis and frame.color == color and frame.powerType == powerType then return end
	frame.direction, frame.color, frame.powerType = axis, color, powerType
	frame.style = styles[powerType] or defaultStyle
	local r, g, b = unpack(color)
	local transparent = CreateColor(r, g, b, 0)
	local fieldColor = CreateColor(r, g, b, 0.56)
	local streakColor = CreateColor(r, g, b, 0.90)
	if axis.sign == 1 then
		frame.field:SetGradient(axis.axis, fieldColor, transparent)
	else
		frame.field:SetGradient(axis.axis, transparent, fieldColor)
	end
	for _, mote in ipairs(frame.motes) do
		mote.first:SetGradient(axis.axis, transparent, streakColor)
		mote.second:SetGradient(axis.axis, streakColor, transparent)
		mote.spark:SetVertexColor(r, g, b)
	end
	animate(frame, 0)
end

function addon:CreateGlow()
	local frame = createVisual(UIParent)
	frame:SetFrameStrata("BACKGROUND")
	frame:SetClampedToScreen(true)
	frame:SetResizable(true)
	frame:SetResizeBounds(self.minSize, self.minSize, self.maxSize.width, self.maxSize.height)
	frame:EnableMouse(false)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		addon:SavePosition()
	end)

	local controls = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	controls:SetAllPoints()
	controls:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	controls:SetBackdropBorderColor(1, 0.82, 0, 0.8)
	controls:Hide()
	frame.editControls = controls

	local grip = CreateFrame("Button", nil, controls)
	grip:SetSize(24, 24)
	grip:SetPoint("BOTTOMRIGHT")
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then frame:StartSizing("BOTTOMRIGHT") end
	end)
	grip:SetScript("OnMouseUp", function(_, button)
		if button == "LeftButton" then
			frame:StopMovingOrSizing()
			addon:SavePosition()
		end
	end)

	local lock = CreateFrame("Button", nil, controls, "UIPanelButtonTemplate")
	lock:SetSize(64, 22)
	lock:SetPoint("BOTTOMLEFT", controls, "TOPLEFT", 0, 2)
	lock:SetClampedToScreen(true)
	lock:SetText("Done")
	lock:SetScript("OnClick", function()
		addon:SetEditable(false)
		addon:OpenOptions()
	end)
	frame:Hide()
	self.glow = frame
end

function addon:CreateGlowPreview(holder)
	self.previewHolder = holder
	self.preview = createVisual(holder)
	self.preview:SetPoint("CENTER")
	holder:SetScript("OnSizeChanged", function() self:ResizePreview() end)
end

function addon:ResizePreview()
	if not self.preview then return end
	local width, height = self.previewHolder:GetSize()
	if width <= 12 or height <= 12 then return end
	local db = self.db
	local scale = math.min((width - 12) / db.width, (height - 12) / db.height, 1)
	self.preview:SetSize(db.width * scale, db.height * scale)
end
