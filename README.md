# ClaudePet

Eine kleine Desktop-Figur für Windows und macOS, die immer im Vordergrund sitzt und zeigt, was [Claude Code](https://claude.com/claude-code) gerade tut.

> Inoffizielles Fan-Projekt. Nicht von Anthropic und nicht mit Anthropic verbunden. „Claude“ ist eine Marke von Anthropic.

![Alle Posen und Outfits](posen.png)

## Funktionen

| Claude Code … | Figur |
|---|---|
| startet eine Sitzung | ploppt auf, winkt, „Hallo!“ |
| denkt nach | Zauberhut und Denkblase |
| schreibt Code | Kopfhörer, Brille, Laptop |
| führt Befehle aus | Bauhelm und Hammer |
| liest Dateien | Doktorhut und Buch |
| sucht im Web | Entdeckerhut und Globus |
| braucht dich | hüpft, „Schau mal!“ |
| ist fertig | Partyhut, Konfetti, „Fertig!“ |

- **Freizeit:** Sofa mit Sonnenbrille und Drink, schlafen, Kaffee, tanzen, herumlaufen.
- **Interaktiv:** Augen folgen der Maus, ziehen und fallen lassen (nach einem tiefen Sturz Sternchen), Anklicken gibt ein Herz. Dein Programm behält dabei den Tastaturfokus.
- **Rechtsklick:** Outfit (automatisch, ohne oder 9 Kopfbedeckungen), 6 Farben, Posen sofort starten, Beenden.
- **Dezember:** Weihnachtsmütze, wenn sie nicht arbeitet.
- Mehrere Sitzungen gleichzeitig; Rückfragen haben Vorrang.

## Installieren

Braucht Windows mit .NET Framework 4 (ist vorinstalliert), sonst nichts.

```powershell
git clone https://github.com/Nick-dev0/claude-pet.git
cd claude-pet
powershell -ExecutionPolicy Bypass -File build.ps1
```

Das prüft die Logik, baut `ClaudePet.exe` und startet die Figur.

### Mit Claude Code verbinden

In `~/.claude/settings.json` unter `hooks` diesen Eintrag für jedes der Ereignisse `SessionStart`, `UserPromptSubmit`, `PreToolUse`, `PermissionRequest`, `Stop`, `StopFailure`, `Interrupt` und `SessionEnd` ergänzen (Pfad anpassen, vorhandene Hooks behalten):

```json
"Stop": [
  { "hooks": [ { "type": "command", "command": "C:/Pfad/zu/claude-pet/ClaudePet.exe", "args": ["hook"], "async": true, "timeout": 15 } ] }
]
```

Zusätzlich für `PostToolUse` mit `"matcher": "AskUserQuestion|ExitPlanMode"`.

Die Figur liest aus den Hook-Daten nur Ereignis, Werkzeugname und Sitzungs-ID. Sie speichert davon nichts und sendet nichts ins Netz.

**Autostart (optional):** `Win + R`, `shell:startup`, dort eine Verknüpfung zur `ClaudePet.exe` ablegen.

## Installieren unter macOS

Braucht die Xcode Command Line Tools (`xcode-select --install`), sonst nichts.

```sh
git clone https://github.com/Nick-dev0/claude-pet.git
cd claude-pet
sh mac/build.sh
```

Das prüft die Logik, baut `~/Applications/ClaudePet.app` und startet die Figur.

Die Hooks sind dieselben wie oben, nur mit diesem Befehl (`<name>` anpassen):

```json
"Stop": [
  { "hooks": [ { "type": "command", "command": "\"/Users/<name>/Applications/ClaudePet.app/Contents/MacOS/ClaudePet\" hook", "async": true, "timeout": 15 } ] }
]
```

Unter macOS lässt sich im Rechtsklick-Menü zusätzlich die Größe wählen (Klein, Normal, Groß, Riesig).

Ebenfalls nur unter macOS: Rechtsklick → **Werkzeug** gibt dir eine Peitsche oder eine Streichelhand. Beides hängt am Mauszeiger und wirkt ohne Klick: die Peitsche schnell durch die Figur schwingen, mit der Hand auf ihr hin und her reiben. Ein Linksklick legt das Werkzeug weg.

**Autostart (optional):** Systemeinstellungen → Allgemein → Anmeldeobjekte → `ClaudePet.app` hinzufügen.

## Grenzen

- Windows: nur Hauptbildschirm. macOS: Die Figur lässt sich auf jeden Bildschirm ziehen.
- Oberfläche auf Deutsch.
