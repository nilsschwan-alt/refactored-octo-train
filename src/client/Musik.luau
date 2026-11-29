-- Hintergrundmusik: eine Schleife für die Insel, eine eigene für jede Welt und für die Events
-- (Goldrausch, Diebes-Nacht, Klick-Fieber, Meteor). Beim Wechsel wird übergeblendet, während
-- der Kisten-Show wird die Musik leiser. Der Knopf "Musik" in der linken Leiste klappt einen
-- Lautstärke-Regler auf, den Wert merkt sich der Spielstand. Stücke und Lautstärken in Config.Music.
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

	-- Lautstärke-Regler: Klick auf "Musik" (oder Taste M) klappt ihn neben der Leiste auf.
	-- 0 = aus. Der Spielstand merkt sich den Wert (Attribut "MusicVolume", gesetzt vom Server).
	local Stil = ctx.Stil
	local label, corner, stroke, tween = ctx.Label, ctx.Corner, ctx.Stroke, ctx.Tween
	local PINK = Color3.fromRGB(235, 90, 160)

	local volume = 1 -- 0 bis 1, so wie der Regler steht
	local beforeMute = 1 -- für Klick auf den Lautsprecher: wieder auf den alten Wert
	local saved = player:GetAttribute("MusicVolume")
	if type(saved) == "number" then
		volume = math.clamp(saved, 0, 1)
	end

	local button, scale, _, holder = ctx.HudButton(7, PINK, "🎵", "Musik", "M")
	local iconLabel: TextLabel? = nil
	for _, d in button:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == "🎵" then
			iconLabel = d
		end
	end

	-- Klappe neben der Leiste, auf Höhe des Knopfs
	local popup, line = Stil.Panel(holder.Parent, UDim2.fromOffset(284, 60), UDim2.new(), Stil.Back)
	popup.AnchorPoint = Vector2.new(0, 0.5)
	popup.Position = UDim2.fromOffset(146, holder.Position.Y.Offset)
	popup.Visible = false
	popup.ZIndex = 6
	line.Color = PINK
	line.Thickness = 2.5
	local popScale = Instance.new("UIScale")
	popScale.Parent = popup

	-- Lautsprecher links: zeigt die Stufe, Klick = stumm / wieder an
	local speaker = Instance.new("TextButton")
	speaker.Size = UDim2.fromOffset(44, 44)
	speaker.Position = UDim2.fromOffset(8, 8)
	speaker.BackgroundTransparency = 1
	speaker.Text = ""
	speaker.ZIndex = 7
	speaker.Parent = popup
	local speakerIcon = label({
		Size = UDim2.fromScale(1, 1),
		ZIndex = 8,
		Text = "🔊",
		Parent = speaker,
	})

	-- Schiene mit Füllung und Knubbel
	local TRACK_W = 136 -- der Knubbel ragt 13 px über das Ende, dahinter kommt erst die Prozent-Zahl
	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.Size = UDim2.fromOffset(TRACK_W, 14)
	track.Position = UDim2.new(0, 60, 0.5, 0)
	track.BackgroundColor3 = Stil.Dark
	track.BorderSizePixel = 0
	track.ZIndex = 7
	track.Parent = popup
	corner(track, 7)
	stroke(track, Stil.Outline, 1.5)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(volume, 1)
	fill.BackgroundColor3 = PINK
	fill.BorderSizePixel = 0
	fill.ZIndex = 8
	fill.Parent = track
	corner(fill, 7)
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(26, 26)
	knob.Position = UDim2.fromScale(volume, 0.5)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BorderSizePixel = 0
	knob.ZIndex = 9
	knob.Parent = track
	corner(knob, 13)
	stroke(knob, PINK:Lerp(Color3.new(0, 0, 0), 0.45), 3).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local knobScale = Instance.new("UIScale")
	knobScale.Parent = knob

	-- Prozent rechts
	local percent = label({
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(58, 28),
		Position = UDim2.new(1, -10, 0.5, 0),
		Font = Enum.Font.FredokaOne,
		ZIndex = 7,
		Text = "",
		Parent = popup,
	})
	Stil.Outlined(percent, 2)

	-- unsichtbare, große Fläche über der Schiene: da kann man greifen (auch am Handy)
	local grab = Instance.new("TextButton")
	grab.AnchorPoint = Vector2.new(0, 0.5)
	grab.Size = UDim2.fromOffset(TRACK_W + 24, 52)
	grab.Position = UDim2.new(0, 48, 0.5, 0)
	grab.BackgroundTransparency = 1
	grab.Text = ""
	grab.ZIndex = 10
	grab.Parent = popup

	local function paint()
		fill.Size = UDim2.fromScale(volume, 1)
		fill.Visible = volume > 0.04 -- ganz kleine Füllung sähe mit den runden Ecken kaputt aus
		knob.Position = UDim2.fromScale(volume, 0.5)
		percent.Text = `{math.round(volume * 100)} %`
		speakerIcon.Text = if volume <= 0 then "🔇" elseif volume < 0.35 then "🔈" elseif volume < 0.7 then "🔉" else "🔊"
		if iconLabel then
			iconLabel.Text = if volume <= 0 then "🔇" else "🎵"
		end
	end
	paint()

	-- Wert an den Server (der speichert ihn). Beim Ziehen erst beim Loslassen.
	local sentVolume = volume
	local function commit()
		if math.abs(volume - sentVolume) > 0.001 then
			sentVolume = volume
			Remotes.Setting:FireServer("MusicVolume", volume)
		end
	end

	local lastTouch = 0
	local dragging = false
	local hovering = false -- Maus über der Klappe (am Handy gibt es das nicht)
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local lastTick = 0
	local setGroup: (boolean?) -> ()

	local function setVolume(v: number)
		v = math.clamp(math.round(v * 20) / 20, 0, 1) -- in 5-%-Schritten
		if v <= 0 then
			v = 0 -- links über den Anfang gezogen gäbe sonst "-0 %"
		end
		lastTouch = os.clock()
		if v == volume then
			return
		end
		volume = v
		paint()
		setGroup(true)
		-- leises Ticken beim Ziehen (nicht bei jedem Schritt, das wäre zu viel)
		if os.clock() - lastTick > 0.08 then
			lastTick = os.clock()
			ctx.PlaySound("ClickTick")
		end
	end

	local function fromX(x: number)
		setVolume((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X))
	end
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	grab.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging = true
			tween(knobScale, 0.1, { Scale = 1.2 })
			fromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and isPress(input) then
			dragging = false
			lastTouch = os.clock()
			tween(knobScale, 0.15, { Scale = 1 }, Enum.EasingStyle.Back)
			commit()
		end
	end)
	popup.MouseEnter:Connect(function()
		hovering = not touchOnly
	end)
	popup.MouseLeave:Connect(function()
		hovering = false
		lastTouch = os.clock()
	end)
	speaker.Activated:Connect(function()
		if volume > 0 then
			beforeMute = volume
			setVolume(0)
		else
			setVolume(if beforeMute > 0 then beforeMute else 0.7)
		end
		ctx.PlaySound("Click")
		commit()
	end)

	-- Der Server schickt den gespeicherten Wert beim Joinen
	player:GetAttributeChangedSignal("MusicVolume"):Connect(function()
		local v = player:GetAttribute("MusicVolume")
		if type(v) == "number" and not dragging and math.abs(v - sentVolume) > 0.001 then
			volume = math.clamp(v, 0, 1)
			sentVolume = volume
			paint()
			setGroup()
		end
	end)

	local function setOpen(open: boolean)
		if open == popup.Visible then
			return
		end
		if open then
			lastTouch = os.clock()
			popScale.Scale = 0.6
			popup.Visible = true
			tween(popScale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
		else
			dragging = false
			commit()
			popup.Visible = false
		end
	end
	local function toggle()
		setOpen(not popup.Visible)
		ctx.PlaySound("Click")
		scale.Scale = 0.85
		tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	button.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.M then
			toggle()
		end
	end)

	-- Gesamtlautstärke: Regler (quadratisch, dann klingt die Mitte auch nach "halb so laut"),
	-- während der Kisten-Show leiser
	local lastGroup = -1
	setGroup = function(fast: boolean?)
		local target = M.Volume * volume * volume
		if ctx.Busy() then
			target *= M.ShowVolume
		end
		if math.abs(target - lastGroup) > 0.0005 then
			lastGroup = target
			TweenService:Create(group, TweenInfo.new(if fast then 0.12 else 0.6), { Volume = target }):Play()
		end
	end

	-- Klappe geht nach ein paar Sekunden ohne Benutzen von selbst zu
	task.spawn(function()
		while true do
			task.wait(0.5)
			if popup.Visible and not dragging and not hovering and os.clock() - lastTouch > 4 then
				setOpen(false)
			end
		end
	end)

	task.spawn(function()
		while true do
			switch(wanted())
			setGroup()
			task.wait(0.5)
		end
	end)
end
