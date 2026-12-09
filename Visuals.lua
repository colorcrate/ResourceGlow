local addonName, addon = ...

local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\"
-- Texture corners in upper-left, lower-left, upper-right, lower-right order.
local directions = {
	UP = { vertical = true, sign = 1, coords = { 0, 0, 0, 1, 1, 0, 1, 1 } },
	DOWN = { vertical = true, sign = -1, coords = { 1, 1, 1, 0, 0, 1, 0, 0 } },
	LEFT = { vertical = false, sign = -1, coords = { 1, 0, 0, 0, 1, 1, 0, 1 } },
	RIGHT = { vertical = false, sign = 1, coords = { 0, 1, 1, 1, 0, 0, 1, 0 } },
}

local styles = {
	[0] = { file = "Star.tga", speed = 0.82, rise = 1.5, size = 0.59, wobble = 0.027, twinkle = true },
	[1] = { file = "Lightning.tga", speed = 1.42, density = 0.69, bolt = true },
	[3] = { file = "Ember.tga", speed = 1.0, rise = 1.25, size = 0.50, wobble = 0.006, fan = math.rad(55) },
}
local defaultStyle = { file = "Ember.tga", speed = 1.0, rise = 1.0, size = 1.0, wobble = 0.006, fan = math.rad(43) }

local tiers = {
	[0] = { waveRate = 0.14, glow = 0.39, body = 0.11, interval = 0.63, life = 3.5, moteAlpha = 0.43 },
	[1] = { waveRate = 0.24, glow = 0.55, body = 0.24, interval = 0.40, life = 3.0, moteAlpha = 0.64 },
	[2] = { waveRate = 0.48, glow = 0.68, body = 0.46, interval = 0.23, life = 2.3, moteAlpha = 0.80 },
	[3] = { waveRate = 0.87, glow = 0.83, body = 0.92, interval = 0.105, life = 1.72, moteAlpha = 1.00 },
}
local minFill = 0.12
local glowGrid, glowTile, glowFrames = 8, 128, 16
local glowBaseCrop = 0.27 -- A flat base starts above the rounded section of the artwork.
-- Each join pairs similar silhouettes in the original and reflected sequences.
local reflectedJoins = {
	[0] = { [4] = 13, [5] = 14, [12] = 5, [13] = 6 },
	[1] = { [4] = 14, [5] = 14, [12] = 6, [13] = 6 },
	[2] = { [5] = 14, [12] = 7, [13] = 6 },
	[3] = { [1] = 1, [6] = 13, [12] = 7, [13] = 6 },
}
addon.tierLabels = { [0] = "Idle", "33%", "66%", "100%" }
local previewSecondsPerTier = 2.5
local waveDuration, waveSpacing = 0.48, 0.085
local burstFlash = { 0.12, 0.18, 0.24 }
local burstSparkleCounts = { 5, 7, 9 }
local burstSparkleLife = { [0] = 1.12, [1] = 0.84 } -- Mana lingers and Rage flashes quickly.
local burstSampleInterval = 0.05
local fullPowerReach = 1.28
local heartbeatPeriod, heartbeatDuration, heartbeatGap = 1.15, 0.34, 0.16
-- The atlas has one original and one alternate stroke at each of these angles on each side.
local boltAngles = { 18, 29, 41, 53, 64, 71, 78, 82 }

local function lightTexture(frame, layer, file, blend)
	local texture = frame:CreateTexture(nil, layer)
	texture:SetTexture(media .. file)
	texture:SetBlendMode(blend or "ADD")
	texture:SetSnapToPixelGrid(false)
	texture:SetTexelSnappingBias(0)
	texture:SetAlpha(0)
	return texture
end

local function place(region, frame, direction, cross, position, width, length)
	if direction.vertical then
		region:SetPoint("CENTER", frame, "CENTER", cross, position)
		region:SetSize(width, length)
	else
		region:SetPoint("CENTER", frame, "CENTER", position, cross)
		region:SetSize(length, width)
	end
end

local function setAtlasCell(texture, coords, cell, columns, rows, tileSize, crop, reflected)
	-- Sample the center of the outer texels so the next tile never bleeds into the crest.
	local inset = 0.5 / tileSize
	local left = (cell % columns + inset) / columns
	local top = (math.floor(cell / columns) + inset) / rows
	local width = (1 - 2 * inset) / columns
	local height = (1 - 2 * inset - crop) / rows
	if reflected then left, width = left + width, -width end
	texture:SetTexCoord(left + coords[1] * width, top + coords[2] * height,
		left + coords[3] * width, top + coords[4] * height,
		left + coords[5] * width, top + coords[6] * height,
		left + coords[7] * width, top + coords[8] * height)
end

local function setGlowCell(frame, texture, cell, reflected)
	setAtlasCell(texture, frame.direction.coords, cell, glowGrid, glowGrid, glowTile, frame.baseCrop, reflected)
end

local function setBoltCell(mote, direction)
	setAtlasCell(mote.texture, direction.coords, mote.variant or 0, 8, 4, 64, 0)
end

local function random(frame)
	-- A private random sequence keeps the displays independent.
	frame.randomState = (frame.randomState * 16807) % 2147483647
	return frame.randomState / 2147483647
end

local function chooseNextPose(frame)
	local join = reflectedJoins[frame.currentTier][frame.waveFrame]
	if join and frame.waveJoinDelay == 0 and random(frame) < 0.48 then
		frame.nextWaveFrame, frame.nextWaveReflected = join, not frame.waveReflected
	else
		frame.nextWaveFrame, frame.nextWaveReflected = (frame.waveFrame + 1) % glowFrames, frame.waveReflected
	end
end

local function animateField(frame, direction, tier, elapsed, across, along)
	local fill = frame.targetFill
	if frame.fill then
		fill = frame.fill + (fill - frame.fill) * (1 - math.exp(-elapsed * 16))
		if math.abs(fill - frame.targetFill) < 0.001 then fill = frame.targetFill end
	end
	if frame.fill ~= fill or frame.fieldAcross ~= across or frame.fieldAlong ~= along then
		frame.fill, frame.fieldAcross, frame.fieldAlong = fill, across, along
		place(frame.gradient, frame, direction, 0, along * (fill - 1) * 0.5 * direction.sign, across, along * fill)
	end

	-- Both orientations advance normally. A matched pose can redirect the next section of the flame.
	if not frame.nextWaveFrame then chooseNextPose(frame) end
	local blend = frame.waveBlend + math.min(elapsed, 0.25) * tier.waveRate * frame.style.speed * glowFrames
	while blend >= 1 do
		blend = blend - 1
		if frame.waveReflected ~= frame.nextWaveReflected then
			frame.waveJoinDelay = 3
		elseif frame.waveJoinDelay > 0 then
			frame.waveJoinDelay = frame.waveJoinDelay - 1
		end
		frame.waveFrame, frame.waveReflected = frame.nextWaveFrame, frame.nextWaveReflected
		chooseNextPose(frame)
		frame.glowCellsDirty = true
	end
	frame.waveBlend = blend
	if frame.glowCellsDirty then
		frame.glowCellsDirty = false
		local offset = frame.currentTier * glowFrames
		setGlowCell(frame, frame.field, offset + frame.waveFrame, frame.waveReflected)
		setGlowCell(frame, frame.nextField, offset + frame.nextWaveFrame, frame.nextWaveReflected)
		setGlowCell(frame, frame.burstFlash, offset + frame.waveFrame, frame.waveReflected)
	end
	frame.field:SetAlpha(tier.glow * (1 - blend))
	frame.nextField:SetAlpha(tier.glow * blend)
end

local function spawnMote(frame, tier, style, motes)
	for _, mote in ipairs(motes) do
		if not mote.age then
			mote.age = 0
			mote.brightness = 0.66 + random(frame) * 0.34
			mote.reach = frame.fill
			if style.bolt then
				mote.life = 0.072 + random(frame) * 0.064
				if random(frame) < 0.26 then mote.life = mote.life + 0.028 + random(frame) * 0.022 end
				mote.height = random(frame) ^ 1.8 * 0.88
				mote.variant = math.floor(random(frame) * 16)
				local angle = math.rad(boltAngles[mote.variant % 8 + 1])
				mote.boltAcross, mote.boltAlong = math.sin(angle), math.cos(angle)
				mote.boltSide = mote.variant < 8 and -1 or 1
				mote.restrikeVariant = random(frame) < 0.38 and mote.variant + 16 or nil
				mote.size = 8 + random(frame) ^ 1.32 * 34
				mote.drift = 2 + random(frame) * 3
				setBoltCell(mote, frame.direction)
			else
				mote.life = tier.life / (style.speed * style.rise) * (0.68 + random(frame) * 0.70)
				mote.lane = (random(frame) - 0.5) * (style.fan and 0.26 or 0.58)
				if style.fan then
					mote.slope = math.tan((random(frame) * 2 - 1) * style.fan)
				else
					mote.slope = mote.lane * (0.18 + random(frame) * 0.32)
				end
				mote.phase = random(frame) * math.pi * 2
				mote.wobble = 2.2 + random(frame) * 3.1
				mote.twinkleRate = 1.9 + random(frame) * 2.2
				mote.size = (10 + random(frame) * 12) * style.size
			end
			if mote.fullPower then
				mote.brightness = 0.35 + mote.brightness * 0.65
				mote.size = mote.size * (style.bolt and 1.15 or 1.34)
				if style.bolt then
					mote.height = 0.13 + mote.height * 0.95
					mote.drift = mote.drift * 1.35
				else
					mote.life = mote.life * 0.92
				end
			end
			return
		end
	end
end

local function drawBolt(frame, mote, direction, tier, progress, sizeScale, across, along)
	local reachScale = mote.fullPower and fullPowerReach or 1
	local span = along * math.min(mote.reach, frame.fill) * 0.91 * reachScale
	local sideways, forward = mote.boltAcross, mote.boltAlong
	-- Limit the travel distance along the ray so wide bolts keep their angle near the edges.
	local acrossExtent, alongExtent = 0.44 * sideways + 0.16 * forward, 0.44 * forward + 0.16 * sideways
	local size = math.min(mote.size * sizeScale, span / (2 * alongExtent), across * 0.48 / acrossExtent)
	local halfAcross, halfAlong = size * acrossExtent, size * alongExtent
	local far = math.max(0, math.min((span - halfAlong) / forward, (across * 0.48 - halfAcross) / sideways))
	local near = math.min(halfAlong / forward, far)
	local drift = math.min(mote.drift, far - near)
	local distance = near + (far - near - drift) * mote.height + drift * progress
	local crossSign = direction.vertical and direction.sign or -direction.sign
	local cross = distance * sideways * mote.boltSide * crossSign
	local rise = distance * forward
	if mote.restrikeVariant and progress >= 0.36 then
		mote.variant, mote.restrikeVariant = mote.restrikeVariant, nil
		setBoltCell(mote, direction)
	end
	local flash = 1
	if progress >= 0.68 then
		flash = 0.84 * ((1 - progress) / 0.32) ^ 2
	elseif progress >= 0.44 then
		flash = 0.84
	elseif progress >= 0.27 then
		flash = 0.06
	end
	place(mote.texture, frame, direction, cross, (rise - along * 0.5) * direction.sign, size, size)
	local brightness = mote.fullPower and 1.56 or 1.36
	mote.texture:SetAlpha(math.min(1, tier.moteAlpha * mote.brightness * brightness * flash))
end

local function drawRisingMote(frame, mote, direction, tier, style, progress, sizeScale, across, along)
	local reachScale = mote.fullPower and fullPowerReach or 1
	local reach = along * mote.reach * reachScale
	local width = mote.size * sizeScale
	local length = math.min(width, reach * 0.47)
	local travel = progress * (style.fan and (1.23 - 0.23 * progress) or (0.82 + 0.18 * progress))
	local wobble = style.wobble * (math.sin(mote.phase + mote.age * mote.wobble) - math.sin(mote.phase))
	local room = across - width
	local origin = mote.lane * room
	local distance = reach - length
	local spread = mote.slope * (style.fan and distance or math.min(room, reach * 1.15))
	local cross = origin + travel * spread
	cross = cross + wobble * math.min(room, 145)
	local edgeFade = 1
	if style.fan then
		-- Keep the launch angle on narrow frames and let sparks fade as they approach the sides.
		edgeFade = math.min(1, (room * 0.48 - math.abs(cross)) / (room * 0.13))
		if edgeFade <= 0 then
			mote.age = nil
			mote.texture:SetAlpha(0)
			return
		end
	end
	local rise = length * 0.5 + travel * distance
	local fade = math.min(1, progress * 11, (1 - progress) * 4.5)
	local crestFade = math.max(0, math.min(1, (along * frame.fill * reachScale - rise) / length))
	local twinkle = 1
	if style.twinkle then
		local phase = (mote.age * mote.twinkleRate + mote.phase / (math.pi * 2)) % 1
		twinkle = 0.17 + 0.83 * math.max(0, 1 - math.abs(phase - 0.5) / 0.16) ^ 1.6
	end
	place(mote.texture, frame, direction, cross, (rise - along * 0.5) * direction.sign, width, length)
	mote.texture:SetAlpha(tier.moteAlpha * mote.brightness * fade * crestFade * twinkle * edgeFade)
end

local function animateMotes(frame, motes, direction, tier, style, elapsed, across, along)
	local sizeScale = math.min(1, math.min(across, along) / 145)
	for _, mote in ipairs(motes) do
		if mote.age then
			mote.age = mote.age + elapsed
			local progress = mote.age / mote.life
			if progress >= 1 then
				mote.age = nil
				mote.texture:SetAlpha(0)
			elseif style.bolt then
				drawBolt(frame, mote, direction, tier, progress, sizeScale, across, along)
			else
				drawRisingMote(frame, mote, direction, tier, style, progress, sizeScale, across, along)
			end
		end
	end

	motes.spawnDelay = motes.spawnDelay - elapsed
	if motes.spawnDelay <= 0 then
		spawnMote(frame, tier, style, motes)
		motes.spawnDelay = tier.interval * motes.intervalScale / (style.speed * (style.density or 1))
			* (0.50 + random(frame) * 1.14)
	end
end

local function clearMotes(motes)
	for _, mote in ipairs(motes) do
		mote.age = nil
		mote.texture:SetAlpha(0)
	end
	motes.spawnDelay = 0
end

local function createMotes(parent, count, fullPower)
	local motes = { spawnDelay = 0, intervalScale = fullPower and 0.8 or 1, fullPower = fullPower }
	for index = 1, count do
		motes[index] = { texture = lightTexture(parent, "ARTWORK", "Ember.tga"), fullPower = fullPower }
	end
	return motes
end

local function styleMotes(motes, orientation, style, styleChanged, color)
	local white = style.bolt and 0.54 or 0.34
	if motes.fullPower then white = white + 0.16 end
	local r, g, b = unpack(color)
	for _, mote in ipairs(motes) do
		local texture = mote.texture
		if styleChanged then texture:SetTexture(media .. style.file) end
		if style.bolt then setBoltCell(mote, orientation) else texture:SetTexCoord(unpack(orientation.coords)) end
		texture:SetVertexColor(white + (1 - white) * r, white + (1 - white) * g, white + (1 - white) * b)
	end
end

local function clearBurstSparkles(sparkles)
	if not sparkles then return end
	for _, sparkle in ipairs(sparkles) do
		if sparkle.visible then
			sparkle.visible = false
			sparkle.texture:SetAlpha(0)
		end
	end
end

local function prepareBurstSparkles(frame, parent, sparkles, tier)
	sparkles = sparkles or {}
	clearBurstSparkles(sparkles)
	local lifeScale = burstSparkleLife[frame.powerType] or 1
	local r, g, b = unpack(frame.color)
	for index = 1, burstSparkleCounts[tier] do
		local sparkle = sparkles[index]
		if not sparkle then
			sparkle = { texture = lightTexture(parent, "OVERLAY", "Star.tga") }
			sparkles[index] = sparkle
		end
		sparkle.delay = (index - 1) * 0.008 + random(frame) * 0.055
		sparkle.life = (0.17 + random(frame) * 0.15) * lifeScale
		sparkle.origin = (random(frame) - 0.5) * 0.16
		sparkle.spread = (random(frame) - 0.5) * 0.76
		sparkle.reach = 0.24 + 0.13 * tier + random(frame) * 0.24
		sparkle.size = 4.6 + 0.65 * tier + random(frame) * 5
		sparkle.brightness = 0.70 + random(frame) * 0.30
		sparkle.twinkle = random(frame) * math.pi * 2
		sparkle.texture:SetVertexColor(0.61 + 0.39 * r, 0.61 + 0.39 * g, 0.61 + 0.39 * b)
	end
	return sparkles
end

local function drawBurstSparkles(sparkles, tier, elapsed, frame, direction, across, along)
	local sizeScale = math.min(1, math.min(across, along) / 88)
	for index = 1, burstSparkleCounts[tier] do
		local sparkle = sparkles[index]
		local age = (elapsed - sparkle.delay) / sparkle.life
		if age > 0 and age < 1 then
			local travel = 1 - (1 - age) ^ 1.65
			local size = sparkle.size * sizeScale
			local cross = (sparkle.origin + sparkle.spread * travel) * (across - size)
			local rise = size * 0.5 + along * sparkle.reach * travel
			local twinkle = 0.66 + 0.34 * math.abs(math.sin(sparkle.twinkle + age * 9))
			local alpha = sparkle.brightness * math.min(1, age * 11) * (1 - age) ^ 1.25 * twinkle
			place(sparkle.texture, frame, direction, cross, (rise - along * 0.5) * direction.sign, size, size)
			sparkle.texture:SetAlpha(alpha)
			sparkle.visible = true
		elseif sparkle.visible then
			sparkle.visible = false
			sparkle.texture:SetAlpha(0)
		end
	end
end

local function clearTierBurst(frame)
	frame.burstStart = nil
	frame.burstFlash:SetAlpha(0)
	for _, texture in ipairs(frame.waves) do texture:SetAlpha(0) end
	clearBurstSparkles(frame.burstSparkles)
end

local function styleWaves(waves, coords, r, g, b)
	for _, texture in ipairs(waves) do
		texture:SetTexCoord(unpack(coords))
		texture:SetVertexColor(0.74 + 0.26 * r, 0.74 + 0.26 * g, 0.74 + 0.26 * b)
	end
end

local function startTierBurst(frame, tier)
	clearTierBurst(frame)
	frame.burstTier, frame.burstStart = tier, frame.time
	frame.burstSparkles = prepareBurstSparkles(frame, frame.waveLayer, frame.burstSparkles, tier)
end

local function drawWave(texture, age, frame, direction, across, along, scale, brightness)
	if age <= 0 or age >= 1 then
		texture:SetAlpha(0)
		return
	end
	local expansion = 1 - (1 - age) ^ 2.4
	local reach = along * scale
	local width = across * 0.98 * scale * (0.30 + 0.70 * expansion)
	local length = reach * (0.19 + 0.65 * expansion)
	local lift = reach * 0.16 * expansion
	local position = ((length - along) * 0.5 + lift) * direction.sign
	local fade = math.max(0, (age - 0.28) / 0.72)
	place(texture, frame, direction, 0, position, width, length)
	texture:SetAlpha(brightness * math.min(1, age * 22) * (1 - fade * fade))
end

local function drawWaves(waves, tier, elapsed, frame, direction, across, along)
	for index = 1, tier + 1 do
		local age = (elapsed - (index - 1) * waveSpacing) / waveDuration
		local echo = index == tier + 1
		drawWave(waves[index], age, frame, direction, across, along, echo and 0.90 or 1, echo and 0.10 or 1)
	end
end

local function setHeartbeat(frame, active)
	if active then
		if not frame.heartbeatWaves then
			frame.heartbeatWaves = {
				lightTexture(frame.fullPowerLayer, "OVERLAY", "Wave.tga"),
				lightTexture(frame.fullPowerLayer, "OVERLAY", "Wave.tga"),
			}
			styleWaves(frame.heartbeatWaves, frame.direction.coords, unpack(frame.color))
		end
		frame.heartbeatStart = frame.heartbeatStart or frame.time
	elseif frame.heartbeatStart then
		frame.heartbeatStart = nil
		for _, texture in ipairs(frame.heartbeatWaves) do texture:SetAlpha(0) end
	end
end

local function animateHeartbeat(frame, direction, across, along)
	local phase = (frame.time - frame.heartbeatStart) % heartbeatPeriod
	drawWave(frame.heartbeatWaves[1], phase / heartbeatDuration, frame, direction, across, along, 0.90, 0.22)
	drawWave(frame.heartbeatWaves[2], (phase - heartbeatGap) / heartbeatDuration, frame, direction, across, along, 0.80, 0.12)
end

local function animateTierBurst(frame, direction, across, along)
	local tier = frame.burstTier
	local elapsed = frame.time - frame.burstStart
	if elapsed >= waveDuration + tier * waveSpacing then
		clearTierBurst(frame)
		return
	end
	local progress = math.min(1, elapsed / waveDuration)
	local fade = (1 - progress) ^ 1.6 * math.min(1, progress * 12)
	frame.burstFlash:SetAlpha(burstFlash[tier] * fade * (1 - progress))
	drawWaves(frame.waves, tier, elapsed, frame, direction, across, along)
	drawBurstSparkles(frame.burstSparkles, tier, elapsed, frame, direction, across, along)
end

local function clearNativeBursts(root)
	root.sampleTime, root.burstDirty = nil, false
	for _, track in ipairs(root.active or {}) do
		track.hasPreviousSample, track.previousBelow = false, nil
		for _, pulse in ipairs(track.pulses) do
			pulse.start = nil
			pulse.before:Hide()
		end
	end
end

local function sampleNativeBurst(frame, track, powerType)
	local ok, below = pcall(UnitPowerPercent, "player", powerType, false, track.belowCurve)
	local hasPreviousSample, previousBelow = track.hasPreviousSample, track.previousBelow
	track.hasPreviousSample, track.previousBelow = ok, below
	if not ok or not hasPreviousSample then return end
	local success, currentTier = pcall(UnitPowerPercent, "player", powerType, false, track.burstCurve)
	if not success then return end

	local pulse
	for _, candidate in ipairs(track.pulses) do
		if not candidate.start then pulse = candidate break end
	end
	if not pulse then
		local before = CreateFrame("Frame", nil, frame.waveLayer)
		before:SetAllPoints()
		local now = CreateFrame("Frame", nil, before)
		now:SetAllPoints()
		pulse = { before = before, now = now, waves = {} }
		for index = 1, track.tier + 1 do
			pulse.waves[index] = lightTexture(now, "OVERLAY", "Wave.tga")
		end
		track.pulses[#track.pulses + 1] = pulse
	end
	-- The renderer multiplies these two opaque alphas. Only an upward crossing is visible.
	-- Lua advances the same animation on every sample, without inspecting either alpha.
	pulse.before:SetAlpha(previousBelow)
	pulse.now:SetAlpha(currentTier)
	styleWaves(pulse.waves, frame.direction.coords, unpack(frame.color))
	pulse.sparkles = prepareBurstSparkles(frame, pulse.now, pulse.sparkles, track.tier)
	for _, texture in ipairs(pulse.waves) do
		texture:SetAlpha(0)
	end
	pulse.start = frame.time
	pulse.before:Show()
end

local function animateNativeBursts(frame, direction, across, along)
	local root = frame.nativeGlow
	local sample = root.burstDirty and (not root.sampleTime or frame.time - root.sampleTime >= burstSampleInterval)
	if sample then
		root.sampleTime, root.burstDirty = frame.time, false
	end
	for _, track in ipairs(root.active) do
		if track.burstCurve then
			local tier = track.tier
			for _, pulse in ipairs(track.pulses) do
				if pulse.start then
					local age = frame.time - pulse.start
					if age >= waveDuration + tier * waveSpacing then
						pulse.start = nil
						pulse.before:Hide()
					else
						drawWaves(pulse.waves, tier, age, frame, direction, across, along)
						drawBurstSparkles(pulse.sparkles, tier, age, frame, direction, across, along)
					end
				end
			end
			if sample then sampleNativeBurst(frame, track, root.powerType) end
		end
	end
end

local function animate(frame, elapsed)
	frame.time = frame.time + elapsed
	local direction = frame.direction
	if not direction then return end
	local width, height = frame:GetSize()
	if width <= 0 or height <= 0 then return end
	local across, along = width, height
	if not direction.vertical then across, along = height, width end
	if frame.nativeGlowActive then
		animateNativeBursts(frame, direction, across, along)
	else
		local tier = tiers[frame.currentTier]
		animateField(frame, direction, tier, elapsed, across, along)
		animateMotes(frame, frame.motes, direction, tier, frame.style, elapsed, across, along)
		if frame.currentTier == 3 then
			animateMotes(frame, frame.fullPowerMotes, direction, tier, frame.style, elapsed, across, along)
		end
	end
	if frame.burstStart then animateTierBurst(frame, direction, across, along) end
	if frame.heartbeatStart then animateHeartbeat(frame, direction, across, along) end
end

local function positionResourceNumber(frame)
	local text = frame.resourceNumber
	text:ClearAllPoints()
	if frame.resourceNumberPinned then
		text:SetPoint("BOTTOM", frame, "BOTTOM", 0, 5)
	else
		local _, height = frame:GetSize()
		text:SetPoint("CENTER", frame, "CENTER", 0, -height * 0.125)
	end
end

local function createVisual(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame.randomState = math.random(1, 2147483646)
	frame.time, frame.waveBlend = 0, 0
	frame.waveFrame, frame.waveReflected, frame.waveJoinDelay = math.floor(random(frame) * glowFrames), false, 0
	local layers = CreateFrame("Frame", nil, frame)
	layers:SetAllPoints()
	frame.layers = layers
	local gradient = CreateFrame("Frame", nil, layers)
	gradient:SetFrameLevel(layers:GetFrameLevel())
	frame.gradient = gradient
	frame.body = lightTexture(gradient, "BACKGROUND", "GlowBody.tga", "BLEND")
	frame.field = lightTexture(gradient, "BORDER", "Glow.tga")
	frame.nextField = lightTexture(gradient, "BORDER", "Glow.tga")
	frame.burstFlash = lightTexture(gradient, "OVERLAY", "Glow.tga")
	for _, texture in ipairs({ frame.body, frame.field, frame.nextField, frame.burstFlash }) do
		texture:SetAllPoints()
	end
	frame.motes = createMotes(layers, 30, false)
	local waveLayer = CreateFrame("Frame", nil, frame)
	waveLayer:SetAllPoints()
	waveLayer:SetFrameLevel(frame:GetFrameLevel() + 6)
	frame.waveLayer = waveLayer
	frame.waves = {}
	for index = 1, #addon.tierLabels + 1 do
		frame.waves[index] = lightTexture(waveLayer, "OVERLAY", "Wave.tga")
	end
	frame:SetScript("OnUpdate", animate)
	frame:SetScript("OnSizeChanged", function(self)
		animate(self, 0)
		if self.resourceNumber and not self.resourceNumberPinned then positionResourceNumber(self) end
	end)
	frame:SetScript("OnHide", function(self)
		clearTierBurst(self)
		setHeartbeat(self, false)
		clearMotes(self.motes)
		if self.fullPowerMotes then clearMotes(self.fullPowerMotes) end
		if self.nativeGlowActive then
			clearNativeBursts(self.nativeGlow)
			self.nativeGlowActive = false
			self.nativeGlow:Hide()
			self.layers:Show()
		end
		self.currentTier, self.fill = nil, nil
		self.burstFraction, self.burstThresholds = nil, nil
		self.direction = nil
	end)
	return frame
end

function addon:SetGlowState(frame, direction, powerType, color, tier, opacity, fraction, shape)
	local orientation = directions[direction]
	local baseCrop = shape == "FLAT" and glowBaseCrop or 0
	frame.targetFill = math.max(minFill, fraction)
	if frame.opacity ~= opacity then
		frame.opacity = opacity
		frame.layers:SetAlpha(opacity)
		frame.waveLayer:SetAlpha(opacity)
	end
	local previousTier = frame.currentTier
	frame.currentTier = tier
	if previousTier ~= tier then
		local body = tiers[tier].body
		frame.body:SetAlpha(body * (1 - body / 6))
		frame.nextWaveFrame, frame.glowCellsDirty = nil, true
	end
	if frame == self.preview then
		if not self.db.burstsEnabled or frame.powerType ~= powerType then
			clearTierBurst(frame)
		elseif previousTier and tier > previousTier then
			startTierBurst(frame, tier)
		end
	end

	local style = styles[powerType] or defaultStyle
	local styleChanged = frame.style ~= style
	local newMotes = tier == 3 and not frame.fullPowerMotes
	if newMotes then
		frame.fullPowerLayer = CreateFrame("Frame", nil, frame.layers)
		frame.fullPowerLayer:SetAllPoints()
		frame.fullPowerMotes = createMotes(frame.fullPowerLayer, 24, true)
	end
	if styleChanged then
		clearMotes(frame.motes)
		if frame.fullPowerMotes then clearMotes(frame.fullPowerMotes) end
	end
	if frame.fullPowerMotes and (previousTier ~= tier or styleChanged) then
		frame.fullPowerLayer:SetShown(tier == 3)
		if tier == 3 then
			frame.fullPowerMotes.spawnDelay = tiers[3].interval / style.speed
		else
			clearMotes(frame.fullPowerMotes)
		end
	end
	if not newMotes and frame.direction == orientation and frame.color == color and frame.powerType == powerType
		and frame.baseCrop == baseCrop then
		if tier ~= previousTier then animate(frame, 0) end
		return
	end
	if frame.direction ~= orientation then frame.fieldAcross = nil end
	frame.direction, frame.color, frame.powerType, frame.style = orientation, color, powerType, style
	frame.baseCrop = baseCrop
	local r, g, b = unpack(color)
	frame.glowCellsDirty = true
	-- Keep the pigment behind the additive crossfade steady. Fading two BLEND layers lowers their combined opacity.
	setAtlasCell(frame.body, orientation.coords, 0, 1, 1, 128, baseCrop)
	frame.body:SetVertexColor(0.57 * r, 0.57 * g, 0.57 * b)
	frame.field:SetVertexColor(r, g, b)
	frame.nextField:SetVertexColor(r, g, b)
	frame.burstFlash:SetVertexColor(0.25 + 0.75 * r, 0.25 + 0.75 * g, 0.25 + 0.75 * b)
	styleMotes(frame.motes, orientation, style, styleChanged, color)
	if frame.fullPowerMotes then
		styleMotes(frame.fullPowerMotes, orientation, style, styleChanged or newMotes, color)
	end
	styleWaves(frame.waves, orientation.coords, r, g, b)
	if frame.heartbeatWaves then styleWaves(frame.heartbeatWaves, orientation.coords, r, g, b) end
	animate(frame, 0)
end

function addon:SetCombatHeartbeat(inCombat)
	local frame = self.glow
	setHeartbeat(frame, inCombat and not frame.nativeGlowActive and frame.currentTier == 3)
	if frame.nativeGlow then
		setHeartbeat(frame.nativeGlow.tracks[3].visual, inCombat and frame.nativeGlowActive)
	end
end

function addon:SetResourceNumber(frame, amount, format, color)
	local text = frame.resourceNumber
	-- Type checks are safe, even when the number itself is restricted.
	if type(amount) ~= "number" then
		if text then text:Hide() end
		return
	end
	if not text then
		local layer = CreateFrame("Frame", nil, frame)
		layer:SetAllPoints()
		layer:SetFrameLevel(frame.waveLayer:GetFrameLevel() + 1)
		text = layer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		text:SetShadowOffset(1, -1)
		frame.resourceNumber = text
	end
	local db = self.db
	if frame.resourceNumberPinned ~= db.pinToPRD then
		frame.resourceNumberPinned = db.pinToPRD
		positionResourceNumber(frame)
	end
	if frame.resourceNumberFont ~= db.resourceNumberFont or frame.resourceNumberSize ~= db.resourceNumberSize then
		local path = self.resourceNumberFontPaths[db.resourceNumberFont]
		if text:SetFont(path, db.resourceNumberSize, "") == false then
			text:SetFont(STANDARD_TEXT_FONT or self.resourceNumberFontPaths.FRIZ, db.resourceNumberSize, "")
		end
		frame.resourceNumberFont, frame.resourceNumberSize = db.resourceNumberFont, db.resourceNumberSize
	end
	if frame.resourceNumberShadow ~= db.resourceNumberShadow then
		text:SetShadowColor(0, 0, 0, db.resourceNumberShadow and 0.95 or 0)
		frame.resourceNumberShadow = db.resourceNumberShadow
	end
	local r, g, b = unpack(color)
	text:SetTextColor(0.25 + 0.75 * r, 0.25 + 0.75 * g, 0.25 + 0.75 * b)
	text:SetAlpha(0.88 * db.opacity)
	-- Let the game's font string render a protected number without reading it from Lua.
	text:SetFormattedText(format, amount)
	text:Show()
end

function addon:UpdateResourceBursts(powerType, fraction, thresholds)
	local frame = self.glow
	if not thresholds or frame.burstPowerType ~= powerType or not fraction then
		clearTierBurst(frame)
	elseif frame.burstFraction and frame.burstThresholds then
		local burst, highest = nil, 0
		for index = 1, 3 do
			local threshold = thresholds[index]
			if threshold and threshold == frame.burstThresholds[index]
				and threshold >= highest and frame.burstFraction < threshold and fraction >= threshold then
				burst, highest = index, threshold
			end
		end
		if burst then startTierBurst(frame, burst) end
	end
	frame.burstPowerType, frame.burstFraction, frame.burstThresholds = powerType, fraction, thresholds
end

local function setNativeGlowShown(frame, shown)
	if frame.nativeGlowActive ~= shown then
		frame.nativeGlowActive = shown
		if frame.nativeGlow then
			if not shown then clearNativeBursts(frame.nativeGlow) end
			frame.nativeGlow:SetShown(shown)
		end
		frame.layers:SetShown(not shown)
	end
	return shown
end

local function nativeTrack(root, tier)
	local track = root.tracks[tier]
	if not track then
		local blend = CreateFrame("Frame", nil, root)
		blend:SetAllPoints()
		blend:SetAlpha(0)
		local visual = createVisual(blend)
		visual:SetAllPoints()
		track = { blend = blend, visual = visual, pulses = {} }
		root.tracks[tier] = track
	end
	return track
end

local function configureNativeGlow(root)
	root.active = {}
	for tier = 0, 3 do
		local track = nativeTrack(root, tier)
		local curve = C_CurveUtil.CreateCurve()
		curve:SetType(Enum.LuaCurveType.Linear)
		for index = 0, 3 do
			curve:AddPoint(addon.powerThresholds[index], index == tier and 1 or 0)
		end
		track.curve, track.tier = curve, tier
		root.active[#root.active + 1] = track
	end
	if Enum.LuaCurveType.Step then
		local curve = C_CurveUtil.CreateCurve()
		curve:SetType(Enum.LuaCurveType.Step)
		curve:AddPoint(0, 0)
		curve:AddPoint(addon.powerThresholds[3], 1)
		root.fullPowerCurve = curve
	end
end

local function configureNativeBursts(root, thresholds)
	local previous = root.thresholds
	if not thresholds and not previous then return end
	if thresholds and previous and thresholds[1] == previous[1] and thresholds[2] == previous[2]
		and thresholds[3] == previous[3] then return end
	clearNativeBursts(root)
	root.thresholds = thresholds
	for tier = 1, 3 do
		local track = root.tracks[tier]
		track.belowCurve, track.burstCurve = nil, nil
		local threshold = thresholds and thresholds[tier]
		if threshold and Enum.LuaCurveType.Step then
			local nextThreshold
			for index = 1, 3 do
				local cost = thresholds[index]
				if cost and (cost > threshold or (cost == threshold and index > tier)) then
					nextThreshold = math.min(nextThreshold or cost, cost)
				end
			end
			if nextThreshold ~= threshold then
				local belowCurve = C_CurveUtil.CreateCurve()
				belowCurve:SetType(Enum.LuaCurveType.Step)
				belowCurve:AddPoint(0, 1)
				belowCurve:AddPoint(threshold, 0)
				local burstCurve = C_CurveUtil.CreateCurve()
				burstCurve:SetType(Enum.LuaCurveType.Step)
				burstCurve:AddPoint(0, 0)
				burstCurve:AddPoint(threshold, 1)
				if nextThreshold then burstCurve:AddPoint(nextThreshold, 0) end
				track.belowCurve, track.burstCurve = belowCurve, burstCurve
			end
		end
	end
end

function addon:SetNativeResourceGlow(restricted, powerType, thresholds)
	local frame = self.glow
	if not restricted or not C_CurveUtil or not C_CurveUtil.CreateCurve then
		return setNativeGlowShown(frame, false)
	end
	local root = frame.nativeGlow
	if not root then
		root = CreateFrame("Frame", nil, frame)
		root:SetAllPoints()
		root.tracks = {}
		root:Hide()
		frame.nativeGlow = root
		configureNativeGlow(root)
	end
	configureNativeBursts(root, thresholds)
	if root.powerType ~= powerType or root.direction ~= frame.direction then
		clearNativeBursts(root)
		root.powerType, root.direction = powerType, frame.direction
	end
	root:SetAlpha(frame.opacity)
	local shape = self:GetGlowShape()
	for _, track in ipairs(root.active) do
		self:SetGlowState(track.visual, self.db.direction, powerType, frame.color, track.tier, 1,
			self.powerThresholds[track.tier], shape)
		-- Get only the display alpha. Lua never reads it back or uses it to choose a tier.
		local ok, alpha = pcall(UnitPowerPercent, "player", powerType, false, track.curve)
		if not ok then return setNativeGlowShown(frame, false) end
		track.blend:SetAlpha(alpha)
		track.blend:Show()
	end
	-- Gate the full-power effects while the regular glow blends continuously between tiers.
	local fullPowerLayer = root.tracks[3].visual.fullPowerLayer
	local ok, alpha = false, nil
	if root.fullPowerCurve then ok, alpha = pcall(UnitPowerPercent, "player", powerType, false, root.fullPowerCurve) end
	if ok then fullPowerLayer:SetAlpha(alpha) else fullPowerLayer:SetAlpha(0) end
	root.burstDirty = thresholds ~= nil
	return setNativeGlowShown(frame, true)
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
	controls:SetFrameLevel(frame.waveLayer:GetFrameLevel() + 1)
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
	local preview = createVisual(holder)
	preview:SetPoint("CENTER")

	local overlay = CreateFrame("Frame", nil, holder)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(preview.waveLayer:GetFrameLevel() + 1)
	local tierText = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	tierText:SetPoint("TOPRIGHT", -8, -8)
	function preview:SetTier(tier, fraction)
		self.tier = tier
		self.fraction = fraction or addon.powerThresholds[tier]
		tierText:SetText(fraction and ("%d%%"):format(math.floor(fraction * 100 + 0.5)) or addon.tierLabels[tier])
	end
	local function resetCycle()
		preview.tierElapsed = 0
		preview:SetTier(preview.heldTier or 0, preview.heldFraction)
	end
	resetCycle()
	preview:HookScript("OnHide", resetCycle)
	preview:SetScript("OnUpdate", function(frame, elapsed)
		animate(frame, elapsed)
		if not frame.direction or frame.heldTier ~= nil then return end
		frame.tierElapsed = frame.tierElapsed + elapsed
		if frame.tierElapsed >= previewSecondsPerTier then
			local steps = math.floor(frame.tierElapsed / previewSecondsPerTier)
			frame.tierElapsed = frame.tierElapsed % previewSecondsPerTier
			frame:SetTier(((frame.tier or 0) + steps) % 4)
			self:SetGlowState(frame, self.db.direction, frame.powerType, frame.color, frame.tier, frame.opacity,
				frame.fraction, self:GetGlowShape())
			self:UpdateResourceNumber(frame, frame.powerType, frame.color, frame.fraction, true)
		end
	end)
	self.preview = preview
end

function addon:SetPreviewMode(heldTier, heldFraction)
	local preview = self.preview
	preview.heldTier, preview.heldFraction, preview.tierElapsed = heldTier, heldFraction, 0
	preview:SetTier(heldTier or preview.tier, heldFraction)
	self:UpdateState()
end

function addon:ResizePreview()
	if not self.preview then return end
	local width, height = self.previewHolder:GetSize()
	if width <= 12 or height <= 12 then return end
	local db = self.db
	local glowWidth = self.prdWidth or db.width
	local glowHeight = db[self:GetSizeSetting("height")]
	local scale = math.min((width - 12) / glowWidth, (height - 12) / glowHeight, 1)
	self.preview:SetSize(glowWidth * scale, glowHeight * scale)
end
