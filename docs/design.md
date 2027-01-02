# giantxarc – Design

Android, Querformat, Iso von oben. Giant-Jagd mit Robotern (ARCs). Setting ähnlich xARC, **eigene Story**.
**[FEST]** = vom Nutzer entschieden · **[VORSCHLAG]** = noch nicht bestätigt.

Diese Datei beschreibt den **gebauten Stand 0.7.0**, Änderungen seither (0.7.1 bis 0.7.3) stehen in `plan.md`, Abschnitte 0.7.1 bis 0.7.3. Was als Nächstes kommt und was sich dabei ändert, steht in [plan.md](plan.md);
bei Widersprüchen gilt plan.md.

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
- **Drei Schadensarten** [FEST]: *Schnitt und Bruch öffnen, Kern tötet.*

  | Trefferort | Schnitt | Bruch | Kern |
  |---|---|---|---|
  | Heiles Teil, Anteil aufs Leben | 50 % | 50 % | 50 % |
  | Rumpf | 60 % | 60 % | 100 % |
  | Offene Stelle | 100 % | 100 % | 200 % |

  Am Teil selbst: passende Art 100 %, falsche 25 %, Kern 10 %. Jedes verlorene Teil kostet 5 % des Giant-Lebens (**Kernschock**).
- **Unterbrechen** [FEST]: nur beim sichtbaren Aufladen (nach 0,4 s) und im Sprung; ein türkiser Ring am Boden zeigt: jetzt. Schwerer Schlag
  von Schwert oder Hammer oder der Impuls: Giant fällt 6 s um. Alle anderen Angriffe bringt er zu Ende, auch bei voller Betäubung.
  Für Kernschaden zählt die aufladende Stelle solange als offen.
- **Trefferflächen** [FEST]: die echten Umrisse der Giant-Teile (`outline.gd`), auch beim Anrempeln.
- **Farben:** Blau Schnitt, Gelb Bruch, Rot Kern · Türkis lädt auf · Orange offene Stelle · Rot am Boden Gefahr. Steht im Spiel unter „Kombos und Farben“.
- **Rote Flächen** [FEST]: nur bei Flächenangriffen, die ersten 3 Male bei einem neuen Angriff oder per Einstellung.
  Sonst liest man die Haltung des Giants.
- **Vier Waffenklassen** [FEST]:
  - *Doppelklingen:* Kern, 20 % kritisch. Dash ist ein Schnitt-Angriff ohne Schutz; trifft er, ist ein zweiter frei.
    Überladen = 30 % schneller und +30 % kritisch für 8 s. Kein schwerer Angriff.
  - *Trennschwert:* leicht Schnitt, schwer Bruch, Wechsel verkettet sich. Rolle mit kurzem Schutz, danach Ausfallstoß oder
    Rollhieb. Volle Wut: 20 s Haltung mit eigenen Schlägen in einer Schadensart: SPEED (Schnitt, schwer = Katana-Schnitte),
    RUPTURE (Bruch, leicht = Sprungdrehungen, schwer = Wellen durch mehrere Teile), ENERGY (Kern, Stiche und Hiebe).
  - *Stanzhammer:* 70 % Bruch, 20 % Kern, langsam, meister Schaden je Schlag. Aufladen kostet Ausdauer; ist sie leer, schlägt er zu.
    Jeder schwere Schlag unterbricht. Impuls alle 18 s.
  - *Klingenaxt:* Schnitt, lange Reichweite, langsam. Schwer halten = Block, loslassen = Rundumschlag, genau beim Treffer = Konter.
    Vergeltung: 2 s drehend vorwärts.
  - Jeder Schlag macht ein wenig Schnitt und Bruch (Hammer und Klingen 20 % Schnitt). Steht ein Teil allein im Weg, trifft es jede Waffe; angezeigt wird nur die höchste Zahl [FEST].
- **Elemente** [FEST]: fest je Waffe, wandeln 20 % des Schadens um. *Titan* hat 10 % mehr Wucht. *Feuer* füllt ein Konto, dann brennt der Giant.
- **Perfektes Ausweichen:** Der Angriff hätte getroffen. Wird angezeigt und füllt mit dem Kabelbrand-Set die Waffenleiste.
- **Waffe ziehen und wegstecken** [FEST]: Rennen geht nur mit weggesteckter Waffe.
- **Kritisch** = doppelter Schaden [FEST]. Nur Doppelklingen haben von Haus aus eine Chance; Module können sie geben.
- **Zielen:** Schläge gehen in Stickrichtung, ein passendes Teil knapp daneben zieht sie zu sich (je Waffe 25–55°, aufgeladener Hammer 0°). Ohne Stick suchen sie es selbst. Abschaltbar.
- **Jeder Giant hat eine Eigenart** [FEST]:
  - *Rammbock:* träge und zäh. Beißt (im Overclock dreimal), schwenkt Schwanz und Strahl, stürmt, stampft, feuert Mörser. Overclock unter 40 % Leben, 15 s lang, dann Überhitzung und 25 s Pause.
    Einzelne Mörsereinschläge bleiben als Pylonen stehen, an denen er sich im Sturm selbst betäubt; sonst gibt es keine Pylonen.
  - *Drahtmarder (Feuer, Kabelbrand):* Laser und Schweif setzen in Brand, der Zickzack lässt Flammen liegen; Ausweichen löscht. Umkreist, springt weg, wird mit jedem abgetrennten Teil langsamer. Der Schweif geht in zwei Stufen ab.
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
- **Drei Zutaten** [FEST]: Giant-Teile (gezielt abschlagen), Material der Region (Schrott, Legierung, Kristall aus Fundstellen), Systemkerne (jeder Sieg gibt sicher einen).
- **Stufen** roh, gehärtet, veredelt. **Rüstung** in vier Plätzen, Set-Boni bei 2 und 4 Teilen [FEST].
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
| 0.7a ✔ | Kampf: Schadensarten, Unterbrechen, Waffe ziehen, neue Movesets, Prüfstand, Einstellungen | Ist das Tempo schwer genug, lohnt sich Unterbrechen? |
| ab 0.7b | siehe [plan.md](plan.md) | |

## Auswertung Spiel-Log 0.6.0 (17 Giant-Kämpfe, kein Tod, 57–61 fps)
- Waffen liegen nah beieinander. Hammer erlegt den Drahtmarder am schnellsten (35 s), holt aber nur 2–3 von 5 Teilen;
  Klingen und Schwert holen 4–5. Druckwelle kommt etwa alle 30 s: so lassen.
- Impuls: 19 von 21 haben einen Angriff unterbrochen, 11 davon eine schwere Fähigkeit: so lassen.
- Rammbock ist harmloser geworden (im Schnitt 24 Schaden je Kampf, in 0.5.1 rund 60). Etwas mehr Druck [VORSCHLAG].
- Schrott-Upgrades werden gesammelt und auf einmal gekauft (+0 auf +4 in 2 s); alle drei Waffen nach 27 min auf +5.
- Aufträge dauern 41–193 s statt 10–15 min. „Heimkehren“ zuhause würfelt die Giants neu; das wird genutzt, um kurze Wege
  zu bekommen. Bleibt im MVP zum Testen, kommt danach raus [FEST].
- Nest nur einmal besucht: Alpha-Teile für die letzten Waffenstufen geben ihm einen Grund.
- Im Log fehlten Pylon-Treffer, Ausweichen, schwere Angriffe und Kits: seit 0.7.0 je Kampf enthalten.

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
