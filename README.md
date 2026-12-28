# xARC Jagd (Prototyp)

Jagd-Actionspiel im xARC-Setting ([SOFI](https://github.com/Longuspong/SOFI)), vom Ablauf her an das frühere Dauntless angelehnt. Godot 4.4, Iso-Ansicht, Querformat.

Du spielst den Monarc und jagst **Rammbock**, einen verwilderten Alpha-ARC.

## Starten

Godot 4.4 öffnen → *Importieren* → `project.godot` → **F5**.

## Steuerung

| Aktion | Tastatur/Maus | Gamepad | Touch |
|---|---|---|---|
| Laufen | WASD / Pfeile | linker Stick | Stick links |
| Leichter Angriff | LMB / J | X | SCHLAG |
| Schwerer Angriff | RMB / K | Y | SCHWER |
| Ausweichen (unverwundbar) | Leertaste | A | DASH |
| Rebond-Impuls | Q | RB | IMPULS |
| Reparatur-Kit | E | B | KIT |
| Zurück ins Lager | Esc | Start | – |

Mit der Maus wird gezielt; mit Touch und Gamepad richtet sich der Angriff auf den Boss, wenn er nah ist. Touch-Knöpfe erscheinen auf Touchgeräten oder mit `godot -- --touch`.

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
