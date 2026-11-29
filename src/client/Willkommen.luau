-- Willkommen-Fenster beim Joinen: Offline-Geld ("Deine Monster haben weiter verdient") und die
-- Tages-Serie mit 7 Kacheln. Mit "Abholen" kommt alles aufs Konto (Konfetti!).
-- Der Server rechnet aus, was es gibt (Welcome.luau), hier wird es nur gezeigt.
-- Wird von Main geladen. Liegt in Studio unter: StarterPlayer > StarterPlayerScripts > Client > Willkommen

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 196, 48)
local W = 640 -- Breite des Fensters
local TILE_GAP = 8

-- "2 Std 15 Min" oder "12 Min"
local function awayText(seconds: number): string
	local minutes = math.floor(seconds / 60)
	local hours = math.floor(minutes / 60)
	if hours >= 24 then
		local days = math.floor(hours / 24)
		return if days == 1 then "1 Tag" else `{days} Tage`
	elseif hours > 0 then
		return `{hours} Std {minutes % 60} Min`
	end
	return `{minutes} Min`
end

return function(ctx)
	local Remotes = ReplicatedStorage:WaitForChild("Remotes")
	local label, tween, playSound = ctx.Label, ctx.Tween, ctx.PlaySound
	local Stil = ctx.Stil

	local panel, showPanel, band = Stil.Window(W, 420, GOLD, "👋 Willkommen zurück!")
	local title = band:FindFirstChild("Titel") :: TextLabel?
	if title then
		title.Size = UDim2.new(1, -90, 0, 40)
	end
	local content = Instance.new("Frame")
	content.Size = UDim2.new(1, 0, 1, -64)
	content.Position = UDim2.fromOffset(0, 64)
	content.BackgroundTransparency = 1
	content.Parent = panel

	local claimed = true -- gibt es gerade etwas abzuholen?
	local pulsing = {} -- Kacheln, die wippen (heute)

	local function claim()
		if claimed then
			return
		end
		claimed = true
		Remotes.Welcome:FireServer()
	end

	-- Fenster zu (auch über das X): dann wird automatisch abgeholt
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible then
			claim()
			table.clear(pulsing)
		end
	end)

	-- Karte mit dem Offline-Geld
	local function offlineCard(y: number, info): number
		local card = Stil.Panel(content, UDim2.fromOffset(W - 32, 96), UDim2.fromOffset(16, y))
		label({
			Size = UDim2.fromOffset(64, 64),
			Position = UDim2.fromOffset(12, 16),
			Text = "💤",
			Parent = card,
		})
		label({
			Size = UDim2.new(1, -300, 0, 24),
			Position = UDim2.fromOffset(88, 18),
			Font = Enum.Font.FredokaOne,
			TextColor3 = Stil.Dim,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = `Du warst {awayText(info.Away)} weg.`,
			Parent = card,
		})
		label({
			Size = UDim2.new(1, -300, 0, 28),
			Position = UDim2.fromOffset(88, 44),
			Font = Enum.Font.FredokaOne,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "Deine Monster haben weiter verdient:",
			Parent = card,
		})
		local amount = label({
			AnchorPoint = Vector2.new(1, 0.5),
			Size = UDim2.fromOffset(200, 52),
			Position = UDim2.new(1, -14, 0.5, 0),
			Font = Enum.Font.FredokaOne,
			TextColor3 = Color3.fromRGB(130, 255, 150),
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = `+{Config.FormatNumber(info.Money)} $`,
			Parent = card,
		})
		Stil.Outlined(amount, 2.5)
		if info.Capped then
			label({
				Size = UDim2.new(1, -24, 0, 14),
				Position = UDim2.new(0, 12, 1, -18),
				Font = Enum.Font.GothamMedium,
				TextColor3 = Stil.Dim,
				TextXAlignment = Enum.TextXAlignment.Right,
				Text = `({math.floor(Config.Offline.Share * 100)} % vom Einkommen, höchstens {Config.Offline.MaxHours} Std)`,
				Parent = card,
			})
		end
		return y + 96 + 12
	end

	-- Tages-Serie: Überschrift und 7 Kacheln
	local function dailyRow(y: number, info, first: boolean): number
		local head = label({
			Size = UDim2.fromOffset(W - 32, 30),
			Position = UDim2.fromOffset(16, y),
			Font = Enum.Font.FredokaOne,
			TextColor3 = GOLD,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = if info.Streak > 1 then `📅 Tages-Serie: {info.Streak} Tage am Stück!` else "📅 Tages-Serie: Tag 1",
			Parent = content,
		})
		Stil.Outlined(head, 2)
		label({
			Size = UDim2.fromOffset(W - 32, 18),
			Position = UDim2.fromOffset(16, y + 30),
			Font = Enum.Font.GothamMedium,
			TextScaled = false,
			TextSize = 15,
			TextColor3 = Stil.Dim,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = if first
				then "Komm jeden Tag wieder: Die Belohnung wird jeden Tag größer!"
				else "Komm morgen wieder, sonst fängt die Serie von vorne an.",
			Parent = content,
		})
		local tileW = math.floor((W - 32 - TILE_GAP * (#info.Days - 1)) / #info.Days)
		local tileY = y + 56
		for i, day in info.Days do
			local isToday = i == info.Day
			local done = i < info.Day
			local holder = Instance.new("Frame")
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			holder.Size = UDim2.fromOffset(tileW, 108)
			holder.Position = UDim2.fromOffset(16 + (i - 1) * (tileW + TILE_GAP) + tileW / 2, tileY + 54)
			holder.BackgroundTransparency = 1
			holder.Parent = content
			local color = if isToday then Stil.Card:Lerp(GOLD, 0.35) elseif done then Stil.Card:Lerp(Stil.Green, 0.25) else Stil.Card
			local card, line = Stil.Panel(holder, UDim2.fromScale(1, 1), UDim2.new(), color)
			if isToday then
				line.Color = GOLD
				line.Thickness = 3
				local scale = Instance.new("UIScale")
				scale.Parent = holder
				table.insert(pulsing, scale)
			elseif not done then
				card.BackgroundTransparency = 0.25
			end
			label({
				Size = UDim2.new(1, -8, 0, 20),
				Position = UDim2.fromOffset(4, 4),
				Font = Enum.Font.FredokaOne,
				TextColor3 = if isToday then WHITE else Stil.Dim,
				Text = if isToday then "HEUTE" else `Tag {i}`,
				Parent = card,
			})
			label({
				Size = UDim2.fromOffset(38, 38),
				Position = UDim2.new(0.5, -19, 0, 26),
				Text = if done then "✅" elseif day.Tokens >= 3 then "🎁" elseif day.Tokens > 0 then "💠" else "💰",
				Parent = card,
			})
			local money = label({
				Size = UDim2.new(1, -8, 0, 20),
				Position = UDim2.fromOffset(4, 66),
				Font = Enum.Font.FredokaOne,
				TextColor3 = if isToday then GOLD else WHITE,
				Text = `{Config.FormatNumber(day.Money)} $`,
				Parent = card,
			})
			Stil.Outlined(money, 1.5)
			if day.Tokens > 0 then
				label({
					Size = UDim2.new(1, -8, 0, 16),
					Position = UDim2.fromOffset(4, 87),
					Font = Enum.Font.FredokaOne,
					TextColor3 = Stil.Token,
					Text = `+{day.Tokens} 💠`,
					Parent = card,
				})
			end
		end
		return tileY + 108 + 14
	end

	-- Fenster mit den Daten vom Server aufbauen und zeigen
	local function open(info)
		-- Der Server hat schon abgeholt (Knopf, automatisch nach 2 Minuten): Fenster zu
		if info.Claimed then
			claimed = true
			if panel.Visible then
				task.delay(0.45, function()
					panel.Visible = false
				end)
			end
			return
		end
		content:ClearAllChildren()
		table.clear(pulsing)
		if title then
			title.Text = if info.First then "👋 Willkommen!" else "👋 Willkommen zurück!"
		end
		local y = 12
		if info.Offline then
			y = offlineCard(y, info.Offline)
		end
		if info.Daily then
			y = dailyRow(y, info.Daily, info.First)
		end
		local total = (if info.Offline then info.Offline.Money else 0) + (if info.Daily then info.Daily.Money else 0)
		local tokens = if info.Daily then info.Daily.Tokens else 0
		local text = `ABHOLEN: +{Config.FormatNumber(total)} $`
		if tokens > 0 then
			text ..= `  +{tokens} 💠`
		end
		local button = Stil.Button(content, text, Stil.Green, UDim2.fromOffset(W - 32, 62), UDim2.fromOffset(16, y))
		panel.Size = UDim2.fromOffset(W, 64 + y + 62 + 16)
		claimed = false

		button.Button.Activated:Connect(function()
			if claimed then
				return
			end
			button.Pop()
			playSound("Achievement")
			local center = button.Holder.AbsolutePosition + button.Holder.AbsoluteSize / 2
			local inset = GuiService:GetGuiInset() -- die Effekt-Ebene liegt auch unter der Roblox-Leiste
			ctx.StarBurst(UDim2.fromOffset(center.X, center.Y + inset.Y), GOLD, 14, 140)
			ctx.Confetti(70)
			claim()
			task.delay(0.45, function()
				panel.Visible = false
			end)
		end)

		-- erst zeigen, wenn keine Kisten-Show läuft und kein anderes Fenster offen ist
		task.spawn(function()
			local waited = 0
			while (ctx.Busy() or ctx.Gui:GetAttribute("FensterOffen")) and waited < 60 do
				waited += task.wait(0.5)
			end
			if claimed then
				return
			end
			playSound("Reveal")
			showPanel()
			-- die Kachel von heute wippt
			while panel.Visible and #pulsing > 0 do
				for _, scale in pulsing do
					tween(scale, 0.45, { Scale = 1.07 })
				end
				task.wait(0.45)
				for _, scale in pulsing do
					tween(scale, 0.45, { Scale = 1 })
				end
				task.wait(0.45)
			end
		end)
	end

	Remotes.Welcome.OnClientEvent:Connect(open)

	return { Panel = panel }
end
