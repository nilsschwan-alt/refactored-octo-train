-- Einführung für neue Spieler: Karte unten in der Mitte mit dem aktuellen Schritt, ein
-- wippender Pfeil zeigt auf den passenden Knopf. Beim Base-Ausbau führt ein Leuchtband vom
-- Spieler zum grünen Upgrade-Knopf. Welche Schritte es gibt, steht in Config.Tutorial,
-- den Fortschritt zählt der Server (Tutorial.luau).
-- Wird von Main geladen. Liegt in Studio unter: StarterPlayer > StarterPlayerScripts > Client > Einfuehrung

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local GOLD = Color3.fromRGB(255, 196, 48)
local CARD_W, CARD_H = 560, 96

return function(ctx)
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local Remotes = ReplicatedStorage:WaitForChild("Remotes")
	local label, tween, playSound, corner, stroke = ctx.Label, ctx.Tween, ctx.PlaySound, ctx.Corner, ctx.Stroke
	local Stil = ctx.Stil
	local T = Config.Tutorial

	local screen = Instance.new("ScreenGui")
	screen.Name = "Einfuehrung"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 3 -- über der linken Leiste und den Aufgaben, unter den Klick-Effekten
	screen.Parent = playerGui

	-- Karte -------------------------------------------------------------------------------
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -222) -- über der Combo-Anzeige
	holder.Size = UDim2.fromOffset(CARD_W, CARD_H)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = screen
	-- auf kleinen Bildschirmen (Handy) wird die Karte kleiner
	local fitScale = Instance.new("UIScale")
	fitScale.Parent = holder
	local function fit()
		local size = screen.AbsoluteSize
		fitScale.Scale = math.clamp(math.min(size.X / (CARD_W + 24), size.Y / 700), 0.55, 1)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	-- innerer Rahmen für das Aufploppen bei jedem neuen Schritt
	local inner = Instance.new("Frame")
	inner.Size = UDim2.fromScale(1, 1)
	inner.BackgroundTransparency = 1
	inner.Parent = holder
	local holderScale = Instance.new("UIScale")
	holderScale.Parent = inner
	local card, line = Stil.Panel(inner, UDim2.fromScale(1, 1), UDim2.new(), Stil.Back)
	card.Active = true -- Klicks auf die Karte geben kein Klick-Geld
	card.BackgroundTransparency = 0.08
	line.Color = GOLD
	line.Thickness = 3

	local badgeBack = Instance.new("Frame") -- gelber Kreis, die Schrift liegt mit Abstand darin
	badgeBack.Size = UDim2.fromOffset(58, 58)
	badgeBack.Position = UDim2.fromOffset(14, 19)
	badgeBack.BackgroundColor3 = GOLD
	badgeBack.BorderSizePixel = 0
	badgeBack.Parent = card
	corner(badgeBack, 29)
	stroke(badgeBack, Stil.Outline, 2.5)
	local badge = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(40, 26),
		Position = UDim2.fromScale(0.5, 0.5),
		Font = Enum.Font.FredokaOne,
		TextColor3 = Stil.Outline,
		Text = "1/6",
		Parent = badgeBack,
	})
	local text = label({
		Size = UDim2.new(1, -110, 0, 50),
		Position = UDim2.fromOffset(86, 10),
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = card,
	})
	Stil.Outlined(text, 1.5)
	local bar = Stil.Bar(card, UDim2.new(1, -230, 0, 20), UDim2.fromOffset(86, 64), Stil.Green)
	local nextButton = Stil.Button(card, "Los geht's!", Stil.Green, UDim2.fromOffset(150, 52), UDim2.new(1, -164, 0, 30))
	nextButton.Holder.Visible = false
	local skip = Instance.new("TextButton")
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Size = UDim2.fromOffset(120, 20)
	skip.Position = UDim2.new(1, -12, 1, -8)
	skip.BackgroundTransparency = 1
	skip.Font = Enum.Font.GothamMedium
	skip.TextSize = 13
	skip.TextColor3 = Stil.Dim
	skip.TextXAlignment = Enum.TextXAlignment.Right
	skip.Text = "Überspringen"
	skip.Parent = card

	-- Pfeil und Leuchtrahmen um den Knopf, auf den es ankommt
	local arrow = label({
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(54, 54),
		Text = "👈",
		Visible = false,
		ZIndex = 3,
		Parent = screen,
	})
	local ring = Instance.new("Frame")
	ring.BackgroundTransparency = 1
	ring.Visible = false
	ring.Parent = screen
	corner(ring, 20)
	local ringStroke = stroke(ring, GOLD, 4)

	-- Stand vom Server ----------------------------------------------------------------------
	local index, have, goal = 0, 0, 0
	local bagSentFor = 0 -- für diesen Schritt wurde "Inventar war offen" schon gemeldet

	-- Was gerade gilt (mit der Wait-Anzeige, solange das Token fehlt)
	local function current()
		local step = T.Steps[index]
		if not step then
			return nil
		end
		if step.Wait and (player:GetAttribute("Tokens") or 0) < 1 then
			return step, step.Wait.Text, step.Wait.Target
		end
		return step, step.Text, step.Target
	end

	local function refresh()
		local step, stepText = current()
		if not step then
			return
		end
		badge.Text = `{index}/{#T.Steps}`
		text.Text = stepText
		local isDone = step.Kind == "Done"
		nextButton.Holder.Visible = isDone
		skip.Visible = not isDone
		text.Size = UDim2.new(1, if isDone then -260 else -110, 0, if isDone then 66 else 50)
		if step.Kind == "BaseUpgrade" then
			-- Wie weit ist das Geld für den Ausbau?
			local cost = Config.BaseCost(2, player:GetAttribute("Rebirths") or 0)
			local money = player:GetAttribute("Money") or 0
			bar.Back.Visible = true
			if money >= cost then
				bar.Set(1, "Genug Geld! Ab zum grünen Knopf!", Stil.Green)
			else
				bar.Set(money / math.max(1, cost), `{Config.FormatNumber(money)} / {Config.FormatNumber(cost)} $`, GOLD)
			end
		elseif goal > 1 then
			bar.Back.Visible = true
			bar.Set(have / goal, `{have} / {goal}`, Stil.Green)
		else
			bar.Back.Visible = false
		end
	end

	Remotes.Tutorial.OnClientEvent:Connect(function(newIndex: number, newHave: number?, newGoal: number?)
		local before = index
		index, have, goal = newIndex, newHave or 0, newGoal or 0
		screen:SetAttribute("Schritt", index) -- 0 = keine Einführung (der Klick-Hinweis schaut darauf)
		if index == 0 then
			holder.Visible = false
			if before > 0 then
				ctx.Confetti(90)
			end
			return
		end
		refresh()
		if index ~= before then
			-- neuer Schritt: Karte ploppt auf
			holderScale.Scale = 0.6
			tween(holderScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
			if before > 0 then
				playSound("Quest")
			end
		end
	end)
	for _, attr in { "Money", "Tokens", "Rebirths" } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			if index > 0 then
				refresh()
			end
		end)
	end

	nextButton.Button.Activated:Connect(function()
		nextButton.Pop()
		playSound("Click")
		Remotes.Tutorial:FireServer("Next")
	end)
	local skipUntil = 0
	skip.Activated:Connect(function()
		if os.clock() > skipUntil then
			skipUntil = os.clock() + 3
			skip.Text = "Sicher? Nochmal klicken"
			skip.TextColor3 = Stil.Red
			task.delay(3, function()
				if os.clock() >= skipUntil then
					skip.Text = "Überspringen"
					skip.TextColor3 = Stil.Dim
				end
			end)
			return
		end
		Remotes.Tutorial:FireServer("Skip")
	end)

	-- Leuchtband zum Upgrade-Knopf in der eigenen Base ---------------------------------------
	local beam: Beam? = nil
	local beamParts = {} -- Attachments und Schild, die wieder weg müssen
	local beamRoot: BasePart? = nil
	local beamTarget: BasePart? = nil

	local function clearBeam()
		for _, inst in beamParts do
			inst:Destroy()
		end
		table.clear(beamParts)
		beam, beamRoot, beamTarget = nil, nil, nil
	end

	local function upgradeButton(): BasePart?
		local map = workspace:FindFirstChild("KreaturenMap")
		local bases = map and map:FindFirstChild("Bases")
		local plot = bases and bases:FindFirstChild("Base_" .. tostring(player:GetAttribute("PlotIndex")))
		if not plot then
			return nil
		end
		for _, d in plot:GetDescendants() do
			if d:IsA("ProximityPrompt") and d:GetAttribute("Kind") == "Upgrade" and d.Parent:IsA("BasePart") then
				return d.Parent :: BasePart
			end
		end
		return nil
	end

	local function setBeam(target: BasePart?, root: BasePart?)
		if target == beamTarget and root == beamRoot and beam then
			return
		end
		clearBeam()
		if not target or not root then
			return
		end
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, -2, 0)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, 0.6, 0)
		a1.Parent = target
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Width0 = 0.9
		b.Width1 = 0.9
		b.FaceCamera = true
		b.LightEmission = 1
		b.Color = ColorSequence.new(GOLD)
		b.Transparency = NumberSequence.new(0.2)
		b.Segments = 1
		b.Parent = root
		-- schwebender Finger über dem Knopf
		local sign = Instance.new("BillboardGui")
		sign.Size = UDim2.fromOffset(70, 70)
		sign.StudsOffset = Vector3.new(0, 5, 0)
		sign.AlwaysOnTop = true
		sign.Adornee = target
		sign.Parent = screen
		local finger = label({ Size = UDim2.fromScale(1, 1), Text = "👇", Parent = sign })
		task.spawn(function()
			while finger.Parent do
				tween(sign, 0.4, { StudsOffset = Vector3.new(0, 6, 0) }).Completed:Wait()
				if not finger.Parent then
					break
				end
				tween(sign, 0.4, { StudsOffset = Vector3.new(0, 5, 0) }).Completed:Wait()
			end
		end)
		table.insert(beamParts, a0)
		table.insert(beamParts, a1)
		table.insert(beamParts, b)
		table.insert(beamParts, sign)
		beam, beamRoot, beamTarget = b, root, target
	end

	-- Pfeil und Karte jedes Bild nachführen ---------------------------------------------------
	local spielUI = playerGui:WaitForChild("SpielUI")
	local hudGui = playerGui:WaitForChild("SpielLeiste")
	local ringPulse = 0

	RunService.RenderStepped:Connect(function(dt)
		local step, _, target = current()
		-- versteckt, solange ein Fenster offen ist oder die Kisten-Show läuft
		local hidden = not step or not spielUI.Enabled or spielUI:GetAttribute("FensterOffen") == true or ctx.Busy()
		holder.Visible = not hidden
		local guiTarget: GuiObject? = nil
		local pointLeft = true -- Pfeil rechts neben dem Ziel, zeigt nach links
		if not hidden and target then
			if target == "Aufgaben" then
				guiTarget = spielUI:FindFirstChild("Aufgaben") :: GuiObject?
				pointLeft = false
			elseif target ~= "Welt" and target ~= "Upgrade" then
				local hud = hudGui:FindFirstChild("LinkeLeiste")
				guiTarget = hud and hud:FindFirstChild(target) :: GuiObject?
			end
		end
		if guiTarget and guiTarget.Visible then
			local pos, size = guiTarget.AbsolutePosition, guiTarget.AbsoluteSize
			local bounce = math.abs(math.sin(os.clock() * 5)) * 12
			if pointLeft then
				arrow.Text = "👈"
				arrow.AnchorPoint = Vector2.new(0, 0.5)
				arrow.Position = UDim2.fromOffset(pos.X + size.X + 6 + bounce, pos.Y + size.Y / 2)
			else
				-- bei den Aufgaben zeigt er auf die Kopfzeile
				arrow.Text = "👉"
				arrow.AnchorPoint = Vector2.new(1, 0.5)
				arrow.Position = UDim2.fromOffset(pos.X - 6 - bounce, pos.Y + 30)
			end
			ring.Position = UDim2.fromOffset(pos.X - 6, pos.Y - 6)
			ring.Size = UDim2.fromOffset(size.X + 12, size.Y + 12)
			ringPulse += dt
			ringStroke.Transparency = 0.15 + 0.35 * (0.5 + 0.5 * math.sin(ringPulse * 6))
			arrow.Visible = true
			ring.Visible = true
		else
			arrow.Visible = false
			ring.Visible = false
		end

		-- Leuchtband nur beim Base-Ausbau und nur, wenn man in der Nähe ist (nicht in einer Welt)
		local wantBeam = not hidden and target == "Upgrade"
		if wantBeam then
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local button = upgradeButton()
			if root and button and (root.Position - button.Position).Magnitude < 400 then
				setBeam(button, root)
			else
				clearBeam()
			end
		elseif beam then
			clearBeam()
		end

		-- Inventar-Schritt: Sobald das Inventar offen ist, dem Server Bescheid sagen
		if step and step.Kind == "OpenBag" and bagSentFor ~= index and ctx.BagPanel and ctx.BagPanel.Visible then
			bagSentFor = index
			Remotes.Tutorial:FireServer("Bag")
		end
	end)

	return { Screen = screen }
end
