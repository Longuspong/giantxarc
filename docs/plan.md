# Plan ab 0.7

Stand: 02.01.2027. **Gebaut ist 0.7a samt Nachbesserung (0.7.1) das vorgezogene Grind-Paket (0.7.2) sowie Optik und Spielgefühl (0.7.3) und die neuen Kombos für Hammer und Klingen (0.7.4)**, als Nächstes folgt nach Rückmeldung der Rest von 0.7b. Dieser Plan gilt vor älteren Notizen in `design.md`.
**[FEST]** = vom Nutzer entschieden · **[VORSCHLAG]** = Idee dazu, wird so gebaut, wenn kein Einspruch kommt.

## 1. Was sich widersprochen hat und was jetzt gilt

| Thema | Früher | Jetzt |
|---|---|---|
| Fähigkeit des Schwerts | Druckwelle, 30 s verwundbar; dann 10 s | **Haltungen**. Die Druckwelle wird Fähigkeit eines späteren Spezialschwerts: 10 s verwundbar, danach aufgeladene Angriffe (bis es Elemente gibt: mehr Schaden) |
| Impuls | eigene Taste für alle Waffen | **nur Hammer**, kostet eine Patrone, Schlag auf den Boden mit Ausholen. Die Taste wird zur **Fähigkeitstaste** jeder Waffe |
| Schwere Taste der Klingen | erst Drehsprung, dann Dash | Der Schnitt-Dash **ersetzt das Ausweichen**; Klingen haben keine schwere Taste |
| Tempo | „Gefühl der Waffen nicht anfassen“ | alle Waffen langsamer, dafür mehr Schaden je Treffer |
| Lauftempo Hammer | „vor allem mit Hammer langsamer“ | bleibt wie heute; die anderen werden mit gezogener Waffe langsamer |
| Giants nach „Heimkehren“ | Vorschlag: bleiben stehen | Neu-Würfeln **bleibt im MVP** zum Testen und fliegt danach raus |
| Zuhause | Haus in der Welt | **Raumstation**; in der Welt steht ein Basislager |
| Reihenfolge | 0.7 = Aufträge | erst Kampf, dann Region, dann Aufträge (die brauchen die neue Region) |

## 2. Schaden

Drei Arten [FEST]: **Schnitt** (SDmg) trennt ab, **Bruch** (BDmg) bricht Panzer, **Kern** (CDmg) tötet.
Merksatz: *Schnitt und Bruch öffnen, Kern tötet.*

Regeln [VORSCHLAG], Anteil am Schaden je Trefferort:

| Trefferort | Schnitt: Leben / Teil | Bruch: Leben / Teil | Kern: Leben / Teil |
|---|---|---|---|
| Teil zum Abtrennen | 50 % / 100 % | 50 % / 25 % | 50 % / 10 % |
| Teil zum Brechen | 50 % / 25 % | 50 % / 100 % | 50 % / 10 % |
| Rumpf | 60 % | 60 % | 100 % |
| **Offene Stelle** | 100 % | 100 % | **200 %** |

Dazu der **Kernschock**: Geht ein Teil ab oder kaputt, verliert der Giant sofort 5 % seines Lebens.

**Kernwaffen erlegen schneller, Schnitt- und Bruchwaffen holen mehr Teile** [FEST]. Wer schnell erlegt, bekommt die zufällige Beute und das eine
abgetrennte Teil: gut für Aufträge, weniger gut zum Farmen. Ziel: Klingen rund 15 % schneller als Hammer und Axt [VORSCHLAG].

Grobe Rechnung (gleicher Rohschaden je Sekunde, ohne Ausweichen, Jagddauer gegen den Rammbock):

| Regel | Hammer | Klingenaxt | Doppelklingen | Schwert |
|---|---|---|---|---|
| Nur Kern tötet richtig | 147 s | 145 s | 102 s | 164 s |
| **Regeln von oben** | 97 s | 101 s | 93 s | 119 s |
| **dazu Klingen +10 % Grundschaden** | 97 s | 101 s | etwa 85 s | 119 s |
| Teile dabei (von 4) | 3 | 1 | 1 | 3–4 |

Ohne Kernschock wären Hammer und Axt alleine benachteiligt. Den Vorsprung der Klingen stellt man über ihren Grundschaden ein, nicht über die
Faktoren, denn davon profitieren alle. Das Schwert liegt ohne Haltungen zurück; die gleichen das aus.
Schadenszahlen bekommen je Art eine Farbe. Fernkampf später: Munition bestimmt die Art, Waffe das Muster [FEST].

## 3. Waffen

| Waffe | Haupt / Neben | Treffer je s heute → Ziel | Ausweichen | Unterbrechen |
|---|---|---|---|---|
| Doppelklingen | Kern / Schnitt, Bruch sehr schwach | 3,9 → 2,4 | keins, der Schnitt-Dash ist ein Angriff | gar nicht; nutzen das Aufladen anders aus |
| Schwert | alles, je nach Schlag | 1,5 → 1,0 | Rolle | jeder schwere Hieb im richtigen Moment |
| Klingenaxt (neu) | Schnitt / Kern beim Konter | 0,7 | kleiner Seitsprung | perfekter Konter |
| Stanzhammer | Bruch / etwas Kern | 0,5 → 0,4 | hoher Sprung | Impuls-Slam |

Abbrechen [FEST]: Klingen und leichte Schwertschläge lassen sich per Ausweichen abbrechen. Schwere Hiebe, Axt und Hammer erst,
wenn der Schlag durch ist. Ziel-Jagddauer: 2–3 Minuten statt 30–90 Sekunden [VORSCHLAG].

Tasten: **A** leicht · **S** schwer · **D** ausweichen · **F** Fähigkeit (ersetzt Impuls) · Gadget · Kit.

**Jede Waffe macht wenigstens 10 % Schnitt und 10 % Bruch** [FEST], angezeigt wird je Treffer nur die höchste Zahl [FEST].
Anteile [VORSCHLAG]: Schnittschlag 85/15, Bruchschlag 85/15, Kernschlag 80/10/10, Hammer 70 Bruch, 20 Kern, 10 Schnitt.

### Doppelklingen: viel Körper, immer in Bewegung
- `A A A A A` [FEST]: rechts, links, Schere, Stich mit beiden Klingen nach vorn, kleiner Drehschlag.
- `A A A A(halten) A` [FEST]: Der Stich wird zur Serie, solange die Ausdauer reicht, halb Kern, halb Bruch. Danach der Drehschlag.
- `A A D A D A(halten)` [FEST]: Dash, Drehangriff, Dash zurück (frei, wenn der erste traf), Drehangriff, solange die Ausdauer reicht, halb Schnitt, halb Kern.
- `D`: **Schnitt-Dash** durch den Gegner hindurch. Macht **Schnittschaden** und hat **keine iframes** [FEST].
  - Kein Kreisel, sondern eine waagerechte Schraube, kürzer als vorher, hin und zurück gleich weit [FEST]: je 4,4 m.
  - Erster Dash kostet Stamina, der zweite nichts und schneidet stärker, aber nur wenn der erste trifft [FEST].
  - Sinn: ein Teil abtrennen, dann an der offenen Stelle Kernschaden machen [FEST].
- Längere Kombos laden die Leiste schneller, auch beim Schwert [FEST].
- Alle Angriffe sind leicht und lassen sich jederzeit abbrechen [FEST]. Das ist ihr Schutz: wegkommen statt unverwundbar sein.
- Spätere Klingen dürfen den Drehangriff mit Bruchschaden haben [FEST].
- Keine schwere Taste, erst so testen. Fehlt etwas, kommt sie als `A` halten zurück, nicht als eigene Taste [VORSCHLAG].
- **Testfrage:** Kommen sie allein zurecht, oder sind sie zu verwundbar? Messung im Log: erlittener Schaden je Jagd. In 0.6 waren es im Schnitt
  41 mit Klingen und 32 mit dem Schwert. Ab etwa dem Doppelten des Schwerts nachbessern, zuerst beim Abbrechen, iframes zuletzt [VORSCHLAG].
- `F`: Überladen (8 s schneller, mehr Krits). Leiste füllt sich je Treffer und **bleibt** [FEST].

### Schwert: der Allrounder
- `A A A`: kleine Säbelschwünge, dann Stich → Schnitt. `S S S`: Hiebe mit Körpereinsatz → Bruch.
- `A A S`: schneller Aufwärtshieb. `S A`: Rückhandschnitt, hält die Kombo am Laufen [VORSCHLAG].
- `D` ist eine Rolle mit iframes. Direkt danach `A` = Ausfallstoß, `S` = Rollhieb von oben [`A` FEST, `S` VORSCHLAG].
- **Wutleiste** [FEST]: füllt sich durch Treffer, Kombos zählen mehr. Voll bleibt sie, solange man kämpft.
  Nach 4 s ohne Treffer sinkt sie langsam (leer nach etwa 20 s) [VORSCHLAG].
- **Haltungen** bei voller Leiste [FEST], Dauer 20 s [VORSCHLAG]. Eine Haltung **verändert leichte und schwere Angriffe** und macht
  **alle Schläge zu einer Schadensart** [FEST]:
  - `F A` **Speed Stance, Schnitt:** schwer wird zu schnellen, katanaartigen Schnitten, die dadurch noch besser unterbrechen. Leicht bleibt, 20 % schneller.
  - `F S` **Rupture Stance, Bruch:** leicht wird zu sprungartigen Drehungen mit je einem Zwischenhieb. Schwer wirft eine Druckwelle, die
    **jede Stelle auf ihrem Weg** trifft.
  - `F F` **Energy Stance, Kern:** Stiche und Hiebe im Wechsel. Leicht schneller mit weniger Wucht, schwer langsamer mit mehr Wucht und Körper.
  - Regel [VORSCHLAG]: In ihrem Fach ist jede Haltung die beste, aber höchstens 1,5-mal so gut wie ohne (prüft `balance.gd`).
- Nicht mehr jeder Schlag ist eine Drehung [FEST].

### Klingenaxt: kontern und drehen
- `A A A A`, jeder Schlag so schwer wie anderswo ein schwerer [FEST]:
  1. **Überkopf:** hinter dem Rücken ausgeholt, über den Kopf nach unten. Aufladbar.
  2. und 3. zwei **Drehschläge**.
  4. **Aufwärts:** wieder hinter dem Rücken aufgeladen, dann dicht am Körper vorbei vom Boden nach oben. Aufladbar.
- `A` gedrückt halten spielt die ganze Kombo mit voll geladenem ersten und vierten Schlag [VORSCHLAG].
- `S` halten: **Block**. Jeder gefangene Treffer kostet Stamina; ist sie leer, taumelt man. Loslassen = Rundumschlag [FEST].
- `S` genau im Moment des Treffers loslassen: **Konter**. Kein Schaden, viel Kernschaden, unterbricht [VORSCHLAG: Kern statt Bruch,
  weil der Konter so gegen wütende Giants mit offenen Stellen am stärksten ist].
- `F` **Vergeltung** [VORSCHLAG]: geblockte Treffer füllen die Leiste; 2 s lang drehend vorwärts schneiden.

### Stanzhammer: lange ausholen, dann wummert es
Prinzip [FEST]: **Leichte Schläge laden Patronen (höchstens 4), aufgeladene zünden sie.** Jede Ladestufe zündet eine. Fehlen Patronen, bleibt die
Stufe, aber nur die gezündeten zählen als Faktor: ×1 / ×1,25 / ×1,7 / ×2,5 bei 0 bis 3 [Werte VORSCHLAG].

- `A A A A A` [FEST]: schnell über den Kopf · kleiner Schlag nach links aus dem Boden · mit dem Schwung von links über den Kopf · Stoß nach vorn ·
  rechts am Körper vorbei über den Kopf mit Hopser. Der dritte und fünfte laden je eine Patrone. Leichte Schläge haben 50–70 % der früheren Wucht.
- `A A S` [FEST]: der Treffer gibt eine Patrone, egal wie viele vorher drin waren. Danach geht es mit `S S` weiter.
- `S S S` [FEST]: jeder stärker als der davor. Ab Stufe 2 gibt direktes Weiterladen nach dem ersten eine Patrone, der zweite Treffer zwei.
  Der zweite holt links am Körper vorbei aus, der dritte dreht sich weg und springt. Mit drei Patronen und voller Ladung **schmettert er jeden Giant
  zu Boden**, egal was er gerade tut. Das geht mit 4 Patronen am Anfang oder mit 3 und `A A` davor. Er liegt 4 s [VORSCHLAG].
- `S A A A` [FEST]: zwei kleine Schläge · Stoß · Drehung um sich selbst. Trifft die Drehung, gibt es zwei Patronen.
- `D`: Sprung, ohne Richtung nach oben, sonst in Stickrichtung [FEST]. Dann `S` halten: Er schwebt und lädt, getroffen wird er dort nur von Angriffen
  in die Luft [FEST]. Das sind Sprünge und der Mörser; Schweben kostet doppelt Ausdauer [VORSCHLAG].
- `S` halten kostet Stamina [FEST], 14 je Sekunde [VORSCHLAG]. Ist sie leer, **schlägt er von selbst zu** [FEST].
- Der schwere Schlag **unterbricht** [FEST] und geht genau in Stickrichtung [FEST: „hat richtig gut funktioniert“].
- `F` **Impuls**: ein Schlag auf den Boden, erst dann läuft die Welle los [FEST]. Kostet eine Patrone [FEST], dafür nur noch 10 s Pause statt 18 [VORSCHLAG].

### Aussehen der Klingenaxt
Vorlage (Bild vom Nutzer): langer Stiel, zwei schmale, geschwungene Klingen links und rechts, die von der Spitze bis kurz über den Griff
reichen und frei vom Stiel abstehen; dazwischen oben ein Dorn, unten ein kantiges Gegengewicht. Fast eine Stabwaffe.
In unsere Welt übersetzt: dunkler Verbundstiel, weiße Klingenplatten mit blauem Feld und türkis leuchtender Schneide, Klammern statt Lederband.

### Waffen und Rüstungen aufwerten
Mit dem Fortschritt steigt auch die Stärke der Ausrüstung [FEST]. Jedes Rezept hat drei Zutaten [FEST]:

| Zutat | Woher | Wofür sie steht |
|---|---|---|
| **Giant-Teil** | gezielt gebrochen oder abgetrennt | welches Stück man baut |
| **Regionales Material** | auf dem Weg gesammelt, auf dem Schrottplatz Legierung | wo man war |
| **Systemkern** | vom erlegten Giant, je Element | wie schwer der Gegner war |

| Stufe | Systemkern [FEST] | Quelle | Stärke [VORSCHLAG] | Schaltkreis |
|---|---|---|---|---|
| *roh* | – | Startwaffe | 100 % | – |
| *gehärtet* | einfacher Titan-Systemkern | normaler Giant | 120 % | **erste Fassung** (nur Energiezellen) |
| *veredelt* | Alpha-Titan-Systemkern | Alphas in Nestern | 140 % (heute +5) | **zweite Fassung** (zweite Zelle oder ein WENN) |
| *elite* (nach dem MVP) | Elite-Titan-Systemkern | Elite-Einsätze, man kommt schon ausgerüstet | 160 % | – |

**Kosten** [FEST, wenn nicht anders markiert]:

| Was | Giant-Teile | Material | Systemkerne | Dazu |
|---|---|---|---|---|
| Ein Rüstungsteil | 2 verschiedene, je 3–5 | 2 verschiedene, je 5–10 | – | 30–40 Credits |
| Eine Waffe (im MVP: Stufe *gehärtet*) | 6 von einem | 10 von einem | 5 des Elements | eine wechselnde Zutat: Teil, Ressource oder besonderer Systemkern |
| Weitere Stufen | je Stufe verschieden | je Stufe verschieden | *veredelt*: 3 Alpha-Kerne, weil jeder ein ganzes Nest ist [VORSCHLAG] | wechselnde Zutat |

Nachgerechnet mit heutiger Beute (1 Teil je Bruchstelle, 1 Systemkern je Sieg, wenn alles fällt): eine Waffe 5–6 Jagden, ein ganzes Set 5–10.
Genug, um stolz zu sein, ohne endlos zu werden. Material: 40–80 je Set, also muss jede Jagd am Weg 8–10 abwerfen (3–4 Fundstellen zu 2–3 Stück).

- Jeder erlegte Giant gibt **sicher einen** Systemkern seiner Art, kein Glück nötig [VORSCHLAG].
- So hat jede Waffe auch beim Farmen ihre Rolle: Klingen erlegen schnell und holen Systemkerne, Hammer und Axt holen Teile.
- Die Stärke kommt vom Schwierigkeitsgrad, nicht von der Region. Regionen bringen andere Elemente, Waffen und Sets.
- Im MVP eine Waffe je Typ [FEST]. Alte Spielstände werden umgerechnet, alte Module zu Material.
- Alte Beute „Marder-Kern“ und „Alpha-Kern“ geht in den Systemkernen auf, damit es nicht drei Sorten „Kern“ gibt.

### Welcher Grind gut ist [FEST]
- **Ja:** gezielt jagen, um verschiedene Waffen und Sets zu sammeln, auch viele Schwerter. Davon lebt der Wiederspielwert.
- **Nein:** 100 Stück von etwas sammeln, nur für die nächste Stufe, oder endlos auf Zufall hoffen.
- Man darf stolz auf ein Set sein: Herstellen soll etwas dauern [FEST]. Mengen stehen in der Kostentabelle oben.
- Jeder neue Giant bringt ein Element, ein Rüstungsset und Waffen dazu [VORSCHLAG].

### Schaltkreis: ersetzt Module und Kombinationen
Das heutige System ist zu beliebig und fliegt raus [FEST]. Der Schaltkreis bietet **feste Werte und WENN–DANN nebeneinander**: einfach am Anfang,
komplex erst später, nie Pflicht [FEST]. Schwere Auslöser verstärken die Wirkung deutlich [FEST].

Umsetzung [VORSCHLAG]: Es gibt nur zwei Sorten Teile.
- **Energiezelle:** wirkt immer, klein und mit Nachteil, z. B. +10 % Schnitt, −10 % Bruch.
- **Auslöser (WENN):** kommt in die Fassung daneben. Dann wirkt dieselbe Zelle nur noch nach dem Auslöser, dafür stark und ohne Nachteil.

| Dieselbe Zelle | Wirkung (Beispielwerte) |
|---|---|
| allein | +10 % dauerhaft, mit Nachteil |
| WENN Kombo beendet | +15 % für 5 s |
| WENN perfekt ausgewichen | +20 % für 6 s |
| WENN Angriff unterbrochen | +35 % für 10 s (Obergrenze) |

- Mit einer Fassung (*gehärtet*) gibt es nur feste Werte. Erst mit der zweiten (*veredelt*) wählt man: zwei Zellen oder Zelle mit WENN.
- Wer selten unterbricht, verliert nichts: Zwei feste Zellen sind im Schnitt gleich stark, WENN lohnt sich für gute Spieler und passende Waffen.
- **Lohnt es sich bei mir?** Nach jeder Jagd steht dort, wie oft der Auslöser kam und was er im Schnitt gebracht hat, z. B. „4× ausgelöst, im Schnitt +12 %“.
  Zum Vergleich: In 0.6 gelang alle 31 s eine Unterbrechung, +35 % für 10 s wären damit im Schnitt +11 %. Mit dem neuen, schwereren
  Unterbrechen wird es seltener; die Werte deshalb nach 0.7 neu festlegen.
- Auslöser, die eine Waffe nicht kann, werden nicht angeboten (Klingen: unterbrechen).
- Umbauen auf der Station **und im Basislager**, nicht mitten in der Jagd. Kostet etwas Credits, nichts geht verloren.
- MVP: 6 Zellen und 4 Auslöser (Kombo beendet, perfekt ausgewichen, unterbrochen, Teil ab oder kaputt). Zellen mit Affinität kommen mit den Elementen.
- Einige Paare können mehr, als dransteht; das findet man erst **im Kampf** heraus.

### Rüstungssets
- Vier Teile [FEST]: **Kopf, Harnisch, Beine, Füße**. Set-Boni bei **2 und 4** Teilen [FEST]. Mischen (2 + 2) ist gleichwertig.
- Jede Region hat eigene Rüstungen und Waffen mit eigener Spezialisierung [FEST].
- Das getroffene Teil bestimmt das Rüstungsteil [VORSCHLAG]: Maske → Kopf, Seiten oder Sicheln → Harnisch, Schwanz → Beine,
  Schwanzspitze oder Kern → Füße. Kosten siehe oben.
- Boni ändern den Spielstil, keine reinen Schadensprozente [VORSCHLAG]. Rüstung hat keine Fassungen, damit es übersichtlich bleibt.

| Set [VORSCHLAG] | 2 Teile | 4 Teile |
|---|---|---|
| **Rammbock** (schwer, etwas langsamer) | Aufladen und Blocken kosten weniger Stamina | beim Ausholen wirft dich kein Treffer um |
| **Drahtmarder** (leicht) | Ausweichen kostet weniger Stamina | perfektes Ausweichen füllt die Waffenleiste |

### Regeln gegen Power Creep [FEST, Umsetzung VORSCHLAG]
Ein automatischer Test (`tests/balance.gd`) läuft bei jeder Änderung mit und vergleicht Waffen gleicher Stufe: Schnitt, Bruch, Kern und
Wucht je Sekunde, Reichweite, Beweglichkeit, Schutz, Leiste.
1. **Besser in allem** → Fehler: Keine Waffe darf eine andere in jedem Wert erreichen und in einem schlagen.
2. **Zwilling** → Warnung: Zwei Waffen mit weniger als 10 % Unterschied und gleicher Eigenheit sind überflüssig.
3. **Kein Platz** → Warnung: Jede Waffe muss irgendwo die beste Wahl sein (Giant × Ziel: erlegen, Teil holen, unterbrechen, überleben).
4. **Ausreißer** → Warnung: Jagddauer mehr als 10 % neben dem Ziel ihrer Rolle (Kernwaffen 15 % schneller als Schnitt- und Bruchwaffen).

5. **Alleskönner** → Warnung: Ist eine Waffe gegen mehr als die Hälfte der Giants die beste ihres Typs, lohnt sich keine andere mehr.

6. **Geschenkter Nachteil** → Fehler: Der Nachteil einer Zelle muss etwas treffen, das die Waffe wirklich nutzt. „−10 % Bruch“ kostet Klingen
   nichts, dort braucht dieselbe Zelle einen anderen Nachteil oder passt nicht hinein.

Dieselben Regeln gelten für Rüstungssets, Energiezellen und Auslöser.
- **Stärke kommt von der Stufe (Systemkern), nicht von der Region.** Verglichen wird immer bei gleicher Stufe; neue Stufen gelten für alle Waffen.
- Waffen desselben Typs teilen Kombos und Rolle, unterscheiden sich aber in **Fähigkeit und einer passiven Eigenheit**.
  Beispiel: Standardschwert mit Haltungen, späteres Schwert mit Druckwelle. Beides Allrounder, anderer Spielstil.

### Elemente (nach dem MVP, ab 0.7a in den Daten vorbereitet)
- Ein Element **wandelt** einen Anteil des Grundschadens um, es kommt nichts obendrauf [FEST]. Die Schadensart bleibt: Aus 100 Schnitt
  mit 20 % Feuer werden 80 Schnitt + 20 Schnitt-Feuer. Die Trefferort-Tabelle aus Abschnitt 2 gilt für beide Teile.
- Nur der umgewandelte Teil hängt von der Affinität ab [FEST]; Faktoren [VORSCHLAG]: wirksam ×1,5, schwach ×0,5, sonst ×1.
  Im Beispiel also 110, 90 oder 100. Spürbar, aber kein Machtsprung und keine Falle.
- **Belastung** [FEST]: Der umgewandelte Schaden füllt je Giant und Element ein Konto; ist es voll, löst der Status aus (Feuer: brennt).
  Gezählt wird Schaden, nicht Treffer [FEST].
- **Giants** tragen Elemente. **Chaos-Giants**: Die Rüstung hat ein anderes Element als der Kern [FEST].
- **Jede Waffe hat ein festes Element** mit eigener Affinität [FEST]. Kein Umstecken: Sonst farmt man ein perfektes Schwert und nie wieder eins.
  Für jedes Element ein eigenes Schwert zu sammeln, ist ausdrücklich gewollt.
- **Energiezellen** verändern Handhabung oder Zusatzeffekte, immer mit **Vor- und Nachteil** [FEST], z. B. +15 % Affinität, aber weniger
  Bruchschaden: Das Schwert trifft schwer schwächer, legt dafür mehr Belastung an. Das Element selbst ändern sie nie.
- **Chaos-Giants** brauchen so keine Sonderregel [VORSCHLAG]: Klingen wählt man nach dem Element des Kerns, Hammer und Axt nach dem der Rüstung.
- Anzeige: Farbe = Schadensart, kleines Symbol = Element. Keine zwölf einzelnen Schadensnamen.

**Kein „Normal“** [FEST]: Waffen und Giants von heute sind vom Element **Titan** [FEST]. Der Typ kann selbst etwas [VORSCHLAG]:
- *Titan-Waffen* sind gegen nichts schwach und haben 10 % mehr Wucht, also verlässlich und gut zum Unterbrechen.
- *Titan-Giants* haben keine Elementschwäche, dafür 10 % zähere Teile.

Jede Sache hat genau eine Aufgabe: **Stufe** = Stärke, **Waffe** = Element und Eigenheit, **Schaltkreis** = Spielstil, **Rüstungsset** = Überleben und Bewegung.

## 4. Bewegung: Waffe weg oder bereit [FEST]
- **Waffe weg:** so schnell wie heute. Rennen, Klettern, Ernten. `A` zieht die Waffe mit dem ersten Schlag.
- **Waffe bereit:** langsamer (Klingen 7,2 → 6,4, Schwert 6,6 → 6,0, Axt 5,8, Hammer bleibt 5,8 m/s).
- **Wegstecken** [FEST]: kleiner Knopf oben rechts **oder** `D` gedrückt halten. Mit Animation (etwa 0,5 s), nicht sofort.
- **Mit weggesteckter Waffe** gibt es nur [FEST]: **Schlag** (zieht und schlägt in einer Bewegung, immer der Hauptangriff), **Ziehen** ohne Schlag
  (derselbe kleine Knopf) und **Rennen** anstelle des Ausweichens, ohne iframes. Das Kit bleibt erreichbar [VORSCHLAG].
- Klettern an festen Kanten mit zwei Höhen je Raum, kein freies Klettern überall [VORSCHLAG].
- Später bestimmt auch das Gewicht der Rüstung das Tempo.

## 5. Giants

### Unterbrechen
- **Nur zwei Fälle** [FEST, geschärft nach 0.7.0]: während ein Angriff **sichtbar auflädt** (Strahl, Sturm, Laser) und **im Sprung**.
  Alles andere bringt der Giant zu Ende, auch wenn er gerade voll betäubt wird; er fällt erst danach.
- Die ersten 0,4 s des Aufladens zählen nicht [VORSCHLAG]: In 0.7.0 waren 12 von 28 Unterbrechungen Zufallstreffer in dieser Zeit.
- Hinweis [VORSCHLAG, statt der leuchtenden Teile, die nach „Weihnachtsbaum“ aussahen]: eine türkise Kugel bzw. ein Teil lädt auf, und
  **ein türkiser Ring am Boden heißt: jetzt**. Sonst gibt es keinen Ring. Später dazu ein Ton.
- Springt ein Giant in einen schweren Hieb, zählt der schon ab der Hälfte des Ausholens [VORSCHLAG].
- Fenster zum Start: **1,3 s** [VORSCHLAG]. Rechnung fürs Schwert: 0,4 s reagieren + bis 0,4 s laufender Schlag + 0,5 s ausholen.
  Deshalb unterbricht jeder schwere Hieb, nicht erst der dritte; auf den käme man nie rechtzeitig.
- Belohnung stärker als der bisherige Impuls (4,5 s): Der Giant **fällt um und liegt 6 s** [VORSCHLAG].
- Jede Waffe hat ihre Antwort auf das Aufladen [Hammer FEST, sonst VORSCHLAG]: Schwert und Hammer unterbrechen mit jedem schweren Schlag, die Axt kontert den Treffer,
  die **Klingen bleiben dran**: Das glühende Teil zählt solange als offene Stelle (200 % Kern), dann rechtzeitig seitlich herausdashen.
- „Perfekt ausgewichen“ heißt für alle Waffen: Der Angriff hätte dich getroffen, und du bist im letzten Moment weg. So gilt es auch ohne iframes.
- Im Log messen: Versuche, Erfolge, zu früh, zu spät. Ziel mit dem Schwert: etwa jeder zweite Versuch sitzt.

**Lesbar statt rot** [FEST]: Trefferflächen passen zum Körperteil. Nahangriffe verraten sich durch Ausholen, rote Flächen gibt es nur
noch bei Flächenangriffen. Vorschlag: Die ersten drei Male zeigt jeder neue Angriff noch seine Fläche, danach nicht mehr.


| Rammbock | Änderung | Unterbrechbar |
|---|---|---|
| Biss | schmal vor dem Maul (heute 100° und 5,2 m weit); im Overclock drei hintereinander | nein |
| Stampfer | mehr Schaden (+30 %) | nein |
| Sturm | mehr Schaden (+30 %) | ja |
| Laser | schwenkt im Viertelkreis von rechts nach links, im Overclock auch zurück | ja |
| Mörser | bleibt, mit Pylonen | nein (lädt nicht sichtbar auf) |

| Drahtmarder | Änderung | Unterbrechbar |
|---|---|---|
| Kralle | schmaler, je Seite | nein |
| Hechtsprung | duckt sich sichtbar; bis zu vier Sprünge am Stück als Stamina-Prüfung | im Sprung |
| Zickzack | bleibt | beim Aufladen und im Sprung |
| Ölsalve statt Drahtfächer | rechts, links, Mitte nacheinander; Pfützen bremsen | ja |
| Klingenkette (nur wütend) | zieht dich heran; weg, sobald die Schwanzspitze ab ist | nein |

**Wut** [FEST] hat jeder Giant, jeder auf seine Art: Beim Rammbock ist es der Overclock (viel schneller), der Marder greift dichter
hintereinander an. Sie endet nach etwa 20 s mit kurzer Erschöpfung. Man kann zurückschlagen, unterbrechen oder abwarten.

## 6. Gadgets [FEST, Werte VORSCHLAG]
- **Drahtfalle** (Marder): viel Schnittschaden, wenn ein Giant hineinläuft. Stoppt auch Stürme, damit Klingen schon im MVP etwas
  zum Unterbrechen haben [VORSCHLAG].
- **Panzergranate** (Rammbock): Bruchschaden in der Fläche; 5 s lang werden 50 % des Schadens am Giant zu Bruchschaden.
- Ein Platz für das Kit, einer für ein Gadget. Ein eigenes Unterbrecher-Gadget folgt später.

## 7. Region Schrottplatz
Faustregel [FEST]: 3–4 Optiken mit je 2–4 Räumen, verschieden groß und geformt, mindestens so groß wie heute (40–52 m).

| Optik | Räume [VORSCHLAG] |
|---|---|
| **Absturzstelle** | *Frachterring:* Kreis von 90 m um das Wrack, Mitte gesperrt · *Landebahn:* 110 × 35 m, Schleifspur und Lichter · *Triebwerksfeld:* klein, viel Deckung |
| **Schrottberge** (Rammbock) | *Große Halde:* 80 m, Berge am Rand · *Pressenhof:* L-Form, Kräne und Pressen · *Kabelschlucht:* schmal, zwei Höhen, Klettern |
| **Rostwald** (Marder) | *Lichtung:* echte Nadelbäume zwischen Robotik-Pflanzen · *Wurzelhang:* zwei Höhen · *Kristallgrotte:* leuchtende Kristalle |
| **Kühlwerk** (später) | Röhrenwerk und Kühlbecken von heute zusammengelegt |

**Bildvorlagen vom Nutzer** (01.01., zwei KI-Bilder der ganzen Region, liegen nur im Chat; weitere Gebietsbilder kommen nicht, für Waffen und
Rüstungen später denkbar). Daraus für 0.8:
- **Eine Farbwelt je Zone**, daran erkennt man ohne Karte, wo man ist: Absturzstelle Anthrazit + Türkis, Schrottberge Sand + Rostorange + Warngelb,
  Rostwald Moosgrün + Rostrot + Türkis, Kristallgrotte Violett.
- **Arenaboden ruhig und fast leer, Details nur am Rand.** Dunkle Konturen, flache Farbstufen.
- *Frachterring:* Trümmerbogen aus einzelnen Hüllensegmenten mit türkisen Lichtmasten rundum, großes helles Wrack in der Mitte.
- *Landebahn:* schräger Streifen, schwarze Schleifspur, Lichter und Container an den Seiten. *Triebwerksfeld:* wenige, sehr große Triebwerke.
- *Große Halde:* Rand aus **gebogenen Rumpfplatten** statt Müllhaufen, Fahnen, Zelte und runde Landeplattform vorn.
- *Pressenhof:* zwei hohe Pressen, Magnetkran, Würfelstapel, Warnstreifen. *Kabelschlucht:* zwei Terrassen, Masten, ein türkis leuchtendes Kabel.
- *Lichtung:* Nadelbäume, dazwischen Pflanzen mit rostroten Metallblättern. *Wurzelhang:* Ranken und Kabel über Stufen. *Kristallgrotte:* violett/türkis.
- **Übergänge:** aufgerissener Rumpf als Tunnel, umgestürzter Kran als Brücke, verbrannter Boden läuft weich in Sand aus, Moos kriecht über Rost.

- Basislager am Rand der Großen Halde; dort starten alle Einsätze. Nester liegen in Landebahn, Kabelschlucht und Kristallgrotte.
- **Ressourcen:** Kristalle (Spitzhacke oder Bruchwaffe), Fasern (Pflanzen, Schnittwaffe geht auch), Legierung (Wracks, Kleinvieh).
  Nur drei Sorten und immer am Weg: kein Grind [VORSCHLAG]. Kristalle → Gadgets, Fasern → Kits, Legierung → Waffen und Station.
- **Kleinvieh:** Schrottlinge wie heute, dazu **Schrotthunde** mit großem Kopf, die beißen [FEST].

## 8. Optik
Ziel [FEST]: echtes 3D, das wie gezeichnetes 2D aussieht, mit mehr Detail; Welt zum Gernhaben.
- Licht in drei Stufen mit Kantenlicht, weiche Schatten in Ecken, Farbverläufe statt Einfarbflächen, feinere Linien innen als außen.
- Giants mit Schichten: Panzerplatten, Kabel, Kolben, Abnutzung, Leuchtteile, die beim Ausholen angehen.
- Boden mit gemalter Struktur, Gras und Kabel im Wind, Staub, Funken, Wolkenschatten, kleine harmlose Tiere.
- Heute höchstens 26.700 Dreiecke je Raum bei stabilen 60 fps; Ziel etwa das Dreifache, auf dem Handy messen.
- **Zuerst eine Stilprobe:** Rammbock und ein Raum als Bild. Erst nach dem Ja kommt der Rest dran [VORSCHLAG].

## 9. Geschichte und Station
- Giants kämpften für ihre Fraktionen gegeneinander und ließen uns in Ruhe. Plötzlich greifen sie auch uns an [FEST].
- Passt zur alten Fassung: Alle halten es für freien Willen; in Wahrheit steckt der **Strippenzieher** dahinter [VORSCHLAG].
- Nach dem Tutorial gründen wir die Raumstation als Außenposten, mit zwei Leuten: Aufträge und Schmiede [FEST].
- Mit dem Schiff wählt man Welt und Region. Je stabiler es ist, desto weiter kommt man [FEST].
- Beim ersten Besuch errichtet man das Basislager. Start per Auftrag oder freie Erkundung, später Boss-Rush [FEST].

### Tutorial: drei Vorschläge
1. **„Der Tag, an dem sie sich umdrehten“** (Empfehlung). Du begleitest einen Frachter zum Schrottplatz. Rammbock und Drahtmarder kämpfen
   wie immer gegeneinander, du läufst und kletterst dazwischen durch und bist ihnen egal. Dann ein Ton, beide erstarren und drehen sich zu dir.
   Ausweichen, kontern, ein Teil abschlagen. Der Frachter stürzt ab und wird zur **Absturzstelle**, die man später bejagt.
   Zwei Überlebende fliegen mit dir zur verlassenen Station: die spätere Auftragsstelle und die Schmiede.
2. **„Letzte Schicht“.** Du arbeitest auf dem Schrottplatz, der Rammbock ist seit Jahren der friedliche Nachbar. Heute nicht.
   Persönlicher, kleiner, günstiger zu bauen.
3. **„Prüfstand“.** Übungsraum auf der Station, der zum Ernstfall wird. Am günstigsten, erzählt aber am wenigsten.

## 10. Reihenfolge
Jedes Paket endet mit Tests, Commit und APK. So gibt es immer eine spielbare Fassung, auch wenn das Limit mittendrin endet.
**Nach jedem Teil gibt der Nutzer Rückmeldung mit Log; erst danach beginnt der nächste** [FEST].

| Version | Inhalt | Testfrage |
|---|---|---|
| **0.7a Kampf, erster Test** | Drei Schadensarten, Kernschock, Farben · Tempo, Abbrechen, Waffe weg/bereit, Rennen · Schwert und Klingen neu · Rammbock mit aufgeladenen Angriffen, schmalen Treffern, Overclock-Angriffen · **Prüfstand** zuhause: Übungsgegner, der ständig auflädt | Kann man mit dem Schwert gut unterbrechen? Fehlt den Klingen etwas? |
| **0.7.2 Grind-Paket** (gebaut) | Feuer und Kabelbrand-Marder · Stufen und Systemkerne · Klingenaxt, zwei Feuerwaffen · drei Rüstungssets · Fundstellen · Schmiede · Einführung am Prüfstand | Macht das Sammeln Spaß? Stimmen die Mengen? |
| **0.7.3 Optik und Spielgefühl** (gebaut) | neuer Look · weichere Bewegung · Impuls als Welle · Marder gegen den Hammer · Messstand | Sieht es besser aus, läuft es runder? |
| **0.7.4 Neue Kombos** (gebaut) | Hammer mit vier Patronen · `S S S` schmettert um · Aufladen in der Luft · Klingen mit Serien und neuem Dash | Versteht man das Prinzip ohne Erklärung? |
| **0.7b Kampf, Rest** | Werte aus dem Test · Drahtmarder neu, Wut | Fühlt sich jede Waffe anders und schwer genug an? |
| **0.8 Region** | Stilprobe · Räume, Formen, Höhen, Klettern · Ressourcen, Schrotthunde · Giants mit mehr Detail | Bleibt man gern dort? |
| **0.9 Fortschritt** | Schaltkreis statt Module · zwei Gadgets · Station, Schiff, Basislager in einfacher Form | Jagt man gezielt? |
| **0.10 MVP** | Drei Aufträge mit Etappen · Tutorial · Ton | Kommen Fremde ohne Erklärung klar? |

Nach dem MVP: mehrere Waffen je Typ, Neu-Würfeln raus, langsamerer Fortschritt, Elemente, Druckwellen-Schwert, Fernkampf, Boss-Rush, weitere Welten.

### 0.7a im Detail
**Gebaut in 0.7.0.** Abweichungen und Entscheidungen beim Bauen:
- Klingen: `A` ist reiner Kernschaden, nur der Dash schneidet. Ausfallstoß des Schwerts macht Kernschaden.
- **Kern-Schläge suchen** offene Stellen, sonst den Rumpf; heile Teile treffen sie nur, wenn nichts anderes in Reichweite ist. Ohne das waren die
  Klingen gegen den Rammbock langsamer als der Hammer (109–131 s gegen 98–101 s).
- Giant-Leben erhöht: Rammbock 14.000, Alpha 19.500, Marder 11.500. Jagddauer des Test-Bots mit +3, je 3–4 Läufe (in 0.6 gegen den Rammbock 36–51 s;
  der Nutzer brauchte dort etwa ein Viertel länger als der Bot):

  | | Klingen | Schwert | Hammer |
  |---|---|---|---|
  | Rammbock | 83–93 s | 100–124 s | 98–101 s |
  | Drahtmarder | 59–98 s | 96–109 s | 91–104 s |
  | Treffer je Sekunde | 2,6 | 1,5 | 1,1 |
  | erlittener Schaden (Rammbock) | 570 | 330 | 410 |

  Die Klingen stecken am meisten ein; der Bot weicht mit ihnen aber nicht aus, sondern dasht nur zum Angriff. Hammer 1,1 Treffer/s liegt über dem Ziel
  von 0,4 [offen, nach Rückmeldung zum Tempo].
- `balance.gd` warnt: Klingen legen den Drahtmarder etwa 29 % schneller als Schwert und Hammer (Ziel 15 %). In 0.7b mit seinem Umbau angehen.
- Flächen des Drahtmarders bleiben bis 0.7b immer sichtbar, weil ihm eigene Haltungen beim Ausholen noch fehlen.
- Wegstecken mit gehaltenem `D`: Das Ausweichen kommt sofort, beim Weiterhalten nach 0,75 s das Wegstecken, danach rennt man.
- Die große Druckwelle ist aus dem Code raus; für das spätere Schwert steckt sie im Commit `2ce0865`.

### 0.7.1: Rückmeldung zu 0.7.0
**Gebaut.** Was der Nutzer wollte [FEST] und was daraus wurde:
- Finger verdecken nicht zu viel, Tempo passt: beides bleibt.
- **Trefferflächen sind die echten Umrisse** statt Kreise (`outline.gd`): je Stelle ein Umriss aus dem Modell, alle 3 Bilder neu, gut 0,08 ms auf dem
  Testrechner. Auch der Zusammenstoß mit dem Giant folgt ihnen. Einstellung „Umrisse der Giants zeigen“ zum Testen.
- **Freies und gezieltes Schlagen verbunden:** Der Schlag geht in Stickrichtung; ein passendes Teil knapp daneben zieht ihn zu sich
  (Klingen bis 55°, Schwert 40°, Hammer 25°, aufgeladen 0°) [Werte VORSCHLAG]. Ohne Stick sucht er das passende Teil.
- Unterbrechen, Haltungen, Hammer und Mindestanteile: siehe Abschnitt 3 und 5.
- **Kombo-Tabelle** samt Farben: Pause oder Werkbank → „Kombos und Farben“.
- Kleines weißes Zeichen ✂ oder ◆ über dem Teil, das der nächste Schlag trifft, statt leuchtender Teile. Schnitt ist jetzt klar blau statt türkisnah.
- Giant-Leben leicht gesenkt (12.800, Alpha 17.800, Marder 11.000), weil gemischte Arten je Treffer etwas weniger schaffen.
- Bot mit +3, je 3 Läufe:

  | | Klingen | Schwert | Hammer |
  |---|---|---|---|
  | Rammbock | 88–99 s | 103–129 s | 100–106 s |
  | Drahtmarder | 67–72 s | 97–99 s | 93–106 s |

- „Von oben nach unten fühlt es sich schneller an“: In der Welt sind alle Richtungen gleich (7,2 m/s). Das Bild zeigt aber rund 33 m in der Breite und
  nur 23 m in der Höhe: von oben nach unten ist man in 3,2 s durch, quer in 4,6 s. Nichts geändert.

Auswertung Log 0.7.0: 28 Unterbrechungen (Strahl 8, Sturm 8, Mörser 5, Zickzack 4, Drahtfächer 3), 12 davon in den ersten 0,35 s, also Zufall. Dazu brach
die volle Betäubung 1–4-mal je Kampf jeden Angriff ab. Jagden: Klingen 67–117 s, Schwert 84–148 s, Hammer 91 s; etwa 9 Tode; 57–60 fps.

### 0.7.2: Grind-Paket
Wunsch des Nutzers [FEST]: mehr zum Grinden schon im Test. Der Rammbock bleibt Titan, der Marder wird **Feuer (Kabelbrand)** und gibt eine Variante für
Doppelklingen und Klingenaxt. Je ein Rüstungsset pro Giant und eines für den Schrottplatz. Ein richtiges Schmiede-Menü, alles nach dem Tutorial mit kurzer Erklärung.
Der Hammer muss wie die Klingen den Schwanz abbekommen können.

**So gebaut** [Werte und Namen VORSCHLAG]:
- **Waffen:** vier Grundwaffen in Titan von Anfang an, dazu Kabelbrand-Klingen und Kabelbrand-Axt. Klasse = Bewegungen und Rolle, Element und Eigenheit je Waffe.
- **Stufen** roh 100 %, gehärtet 120 %, veredelt 140 %, Kosten nach der Tabelle in Abschnitt 3. Waffen aus Giant-Teilen sind beim Bauen gleich gehärtet.
- **Feuer:** 20 % des Schadens. 480 Feuerschaden, dann brennt der Giant 8 s und verliert 4 % Leben; danach jedes Mal das 1,5-Fache nötig. Feuer-Giants: halbe Wirkung, doppeltes Konto.
  Titan-Waffen haben 10 % mehr Wucht.
- **Kabelbrand-Marder:** Laser und Schweif setzen dich in Brand (2 Leben je halbe Sekunde, tötet nicht allein), der Zickzack lässt Flammen liegen. **Ausweichen löscht.**
- **Klingenaxt** wie in Abschnitt 3: vier Schläge, der erste und letzte gehalten aufgeladen; Block, Rundumschlag, Konter (0,24 s), Vergeltung.
- **Sets:** Bergungsset (Schrottplatz: Kits, Fundstellen), Rammwerk (schwer: Aufladen und Blocken billiger, steht fest), Kabelbrand (leicht: Ausweichen billiger, perfektes Ausweichen füllt die Leiste). Man sieht jedes Teil an der Figur.
- **Fundstellen:** vier je Gebiet, zwei im Nest, je Ausflug neu. Drei Stück Legierung oder Kristall.
- **Schmiede:** Liste, drehende Vorschau, Kosten mit Bestand und **Herkunft**. „Merken“ zeigt draußen, was noch fehlt. Module bleiben bis zum Schaltkreis als eigener Reiter.
- **Einführung:** vier Schritte am Prüfstand, überspringbar. Danach ist die Schmiede offen und erklärt jeden Reiter einmal.
- **Schwanz für alle:** Steht ein Teil allein vorn im Weg (der Schwanz, wenn man dahinter steht), trifft es jede Waffe. Hammer 20 % Schnitt statt 10 %, Klingen ebenso.
  Nachgerechnet braucht der Hammer gut doppelt so viel Schaden wie das Schwert, vorher dreimal so viel, und der Schlag zog lieber zu den Bruchstellen.
- Alte Spielstände: +1 bis +4 → gehärtet, +5 → veredelt, Alpha-Kern → Titan-Systemkern, Marder-Kern → Feuer-Systemkern, Rammpanzer → Rammharnisch.
- Bot, gehärtet, je 2 Läufe: Rammbock Schwert 95–116 s, Hammer 111–116 s, Kabelbrand-Klingen 101–104 s, Axt 134–149 s, Kabelbrand-Axt 120–135 s.
  Marder Axt 118–135 s, Kabelbrand-Axt 131–140 s, Kabelbrand-Klingen 106–117 s. Der Bot kontert kaum, ein Mensch mit der Axt sollte schneller sein.

Fragen nach 0.7.2: Stimmen die Mengen? Trifft man den Konter? Welches Set will man zuerst?

### 0.7.3: Optik und Spielgefühl
**Gebaut.** Wünsche des Nutzers [FEST]: weniger Low Poly, weniger hakelig, Impuls soll sichtbar wirken, Hammer gegen den Marder, eigener Messstand,
Log löschen können. Umsetzung [VORSCHLAG]:
- **Impuls ist eine echte Welle** (`impulse.gd`): läuft mit 20 m/s bis 7 m, wirkt genau dort und dann, wo sie ankommt. Keine Reichweitenprüfung vorab.
- **Hammer gegen Marder:** Er war wirklich zu zäh, denn fast alle Teile lassen sich nur abtrennen. Jetzt gibt es einen **Rückenkamm zum Brechen**
  (Drop: Panzersplitter, vorher Maskensplitter), weniger Leben (10.000) und weniger Widerstand; wuchtige Treffer bringen ihn ins **Straucheln**
  (2,2 s langsamer, kein Haken). Der Bot braucht mit dem Hammer etwa 120 s statt 163 s, gegen den Rammbock 112–123 s. Streuung bleibt groß (99–201 s).
- **Messstand** `tests/arena.sh [Läufe] [Stufe]`: Schaden am Übungsgegner und echte Jagden mit allen Grundwaffen. Der Prüfstand im Spiel schreibt seine
  Werte jetzt ins Log (`pruefstand`); in den Logs bis 0.7.2 standen sie nicht. Rumpfschaden roh: Klingen 100, Schwert 70, Hammer 75, Axt 60 je s.
- **Log:** nach dem Kopieren „Bisheriges Log löschen“ oder „Behalten“.
- **Look:** eigene Shader mit drei Lichtstufen, Kantenlicht und gemaltem Boden; runde Formen, Tannen, Container; Rammbock, Alpha und Kleinvieh neu
  gebaut. 2- bis 4-mal so viele Dreiecke bei etwa gleich vielen Zeichenaufrufen; **Bildrate auf dem Handy muss der Nutzer prüfen** (steht im Log).
- **Spielgefühl:** Figur läuft an (0,07 s) und rollt aus (0,1 s), dreht weich und legt sich in die Kurve; Zielen und Treffer zählen weiter sofort.
  Aus dem Ausweichen läuft man mit Schwung weiter. Wer nach einem Treffer lenkt, bricht das Auspendeln früher ab (leicht nach 60 %, schwer nach 85 %).
  Hiebe ziehen als Sichel in Schlagrichtung durch, Giants geben bei Treffern nach, Schritte und Aufschläge machen Staub.

Fragen nach 0.7.3: Läuft es flüssig? Reagiert die Figur gut oder rutscht sie? Ist der Marder mit dem Hammer jetzt fair?

Fragen nach 0.7.1: Fühlt sich das Zielen mit den Klingen jetzt richtig an? Ist klar, wann man unterbrechen kann? Welche Haltung nutzt man, welche nie?

### 0.7.4: Neue Kombos für Hammer und Klingen
**Gebaut** nach der Vorlage des Nutzers, siehe Abschnitt 3. Dazu beim Bauen entschieden [VORSCHLAG]:
- „50–70 % Wucht“ gilt für Schaden und Betäubung der leichten Schläge.
- Serien starten nur, wenn man SCHLAG beim vierten Mal neu drückt und hält. Wer am Handy den Knopf die ganze Zeit hält, spielt die normale Kombo.
- Der zweite und dritte `S` laden 25 % schneller, damit `S S S` in die 6 s eines unterbrochenen Giants passt.
- Zwei Fehler behoben: Kombos zählten nach dem letzten Schlag endlos weiter (`A A S` ging nur in der ersten Runde), und ein gehaltenes SCHWER verfiel,
  wenn man dabei getroffen wurde.
- **Messstand berichtigt:** Der Bot konnte bis 0.7.3 keine Taste halten, lud also mit dem Hammer nie auf und blockte mit der Axt nie.
  Die alten Hammer- und Axtwerte gelten nur für leichte Schläge. Neu:

  | | Klingen | Schwert | Hammer | Axt |
  |---|---|---|---|---|
  | Rumpfschaden je s | 138 | 63 | 109 | 68 |
  | Jagd Rammbock | 91–99 s | 114–118 s | 89–101 s | 122–130 s |
  | Jagd Marder | 82–99 s | 84–90 s | 74–87 s | 98–109 s |

  Der Hammer ist damit beim Bot die schnellste Waffe, weil er Patronen und Lücken perfekt nutzt. Erst am Log des Nutzers prüfen, dann senken.

Fragen nach 0.7.4: Ist das Prinzip der Patronen klar? Schafft man `S S S` im Kampf? Sieht der Dash so aus wie gemeint?

### Lücken vor 0.7a
Lücken, die beim Abgleich mit dem Code auffielen, und wie sie gelöst werden [VORSCHLAG]:
1. **Welches Teil wird getroffen?** Heute gehen heile Teile immer vor offenen Stellen, und auf dem Handy dreht sich jeder Schlag zur **Mitte** des
   Giants (`aim_direction` in `main.gd`). Klingen kämen so kaum an den Kern. Neu:
   - Die Schadensart sucht sich in Reichweite das passende Ziel [FEST]: Kern → offene Stelle, Schnitt → Teil zum Abtrennen, Bruch → Teil zum Brechen.
   - **Einstellung „Schläge in Blickrichtung“**, ein und aus [FEST].
     *Aus* (Start) [VORSCHLAG]: Der Schlag dreht sich zum passenden Teil; drückt man den Stick, gewinnt das Teil in Stickrichtung.
     *Ein:* Der Schlag geht genau dahin, wohin die Figur schaut, ohne Nachdrehen. Liegen dort mehrere Teile, zählt weiter das passende.
   - Das Teil, das der nächste Schlag träfe, leuchtet in beiden Fällen schwach auf [VORSCHLAG].
   - Das Log notiert die Einstellung und wie viele Treffer auf dem passenden Teil landen, so sieht man, was besser funktioniert.
2. **Einstellungen** (fehlen noch), erreichbar in der Pause und zuhause: Blickrichtung, Vibration, Kamerawackeln, Bodenflächen immer anzeigen.
   Lautstärke kommt mit dem Ton. Rennen kostet im Kampf Stamina, sonst nicht [VORSCHLAG].
3. **Haltung wählen:** Nach `F` sind 2 s Zeit, die Tasten zeigen solange die Haltungen an. Man kann dabei laufen.
4. **Hammer** bleibt wie in 0.6; sein Impuls liegt auf der Fähigkeitstaste. Aufladen kostet schon Stamina.
5. **Drahtmarder** behält seine Angriffe; Zickzack und Drahtfächer laden sichtbar auf und sind unterbrechbar.
6. **Aufwerten** bleibt bis 0.9 bei Schrott, damit Testen schnell geht. Der Spielstand bleibt.
7. **Prüfstand:** unzerstörbarer Übungsgegner mit einem Teil zum Brechen, einem zum Abtrennen und einer offenen Stelle. Lädt alle 5 s auf und
   zeigt Schaden je Art und ob eine Unterbrechung zu früh, zu spät oder richtig war.

8. **Kamera** (Frage des Nutzers: drehbar, damit die Finger den Giant nicht verdecken?): Am Handy rückt der Kampf in die obere Bildmitte, weg von den
   Daumen; steht der Giant unter einem, rückt sie stärker nach [VORSCHLAG]. Drehen in festen Schritten erst in 0.8 prüfen, wenn die Räume neu
   entstehen: Heute sind die Wände oben im Bild hoch und unten niedrig, gedreht verdecken sie die Sicht. Freies oder automatisches Drehen nicht, weil
   beide Daumen belegt sind und sich beim Umrunden ständig die Stickrichtung ändern würde.

Fragen an den Nutzer nach 0.7a: Verdecken die Finger noch zu viel? Ist das Tempo schwer genug? Unterbrechen mit dem Schwert: zu leicht, zu schwer, lohnend? Sind Klingen ohne
iframes zu verwundbar? Fehlt ihnen eine Taste? Werden die Haltungen benutzt, und welche?

## 11. Auswertung zweites Log 0.6.0 (37 Minuten, 21 Siege, 1 Tod)
- Trefferraten bestätigen „zu schnell“: Klingen 3,9 je Sekunde, Schwert 1,5, Hammer 0,5. Jagden dauern 30–92 s.
- **Hinterhalt ist zu stark:** Schwert mit dieser Kombination hatte bis zu 29 Krits bei 31 Treffern und nahm in 3 von 5 Jagden keinen
  Schaden. Ausweichen, schlagen, ausweichen schlägt alles andere. Mit der Rolle würde das noch stärker: höchstens alle 5 s ein Krit.
- **Alle vier versteckten Kombinationen gefunden**, aber durch Probieren an der Werkbank statt auf der Jagd. Vorschlag: Eine Kombination
  zeigt sich erst, wenn sie im Kampf zum ersten Mal wirkt. Das übernimmt ab 0.9 der Schaltkreis.
- Neu gewürfelt wurde bis zu siebenmal hintereinander (bleibt im MVP).
- Im Log ergänzen: Ausweichen, schwere Angriffe, Kits, Pylonen, Schaden je Art, Haltung, Konter.

## 12. Hinweise für die Umsetzung
- Schon in 0.7a: Waffen und Giant-Teile bekommen ein Feld `element` (vorerst überall `titan`), der Kern ein eigenes. Schaden läuft durch eine
  einzige Funktion (Art, Ort, Element), damit Elemente später nur Daten sind.
- `weapons.gd`: je Angriff `type` (slash/break/core oder Mischung) statt `AFFINITY` in `items.gd`; `cancel` je Angriff.
- `touch.gd`: Impuls-Taste wird Fähigkeitstaste, Beschriftung je Waffe und Zustand; schwere Taste bei Klingen ausblenden.
- `wave.gd` für Rupture Stance (klein) und das spätere Druckwellen-Schwert weiterverwenden.
- `boss.gd`: Rammbock-Overclock zu allgemeiner Wut verallgemeinern; Angriffe bekommen `interrupt` und `telegraph`.
- Alte Module bis 0.9 nur so weit anpassen, dass nichts kaputt ist; keine Arbeit hineinstecken, der Schaltkreis ersetzt sie.
- `tests/balance.gd` schon in 0.7a anlegen (Regel 1 und 4 für drei Waffen), in 0.7b um die Axt erweitern.
