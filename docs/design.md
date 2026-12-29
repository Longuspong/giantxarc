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

## Welt
- **Semi-offen** [FEST]: größere Räume, durch Gänge verbunden; nur der aktuelle Raum wird gerendert.
  Umsetzung: Räume liegen an echten Orten, Gänge sind begehbar, die Farben gehen ineinander über. Gegner sind nur im
  aktuellen und im nächstgelegenen Raum aktiv. Eine Blende gibt es nur bei Nest und Heimkehr.
- Röhrenwerk (schließt den Rundweg) und Frachterwrack (Sackgasse) als zusätzliche Gebiete [VORSCHLAG].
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

## Vertical Slice [VORSCHLAG]
- Zuhause, 1 Welt mit 6–8 Räumen, Kompass, 1 Nest-Typ
- Heimischer Giant (Rammbock) als Mini, normal und Alpha; 1 zweiter Giant; je 4 Teile
- 2 Waffen, 1 Rüstung je Giant, 2 Gadgets, 2 Consumables
- Crafting mit Modulplätzen, 2–3 versteckte Kombinationen, Logbuch
- 3 Aufträge und freies Erkunden, 1 Story-Hinweis auf den Strippenzieher

## Prototyp 2 [VORSCHLAG]
7 feste Räume, 1 prozedurales Nest, Kompass, Rammbock mit Alpha, Kleinvieh, Brechen/Abtrennen,
1 Auftrag und freies Erkunden, wenige Rezepte, 1 versteckte Kombination, Zerlegen, Log-Export.

| Testfrage | Messung im Log |
|---|---|
| Findet man sich mit dem Kompass zurecht? | Raumfolge, Zeit bis zum Giant; 2. Lauf gegen 1. |
| Bricht man gezielt für ein Rezept? | gewähltes Rezept gegenüber getroffenen Teilen |
| Probiert man Kombinationen aus? | gebaute und zerlegte Module |

Zusätzlich: Schaden je Angriff, Tode, Jagddauer, Bildrate. Export per Knopf in die Zwischenablage.

## Offen
- Zweiter Giant; Name des Spiels, der Hauptfigur und des Zuhauses.
- Mehr Beute beim Alpha: feste Zusatzteile statt höherer Zufallschance [VORSCHLAG].
