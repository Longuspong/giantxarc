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
- **Drei Waffenklassen** [FEST]:
  - *Doppelklingen:* Griff im Griffloch, Klinge um die Faust. Sehr schnell, 20 % kritisch; schwer = Drehsprung rundum;
    Überladen = 30 % schneller und +30 % kritisch für 8 s. Trennt stark, bricht schwach.
  - *Trennschwert:* groß, schmal, gerade. Leichte Drehschläge tragen nach vorn, schwere Hiebe sind langsamer; beide teilen
    sich eine Kombo, Wechsel füllt die Leiste doppelt. Druckwelle: viel Schaden, 30 s verwundbar (+20 %). Beides mittel.
  - *Stanzhammer:* langsam, meister Schaden je Schlag, bricht stark.
- **Kritisch** = doppelter Schaden [FEST]. Nur Doppelklingen haben von Haus aus eine Chance; Module können sie geben.
- **Impuls schafft ein Zeitfenster** [FEST]: 1,5 s gelähmt, 2,4 s nach einem unterbrochenen Angriff, 4,5 s nach einer
  schweren Fähigkeit (Sturm, Strahl, Zickzack, Drahtfächer).
- **Jeder Giant hat eine Eigenart** [FEST]:
  - *Rammbock:* träge und zäh. Overclock unter 40 % Leben, 15 s lang, dann Überhitzung und 25 s Pause.
    Einzelne Mörsereinschläge bleiben als Pylonen stehen, an denen er sich im Sturm selbst betäubt; sonst gibt es keine Pylonen.
  - *Drahtmarder:* umkreist, springt weg, wird mit jedem abgetrennten Teil langsamer. Der Schweif geht in zwei Stufen ab.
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
- Zweiter Giant (Drahtmarder) als **Gast**: eigene Route, kein Nest, vor allem Teile zum Abtrennen ✔
- 3 Waffen ✔; Teile sind gegen die falsche Waffe zäh ✔. Das Gefühl der Waffen bleibt.
- 1 Rüstung je Giant, 2 Gadgets, 2 Consumables, erster sichtbarer Ausbau des Zuhauses
- Crafting mit Modulplätzen, versteckte Kombinationen, Logbuch
- 3 Aufträge mit Etappen und freies Erkunden, 1 Story-Hinweis auf den Strippenzieher, Ton, kurzer Einstieg

Bis dahin bewusst nicht: weitere Welten, Koop, Elemente.

## Plan [FEST]
Jede Stufe endet mit einer spielbaren APK und einem Spiel-Log.

| Stufe | Inhalt | Testfrage |
|---|---|---|
| 0.5 ✔ | Skelett: Giants, Aufträge, Rezepte als Daten; mehrere Giants gleichzeitig möglich | Spielt es sich wie 0.4? |
| 0.6 ✔ | Zweiter Giant mit neuen Teilen, Rezepten, Kombinationen; drei Waffenklassen, Krit | Wechselt man je nach Giant die Waffe? |
| 0.7 | Drei Aufträge mit Etappen | 10–15 Minuten, ohne sich zu ziehen? |
| 0.8 | Rüstungen, Gadgets, Consumables, Ausbau des Zuhauses | Bereitet man sich gezielt vor? |
| 0.9 | Ton, Story-Hinweis, Einstieg | Kommen 3–5 Fremde ohne Erklärung klar? |

## Vorgemerkt für die nächste Umsetzung (noch nicht gebaut)
- **Doppelklingen, schwer** [FEST]: kein Drehsprung mehr, sondern ein schneidender Dash durch Gegner hindurch, ähnlich Renektons E.
  Trifft er, darf man kurz danach ein zweites Mal [VORSCHLAG].
- **Ausweichen je Waffe verschieden** [FEST]:
  - *Doppelklingen:* Dash wie bisher.
  - *Trennschwert:* Rolle mit iframes. Schlag direkt nach der Rolle = eigener Spezialschlag.
  - *Stanzhammer:* Sprung, ohne Richtung nach oben, sonst in Stickrichtung. Mit einer Patrone kann er aus der Luft
    herabstürzen und einen Slam machen; das verbraucht die Patrone [VORSCHLAG].
- **Aufladen des Hammers kostet Stamina** [FEST]. Ist sie leer, hält er die erreichte Stufe [VORSCHLAG].
- **Waffen aufwerten mit Giant-Teilen statt nur Schrott** [FEST]. Je Waffe passende Teile: Klingen abgetrennte, Hammer gebrochene,
  Schwert gemischt; die letzten Stufen brauchen Alpha-Teile. Erreichte Stufen bleiben erhalten [VORSCHLAG].

### Auswertung Spiel-Log 0.6.0 (17 Giant-Kämpfe, kein Tod, 57–61 fps)
- Waffen liegen nah beieinander. Hammer erlegt den Drahtmarder am schnellsten (35 s), holt aber nur 2–3 von 5 Teilen;
  Klingen und Schwert holen 4–5. Druckwelle kommt etwa alle 30 s: so lassen.
- Impuls: 19 von 21 haben einen Angriff unterbrochen, 11 davon eine schwere Fähigkeit: so lassen.
- Rammbock ist harmloser geworden (im Schnitt 24 Schaden je Kampf, in 0.5.1 rund 60). Etwas mehr Druck [VORSCHLAG].
- Schrott-Upgrades werden gesammelt und auf einmal gekauft (+0 auf +4 in 2 s); alle drei Waffen nach 27 min auf +5.
- Aufträge dauern 41–193 s statt 10–15 min. „Heimkehren“ zuhause würfelt die Giants neu; das wird genutzt, um kurze Wege
  zu bekommen. Vorschlag: Positionen bleiben, bis ein Auftrag erfüllt oder ein Giant erlegt ist [VORSCHLAG].
- Nest nur einmal besucht: Alpha-Teile für die letzten Waffenstufen geben ihm einen Grund.
- Im Log fehlen noch: Pylon-Treffer, Ausweichen, schwere Angriffe, Kits.

## Testfragen aus Prototyp 2
| Testfrage | Messung im Log |
|---|---|
| Findet man sich mit dem Kompass zurecht? | Raumfolge, Zeit bis zum Giant; 2. Lauf gegen 1. |
| Bricht man gezielt für ein Rezept? | gewähltes Rezept gegenüber getroffenen Teilen |
| Probiert man Kombinationen aus? | gebaute und zerlegte Module |

Zusätzlich: Schaden je Angriff, Tode, Jagddauer, Bildrate. Export per Knopf in die Zwischenablage.

## Offen
- Name des Spiels, der Hauptfigur und des Zuhauses.
- Mehr Beute beim Alpha: feste Zusatzteile statt höherer Zufallschance [VORSCHLAG].
