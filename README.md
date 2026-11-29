# Roblox-Spiel

Der Code für das Spiel liegt hier als normale Dateien. **Rojo** überträgt sie live in Roblox Studio.
Claude schreibt Skripte und Logik hier ins Repo, du baust Maps, Parts und Modelle direkt in Studio.

## Ordner

| Ordner | Landet in Studio unter | Wofür |
|---|---|---|
| `src/server` | ServerScriptService > Server | Server-Logik (Punkte, Daten speichern, Spielregeln) |
| `src/client` | StarterPlayer > StarterPlayerScripts > Client | Alles, was der Spieler sieht (UI, Kamera, Eingaben) |
| `src/shared` | ReplicatedStorage > Shared | Module, die beide Seiten nutzen (Einstellungen, Hilfsfunktionen) |

Dateinamen bestimmen den Skript-Typ:
- `Name.server.luau` → Script (Server)
- `Name.client.luau` → LocalScript (Client)
- `Name.luau` → ModuleScript

## Einmalig einrichten

1. **Programme installieren**
   - Git: https://git-scm.com
   - VS Code: https://code.visualstudio.com
   - Roblox Studio (hast du wahrscheinlich schon)

2. **Repo auf den PC holen**
   Terminal öffnen (Windows: „Git Bash“ oder PowerShell) und eingeben:
   ```
   git clone https://github.com/nilsschwan-alt/refactored-octo-train.git
   ```

3. **In VS Code öffnen**
   VS Code starten, „Datei“ > „Ordner öffnen“ und den Ordner `refactored-octo-train` wählen.
   Unten rechts schlägt VS Code die empfohlenen Erweiterungen vor (Rojo und Luau). Auf „Installieren“ klicken.

4. **Studio-Plugin installieren**
   In VS Code `Strg+Shift+P` drücken, „Rojo: Install Roblox Studio plugin“ eintippen und Enter.
   Danach Roblox Studio einmal neu starten.

## Jedes Mal zum Arbeiten

1. **Neuesten Code holen:** In VS Code links auf das Verzweigungs-Symbol (Source Control) und dann auf „Sync“ bzw. „Pull“ klicken. Oder im Terminal `git pull`.
2. **Rojo-Server starten:** `Strg+Shift+P` > „Rojo: Open menu“ > `default.project.json` anklicken. Unten in der Leiste steht dann, dass Rojo läuft.
3. **Studio verbinden:** Roblox Studio öffnen, ein Spiel öffnen (z. B. „Baseplate“), oben im Tab **Plugins** auf **Rojo** und dann auf **Connect** klicken.
4. **Testen:** Auf **Play** drücken.

### Hat es geklappt?

Nach Play solltest du im **Output**-Fenster (Ansicht > Output) `[Server] Bereit!` sehen und in deiner eigenen Base stehen.

## Das Spiel: Kreaturen-Klau

- **Map:** Zwei Reihen mit je 4 Bases an einer breiten Straße mit Gehwegen, Laternen und Brunnen. Am einen Ende der **Pack-Shop**, am anderen eine Riesen-Statue. Drumherum Wald, Hügel, See und Berge (Welt-Deko in `src/server/Modules/World.luau`).
- **Start:** Neue Spieler bekommen 300 $ und einen Blubbo geschenkt.
- **Packs:** Über den **Packs-Knopf** links (oder Taste **P**) von überall öffnen. Es gibt 3 Packs mit angezeigten Chancen, jeweils als **1x, 3x oder 10x** (10x mit 10 % Rabatt). Ist die Base voll, stehen danach die besten Kreaturen dort, der Rest kommt ins Inventar. Mit Öffnungs-Animation und Pity: Nach 20 Packs ohne Legendär ist das nächste garantiert Legendär oder besser.
- **Mutationen:** Jede Kreatur kann Gold (x2), Diamant (x3) oder Regenbogen (x5) sein.
- **Geld:** Deine Kreaturen verdienen jede Sekunde automatisch Geld, du musst nichts einsammeln.
- **Events** alle 3 bis 5 Minuten (das erste nach 3 Minuten), jedes mit Countdown oben in der Mitte: **Meteor** (roter Zielkreis kündigt den Einschlag an, ein Pfeil mit Entfernung zeigt hin, wer die seltene Kreatur heimträgt, behält sie; bei voller Base tauscht sie mit dem schwächsten Monster oder kommt ins Inventar), **Goldrausch** (doppeltes Geld, auch pro Klick, alles wird golden, am Ende die Bilanz), **Diebes-Nacht** (dunkel, keine Schlösser, alle schneller, Schatten-Diebe schleichen zu den Bases: mit der Klatsche verjagen gibt Geld und manchmal ein Token), **Klick-Fieber** (die Combo reißt nicht ab und Volltreffer kommen dreimal so oft). Optik dazu in `src/client/EventEffekte.luau`.
- **Klauen:** In einer fremden Base E an einer Kreatur halten. Beim Tragen bist du langsam, kannst nicht springen und leuchtest. Erst in deiner Base gehört sie dir.
- **Klatsche** (Taste 1): Träger hauen, dann ist die Beute weg.
- **Schloss** (roter Knopf) und **Upgrade** (grüner Knopf, 5 Stufen) in deiner Base. **Verkaufen:** E an einer eigenen Kreatur.
- **Willkommen-Fenster** beim Joinen: **Offline-Geld** (deine Monster verdienen weiter, während du weg bist: 10 % vom Einkommen, höchstens 3 Stunden) und die **Tages-Serie** (jeden Tag einmal, 7 Tage mit immer größerer Belohnung, an Tag 3, 5 und 7 gibt es Tokens; wer einen Tag auslässt, fängt bei Tag 1 an). Mit „Abholen“ kommt alles aufs Konto. Werte in `Config.Offline` und `Config.Daily`.
- **Einführung** für neue Spieler: Eine Karte unten in der Mitte zeigt Schritt für Schritt, was als Nächstes dran ist (klicken, Kiste kaufen, Inventar, Base ausbauen, Skill lernen, Ziel Wiedergeburt), ein Pfeil zeigt auf den passenden Knopf, beim Base-Ausbau führt ein Leuchtband zum grünen Knopf. Jeder Schritt gibt etwas Geld, am Ende gibt es 500 $ und 1 Token. Kann man überspringen. Schritte in `Config.Tutorial`. Wer schon vorher gespielt hat, bekommt die Einführung nicht.
- **Neulings-Schutz:** In den ersten 10 Minuten Spielzeit kann niemand deine Base beklauen (auch keine Schatten-Diebe). Wer selbst klaut, verliert den Schutz sofort. Das letzte Monster einer Base kann nie geklaut werden. Werte in `Config.Steal`.
- **Musik:** Eigene Hintergrundmusik für die Insel, für jede Welt und für die Events (Goldrausch, Diebes-Nacht, Klick-Fieber, Meteor), mit Überblenden. Während der Kisten-Show wird sie leiser. Der Knopf **🎵 Musik** (oder Taste **M**) klappt einen Lautstärke-Regler auf (ziehen, 0 % = aus, Klick auf den Lautsprecher = stumm), der Wert wird gespeichert. Stücke und Lautstärken in `Config.Music`, Geräusche in `Config.SoundSamples` und `Config.Sounds`.
- **Speichern:** Alle 2 Minuten, beim Verlassen und beim Herunterfahren. Ein Spielstand ist immer nur auf einem Server „offen“: Wechselt jemand schnell den Server, wartet der neue kurz, bis der alte fertig gespeichert hat. So kann kein alter Stand einen neueren überschreiben.
- **Selbst Geld machen (Klicker):** **Überall in die Welt klicken oder tippen** gibt sofort Geld. Schnell hintereinander klicken baut eine **Combo** auf (WARM, HEISS, FEUER, INFERNO) und bringt bis zu 3x so viel. Dazu Volltreffer und mit Glück der Jackpot. In den Welten ist jeder Klick mehr wert.
- **Aufgaben** (rechts): immer 3 gleichzeitig, z.B. "Klicke 300x für Geld". Geschafft = Geld **und 1 Token** für den Skill-Baum, dann kommt sofort eine neue. Aufgaben zum Klauen und Diebe-Hauen gibt es nur, wenn Mitspieler da sind.
- **Erfolge:** Meilensteine, die nebenbei fallen (Kisten geöffnet, Klicks, verdientes Geld, verteilte Sterne, legendäre Kreaturen, Base-Ausbau, wilde Kreaturen, verjagte Schatten, Geklautes). Jede Stufe gibt Tokens und eine große Ansage. Ziele in `Config.Achievements`.
- **Bestenlisten** neben der Riesen-Statue: Top 10 aller Zeiten (nur im veröffentlichten Spiel) und dieser Server.
- **Wiedergeburt** (lila Knopf oder Taste **R**): Kostet Geld, setzt Geld und Base-Stufe zurück, deine 4 besten Kreaturen bleiben. Dafür +50 % Einkommen für immer und Tokens für den Skill-Baum. Der Base-Ausbau kostet nach jeder Wiedergeburt 20x so viel (`Config.BaseCostGrowth`), damit die Base in jeder Runde ein Ziel bleibt.
- **Skill-Baum** (Knopf oder Taste **K**): 36 Fähigkeiten als Karten in drei Reitern (Geld & Klick, Glück, Dieb & Schutz), lernen mit einem Tipp auf den Knopf der Karte. Jeder Bereich hat 3 Reihen, Reihe 2 und 3 gehen ab 4 bzw. 10 gelernten Stufen im Bereich auf (`Config.Skills.RowNeed`). Der vierte Reiter zeigt die **Erfolge** mit Fortschritt und Belohnung.
- **Fenster-Stil:** Alle Fenster (Shop, Wiedergeburt, Skill-Baum, Inventar, Welten) nutzen dieselben Bausteine aus `src/client/Stil.luau` (Kopfleiste, dicke Knöpfe, Karten). Farben dort ändern = überall anders.
- **Inventar** (Knopf oder Taste **V**): Hier siehst du alle deine Kreaturen. Die aktiven stehen in der Base und verdienen Geld, der Rest liegt sicher im Inventar (100 Plätze). Oben die Reihe **In der Base**, darunter das **Inventar** mit Filter „Verbesserbar“ und Sortierung. Pro Kreatur gibt es **Verbessern**, **Aufstellen/Einpacken** und **Verkaufen**, dazu **Beste aufstellen** und **Alle verbessern**. Verbessern gibt einen Stern (bis 5, jeder verdoppelt das Einkommen) und kostet Futter: Kreaturen derselben Art aus dem Inventar, die Mutation ist egal, verfüttert werden nur schwächere (oder genau gleiche). Freie Plätze in der Base füllen sich nach Upgrade, Verkauf oder Diebstahl von selbst aus dem Inventar. Neue Kreaturen kommen in die Base, wenn sie besser sind als die schwächste dort, sonst ins Inventar.
- **Welten** (Knopf 🌀 **Welten** oder Taste **T**): Vier Welten, eine pro Wiedergeburt 1 bis 4. Von überall direkt hinreisen oder zu Fuß durch die Portale hinter dem Kisten-Shop. Dort bringt jeder Klick mehr Geld und es tauchen wilde Monster auf, die man zu Fuß nach Hause trägt. Mit **Heim** (Taste **H**) geht es zurück.

**Balancen:** Alle Zahlen und **alle Drop-Raten** (Packs, Mutationen, Meteor, Events) stehen in `src/shared/Config.luau`.

**Tempo:** Seit v0.18.0 ist das Spiel deutlich langsamer: erste Wiedergeburt nach rund 10 bis 15 Minuten, alle Kisten nach rund 3 Stunden (durchgerechnet, nicht gemessen). Die Stellschrauben: Kisten-Preise (`Config.Packs`), Kosten der Wiedergeburt (`Config.Rebirth.Costs`), Geld für Aufgaben (`Config.Quests.RewardSeconds`) und `Config.BaseCostGrowth`. Kleinere Zahlen = schnelleres Spiel.

### Klauen testen (mit 2 Spielern)

In Studio oben im Tab **Test** bei „Clients and Servers“ **2 Players** einstellen und **Start** drücken. Dann öffnen sich zwei Spieler-Fenster, und du kannst dich selbst beklauen.

### Speichern einschalten

Damit Geld und Kreaturen gespeichert werden:
1. Spiel einmal veröffentlichen: **File > Publish to Roblox**.
2. **Home > Game Settings > Security** > **Enable Studio Access to API Services** einschalten > Save.

Ohne das läuft das Spiel trotzdem, es wird nur nichts gespeichert (steht dann auch als Hinweis im Spiel).

### Spieler pro Server

Im Creator Dashboard bzw. in **Game Settings > Places** die **Server-Größe auf 8** stellen, passend zu den 8 Bases.

## Veröffentlichen (v1.0.0)

Die Klick-Liste mit allen Schritten (Voraussetzungen, Publish, Experience Settings, Fragebogen, öffentlich schalten, Beschreibung zum Kopieren, Icon- und Screenshot-Tipps) liegt als Dokument „Kreaturen-Klau veröffentlichen“ bei Claude. Kurz:

1. Playtest stoppen, Pull origin, warten bis Rojo fertig ist, dann **File > Publish to Roblox**.
2. **File > Experience Settings:** Name, Beschreibung, Genre, Icon, Screenshots; unter Places die **Max Players auf 8**.
3. **create.roblox.com:** beim Spiel den Fragebogen zur Altersfreigabe ausfüllen, dann unter **Manage Audience** auf **Public** stellen.

Nach jeder Änderung am Spiel: Pull origin, dann wieder **Publish to Roblox**. Neue Server starten dann mit der neuen Version.

## Wichtig

- **Skripte nur im Repo ändern, nicht in Studio.** Rojo überschreibt Skripte in Studio mit dem Stand aus den Dateien.
- **Map und Modelle in Studio speichern** (Datei > Speichern bzw. „Publish to Roblox“). Die stehen nicht im Repo.
- Wenn Rojo keine Verbindung bekommt: Läuft der Server in VS Code noch? Ist der Port bei beiden gleich (Standard 34872)?
