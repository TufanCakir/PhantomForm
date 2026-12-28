# Phantom Form

## Spielinhalte mit JSON erweitern

Die Dateien liegen in [Phantom Form/Ressource](Phantom%20Form/Ressource). Kopiere ein vollständiges Objekt zwischen `{` und `}` in die passende Liste, ändere die Werte und starte die App in Xcode neu. Die Dateien werden mit der App ausgeliefert. Zwischen zwei Objekten steht ein Komma, hinter dem letzten keines.

| Was möchtest du hinzufügen? | Datei und Liste | Kopiervorlage |
|---|---|---|
| Spielbare Figur | [Characters.json](Phantom%20Form/Ressource/Characters.json) → `recruits` | `lyra` für Tempo, `orin` für Lebenspunkte, `sora` für Reichweite |
| Mika-Skin | [Skins.json](Phantom%20Form/Ressource/Skins.json) | `brine` |
| Gegner oder Boss | [Enemies.json](Phantom%20Form/Ressource/Enemies.json) | `f` für einen schnellen Gegner, `Y` für einen Boss mit zwei Phasen |
| Feste Karte | [dungeon_levels.json](Phantom%20Form/Ressource/dungeon_levels.json) → `levels` | Flutarchiv, Aschengießerei oder Halle der Echos |

### Figuren und Skins

Jede ID darf über beide Listen hinweg nur einmal vorkommen. Die IDs `mika` und `classic` sind belegt. Behalte veröffentlichte IDs bei, weil Besitz und Fortschritt daran hängen. Figuren kosten 1 bis 10.000 Credits, Skins 0 bis 10.000.

Dieses Beispiel kannst du als neues Objekt in die Liste in `Skins.json` einfügen.

```json
{
    "id": "lumen",
    "name": "Mondlicht",
    "price": 90,
    "style": {
        "preset": "street",
        "top": "243255",
        "accent": "FFEDAC",
        "pants": "141B34",
        "ghost": "445A92"
    }
}
```

`preset` bestimmt das Muster. Die Farben für Oberteil, Akzent, Hose und Geisterform sind sechsstellige RGB-Hexwerte ohne Raute. Für die Standardfarben genügt beispielsweise `"style": "street"`. Dasselbe Format gilt für das äußere Feld `style` einer Figur.

Verfügbare Vorlagen sind `classic`, `nova`, `atlas`, `nyx`, `vex`, `echo`, `kairo`, `zero`, `aurora`, `street`, `ectoplasm`, `crimson`, `void`, `glacier`, `solar`, `spectral`, `monochrome`, `royal` und `sovereign`. Neue Zeichenmuster benötigen Swift-Code.

Für eine spielbare Figur kopierst du den gesamten Eintrag von `lyra` unter `recruits`. Ändere neben ID, Preis und Outfit auch diese Felder in `player`.

- `name` und optional `surname` bestimmen den angezeigten Namen.
- `health` und `ghostDuration` bestimmen Lebenspunkte und Dauer der Geisterform in Sekunden.
- In `human` und `ghost` regeln `speed`, `damage`, `range` und `cooldown` das Tempo, den Schaden, die Reichweite und die Pause zwischen Angriffen. Behalte `mikaHuman` und `mikaGhost` als `artwork` bei.
- `hair.style` wählt eine Frisur, etwa `braided`, `short` oder `swept`. `humanColor` und `ghostColor` färben die Haare.

Skins gelten für Mika. Andere Figuren tragen ihr eigenes Outfit. Der separate Bereich `storyCast` enthält die Rollen für die Geschichte.

### Gegner und Bosse

Ein neuer Gegner braucht ein freies Kartenzeichen. Das folgende Beispiel verwendet das kleine `r`. Groß- und Kleinschreibung zählen.

```json
{
    "tile": "r",
    "color": "F5A65B",
    "health": 3,
    "speed": 58,
    "damage": 1,
    "radius": 10,
    "charge": 20,
    "inRandomDungeon": false
}
```

Wähle ein eindeutiges ASCII-Zeichen außer `#`, `.`, `P` und `O`. Lebenspunkte, Tempo und Schaden müssen positiv sein. Der Radius liegt zwischen 4 und 22, die Ladung zwischen 0 und 100. Mit `inRandomDungeon` auf `false` erscheint der Gegner nur dort, wo du ihn platzierst. Ohne das Feld nimmt er an der Zufallsauswahl teil.

Ein Gegner mit `bossName` zählt als Boss. Für einen einfachen Boss genügt dieses zusätzliche Feld. Für mehrere Phasen kopiere das `bossProfile` des Gezeitenhüters (`Y`). Die erste Phase beginnt bei `1`, die zweite bei `0.5` oder weniger verbleibender Lebensenergie. Die Schwellen müssen absteigend sortiert sein. Angriffsmuster sind `pulse`, `ring`, `beam` und `shadowStep`.

### Feste Dungeons

Füge dieses Objekt in die oberste Liste `levels` ein. Die Karte verwendet bereits vorhandene Gegner und Sonus als Boss.

```json
{
    "name": "Klangkammer",
    "floor": "241B39",
    "wall": "594078",
    "portal": "F9A8FF",
    "wallHeight": 38,
    "map": [
        "#############",
        "#.....O.....#",
        "#.....Q.....#",
        "#..##...##..#",
        "#.f.......j.#",
        "#.....P.....#",
        "#############"
    ]
}
```

| Zeichen | Bedeutung |
|---|---|
| `#` und `.` | Wand und begehbarer Boden |
| `P` und `O` | Start und Portal, jeweils genau einmal |
| `f`, `j`, `t` | Schneller, mittelschneller und robuster Gegner |
| `Y`, `Z` | Gezeitenhüter und Ascheschmied |
| `U`, `I`, `Q`, `H` | Umbra, Anima, Sonus und Nox |

Jede Karte braucht genau einen Boss. Ersetze zum Beispiel `Q` durch `U`, um gegen Umbra zu kämpfen. Der Eintrag in `Enemies.json` bleibt unverändert. Für einen Dungeon brauchst du dafür kein neues Story-Kapitel.

Alle Zeilen müssen gleich lang sein. Erlaubt sind 3 bis 40 Spalten, 3 bis 64 Zeilen und eine `wallHeight` von 20 bis 55. Alle Felder außer Wänden müssen vom Start aus waagerecht oder senkrecht erreichbar sein.

### Zufallsdungeons

In `dungeon_levels.json` bestimmt `generator.levels` die Abfolge der generierten Etagen. Kopiere dort eine Etage und passe Breite (`width`), Höhe (`height`), Raumzahl (`rooms`) und Gegner pro Raum (`enemiesPerRoom`) an. Aus `generator.environments` wählt das Spiel pro Etage einen Namen, Farben und eine Wandhöhe. Eine feste Karte wird dadurch nicht übernommen.

### Wenn etwas fehlt

Prüfe zuerst Kommas, Anführungszeichen und doppelte IDs oder Kartenzeichen. Schon ein ungültiger Eintrag kann die gesamte Liste blockieren. Wenn die Dungeon-Auswahl fehlt, prüfe besonders die Zeilenlängen, die Erreichbarkeit und die Anzahl der Bosse. Baue die App danach erneut in Xcode und kontrolliere Shop, Vorschau und Dungeon-Auswahl.
