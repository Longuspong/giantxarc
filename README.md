# xARC Jagd (Prototyp)

Jagd-Actionspiel im xARC-Setting ([SOFI](https://github.com/Longuspong/SOFI)), vom Ablauf her an das frühere Dauntless angelehnt. Android-App im Querformat, Godot 4.4, Iso-Ansicht.

Du spielst den Monarc und jagst **Rammbock**, einen verwilderten Alpha-ARC.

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

## Was drin ist

- **Kreislauf:** Lager → Jagd → Beute → Waffe aufwerten (+8 % Schaden je Stufe, gespeichert).
- **Trennklingen (schnell):** 4er-Kombo, lädt Überladung. Schwer ist der Kreuzschnitt, bei voller Leiste stattdessen 8 s Überladen.
- **Stanzhammer (hart):** 3er-Kombo, der dritte Schlag lädt eine Druckpatrone. Schwer halten lädt 3 Stufen; ab Stufe 2 verstärkt eine Patrone den Schlag um 50 %.
- **Brechbare Teile:** Rammschild, beide Schultern, Schwanzsäge. Gebrochen werden sie zu Schwachstellen (1,5× Schaden) und geben Material. Ohne Säge kein Schwanzfeger.
- **Betäubung:** volle blaue Leiste wirft den Boss um.
- **Angriffe mit roter Ansage:** Stampfer, Biss, Schwanzfeger, Sturmangriff, Strahl, Mörser. Unter 40 % Leben: Overclock.
- **Tech-Kniffe:** Sturmangriff in einen Pylon lenken (lange betäubt). Rebond-Impuls während einer Ansage unterbricht den Angriff.

## Tunen und testen

Waffenwerte stehen in `scripts/weapons.gd`, Boss-Werte oben in `scripts/boss.gd`.

```
godot --headless --import
godot --headless --fixed-fps 60 -s tests/bot.gd
```

Der Test-Bot ist unverwundbar: Er prüft, dass beide Waffen die Jagd beenden können, nicht die Schwierigkeit.

## Noch nicht drin

Ton, echte ARC-Modelle aus SOFI, Elemente, mehr Bosse, Rüstung, Koop.
