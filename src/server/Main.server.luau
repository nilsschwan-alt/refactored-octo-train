-- Server-Hauptskript: baut die Map, verbindet Spieler, Knöpfe, Packs, Events und Klauen.
-- Liegt in Studio unter: ServerScriptService > Server > Main

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Modules = script.Parent:WaitForChild("Modules")
local Data = require(Modules.Data)
local Map = require(Modules.Map)
local Bases = require(Modules.Bases)
local Steal = require(Modules.Steal)
local Packs = require(Modules.Packs)
local Events = require(Modules.Events)
local Clicker = require(Modules.Clicker)
local Quests = require(Modules.Quests)
local Achievements = require(Modules.Achievements)
local Rebirth = require(Modules.Rebirth)
local Skills = require(Modules.Skills)
local Worlds = require(Modules.Worlds)
local Leaderboard = require(Modules.Leaderboard)
local Welcome = require(Modules.Welcome)
local Tutorial = require(Modules.Tutorial)

print(`[Server] {Config.GameName} v{Config.Version} startet ...`)

-- Remotes (Kommunikation Server <-> Client) ----------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
for _, name in { "Notify", "BigText", "Announce", "MoneyPopup", "OpenPacks", "BuyPack", "PackResult", "Pop", "Quests", "Rebirth", "BuySkill", "Inventory", "InventoryAction", "Achievements", "Travel", "GoHome", "TravelTo", "Click", "Clicked", "EventFx", "Welcome", "Tutorial", "Setting" } do
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = remotes
end
remotes.Parent = ReplicatedStorage

-- Map bauen ------------------------------------------------------------------
local plots = Map.Build()
Bases.Init(plots, remotes)
Packs.Init(remotes)
local mapFolder = workspace:WaitForChild("KreaturenMap")
Events.Start(mapFolder, remotes)
Clicker.Start(remotes)
do
	-- Falls beim Bauen der Welten etwas schiefgeht, soll der Rest des Spiels trotzdem laufen
	local ok, err = pcall(Worlds.Start, mapFolder, remotes)
	if not ok then
		warn(`[Server] Die Welten konnten nicht gebaut werden: {err}`)
	end
end
Quests.Init(remotes)
Achievements.Init(remotes) -- nach den Aufgaben: zählt alles mit, was dort gezählt wird
Tutorial.Init(remotes) -- nach den Erfolgen: braucht deren Zähler
Leaderboard.Start(mapFolder)
Welcome.Init(remotes)

-- Klatsche (zum Schlagen von Dieben) -------------------------------------------
local function giveSlapper(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack or backpack:FindFirstChild("Klatsche") then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name = "Klatsche"
	tool.ToolTip = "Hau Diebe, damit sie die Beute fallen lassen!"
	tool.CanBeDropped = false
	tool.GripPos = Vector3.new(0, -1.5, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.6, 4, 0.6)
	handle.Color = Color3.fromRGB(140, 90, 50)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local head = Instance.new("Part")
	head.Name = "Kopf"
	head.Size = Vector3.new(2.2, 1.6, 0.4)
	head.Color = Color3.fromRGB(255, 80, 80)
	head.CanCollide = false
	head.Massless = true
	head.CFrame = handle.CFrame * CFrame.new(0, 2.6, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = head
	weld.Parent = head
	head.Parent = tool

	local normalGrip = tool.Grip
	local swinging = false
	tool.Activated:Connect(function()
		if swinging then
			return
		end
		swinging = true
		-- kleine Schwung-Animation über den Griff
		tool.Grip = normalGrip * CFrame.Angles(math.rad(-80), 0, 0)
		local hit = Steal.Hit(player)
		if hit then
			Bases.BigText(player, "TREFFER!", Color3.fromRGB(100, 255, 130), "Hit")
			Bases.Track(Bases.GetState(player), "HitThief", 1)
		end
		task.wait(0.25)
		tool.Grip = normalGrip
		swinging = false
	end)

	tool.Parent = backpack
end

-- Spieler --------------------------------------------------------------------
local function onCharacter(player: Player, character: Model)
	local state = Bases.GetState(player)
	if not state then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	task.wait(0.1)
	if character.Parent then
		character:PivotTo(Bases.SpawnCFrame(state))
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = Steal.SpeedFor(player)
	end
	giveSlapper(player)
end

local function onPlayerAdded(player: Player)
	local data, saveable = Data.Load(player.UserId)
	if not player.Parent then
		-- schon wieder weg: Sperre freigeben, sonst muss der nächste Server warten
		if saveable then
			Data.Release(player.UserId)
		end
		return
	end
	local state = Bases.AddPlayer(player, data, saveable)
	if not state then
		if saveable then
			Data.Release(player.UserId)
		end
		player:Kick("Dieser Server ist voll (alle Bases belegt). Bitte nochmal joinen!")
		return
	end
	if not saveable then
		Bases.Notify(player, "Hinweis: Dein Fortschritt wird gerade nicht gespeichert.", Color3.fromRGB(255, 200, 90))
	end
	player:SetAttribute("MusicVolume", data.MusicVolume)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
	print(`[Server] {player.Name} hat Base {state.Plot.Index} bekommen.`)
	Quests.Fill(state)
	task.delay(2, function()
		if player.Parent and Bases.GetState(player) == state then
			Tutorial.Start(state)
		end
	end)
	-- Willkommen-Fenster: Offline-Geld und Tages-Serie
	task.delay(4, function()
		if player.Parent and Bases.GetState(player) == state then
			Welcome.Check(state)
		end
	end)
end

local function onPlayerRemoving(player: Player)
	Steal.OnPlayerLeaving(player)
	local state = Bases.RemovePlayer(player)
	if state then
		Welcome.OnLeave(state) -- noch nicht abgeholtes Geld kommt vorher aufs Konto
		Quests.Forget(state)
		Tutorial.Forget(state)
		task.spawn(Leaderboard.Submit, player, state)
	end
	if state and state.Saveable then
		Data.Save(player.UserId, state.Data, true)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

-- Knöpfe und Kreaturen (ProximityPrompts) ------------------------------------
ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
	local kind = prompt:GetAttribute("Kind")
	local plotIndex = prompt:GetAttribute("PlotIndex")
	local slot = prompt:GetAttribute("Slot")
	if kind == "Packs" then
		remotes.OpenPacks:FireClient(player)
	elseif kind == "Wild" then
		Events.Grab(player, prompt:GetAttribute("WildId"))
	elseif kind == "Steal" then
		Steal.TryStart(player, plotIndex, slot)
	elseif kind == "Sell" then
		Bases.Sell(player, plotIndex, slot)
	elseif kind == "Lock" then
		Bases.Lock(player, prompt.Parent.Parent:GetAttribute("PlotIndex"))
	elseif kind == "Upgrade" then
		Bases.Upgrade(player, prompt.Parent.Parent:GetAttribute("PlotIndex"))
	end
end)

-- Pack-Kauf vom Client ------------------------------------------------------
remotes.BuyPack.OnServerEvent:Connect(function(player, packId, count)
	if type(packId) == "string" and (count == nil or type(count) == "number") then
		Packs.Buy(player, packId, count)
	end
end)

-- Wiedergeburt, Skill-Baum und Inventar
remotes.Rebirth.OnServerEvent:Connect(function(player)
	Rebirth.Do(player)
end)
remotes.BuySkill.OnServerEvent:Connect(function(player, id)
	if type(id) == "string" then
		Skills.Buy(player, id)
	end
end)
remotes.TravelTo.OnServerEvent:Connect(function(player, id)
	Worlds.TravelTo(player, id)
end)
remotes.GoHome.OnServerEvent:Connect(function(player)
	Worlds.GoHome(player)
end)
-- Inventar: Aufstellen, Einpacken, Verbessern, Verkaufen
local lastInventory = {} -- [player] = os.clock(), damit niemand die Knöpfe hämmert
remotes.InventoryAction.OnServerEvent:Connect(function(player, action, entry, slot)
	if type(action) ~= "string" then
		return
	end
	if entry ~= nil and (type(entry) ~= "string" or #entry > 80) then
		return
	end
	if slot ~= nil and (type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > 12) then
		return
	end
	local now = os.clock()
	if lastInventory[player] and now - lastInventory[player] < 0.15 then
		return
	end
	lastInventory[player] = now
	local state = Bases.GetState(player)
	if not state then
		return
	end
	if action == "EquipBest" then
		Bases.EquipBest(player)
	elseif action == "StarUpAll" then
		Bases.StarUpAll(player)
	elseif action == "Unequip" and slot then
		Bases.Unequip(player, slot)
	elseif action == "SellActive" and slot then
		Bases.Sell(player, state.Plot.Index, slot)
	elseif not entry then
		return
	elseif action == "Equip" then
		Bases.Equip(player, entry)
	elseif action == "StarUp" then
		Bases.StarUp(player, entry, slot)
	elseif action == "Sell" then
		Bases.SellFromBag(player, entry, false)
	elseif action == "SellAll" then
		Bases.SellFromBag(player, entry, true)
	end
end)
Players.PlayerRemoving:Connect(function(player)
	lastInventory[player] = nil
end)

-- Einstellungen vom Client (bisher nur: Lautstärke der Musik)
remotes.Setting.OnServerEvent:Connect(function(player, name, value)
	local state = Bases.GetState(player)
	if state and name == "MusicVolume" and type(value) == "number" and value == value then
		local volume = math.clamp(math.round(value * 100) / 100, 0, 1)
		state.Data.MusicVolume = volume
		player:SetAttribute("MusicVolume", volume)
	end
end)

-- Schleifen ------------------------------------------------------------------
task.spawn(function()
	while true do
		task.wait(Config.IncomeInterval)
		Bases.Tick(Config.IncomeInterval)
	end
end)

local stealTimer = 0
RunService.Heartbeat:Connect(function(dt)
	stealTimer += dt
	if stealTimer >= 0.1 then
		stealTimer = 0
		Steal.Update()
	end
end)

task.spawn(function()
	while true do
		task.wait(Config.AutoSaveInterval)
		for player, state in Bases.States do
			if state.Saveable then
				task.spawn(Data.Save, player.UserId, state.Data)
			end
		end
	end
end)

-- Beim Herunterfahren alle speichern und warten, bis wirklich alles gespeichert ist
-- (auch die Speicherungen von Spielern, die gerade erst gegangen sind)
game:BindToClose(function()
	for player, state in Bases.States do
		if state.Saveable then
			Welcome.OnLeave(state)
			task.spawn(Data.Save, player.UserId, state.Data, true)
		end
	end
	task.wait(0.1)
	local start = os.clock()
	while Data.Pending > 0 and os.clock() - start < 25 do
		task.wait(0.2)
	end
end)

print("[Server] Bereit! Viel Spaß beim Sammeln und Klauen.")
