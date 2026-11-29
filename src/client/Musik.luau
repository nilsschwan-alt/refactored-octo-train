-- Hintergrundmusik: eine Schleife für die Insel, eine eigene für jede Welt und für die Events
-- (Goldrausch, Diebes-Nacht, Klick-Fieber, Meteor). Beim Wechsel wird übergeblendet, während
-- der Kisten-Show wird die Musik leiser. Der Knopf "Musik" in der linken Leiste schaltet sie
-- aus und an, das merkt sich der Spielstand. Stücke und Lautstärken in Config.Music.
-- Wird von Main geladen. Liegt in Studio unter: StarterPlayer > StarterPlayerScripts > Client > Musik

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

local M = Config.Music

return function(ctx)
	local player = Players.LocalPlayer
	local Remotes = ReplicatedStorage:WaitForChild("Remotes")

	local group = Instance.new("SoundGroup")
	group.Name = "Musik"
	group.Volume = 0
	group.Parent = SoundService

	local sounds: { [string]: Sound } = {}
	local fades: { [string]: Tween } = {}

	-- Sound für ein Stück (wird beim ersten Mal angelegt). nil, wenn es keine Id hat.
	local function soundFor(key: string): Sound?
		local track = M.Tracks[key]
		if not track or type(track.Id) ~= "string" or track.Id == "" then
			return nil
		end
		local sound = sounds[key]
		if not sound then
			sound = Instance.new("Sound")
			sound.Name = key
			sound.SoundId = track.Id
			sound.Looped = true
			sound.Volume = 0
			sound.SoundGroup = group
			sound.Parent = group
			sounds[key] = sound
		end
		return sound
	end

	local function fade(key: string, sound: Sound, volume: number, after: (() -> ())?)
		if fades[key] then
			fades[key]:Cancel()
		end
		local t = TweenService:Create(sound, TweenInfo.new(M.FadeTime), { Volume = volume })
		fades[key] = t
		t.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed and after then
				after()
			end
		end)
		t:Play()
	end

	-- Welches Stück soll gerade laufen?
	local function wanted(): string
		local world = player:GetAttribute("World")
		local inWorld = type(world) == "string" and world ~= ""
		local event = workspace:GetAttribute("EventName")
		if type(event) == "string" and workspace:GetAttribute("EventPhase") == "active" then
			-- Die Diebes-Nacht spielt nur zu Hause (die Welten haben ihre eigene Uhr)
			local fits = not inWorld or event == "Goldrausch" or event == "Klickfieber"
			if fits and soundFor(event) then
				return event
			end
		end
		if inWorld and soundFor(world) then
			return world
		end
		return "Insel"
	end

	local current: string? = nil
	local function switch(key: string)
		if key == current then
			return
		end
		local old = current
		current = key
		if old and sounds[old] then
			local oldSound = sounds[old]
			fade(old, oldSound, 0, function()
				if current ~= old then
					oldSound:Pause() -- spart Leistung, und die Insel-Musik geht später an derselben Stelle weiter
				end
			end)
		end
		local sound = soundFor(key)
		if sound then
			local track = M.Tracks[key]
			if not sound.IsPlaying then
				if track.Restart then
					sound.TimePosition = 0 -- Event-Musik fängt immer vorne an
				end
				sound:Resume()
			end
			fade(key, sound, track.Volume or 0.6)
		end
	end

	-- Aus/an (Spielstand merkt es sich über das Attribut "MusicOff")
	local function musicOn(): boolean
		return player:GetAttribute("MusicOff") ~= true
	end
	local button, scale = ctx.HudButton(7, Color3.fromRGB(235, 90, 160), "🎵", "Musik", "M")
	local iconLabel: TextLabel? = nil
	for _, d in button:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == "🎵" then
			iconLabel = d
		end
	end
	local function paintButton()
		if iconLabel then
			iconLabel.Text = if musicOn() then "🎵" else "🔇"
		end
	end
	local function toggle()
		local on = not musicOn()
		player:SetAttribute("MusicOff", not on) -- sofort, der Server speichert es
		Remotes.Setting:FireServer("Music", on)
		ctx.PlaySound("Click")
		scale.Scale = 0.85
		ctx.Tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	button.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.M then
			toggle()
		end
	end)
	player:GetAttributeChangedSignal("MusicOff"):Connect(paintButton)
	paintButton()

	-- Gesamtlautstärke: aus, leise während der Kisten-Show oder normal
	local lastGroup = -1
	local function setGroup()
		local target = if not musicOn() then 0 elseif ctx.Busy() then M.Volume * M.ShowVolume else M.Volume
		if math.abs(target - lastGroup) > 0.001 then
			lastGroup = target
			TweenService:Create(group, TweenInfo.new(0.6), { Volume = target }):Play()
		end
	end

	task.spawn(function()
		while true do
			switch(wanted())
			setGroup()
			task.wait(0.5)
		end
	end)
end
