# Giantxarc (Prototyp)

Jagd-Actionspiel im xARC-Setting ([SOFI](https://github.com/Longuspong/SOFI)), vom Ablauf her an das frühere Dauntless angelehnt. Android-App im Querformat, Godot 4.4, Iso-Ansicht.

Söldner-Jagden auf wilde ARCs.

## Steuerung (Android)

| Bedienung | Wirkung |
|---|---|
| Linke Bildschirmhälfte ziehen | Laufen (der Stick entsteht unter dem Daumen) |
| SCHLAG (halten = Kombo) | Leichter Angriff |
| SCHWER | Schwerer Angriff; beim Hammer halten zum Aufladen |
| DASH | Ausweichen (unverwundbar) in Stickrichtung |
| IMPULS | Rebond-Impuls |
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

## Prototyp 2

Design und offene Punkte: [docs/design.md](docs/design.md).

- **Welt:** Zuhause und 6 Gebiete, verbunden durch begehbare Gänge ohne Ladeschnitt. Laternen im Gang leuchten in der Farbe des Ziels. Nur ein Kompass (blauer Zeiger = Zuhause, im Nest = Aufstieg). Der Rammbock wandert; orange Spuren führen durch den Gang zu ihm.
- **Aufmerksamkeit:** Gegner bemerken dich erst aus der Nähe oder wenn du sie triffst. Fliehst du aus dem Raum, geben sie auf.
- **Zuhause:** Ankommen heilt und füllt die Kits auf.
- **Schrottlinge:** kleines Viehzeug im Rudel, bringt Schrott.
- **Nest:** Loch im Boden an einem von vier Plätzen, 3 Höhlen, am Ende der Alpha. Nach dem Sieg erscheint ein Aufstieg; das Nest ist dann leer und später taucht woanders ein neues auf.
- **Teile:** ◆ brechen (Hammer besser), ✂ abtrennen (Klingen besser). Du bekommst genau das Teil.
- **Werkbank (zuhause):** Waffe wählen, aufwerten, bauen, 2 Modulplätze je Waffe, Zerlegen für 10 Credits, Auftrag, Logbuch.
- **Spiel-Log:** Werkbank oder Pause → *Log kopieren*.

Am PC öffnet **F** die Werkbank.

## Tunen und testen

Waffenwerte stehen in `scripts/weapons.gd`, Boss-Werte oben in `scripts/boss.gd`, die Karte in `scripts/rooms.gd`.

```
godot --headless --import
GODOT=godot tests/run.sh
```

Der Test-Bot ist unverwundbar: Er prüft, dass beide Waffen die Jagd beenden können, nicht die Schwierigkeit.

## Noch nicht drin

Ton, echte ARC-Modelle aus SOFI, Elemente, mehr Bosse, Rüstung, Koop.
