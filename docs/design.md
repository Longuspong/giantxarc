# giantxarc – Design

Android, Querformat, Iso von oben. Giant-Jagd mit Robotern (ARCs). Setting ähnlich xARC, **eigene Story**.
**[FEST]** = vom Nutzer entschieden · **[VORSCHLAG]** = noch nicht bestätigt.

## Story [FEST]
Wilde ARCs haben ihren freien Willen genutzt, um in die Lebensräume anderer einzudringen. Ein Wettrüsten hat begonnen;
wilde, kontrollierte und menschliche Fraktionen leiden unter dem entstehenden Krieg.
Du jagst als Söldner für Aufträge und um dein Zuhause zu errichten und auszubauen.
Ziel: den Strippenzieher besiegen, der die ARCs gegeneinander aufhetzt, und den Frieden wiederherstellen.

## Alleinstellung [FEST]
1. **Entdecken:** Kernmechaniken werden erklärt, Details und Kombinationen findet man selbst. Nur Kompass-Minikarte.
2. **Determinismus:** Was du brichst oder abtrennst, bekommst du (Schwanz → Schwanzteil). Zufall ist nur die Zugabe.

**Designregel:** relativ linearer Fortschritt, keine Machtsprünge, kein Trap-Build.

## Module
| Modul | Systeme |
|---|---|
| Kampf | Waffen (Moveset), Gegner, Umgebung, Konter und Effektivität |
| Spielwelt | Welten, Karte, Nester, Einsätze, Story, Logbuch (Entdecktes) |
| Ressourcen | Crafting, Upgrades, Waffen, Rüstungen, Gadgets, Consumables, Credits |
| Basis | Steuerung, UI, Speichern, Spiel-Logs, Ton |

## Kampf
- **Brechen und Abtrennen** sind zwei Spezialisierungen [FEST]. Jede Waffe kann beides:
  Die harte Waffe bricht gut (Panzer, Hörner) und trennt schlechter ab; die schnelle umgekehrt.
  Teile sind gegen die falsche Waffe deutlich zäher [FEST]; ein passendes Modul gleicht einen Teil davon aus.
- **Offene Stellen** [FEST]: Wo ein Teil gebrochen oder abgetrennt ist, machen Treffer 50 % mehr Schaden.
- Der Hammer macht mehr Schaden als die Klingen, weil diese viel beweglicher sind [FEST].
- **Spielfigur:** Monarc in Weiß und Blau mit Visierband, geschwungenen Helmplatten, Antennen und Söldnerschal;
  klar lesbare Silhouette auch in Spielgröße.

## Welt
- **Semi-offen** [FEST]: größere Räume, durch Gänge verbunden; nur der aktuelle Raum wird gerendert.
  Umsetzung: Räume liegen an echten Orten, Gänge sind begehbar, die Farben gehen ineinander über. Gegner sind nur im
  aktuellen und im nächstgelegenen Raum aktiv. Eine Blende gibt es nur bei Nest und Heimkehr.
- Röhrenwerk (schließt den Rundweg) und Frachterwrack (Sackgasse) als zusätzliche Gebiete [FEST].
- Giants haben Routen bzw. Vorkommen auf verschiedenen Feldern der Karte [FEST].
- Je Welt ist ein ARC **heimisch** [FEST].
- **Nester** [FEST]: einziger prozeduraler Teil. Tauchen zufällig an dafür vorgesehenen Plätzen auf und führen
  zu Ressourcen und zum **Alpha** des heimischen Giants (stärker, mehr Beute).
- **Kleinvieh** streift in Rudeln über die Karte und gibt nur gewöhnliche Ressourcen [FEST]: kleine Monster wie in Dauntless,
  keine Miniboss-Kämpfe; dem heimischen Giant ähnlich, aber mit eigener Form.
- **Aufträge** dauern 10–15 Minuten, wenn man den Weg kennt; länger farmen oder ohne Auftrag erkunden geht [FEST].

## Ressourcen
- Zerlegen gibt alles zurück und kostet etwas Credits [FEST].
- Keine Trap-Kombinationen; manche Kombinationen sind gerade besonders gut [FEST].

## Vertical Slice [FEST]
- Zuhause, 1 Welt mit 7 Räumen, Kompass, 1 Nest-Typ, Kleinvieh ✔
- Heimischer Giant (Rammbock) normal und als Alpha im Nest ✔
- Zweiter Giant als **Gast**: eigene Route, kein Nest, vor allem Teile zum Abtrennen
- 2 Waffen ✔; Teile sind gegen die falsche Waffe zäh ✔. Das Gefühl der Waffen bleibt.
- 1 Rüstung je Giant, 2 Gadgets, 2 Consumables, erster sichtbarer Ausbau des Zuhauses
- Crafting mit Modulplätzen, versteckte Kombinationen, Logbuch
- 3 Aufträge mit Etappen und freies Erkunden, 1 Story-Hinweis auf den Strippenzieher, Ton, kurzer Einstieg

Bis dahin bewusst nicht: weitere Welten, Koop, Elemente.

## Plan [FEST]
Jede Stufe endet mit einer spielbaren APK und einem Spiel-Log.

| Stufe | Inhalt | Testfrage |
|---|---|---|
| 0.5 ✔ | Skelett: Giants, Aufträge, Rezepte als Daten; mehrere Giants gleichzeitig möglich | Spielt es sich wie 0.4? |
| 0.6 | Zweiter Giant mit neuen Teilen, Rezepten, Kombinationen | Wechselt man je nach Giant die Waffe? |
| 0.7 | Drei Aufträge mit Etappen | 10–15 Minuten, ohne sich zu ziehen? |
| 0.8 | Rüstungen, Gadgets, Consumables, Ausbau des Zuhauses | Bereitet man sich gezielt vor? |
| 0.9 | Ton, Story-Hinweis, Einstieg | Kommen 3–5 Fremde ohne Erklärung klar? |

## Testfragen aus Prototyp 2
| Testfrage | Messung im Log |
|---|---|
| Findet man sich mit dem Kompass zurecht? | Raumfolge, Zeit bis zum Giant; 2. Lauf gegen 1. |
| Bricht man gezielt für ein Rezept? | gewähltes Rezept gegenüber getroffenen Teilen |
| Probiert man Kombinationen aus? | gebaute und zerlegte Module |

Zusätzlich: Schaden je Angriff, Tode, Jagddauer, Bildrate. Export per Knopf in die Zwischenablage.

## Offen
- Zweiter Giant; Name des Spiels, der Hauptfigur und des Zuhauses.
- Mehr Beute beim Alpha: feste Zusatzteile statt höherer Zufallschance [VORSCHLAG].
