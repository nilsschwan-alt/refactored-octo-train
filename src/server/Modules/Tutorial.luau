-- Einführung für neue Spieler: Schritt für Schritt durch die ersten Minuten
-- (klicken, Kiste kaufen, Inventar, Base ausbauen, Skill lernen, Ziel Wiedergeburt).
-- Der Fortschritt steht im Spielstand (Data.Tutorial = erledigte Schritte, -1 = fertig).
-- Gezählt wird über Bases.Track und die Zähler der Erfolge (Data.Stats). Was ein Spieler schon
-- vorher gemacht hat, zählt mit, dann springt die Einführung einfach weiter.
-- Die Schritte stehen in Config.Tutorial, die Karte dazu zeigt der Client (Einfuehrung.luau).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Bases = require(script.Parent.Bases)

local Tutorial = {}

local T = Config.Tutorial
local GREEN = Color3.fromRGB(120, 255, 160)
local remotes
local sawBag = {} -- [state] = true, sobald das Inventar einmal offen war
local lastSent = {} -- [state] = zuletzt geschickter Stand (damit nicht jede Sekunde etwas rausgeht)

-- Wie weit ist dieser Schritt? Gibt (Fortschritt, Ziel) zurück.
local function progress(state, step): (number, number)
	local data = state.Data
	local goal = step.Goal or 1
	if step.Kind == "OpenBag" then
		return if sawBag[state] then 1 else 0, 1
	elseif step.Kind == "Skill" then
		local learned = 0
		for _, level in data.Skills do
			learned += level
		end
		return math.min(learned, goal), goal
	elseif step.Kind == "Done" then
		return 0, 1 -- geht nur mit dem Knopf auf der Karte weiter
	end
	return math.min(data.Stats[step.Kind] or 0, goal), goal
end

-- Aktuellen Schritt an den Client schicken (0 = Einführung aus). Nur wenn sich etwas geändert hat.
local function send(state, force: boolean?)
	local data = state.Data
	local index, have, goal = 0, 0, 0
	if data.Tutorial >= 0 then
		index = data.Tutorial + 1
		have, goal = progress(state, T.Steps[index])
	end
	local key = `{index}:{have}`
	if not force and lastSent[state] == key then
		return
	end
	lastSent[state] = key
	if state.Player.Parent then
		remotes.Tutorial:FireClient(state.Player, index, have, goal)
	end
end

local function finish(state)
	local data = state.Data
	data.Tutorial = -1
	sawBag[state] = nil
	local reward = T.Reward
	Bases.AddMoney(state, reward.Money, "quest")
	remotes.MoneyPopup:FireClient(state.Player, reward.Money)
	if reward.Tokens > 0 then
		data.Tokens += reward.Tokens
		Bases.RefreshStats(state)
	end
	local tokenText = if reward.Tokens > 0 then ` +{reward.Tokens} 💠` else ""
	Bases.BigText(state.Player, `EINFÜHRUNG GESCHAFFT! +{Config.FormatNumber(reward.Money)} ${tokenText}`, Color3.fromRGB(255, 215, 70), "Achievement", true)
	send(state)
end

-- Erledigte Schritte abhaken (auch mehrere auf einmal) und den Stand schicken
function Tutorial.Check(state)
	local data = state and state.Data
	if not data or data.Tutorial < 0 then
		return
	end
	local advanced = false
	while data.Tutorial >= 0 do
		local step = T.Steps[data.Tutorial + 1]
		if not step then
			finish(state)
			return
		end
		local have, goal = progress(state, step)
		if have < goal then
			break
		end
		data.Tutorial += 1
		advanced = true
		if T.StepMoney > 0 then
			Bases.AddMoney(state, T.StepMoney, "quest")
			Bases.Notify(state.Player, `✅ Geschafft! +{Config.FormatNumber(T.StepMoney)} $`, GREEN)
		end
	end
	send(state, advanced)
end

-- Spieler ist da: Einführung zeigen (oder nichts, wenn er sie schon hat)
function Tutorial.Start(state)
	if state.Data.Tutorial >= 0 then
		Tutorial.Check(state)
	end
	send(state, true)
end

function Tutorial.Forget(state)
	sawBag[state] = nil
	lastSent[state] = nil
end

-- Muss nach Achievements.Init aufgerufen werden (die Zähler in Data.Stats sind dann schon neu)
function Tutorial.Init(remoteFolder)
	remotes = remoteFolder
	local inner = Bases.Track
	Bases.Track = function(state, kind: string, amount: number)
		inner(state, kind, amount)
		if state and state.Data and state.Data.Tutorial >= 0 then
			Tutorial.Check(state)
		end
	end
	-- Vom Client: "Bag" (Inventar war offen), "Next" (Knopf auf der Karte), "Skip" (überspringen)
	remotes.Tutorial.OnServerEvent:Connect(function(player, action)
		local state = Bases.GetState(player)
		if not state or state.Data.Tutorial < 0 or type(action) ~= "string" then
			return
		end
		local step = T.Steps[state.Data.Tutorial + 1]
		if action == "Bag" then
			sawBag[state] = true
			Tutorial.Check(state)
		elseif action == "Next" and step and step.Kind == "Done" then
			state.Data.Tutorial += 1
			Tutorial.Check(state)
		elseif action == "Skip" then
			state.Data.Tutorial = -1
			sawBag[state] = nil
			Bases.Notify(player, "Einführung übersprungen.", Color3.fromRGB(200, 200, 220))
			send(state)
		end
	end)
end

return Tutorial
