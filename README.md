# Giantxarc (Prototyp)

Jagd-Actionspiel im xARC-Setting ([SOFI](https://github.com/Longuspong/SOFI)), vom Ablauf her an das frühere Dauntless angelehnt. Android-App im Querformat, Godot 4.4, Iso-Ansicht.

Söldner-Jagden auf wilde ARCs.

## Steuerung (Android)

| Bedienung | Wirkung |
|---|---|
| Linke Bildschirmhälfte ziehen | Laufen (der Stick entsteht unter dem Daumen) |
| SCHLAG (halten = Kombo) | Leichter Angriff; mit weggesteckter Waffe zieht er sie in derselben Bewegung |
| SCHWER / BLOCK | Schwerer Angriff (Schwert), blocken und kontern (Axt), halten zum Aufladen (Hammer: je Ladestufe zündet eine Patrone; kostet Ausdauer, ist sie leer, schlägt er zu). Die Klingen haben keinen |
| DASH / ROLLE / SPRUNG / SCHRITT | Ausweichen in Stickrichtung. Klingen: Schnitt-Dash, ein Angriff ohne Schutz; trifft er, ist ein zweiter frei. Hammer: Sprung, dann SCHWER halten = schweben und aufladen |
| DASH / ROLLE halten | Waffe wegstecken, danach RENNEN |
| Fähigkeit | Klingen: ÜBERLADEN. Schwert: HALTUNG, dann SPEED, RUPTURE oder ENERGY. Hammer: IMPULS. Axt: VERGELTUNG |
| WEG / ZIEHEN (klein, rechts oben) | Waffe wegstecken oder ziehen |
| KIT | Reparatur-Kit |
| Pause-Knopf oder Android-Zurück | Pause, Einstellungen, Kombo-Tabelle und Farben |

Schläge gehen in Stickrichtung; ein passendes Teil knapp daneben zieht sie zu sich. Ohne Stick suchen sie es selbst. In den Einstellungen lässt sich das abschalten („Schläge ganz frei“).

Zum Testen am PC (`godot -- --touch` zeigt die Touch-Knöpfe): WASD, LMB/RMB (oder J/K), Leertaste, Q (Fähigkeit), R (Waffe weg/ziehen), E, Esc. Gamepad geht auch.

## APK bauen

Godot 4.4.1 mit Export-Vorlagen, Android-SDK (Build-Tools 34) und JDK. Pfade in den Editor-Einstellungen setzen, dann *Projekt → Exportieren → Android* oder:

```
godot --headless --export-release Android build/giantxarc.apk
```

Den Signierschlüssel liefern `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` und `_PASSWORD`. Er liegt nicht im Repo.

## Stand 0.7.4 (Neue Kombos für Hammer und Klingen)

Gebauter Stand: [docs/design.md](docs/design.md). Wie es weitergeht: [docs/plan.md](docs/plan.md).

- **Welt:** Zuhause und 6 Gebiete, verbunden durch begehbare Gänge ohne Ladeschnitt. Laternen im Gang leuchten in der Farbe des Ziels. Nur ein Kompass (blauer Zeiger = Zuhause, im Nest = Aufstieg). Zwei Giants wandern auf eigenen Routen: orange Spuren führen zum Rammbock, rote zum Drahtmarder.
- **Aufmerksamkeit:** Gegner bemerken dich erst aus der Nähe oder wenn du sie triffst. Fliehst du aus dem Raum, geben sie auf.
- **Zuhause:** Ankommen heilt und füllt die Kits auf.
- **Schrottlinge:** kleines Viehzeug im Rudel, bringt Schrott.
- **Nest:** Loch im Boden an einem von vier Plätzen, 3 Höhlen, am Ende der Alpha. Nach dem Sieg erscheint ein Aufstieg; das Nest ist dann leer und später taucht woanders ein neues auf.
- **Drei Schadensarten:** *Schnitt und Bruch öffnen, Kern tötet.* Schnitt (blau) trennt ✂-Teile ab, Bruch (gelb) bricht ◆-Teile, Kern (rot) wirkt auf offene Stellen doppelt. Jedes verlorene Teil kostet den Giant 5 % Leben (Kernschock).
- **Unterbrechen:** Nur beim sichtbaren Aufladen und im Sprung. Ein türkiser Ring am Boden heißt: jetzt schwer schlagen (Schwert, Hammer) oder Impuls, dann liegt der Giant 6 s. Für die Klingen zählt die aufladende Stelle solange als offen.
- **Trefferflächen:** die echten Umrisse der Giants. Zum Testen einblendbar („Umrisse der Giants zeigen“).
- **Waffen:** Doppelklingen (Kern, Schnitt-Dash), Trennschwert (leicht = Schnitt, schwer = Bruch), Stanzhammer (Bruch; leichte Schläge laden bis zu vier Patronen, aufgeladene zünden sie), Klingenaxt (Schnitt, blockt und kontert). Dazu Kabelbrand-Klingen und Kabelbrand-Axt mit Feuer. Die drei Haltungen des Schwerts tauschen Schläge aus und machen alles zu einer Schadensart. Alle Kombos stehen im Spiel unter „Kombos und Farben“.
- **Rammbock:** jeder Angriff hat eine eigene Haltung beim Ausholen; rote Flächen gibt es nur bei Flächenangriffen und solange ein Angriff neu ist. Strahl schwenkt von seiner rechten zur linken Seite. Stürmt er in einen stehen gebliebenen Pylon, betäubt er sich. Im Overclock beißt er dreimal und schwenkt zurück, danach überhitzt er.
- **Drahtmarder:** flinker Gast ohne Nest, Element Feuer (Kabelbrand). Fast alles an ihm lässt sich abtrennen. Brennst du, hilft Ausweichen.
- **Prüfstand (zuhause):** unzerstörbarer Übungsgegner mit allen drei Trefferorten. Lädt alle 5 s auf und zeigt Schaden je Art und das Ergebnis beim Unterbrechen.
- **Werkbank (zuhause):** Aufträge, Einstellungen und die **Schmiede**: sechs Waffen in drei Stufen, drei Rüstungssets zu je vier Teilen, Module, Materialliste mit Herkunft. Zerlegen gibt für 10 Credits alles zurück.
- **Fundstellen:** blanke Wrackplatten (Legierung) und türkise Kristalle in jedem Gebiet, mit jeder Waffe abzubauen.
- **Einführung:** neue Spielstände üben kurz am Prüfstand, danach öffnet die Schmiede.
- **Look:** eigene Shader in `shaders/` (`toon`, `ground`, `shadow`, `slash`), Formen in `kit.gd`.
- **Impuls:** ein Schlag auf den Boden, der eine Patrone kostet. Die Welle wirkt erst, wo sie ankommt.
- **Spiel-Log:** Werkbank oder Pause → *Log kopieren*, danach auf Wunsch löschen. Enthält nur Sitzungen ab der aktuellen Version.

Am PC öffnet **F** die Werkbank.

## Tunen und testen

Inhalte sind Daten:

| Datei | Inhalt |
|---|---|
| `scripts/giants.gd` | Giants: Werte, Teile, Angriffe, Route, Beute, Alpha (Körper in `models.gd`) |
| `scripts/orders.gd` | Aufträge als Etappen |
| `scripts/items.gd` | Waffen, Stufen, Rüstungssets, Module und ihre Wirkung (Menü in `forge.gd`, Aussehen aller Menüs in `look.gd`) |
| `scripts/damage.gd` | Schadensarten, Trefferorte, Kernschock, Elemente |
| `scripts/weapons.gd` | Waffenklassen, Kombos, Ausweichen, Haltungen, Kombo-Tabelle (`wave.gd` = Energiewelle) |
| `scripts/outline.gd` | Umrisse der Giant-Teile als Trefferflächen |
| `scripts/monarc.gd` | Aussehen und Posen der Spielfigur und ihrer Waffen |
| `scripts/rooms.gd` | Karte, Nestplätze, heimischer ARC |

```
godot --headless --import
GODOT=godot tests/run.sh
GODOT=godot tests/arena.sh 2   # Messstand: Schaden je Sekunde und echte Jagden mit allen Grundwaffen
```

`tests/balance.gd` läuft dabei mit: Fehler, wenn eine Waffe eine andere in allem schlägt oder eine Haltung zu stark oder zu schwach ist; Warnung, wenn die gerechnete Jagddauer weit neben dem Ziel liegt.

Der Test-Bot ist unverwundbar: Er prüft, dass die Waffen die Jagd beenden können, nicht die Schwierigkeit.

## Noch nicht drin

Ton, echte ARC-Modelle aus SOFI, weitere Elemente und Giants, Schaltkreis, Koop.
