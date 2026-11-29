-- Wiederkommen lohnt sich: Offline-Geld und Tages-Serie.
-- Beim Joinen wird ausgerechnet, was es gibt. Der Client zeigt es im Willkommen-Fenster,
-- und mit "Abholen" kommt es aufs Konto. Klickt jemand nicht, gibt es das Geld trotzdem
-- (nach kurzer Zeit oder spätestens beim Verlassen).
-- Werte in Config.Offline und Config.Daily.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Bases = require(script.Parent.Bases)

local Welcome = {}

local GOLD = Color3.fromRGB(255, 215, 70)
local AUTO_CLAIM = 120 -- nach so vielen Sekunden wird automatisch abgeholt
local remotes
local pending = {} -- [state] = { Money, Tokens }

-- Einkommen ohne Goldrausch (der soll das Offline-Geld nicht verdoppeln)
local function baseIncome(state): number
	return Bases.Income(state) / math.max(1, Bases.RushFactor(state))
end

-- Geld für einen Tag der Serie bei diesem Einkommen
local function dayMoney(state, reward, income: number): number
	return math.floor(math.max(reward.Min, income * reward.Seconds) * (1 + Bases.Skill(state, "DailyLuck")))
end

-- Gibt aus, was noch abzuholen ist
function Welcome.Claim(state)
	local info = pending[state]
	if not info then
		return
	end
	pending[state] = nil
	local player = state.Player
	if player.Parent then
		remotes.Welcome:FireClient(player, { Claimed = true }) -- Fenster zu (auch beim automatischen Abholen)
	end
	if info.Money > 0 then
		-- zählt nicht für die "Verdiene X $"-Aufgabe (wie die Belohnungen der Aufgaben)
		Bases.AddMoney(state, info.Money, "quest")
		if player.Parent then
			remotes.MoneyPopup:FireClient(player, info.Money)
		end
	end
	if info.Tokens > 0 then
		state.Data.Tokens += info.Tokens
		Bases.RefreshStats(state)
		Bases.Notify(player, `💠 +{info.Tokens} Token für den Skill-Baum!`, Color3.fromRGB(120, 220, 255))
	end
end

-- Beim Joinen: Offline-Geld und Tages-Serie ausrechnen und das Fenster schicken
function Welcome.Check(state)
	local data = state.Data
	local now = os.time()
	local income = baseIncome(state)
	local info = { Money = 0, Tokens = 0 }
	local show = {}

	-- Offline-Geld
	local away = if data.LastSeen > 0 then now - data.LastSeen else 0
	if away >= Config.Offline.MinMinutes * 60 then
		local maxSeconds = Config.Offline.MaxHours * 3600
		local money = math.floor(income * math.min(away, maxSeconds) * Config.Offline.Share)
		if money >= 1 then
			info.Money += money
			show.Offline = { Money = money, Away = away, Capped = away > maxSeconds }
		end
	end

	-- Tages-Serie (Tage nach UTC gezählt)
	local today = math.floor(now / 86400)
	if data.LastDaily < today then
		local streak = if data.LastDaily == today - 1 then data.Streak + 1 else 1
		data.Streak = streak
		data.LastDaily = today
		local day = (streak - 1) % #Config.Daily + 1
		local reward = Config.Daily[day]
		local money = dayMoney(state, reward, income)
		info.Money += money
		info.Tokens += reward.Tokens or 0
		-- alle 7 Tage mit den Beträgen beim jetzigen Einkommen (für die Kacheln im Fenster)
		local days = {}
		for i, r in Config.Daily do
			days[i] = { Money = dayMoney(state, r, income), Tokens = r.Tokens or 0 }
		end
		show.Daily = { Day = day, Streak = streak, Money = money, Tokens = reward.Tokens or 0, Days = days }
	end

	if info.Money <= 0 and info.Tokens <= 0 then
		return
	end
	pending[state] = info
	show.First = data.LastSeen == 0 -- ganz neu im Spiel (noch nie gespeichert)
	remotes.Welcome:FireClient(state.Player, show)
	task.delay(AUTO_CLAIM, function()
		if pending[state] == info then
			Welcome.Claim(state)
		end
	end)
end

-- Spieler geht: Was noch offen ist, wird vor dem Speichern gutgeschrieben
function Welcome.OnLeave(state)
	if pending[state] then
		Welcome.Claim(state)
	end
	pending[state] = nil
end

function Welcome.Init(remoteFolder)
	remotes = remoteFolder
	remotes.Welcome.OnServerEvent:Connect(function(player)
		local state = Bases.GetState(player)
		if state and pending[state] then
			Welcome.Claim(state)
			Bases.BigText(player, "ABGEHOLT!", GOLD, "Reveal")
		end
	end)
end

return Welcome
