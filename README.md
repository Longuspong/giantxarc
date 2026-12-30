# Giantxarc (Prototyp)

Jagd-Actionspiel im xARC-Setting ([SOFI](https://github.com/Longuspong/SOFI)), vom Ablauf her an das frühere Dauntless angelehnt. Android-App im Querformat, Godot 4.4, Iso-Ansicht.

Söldner-Jagden auf wilde ARCs.

## Steuerung (Android)

| Bedienung | Wirkung |
|---|---|
| Linke Bildschirmhälfte ziehen | Laufen (der Stick entsteht unter dem Daumen) |
| SCHLAG (halten = Kombo) | Leichter Angriff |
| SCHWER | Schwerer Angriff; beim Hammer halten zum Aufladen. Bei voller Leiste: Überladen (Klingen) oder Druckwelle (Schwert) |
| DASH | Ausweichen (unverwundbar) in Stickrichtung |
| IMPULS | Rebond-Impuls: lähmt kurz; unterbricht er einen Angriff, länger, bei schweren Fähigkeiten am längsten |
| KIT | Reparatur-Kit |
| Pause-Knopf oder Android-Zurück | Pause |

Nah am Boss richten sich Angriffe automatisch auf ihn.

Zum Testen am PC (`godot -- --touch` zeigt die Touch-Knöpfe): WASD, LMB/RMB (oder J/K), Leertaste, Q, E, Esc. Gamepad geht auch.

## APK bauen

Godot 4.4.1 mit Export-Vorlagen, Android-SDK (Build-Tools 34) und JDK. Pfade in den Editor-Einstellungen setzen, dann *Projekt → Exportieren → Android* oder:

```
godot --headless --export-release Android build/giantxarc.apk
```

Den Signierschlüssel liefern `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` und `_PASSWORD`. Er liegt nicht im Repo.

## Stand 0.6

Design und offene Punkte: [docs/design.md](docs/design.md).

- **Welt:** Zuhause und 6 Gebiete, verbunden durch begehbare Gänge ohne Ladeschnitt. Laternen im Gang leuchten in der Farbe des Ziels. Nur ein Kompass (blauer Zeiger = Zuhause, im Nest = Aufstieg). Zwei Giants wandern auf eigenen Routen: orange Spuren führen zum Rammbock, magentafarbene zum Drahtmarder.
- **Aufmerksamkeit:** Gegner bemerken dich erst aus der Nähe oder wenn du sie triffst. Fliehst du aus dem Raum, geben sie auf.
- **Zuhause:** Ankommen heilt und füllt die Kits auf.
- **Schrottlinge:** kleines Viehzeug im Rudel, bringt Schrott.
- **Nest:** Loch im Boden an einem von vier Plätzen, 3 Höhlen, am Ende der Alpha. Nach dem Sieg erscheint ein Aufstieg; das Nest ist dann leer und später taucht woanders ein neues auf.
- **Waffen:** Doppelklingen (schnell, 20 % kritisch = doppelter Schaden), Trennschwert (leichte und schwere Schläge mischbar, Druckwelle macht 30 s verwundbar), Stanzhammer (langsam, hart).
- **Rammbock:** Einzelne Mörsereinschläge bleiben als Pylonen stehen. Stürmt er hinein, betäubt er sich. Sein Overclock endet nach 15 s mit einer Überhitzung.
- **Drahtmarder:** flinker Gast ohne Nest, fast alles an ihm lässt sich abtrennen.
- **Teile:** ◆ brechen (Hammer), ✂ abtrennen (Klingen), das Schwert kann beides mittelmäßig. Die falsche Waffe braucht gut fünfmal so lange; ihre Treffer erscheinen grau. Du bekommst genau das Teil. Die offene Stelle glüht, Treffer dort machen 50 % mehr Schaden.
- **Werkbank (zuhause):** Waffe wählen, aufwerten, bauen, 2 Modulplätze je Waffe, Zerlegen für 10 Credits, Auftrag, Logbuch.
- **Spiel-Log:** Werkbank oder Pause → *Log kopieren*. Enthält nur Sitzungen ab der aktuellen Version.

Am PC öffnet **F** die Werkbank.

## Tunen und testen

Inhalte sind Daten:

| Datei | Inhalt |
|---|---|
| `scripts/giants.gd` | Giants: Werte, Teile, Angriffe, Route, Beute, Alpha (Körper in `models.gd`) |
| `scripts/orders.gd` | Aufträge als Etappen |
| `scripts/items.gd` | Rezepte, Kombinationen und ihre Wirkung |
| `scripts/weapons.gd` | Waffenklassen, Kombos, Krit, Druckwelle (`wave.gd`) |
| `scripts/monarc.gd` | Aussehen und Posen der Spielfigur und ihrer Waffen |
| `scripts/rooms.gd` | Karte, Nestplätze, heimischer ARC |

```
godot --headless --import
GODOT=godot tests/run.sh
```

Der Test-Bot ist unverwundbar: Er prüft, dass die Waffen die Jagd beenden können, nicht die Schwierigkeit.

## Noch nicht drin

Ton, echte ARC-Modelle aus SOFI, Elemente, mehr Bosse, mehr Rüstung, Koop.
