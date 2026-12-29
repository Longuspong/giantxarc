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
godot --headless --export-release Android build/xarc-jagd.apk
```

Den Signierschlüssel liefern `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` und `_PASSWORD`. Er liegt nicht im Repo.

## Prototyp 2

Design und offene Punkte: [docs/design.md](docs/design.md).

- **Welt:** Zuhause und 4 Räume, verbunden durch Tore. Nur ein Kompass (blauer Zeiger = Zuhause). Der Rammbock wandert; orange Spuren zeigen in den Nachbarraum, in dem er ist.
- **Schrottlinge:** kleines Viehzeug im Rudel, bringt Schrott.
- **Nest:** taucht an einem von drei Plätzen auf, 3 Räume, am Ende der Alpha.
- **Teile:** ◆ brechen (Hammer besser), ✂ abtrennen (Klingen besser). Du bekommst genau das Teil.
- **Werkbank (zuhause):** Waffe wählen, aufwerten, bauen, 2 Modulplätze je Waffe, Zerlegen für 10 Credits, Auftrag, Logbuch.
- **Spiel-Log:** Werkbank oder Pause → *Log kopieren*.

Am PC öffnet **F** die Werkbank.

## Tunen und testen

Waffenwerte stehen in `scripts/weapons.gd`, Boss-Werte oben in `scripts/boss.gd`.

```
godot --headless --import
godot --headless --fixed-fps 60 -s tests/bot.gd
```

Der Test-Bot ist unverwundbar: Er prüft, dass beide Waffen die Jagd beenden können, nicht die Schwierigkeit.

## Noch nicht drin

Ton, echte ARC-Modelle aus SOFI, Elemente, mehr Bosse, Rüstung, Koop.
