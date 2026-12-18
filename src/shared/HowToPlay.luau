-- Duck Evolution - HOW TO PLAY cards (client): 4 simple pictures made from the game's own models (ViewportFrames,
-- ReplicatedStorage.HowToModels) with arrows and one short line each. Used by the "How to Play" window (MainUI) and
-- the sign on every island (HowToSigns). HowToPlay.build(parent) fills `parent` (sizes in Scale: fits any frame).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Models = ReplicatedStorage:WaitForChild("HowToModels")
local DuckOutfits = require(ReplicatedStorage.Shared:WaitForChild("DuckOutfits"))

local M = {}
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- view: direction the camera looks FROM (towards the model), zoom: >1 = further away
M.CARDS = {
	{ title = "THE LAKE", color = rgb(70, 170, 255), text = "Your ducks and the BIG duck lay eggs. Grab them in the egg box!",
		items = { { duck = 1, label = "Duck" }, { model = "Egg", label = "Egg", zoom = 1.3 }, { model = "EggBox", label = "Egg Box", view = Vector3.new(0.2, 0.75, -1) } } },
	{ title = "DEPOSIT", color = rgb(255, 150, 40), text = "Stand on DEPOSIT to send your eggs to the tower.",
		items = { { model = "Egg", label = "Eggs", zoom = 1.3 }, { model = "Deposit", label = "DEPOSIT", view = Vector3.new(0, 1, -0.55), zoom = 0.8 } } },
	{ title = "COLLECT", color = rgb(80, 200, 90), text = "The tower turns eggs into coins. Stand on COLLECT!",
		items = { { model = "CashMachine", label = "Tower" }, { model = "Collect", label = "COLLECT", view = Vector3.new(0, 1, -0.55), zoom = 0.85 }, { model = "Coin", label = "Coins", view = Vector3.new(1, 0.25, 0.15) } } },
	{ title = "INCUBATOR", color = rgb(190, 100, 255), text = "Put a crate in the INCUBATOR to hatch a new duck!",
		items = { { model = "Crate", label = "Crate" }, { model = "Incubator", label = "Incubator" }, { duck = 2, label = "New Duck" } } },
}

local function text(parent, props)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.FontFace = FONT
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	for k, v in pairs(props) do t[k] = v end
	local s = Instance.new("UIStroke", t); s.Thickness = 2; s.Color = rgb(0, 0, 0)
	t.Parent = parent
	return t
end

-- LAYOUT (fractions of the frame given to build): 2 x 2 cards, pictures in a row with arrows between them
M.CELL_W, M.CELL_H, M.PAD_X, M.PAD_Y = 0.485, 0.47, 0.03, 0.04
M.ROW_X, M.ROW_Y, M.ROW_W, M.ROW_H, M.PIC_H, M.ARROW_W = 0.03, 0.22, 0.94, 0.56, 0.78, 0.1
-- where each picture is: { card = i, item = k, x, y (centre), w, h } as fractions of the frame (for the island sign)
function M.pictureRects()
	local out = {}
	local gridH = 2 * M.CELL_H + M.PAD_Y
	local gridW = 2 * M.CELL_W + M.PAD_X
	for i, c in ipairs(M.CARDS) do
		local col, row = (i - 1) % 2, (i - 1) // 2
		local cx = (1 - gridW) / 2 + col * (M.CELL_W + M.PAD_X)
		local cy = (1 - gridH) / 2 + row * (M.CELL_H + M.PAD_Y)
		local n = #c.items
		local picW = (1 - M.ARROW_W * (n - 1)) / n
		for k = 1, n do
			local rx = M.ROW_X + M.ROW_W * ((k - 1) * (picW + M.ARROW_W) + picW / 2)
			local ry = M.ROW_Y + M.ROW_H * (M.PIC_H / 2)
			table.insert(out, { card = i, item = k, x = cx + rx * M.CELL_W, y = cy + ry * M.CELL_H,
				w = M.ROW_W * picW * M.CELL_W, h = M.ROW_H * M.PIC_H * M.CELL_H })
		end
	end
	return out
end

local function picture(parent, item)
	local vf = Instance.new("ViewportFrame")
	vf.BackgroundTransparency = 1
	vf.Size = UDim2.fromScale(1, 0.78)
	vf.Ambient = rgb(200, 200, 200)
	vf.LightColor = Color3.new(1, 1, 1)
	vf.LightDirection = Vector3.new(-0.5, -1, -0.6)
	vf.Parent = parent
	local model
	if item.duck then
		local ok, m = pcall(DuckOutfits.buildLevel, item.duck, CFrame.Angles(0, math.rad(20), 0), 1)
		if ok then model = m; for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end end
	else
		local src = Models:FindFirstChild(item.model)
		model = src and src:Clone()
	end
	if not model then return vf end
	model.Parent = vf
	local cf, size = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vf
	vf.CurrentCamera = cam
	local dir = (item.view or Vector3.new(0.35, 0.35, -1)).Unit
	local dist = (size.Magnitude * 0.5) / math.tan(math.rad(15)) * (item.zoom or 1)
	cam.CFrame = CFrame.lookAt(cf.Position + dir * dist, cf.Position)
	return vf
end

function M.build(parent, noPictures)
	local root = Instance.new("Frame")
	root.Name = "HowToPlay"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = parent
	local grid = Instance.new("UIGridLayout", root)
	grid.CellSize = UDim2.fromScale(M.CELL_W, M.CELL_H)
	grid.CellPadding = UDim2.fromScale(M.PAD_X, M.PAD_Y)
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.VerticalAlignment = Enum.VerticalAlignment.Center
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	for i, c in ipairs(M.CARDS) do
		local card = Instance.new("Frame")
		card.Name = "Card" .. i
		card.LayoutOrder = i
		card.BackgroundColor3 = rgb(45, 50, 65)
		card.Parent = root
		Instance.new("UICorner", card).CornerRadius = UDim.new(0.06, 0)
		local st = Instance.new("UIStroke", card); st.Thickness = 3; st.Color = rgb(0, 0, 0); st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		-- coloured title bar
		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = c.color
		bar.Size = UDim2.fromScale(1, 0.2)
		bar.Parent = card
		Instance.new("UICorner", bar).CornerRadius = UDim.new(0.3, 0)
		text(bar, { Size = UDim2.fromScale(1, 0.86), Position = UDim2.fromScale(0, 0.07), Text = c.title })
		-- the pictures with arrows between them
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromScale(M.ROW_X, M.ROW_Y)
		row.Size = UDim2.fromScale(M.ROW_W, M.ROW_H)
		row.Parent = card
		local list = Instance.new("UIListLayout", row)
		list.FillDirection = Enum.FillDirection.Horizontal
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.SortOrder = Enum.SortOrder.LayoutOrder
		local n = #c.items
		local arrowW = M.ARROW_W
		local picW = (1 - arrowW * (n - 1)) / n
		for k, item in ipairs(c.items) do
			local cell = Instance.new("Frame")
			cell.BackgroundTransparency = 1
			cell.LayoutOrder = k * 2
			cell.Size = UDim2.fromScale(picW, 1)
			cell.Parent = row
			if not noPictures then picture(cell, item) end
			text(cell, { Position = UDim2.fromScale(0, 0.78), Size = UDim2.fromScale(1, 0.22), Text = item.label, TextColor3 = rgb(255, 230, 120) })
			if k < n then
				text(row, { LayoutOrder = k * 2 + 1, Size = UDim2.fromScale(arrowW, 0.4), Text = ">", TextColor3 = rgb(255, 214, 60) }) -- (plain ">": the font has no arrow symbol)
			end
		end
		-- one short line
		text(card, { Position = UDim2.fromScale(0.04, 0.79), Size = UDim2.fromScale(0.92, 0.18), Text = c.text, TextWrapped = true, TextColor3 = rgb(225, 232, 245) })
	end
	return root
end

return M
