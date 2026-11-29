-- Laden und Speichern der Spielstände (Geld, Base-Stufe, Kreaturen) per DataStore.
-- Wenn der DataStore nicht erreichbar ist (z. B. in Studio ohne API-Zugriff),
-- spielt man mit einem frischen Stand, und es wird NICHTS gespeichert,
-- damit kein echter Spielstand überschrieben wird.
--
-- Sitzungs-Sperre: Solange ein Server einen Spielstand benutzt, steht im Spielstand, welcher
-- Server das ist (Session). Wechselt ein Spieler schnell den Server, wartet der neue kurz, bis
-- der alte fertig gespeichert hat. Hat ein anderer Server übernommen, speichert der alte
-- nichts mehr. So kann kein alter Stand einen neueren überschreiben.

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local Data = {}

local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[Data] DataStore nicht verfügbar, es wird nicht gespeichert:", result)
	end
end

local function key(userId: number): string
	return "Spieler_" .. userId
end

-- Wer bin ich? (in Studio ist die JobId leer)
local SESSION = if game.JobId ~= "" then game.JobId else "Studio"
local LOCK_STALE = 30 * 60 -- so alt darf eine fremde Sperre sein, danach gilt der Server als abgestürzt
local LOCK_TRIES = 6 -- so oft wird gewartet, wenn ein anderer Server den Stand noch hat
local LOCK_WAIT = 4 -- Sekunden zwischen zwei Versuchen

-- Wie viele Speicherungen laufen gerade? (BindToClose wartet darauf)
Data.Pending = 0
local savingUser = {} -- [userId] = Anzahl laufender Speicherungen für diesen Spieler

function Data.Default()
	return {
		Money = Config.StartMoney,
		BaseLevel = 1,
		Slots = {}, -- ["1"] = "Blubbo", ["2"] = "Funkelfuchs|Gold", mit Sternen "Blubbo||2"
		Bag = {}, -- Inventar: alle Kreaturen, die nicht in der Base stehen, z.B. { Blubbo = 3, ["Blubbo|Gold"] = 1 }
		Feed = {}, -- Futter, das beim Verbessern übrig blieb, pro Art, z.B. { Blubbo = 1 }
		Cash = 0, -- alt: frühere Kasse. Reste werden beim Join aufs Konto gebucht
		Pity = 0, -- Packs seit dem letzten Legendär+
		LastDaily = 0, -- Tag (seit 1970) des letzten Tagesbonus
		Streak = 0, -- so viele Tage am Stück war man da (Tages-Serie)
		LastSeen = 0, -- os.time() der letzten Speicherung (für das Offline-Geld)
		PlayTime = 0, -- gespielte Sekunden insgesamt (für das Neulings-Schild)
		Tutorial = 0, -- erledigte Schritte der Einführung (-1 = fertig oder übersprungen)
		MusicVolume = 1, -- Lautstärke der Musik von 0 bis 1 (Regler am Knopf "Musik")
		Rebirths = 0, -- Wiedergeburten
		Tokens = 0, -- für den Skill-Baum
		Skills = {}, -- { Income = 2, Luck = 1, ... } gelernte Stufen im Skill-Baum
		QuestCount = 0, -- geschaffte Aufgaben (jede x-te gibt Tokens)
		Stats = {}, -- Zähler für die Erfolge, z.B. { OpenPacks = 12, Clicks = 340 }
		Achieved = {}, -- erreichte Stufe pro Erfolg, z.B. { Packs = 2 }
		TotalEarned = 0, -- insgesamt verdient (für die Bestenliste)
		Quests = {}, -- { { Kind = "Clicks", Goal = 20, Progress = 3, Reward = 500 }, ... }
	}
end

-- Ganz neuer Spieler: Startgeld + eine Gratis-Kreatur
function Data.NewPlayer()
	local data = Data.Default()
	if Config.CreatureById[Config.StarterCreature] then
		data.Slots["1"] = Config.StarterCreature
	end
	return data
end

-- Prüft geladene Daten und repariert Unsinn (falsche Typen, gelöschte Kreaturen ...)
local function sanitize(raw)
	local data = Data.Default()
	if type(raw) ~= "table" then
		return data
	end
	if type(raw.Money) == "number" and raw.Money == raw.Money then
		data.Money = math.max(0, raw.Money)
	end
	if type(raw.BaseLevel) == "number" then
		data.BaseLevel = math.clamp(math.floor(raw.BaseLevel), 1, #Config.BaseLevels)
	end
	for _, field in { "Cash", "Pity", "LastDaily", "Streak", "LastSeen", "PlayTime", "Rebirths", "Tokens", "TotalEarned", "QuestCount" } do
		if type(raw[field]) == "number" and raw[field] == raw[field] then
			data[field] = math.max(0, raw[field])
		end
	end
	data.Rebirths = math.floor(data.Rebirths)
	data.Tokens = math.floor(data.Tokens)
	data.QuestCount = math.floor(data.QuestCount)
	data.Streak = math.floor(data.Streak)
	if type(raw.MusicVolume) == "number" and raw.MusicVolume == raw.MusicVolume then
		data.MusicVolume = math.clamp(raw.MusicVolume, 0, 1)
	elseif raw.MusicOff == true then
		data.MusicVolume = 0 -- aus v0.20.0: Musik war ausgeschaltet
	end
	-- Alte Spielstände kennen die Spielzeit noch nicht: Die sind keine Neulinge mehr
	if type(raw.PlayTime) ~= "number" then
		data.PlayTime = Config.Steal.NewbieShield or 0
	end
	-- Einführung: Wer schon einen Spielstand von vor der Einführung hat, braucht sie nicht mehr
	if type(raw.Tutorial) == "number" and raw.Tutorial == raw.Tutorial then
		data.Tutorial = math.max(-1, math.floor(raw.Tutorial))
	else
		data.Tutorial = -1
	end
	if type(raw.Stats) == "table" then
		for kind, value in raw.Stats do
			if type(kind) == "string" and #kind <= 30 and type(value) == "number" and value == value and value > 0 then
				data.Stats[kind] = value
			end
		end
	end
	if type(raw.Achieved) == "table" then
		for _, achievement in Config.Achievements do
			local tier = raw.Achieved[achievement.Id]
			if type(tier) == "number" and tier == tier then
				data.Achieved[achievement.Id] = math.clamp(math.floor(tier), 0, #achievement.Goals)
			end
		end
	end
	-- Alte Spielstände hatten "Upgrades" (Glück, Münz-Magnet, Klick-Kraft): Die Stufen
	-- gelten im Skill-Baum weiter.
	local rawSkills = if type(raw.Skills) == "table" then raw.Skills elseif type(raw.Upgrades) == "table" then raw.Upgrades else nil
	if rawSkills then
		for _, skill in Config.Skills.List do
			local level = rawSkills[skill.Id]
			if type(level) == "number" and level == level then
				data.Skills[skill.Id] = math.clamp(math.floor(level), 0, skill.Max)
			end
		end
		-- Die Münzen gibt es nicht mehr: Wer Münz-Fähigkeiten hatte, behält die Stufen
		-- als die Klick-Fähigkeit, die jetzt auf derselben Wabe sitzt.
		for old, new in { Magnet = "AutoClick", CoinValue = "Crit", BigCoins = "CritPower" } do
			local level = rawSkills[old]
			if type(level) == "number" and level == level and data.Skills[new] == nil then
				data.Skills[new] = math.clamp(math.floor(level), 0, Config.SkillById[new].Max)
			end
		end
	end
	if type(raw.Quests) == "table" then
		for _, q in raw.Quests do
			if
				type(q) == "table"
				and Config.Quests.Types[q.Kind]
				and type(q.Goal) == "number"
				and type(q.Progress) == "number"
				and type(q.Reward) == "number"
				and #data.Quests < Config.Quests.Active
			then
				table.insert(data.Quests, { Kind = q.Kind, Goal = math.max(1, q.Goal), Progress = math.max(0, q.Progress), Reward = math.max(0, q.Reward) })
			end
		end
	end
	local maxSlots = Config.BaseLevels[data.BaseLevel].Slots
	if type(raw.Slots) == "table" then
		for slotKey, creatureId in raw.Slots do
			local slot = tonumber(slotKey)
			if slot and slot >= 1 and slot <= maxSlots and type(creatureId) == "string" and Config.ParseEntry(creatureId) then
				data.Slots[tostring(slot)] = creatureId
			end
		end
	end
	-- Inventar (früher hieß es Lager: Stock). Mehr als hineinpasst, wird nicht geladen.
	local bagLeft = Config.Inventory.Size
	for _, source in { raw.Bag, raw.Stock } do
		if type(source) == "table" then
			for entry, amount in source do
				if bagLeft > 0 and type(entry) == "string" and type(amount) == "number" and amount == amount and amount >= 1 then
					local def, mutation, stars = Config.ParseEntry(entry)
					if def then
						local clean = Config.MakeEntry(def.Id, mutation, stars)
						local count = math.min(math.floor(amount), bagLeft)
						data.Bag[clean] = (data.Bag[clean] or 0) + count
						bagLeft -= count
					end
				end
			end
		end
	end
	if type(raw.Feed) == "table" then
		for id, amount in raw.Feed do
			if type(id) == "string" and Config.CreatureById[id] and type(amount) == "number" and amount == amount and amount >= 1 then
				data.Feed[id] = math.min(math.floor(amount), 999)
			end
		end
	end
	return data
end

-- Holt den Spielstand und setzt die Sperre für diesen Server.
-- Gibt zurück: "new" (noch kein Stand), "ok" (Stand + Sperre), "locked" (anderer Server hat ihn) oder
-- "error" (DataStore-Fehler), dazu den rohen Stand.
local function lockAndGet(userId: number, force: boolean)
	local status, raw = "error", nil
	local ok, err = pcall(function()
		store:UpdateAsync(key(userId), function(old)
			if old == nil then
				status, raw = "new", nil
				return nil -- nichts schreiben, das erste Speichern legt den Stand an
			end
			if type(old) ~= "table" then
				status, raw = "ok", nil
				return nil
			end
			local s = old.Session
			local fresh = type(s) == "table" and type(s.Time) == "number" and math.abs(os.time() - s.Time) < LOCK_STALE
			if fresh and s.Job ~= SESSION and not force then
				status, raw = "locked", nil
				return nil
			end
			old.Session = { Job = SESSION, Time = os.time() }
			status, raw = "ok", old
			return old, { userId }
		end)
	end)
	if not ok then
		return "error", tostring(err)
	end
	return status, raw
end

-- Gibt (daten, darfSpeichern) zurück
function Data.Load(userId: number)
	if not store then
		return Data.NewPlayer(), false
	end
	-- Kommt jemand auf demselben Server sofort zurück, erst das letzte Speichern abwarten
	local waited = 0
	while (savingUser[userId] or 0) > 0 and waited < 15 do
		waited += task.wait(0.25)
	end
	local errors = 0
	local tries = 0
	while true do
		tries += 1
		local status, raw = lockAndGet(userId, tries > LOCK_TRIES)
		if status == "new" then
			return Data.NewPlayer(), true
		elseif status == "ok" then
			return sanitize(raw), true
		elseif status == "locked" then
			-- Ein anderer Server speichert gerade noch (Server-Wechsel). Kurz warten.
			warn(`[Data] Spielstand von {userId} ist noch auf einem anderen Server, warte (Versuch {tries}) ...`)
			task.wait(LOCK_WAIT)
		else
			errors += 1
			warn(`[Data] Laden fehlgeschlagen (Versuch {errors}):`, raw)
			if tostring(raw):find("Studio") or tostring(raw):find("API") then
				warn(
					"[Data] Tipp: In Studio unter Home > Game Settings > Security 'Enable Studio Access to API Services' einschalten (Spiel muss veröffentlicht sein)."
				)
				break
			end
			if errors >= 3 then
				break
			end
			task.wait(2)
		end
	end
	return Data.NewPlayer(), false
end

-- Kopie, die in den DataStore passt (keine Instanzen, ganze Zahlen)
local function snapshot(data)
	local copy = {
		Money = math.floor(data.Money),
		BaseLevel = data.BaseLevel,
		Slots = table.clone(data.Slots),
		Bag = table.clone(data.Bag),
		Feed = table.clone(data.Feed),
		Cash = math.floor(data.Cash),
		Pity = data.Pity,
		LastDaily = data.LastDaily,
		Streak = data.Streak,
		LastSeen = os.time(),
		PlayTime = math.floor(data.PlayTime),
		Tutorial = data.Tutorial,
		MusicVolume = data.MusicVolume,
		Rebirths = data.Rebirths,
		Tokens = data.Tokens,
		Skills = table.clone(data.Skills),
		QuestCount = data.QuestCount,
		Stats = table.clone(data.Stats),
		Achieved = table.clone(data.Achieved),
		TotalEarned = math.floor(data.TotalEarned),
		Quests = {},
	}
	for _, q in data.Quests do
		table.insert(copy.Quests, { Kind = q.Kind, Goal = q.Goal, Progress = math.floor(q.Progress), Reward = math.floor(q.Reward) })
	end
	return copy
end

-- Speichert den Stand. release = true: Der Spieler geht, die Sperre wird freigegeben.
-- Gibt true zurück, wenn gespeichert wurde.
function Data.Save(userId: number, data, release: boolean?): boolean
	if not store then
		return false
	end
	local copy = snapshot(data)
	copy.Session = if release then nil else { Job = SESSION, Time = os.time() }
	Data.Pending += 1
	savingUser[userId] = (savingUser[userId] or 0) + 1
	local saved = false
	for attempt = 1, 3 do
		local refused = false
		local ok, err = pcall(function()
			store:UpdateAsync(key(userId), function(old)
				-- Hat ein anderer Server den Stand übernommen, ist unserer veraltet
				local s = type(old) == "table" and old.Session
				if type(s) == "table" and s.Job ~= SESSION then
					refused = true
					return nil
				end
				return copy, { userId }
			end)
		end)
		if ok then
			if refused then
				warn(`[Data] Spielstand von {userId} gehört inzwischen einem anderen Server, hier wird nicht mehr gespeichert.`)
			end
			saved = not refused
			break
		end
		warn(`[Data] Speichern fehlgeschlagen (Versuch {attempt}):`, err)
		if attempt < 3 then
			task.wait(2)
		end
	end
	Data.Pending -= 1
	savingUser[userId] -= 1
	if savingUser[userId] <= 0 then
		savingUser[userId] = nil
	end
	return saved
end

-- Sperre freigeben, ohne zu speichern (z.B. wenn der Spieler schon beim Laden wieder weg ist)
function Data.Release(userId: number)
	if not store then
		return
	end
	pcall(function()
		store:UpdateAsync(key(userId), function(old)
			if type(old) == "table" and type(old.Session) == "table" and old.Session.Job == SESSION then
				old.Session = nil
				return old, { userId }
			end
			return nil
		end)
	end)
end

-- In Studio sieht man im Output, ob gespeichert wird
if RunService:IsStudio() then
	print(`[Data] Speichern {if store then "an" else "aus"} (Sitzung {SESSION})`)
end

return Data
